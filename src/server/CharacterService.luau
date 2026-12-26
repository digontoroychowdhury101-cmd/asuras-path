--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/CharacterService
-- Authoritative entity coordinator for player characters and PvE humanoids. Runs CombatRules on a
-- fixed 60 Hz clock, resolves weapon contact through LagCompensation and replicates each fighter as
-- a packed base64 attribute plus a batched event stream. Behaviour (AI) and world rules (altars,
-- bloodstains, progression) attach through step listeners, event subscriptions and hooks.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local Settings = require(Shared.Shared.CombatSettings) :: any
local Schema = require(Shared.Simulation.MoveSchema) :: any
local Weapons = require(Shared.Simulation.WeaponSchema) :: any
local Combat = require(Shared.Simulation.CombatRules)
local Strike = require(Shared.Simulation.StrikeGeometry)
local Trajectories = require(Shared.Shared.StrikeTrajectories)
local Bodies = require(Shared.Shared.BossBodies) :: any
local Contact = require(Shared.Shared.ContactCues)
local InputBuffer = require(Shared.Simulation.InputBuffer)
local Tempo = require(Shared.Simulation.Tempo) :: any
local Protocol = require(Shared.Shared.IntentProtocol)
local AnimationCatalog = require(Shared.Shared.AnimationCatalog)
local Lag = require(script.Parent:WaitForChild("LagCompensation") :: ModuleScript)
local Recovery = require(script.Parent:WaitForChild("RecoveryRules") :: ModuleScript)

local Persistence: any = nil
pcall(function()
	Persistence = require(script.Parent:WaitForChild("PersistenceService", 5) :: ModuleScript)
end)

type Fighter = Combat.Fighter
type Event = Combat.Event
type History = Lag.History
type Bucket = Protocol.Bucket
type WeaponType = Combat.WeaponType
export type EntityKind = "Player" | "Enemy"

export type EnemySpec = {
	Name: string,
	Weapon: WeaponType,
	CFrame: CFrame,
	Template: Model?,
	Stats: Combat.Stats?,
	Definition: string?,
	BodyColor: { number }?,
	Boss: boolean?,
	Ordinary: boolean?, -- an ordinary foe (AIService.SpawnMob, no one-time Reward): a deathblow kills it outright
}

export type Hooks = {
	RespawnPoint: ((userId: number) -> CFrame?)?,
	WakeReady: ((userId: number) -> boolean)?, -- whether the ground at the respawn point is written yet
	Stats: ((userId: number) -> Combat.Stats?)?,
	Loadout: ((userId: number) -> (string?, string?))?,
	CanEquip: ((userId: number, weapon: string) -> boolean)?,
	Rest: ((userId: number) -> (boolean, string))?,
	Heal: ((userId: number) -> (boolean, string))?,
	Interact: ((userId: number) -> (boolean, string))?,
	LevelUp: ((userId: number, attribute: string) -> (boolean, string))?,
	Swap: ((userId: number) -> (boolean, string))?,
	Travel: ((userId: number, altarId: string) -> (boolean, string))?,
	Skip: ((userId: number) -> (boolean, string))?,
}

export type Entity = {
	Id: number,
	Kind: EntityKind,
	Player: Player?,
	Model: Model,
	Humanoid: Humanoid,
	Root: BasePart,
	Fighter: Fighter,
	History: History,
	Buffer: InputBuffer.Buffer,
	IntentLog: { string }, -- the latest terminal intent records, replicated as AsuraIntent
	Eligible: InputBuffer.Filter,
	Actions: Bucket,
	LastSeq: number,
	GuardOff: number?, -- when a guard let go during a stall comes down (dueAt)
	Scratch: buffer,
	Packed: string,
	MirroredHealth: number,
	WalkSpeed: number,
	Pace: number, -- AI walk/run fraction of the combat walk speed (MobSpacing.pace); players stay at 1
	MoveCap: number?, -- a boss body's fastest ground speed, studs per second (SetMotionLimits)
	TurnLimit: number?, -- a boss body's fastest turn, degrees per second (SetMotionLimits)
	NeutralTurnLimit: number?, -- the same, outside its attacks only: they keep the shared windup turn (SetMotionLimits)
	Steered: boolean?, -- only Face turns this body, whatever way it walks (Steer)
	MotionRamp: number?, -- seconds a boss body takes to reach its full walk speed and turn rate from a stand (SetMotionLimits)
	MoveSince: number?, -- when it last started walking from a stand, and when its turn last began and last stepped (MotionRamp)
	StopRamp: number?, -- seconds a boss body takes to brake from its full walk speed to a stand at its goal (SetMotionLimits)
	FullSpeed: number?, -- its walk speed this tick before the ramp and the brake (StopMoving's eased stop reads it)
	GaitIntent: number?, -- the speed it is being taken to, 0 standing (AsuraGaitIntent, ramped bodies only)
	BrakeUntil: number?, BrakeFull: number?, -- a boss move's windup brake (BrakeTo): until when, and from what full speed
	TurnSince: number?,
	TurnedAt: number?,
	StrikeLow: boolean?, -- a colossus's blows sweep at a standing player's height, not at his own root (SetMotionLimits)
	FaceAim: Vector3?, -- where Face last told a turn-limited body to look, and when (stepTurn)
	FaceAimAt: number?,
	PivotSince: number?, -- when a turn-limited body began standing to turn onto its path (applyLocomotion)
	JumpHeight: number,
	AppliedDashSeq: number,
	Carried: boolean?, -- on its way through a step of its own (applyDash)
	WeaponPart: BasePart?,
	Connections: { RBXScriptConnection },
	RespawnAt: number,
	DespawnAt: number,
	Respawning: boolean,
	Shrine: CFrame?,
	Duel: string?,
	SpawnOverride: CFrame?,
	Placement: Recovery.Hold?,
	Definition: string?,
	Boss: boolean,
	Ordinary: boolean?, -- a deathblow kills it outright (SpawnEnemy's spec)
	LastMoveTo: Vector3,
	MoveIssuedAt: number,
	Style: string,
	Elo: number,
	Vip: boolean,
	Cosmetics: any,
	-- StrikeGeometry facing/air state: press aim and committed yaw (each keyed by Fighter.MoveStart),
	-- last enemy Face time and the airtime allowances.
	Omni: { Aim: number?, AimFor: number, Yaw: number?, YawFor: number, LastFace: number, Air: Strike.Air,
		Blade: any?, BladeFor: string?, BladeScale: number, Cut: number?, Cover: any?, SweepFor: number?, SweepAt: Vector3?,
		-- Settle (StrikeGeometry): where the foe a light was pressed at stood, and where the attacker stood, at the press.
		Anchor: Vector3?, AnchorFrom: Vector3?, AnchorFor: number? },
}

type Duel = {
	Id: string,
	Mode: string,
	A: number,
	B: number,
	Complete: (string, number?, boolean, number, { [number]: number }) -> any,
	Finished: boolean,
	Spawns: { CFrame }?,
	Xp: { [number]: number },
}

type EventListener = (event: Event, point: Vector3?) -> ()
type StepListener = (now: number, dt: number) -> ()
type EntityListener = (id: number, kind: EntityKind) -> ()

local Service = {}
local Appearance = require(script.Parent:WaitForChild("FighterAppearance") :: ModuleScript)
local WeaponModels = require(script.Parent:WaitForChild("WeaponModels") :: ModuleScript)
local ArmorSkin = require(script.Parent:WaitForChild("ArmorSkin") :: ModuleScript)
local EnemyAppearance = require(script.Parent:WaitForChild("EnemyAppearance") :: ModuleScript)

local TICK: number = Tempo.TickSeconds
local MAX_CATCHUP: number = Config.Movement.MaxCatchupSteps
local BREAK = 0.75 -- seconds: a stop this long is not made good (Start), the fight goes on from the server's own time
local SNAPSHOT_INTERVAL = math.max(1, math.floor(Tempo.TickRate / Config.Network.SnapshotRate + 0.5))
local STATE_ATTRIBUTE = "AsuraState"
local ID_ATTRIBUTE = "AsuraId"
local ENEMY_TAG = "AsuraEnemy"
local FACING_DOT = 0.15
local MOVE_RENEW = 4 -- seconds; Humanoid:MoveTo times out after 8
local PROTOCOL_TAG = "Asura1"
local MAX_SEQUENCE_GAP = 4096
local DEFAULT_JUMP = 7.2

local INTENT_ACTIONS: { [string]: boolean } = {
	Light = true,
	Heavy = true,
	WeaponArt = true,
	Roll = true,
	Dash = true,
	Deflect = true,
	Block = true,
	Sprint = true,
	Feint = true,
	Equip = true,
	Swap = true,
	Rest = true,
	Heal = true,
	Interact = true,
	LevelUp = true,
	Travel = true,
	Skip = true,
}
local BUFFERED: { [string]: boolean } = { Light = true, Heavy = true, WeaponArt = true, Roll = true, Dash = true, Deflect = true }
local INTENT_KEYS: { [string]: string } = {
	seq = "number",
	action = "string",
	time = "number",
	variant = "string",
	x = "number",
	z = "number",
	held = "boolean",
}

local entities: { [number]: Entity } = {}
local byModel: { [Model]: Entity } = {}
local playerConnections: { [number]: { RBXScriptConnection } } = {}
local pendingSpawn: { [number]: boolean } = {}
local retryAt: { [number]: number } = {}
local awaited: { [number]: boolean } = {} -- Service.Await
local connections: { RBXScriptConnection } = {}
local frameEvents: { Event } = {}
local eventPoints: { [Event]: Vector3 } = {}
local stepTimes: { number } = {}
local eventListeners: { EventListener } = {}
local stepListeners: { StepListener } = {}
local addedListeners: { EntityListener } = {}
local removedListeners: { EntityListener } = {}
local spawnedListeners: { EntityListener } = {}
local hooks: Hooks = {}
local stepTimeIndex = 0
local droppedSteps = 0
local running = false
local frameAt = 0 -- the server's clock at the last frame (Start)
local clockWorst, clockLate, clockTold = 0, 0, 0 -- how far the fight's clock has been from the server's own (Start)
local tickCount = 0
local terminal: (e: any, seq: number, status: string, reason: string) -> () -- intent records, defined with report
-- Boss pulses submitted by step listeners this tick (BossAttackService, BossHazards); resolved in the
-- contact phase after the tick's intents drain, so a deflect pressed for the impact tick counts.
-- Boss contacts wait here. A player target that could still defend is given the same bounded grace a weapon
-- contact gets (graceFor), so a deflect or dash pressed in time but still in flight counts. At, State, Facing,
-- Invulnerable and Slipped are stamped when the contact is first seen; Until is set only while it is held.
type BossContact = { Source: number, Target: number, Damage: number, Posture: number, Kind: string, Above: boolean?, Escaped: ((Vector3) -> boolean)?,
	Cut: Combat.Cut?, At: number?, State: string?, Facing: boolean?, Invulnerable: boolean?, Slipped: boolean?, Until: number? }
local bossContacts: { BossContact } = {}
local resolveBossContacts: () -> ()
local simTime = 0
-- Enemy entity ids count down from far below zero: Studio's local test players get UserIds -1, -2, ...,
-- and an enemy holding the same id made ensurePlayer skip spawning them (no multi-client tests).
local nextEnemyId = -1000000
local duels: { [string]: Duel } = {}

local net = Shared:WaitForChild("Net")
local actionRemote = net:WaitForChild("ActionIntent") :: RemoteEvent
local eventRemote = net:WaitForChild("StateSnapshots") :: RemoteEvent

local function rootFolder(name: string): Folder
	local root = Workspace:FindFirstChild(Config.Names.Root)
	if not root then
		local folder = Instance.new("Folder")
		folder.Name = Config.Names.Root
		folder.Parent = Workspace
		root = folder
	end
	local child = (root :: Instance):FindFirstChild(name)
	if not child then
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = root
		child = folder
	end
	return child :: Folder
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function notify(list: { EntityListener }, id: number, kind: EntityKind)
	for _, listener in table.clone(list) do
		local ok, problem = pcall(listener, id, kind)
		if not ok then
			warn("[CharacterService] Entity listener failed: " .. tostring(problem))
		end
	end
end

local function subscribe<T>(list: { T }, listener: T): () -> ()
	table.insert(list, listener)
	return function()
		local index = table.find(list, listener)
		if index then
			table.remove(list, index)
		end
	end
end

local function awardXp(e: Entity, amount: number)
	local duelId = e.Duel
	local active = if duelId then duels[duelId] else nil
	if not active or active.Finished or active.Mode ~= "Ranked1v1" or e.Kind ~= "Player" then
		return
	end
	active.Xp[e.Id] = (active.Xp[e.Id] or 0) + amount
end

local function hostile(a: Entity, b: Entity): boolean
	if a.Id == b.Id then
		return false
	end
	-- Duelists are sealed inside their match: nothing outside it can strike in, nor they out.
	if (a.Duel ~= nil) ~= (b.Duel ~= nil) then
		return false
	end
	if a.Kind ~= b.Kind then
		return true
	end
	if a.Kind == "Enemy" then
		return false
	end
	if a.Duel ~= nil and a.Duel == b.Duel then
		return true
	end
	return false
end

local function flatUnit(v: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	local magnitude = flat.Magnitude
	if magnitude < 1e-5 then
		return Vector3.zero
	end
	return flat / magnitude
end

local function facingDot(from: Entity, toward: Entity): number
	local look = flatUnit(from.Root.CFrame.LookVector)
	local direction = flatUnit(toward.Root.Position - from.Root.Position)
	return look:Dot(direction)
end

local function alive(e: Entity): boolean
	return e.Model.Parent ~= nil and e.Humanoid.Parent ~= nil and e.Root.Parent ~= nil
end

-------------------------------------------------------------------------------------------------
-- Weapon visuals, tint and procedural weapon volumes
-------------------------------------------------------------------------------------------------

-- A production skin that carries its own weapon mesh (BossSkin: OwnsWeapon) keeps the held weapon
-- visual hidden; the weapon is attached after the skin, so the skin's own pass never sees it.
local function hideSkinnedWeapon(e: Entity)
	local skin = e.Model:FindFirstChild("AsuraBossSkin")
	if not skin or skin:GetAttribute("OwnsWeapon") ~= true then
		return
	end
	for _, name in { "AsuraWeapon", "ArsenalWeapon" } do
		local held = e.Model:FindFirstChild(name)
		if not held then continue end
		for _, part in held:GetDescendants() do
			if part:IsA("BasePart") then part.Transparency, part.CastShadow = 1, false end
		end
		if held:IsA("BasePart") then held.Transparency, held.CastShadow = 1, false end
	end
end

local function attachWeapon(e: Entity)
	if e.WeaponPart then
		e.WeaponPart:Destroy()
		e.WeaponPart = nil
	end
	if e.Model:GetAttribute("AsuraWeaponVisual") == "Costume" then
		e.Model:SetAttribute("AsuraWeapon", e.Fighter.Weapon);return -- the boss look carries its weapon
	end
	if WeaponModels.attach(e.Model,e.Fighter.Weapon) then
		e.Model:SetAttribute("AsuraWeapon",e.Fighter.Weapon);hideSkinnedWeapon(e);return
	end
	e.Model:SetAttribute("AsuraWeapon", e.Fighter.Weapon)
	local hand = e.Model:FindFirstChild("RightHand") or e.Model:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local part = WeaponModels.stockPart(e.Fighter.Weapon)
	if not part then return end
	part.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.5, -part.Size.Z * 0.5 + 0.4)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = part
	weld.Parent = part
	part.Parent = e.Model
	WeaponModels.dress(part, e.Fighter.Weapon, nil, e.Definition)
	e.WeaponPart = part
	hideSkinnedWeapon(e)
end

local function tint(model: Model, rgb: { number })
	if model:GetAttribute("AsuraCostume") ~= nil then
		return -- authored looks recolour per phase themselves (CostumeKit)
	end
	local color = Color3.fromRGB(rgb[1] or 255, rgb[2] or 255, rgb[3] or 255)
	local attire = model:FindFirstChild("AsuraAttire")
	for _, descendant in model:GetDescendants() do
		local fitting = descendant.Parent ~= nil and descendant.Parent.Name == "AsuraWeapon" -- WeaponModels.dress
		if descendant:IsA("BasePart") and descendant.Name ~= "HumanoidRootPart" and descendant.Name ~= "AsuraWeapon" and not fitting
			and not (attire and descendant:IsDescendantOf(attire)) then
			descendant.Color = color
		end
	end
end

-- World-space weapon segment for a move at `progress` through its active frames: the visible blade baked from the
-- clip this fighter plays (StrikeTrajectories, chosen at commit) where there is one, otherwise StrikeGeometry's
-- generic path (slashes sweep the authored arc around the root, thrusts extend along the facing; lunge and reach bonus
-- fold into the tip). The client draws the same path, so no client pose decides a hit.
local function weaponSegment(rootCFrame: CFrame, move: Combat.MoveData, progress: number, bonus: number, omni: any?): (Vector3, Vector3)
	local blade = if omni and omni.BladeFor == move.Id then omni.Blade else nil
	local ax, ay, az, bx, by, bz
	if blade then
		ax, ay, az, bx, by, bz = Trajectories.segment(blade, progress, bonus, omni.BladeScale)
	else
		ax, ay, az, bx, by, bz = Strike.segment(move, progress, bonus)
	end
	return rootCFrame:PointToWorldSpace(Vector3.new(ax, ay, az)), rootCFrame:PointToWorldSpace(Vector3.new(bx, by, bz))
end

-- World-space point where the arm behind a baked blade leaves the body (StrikeTrajectories.arm), or nil on the
-- generic path, whose segment already starts there.
local function armRoot(rootCFrame: CFrame, move: Combat.MoveData, omni: any?): Vector3?
	if not (omni and omni.BladeFor == move.Id and omni.Blade) then
		return nil
	end
	return rootCFrame:PointToWorldSpace(Vector3.new(Trajectories.arm(omni.BladeScale)))
end

local function yawOf(cframe: CFrame): number
	local look = cframe.LookVector
	return Strike.yaw(look.X, look.Z) or 0
end

local FACE_KEEP = 0.25 -- seconds a Face aim stays live: a few thinks, so the turn runs on between them and stops when the AI stops asking
local PIVOT_MAX = 1.5 -- seconds a turn-limited body may stand to turn onto its path before it walks as it stands
-- A body with a turn limit turns toward the last point Face named a tick's worth at a time, so a large body never steps round in
-- think-sized jumps. The rules are Face's: its limit in neutral, the slower of it and the shared rate in a windup or recovery,
-- and no turn in the commit lead, a swing, a dash or a stun.
-- The limit a body turns at now: its TurnLimit always, its NeutralTurnLimit only in neutral (no windup, swing or recovery).
local function turnLimit(e: Entity): number?
	if e.TurnLimit then return e.TurnLimit end
	return if e.NeutralTurnLimit and Strike.turnStep(e.Fighter.State, 0, 0, 1) == math.huge then e.NeutralTurnLimit else nil
end

local function stepTurn(e: Entity)
	local aim, limit = e.FaceAim, turnLimit(e)
	if not aim or not limit or simTime - (e.FaceAimAt or -math.huge) > FACE_KEEP then return end
	local f = e.Fighter
	if f.State == "Dashing" or f.State == "Active" or Schema.isStunned(f.State) or Schema.isLocked(f.State) then return end
	local origin = e.Root.Position
	local direction = flatUnit(aim - origin)
	if direction.Magnitude == 0 then return end
	local startup = if f.Move then f.Move.Timing.StartupSeconds else 0
	-- A body with a MotionRamp eases into each neutral turn, so its planted paws are not dragged before its turn clip steps them
	-- round. Windups keep their full tracking (tells stay as fair as before); only a turn after a full ramp's stillness restarts it.
	local ramp = 1
	if e.MotionRamp and Strike.turnStep(f.State, 0, 0, 1) == math.huge then
		if not e.TurnSince or simTime - (e.TurnedAt or -math.huge) > e.MotionRamp then e.TurnSince = simTime end -- a windup turn sets TurnedAt only
		ramp = math.clamp((simTime - (e.TurnSince :: number) + TICK) / e.MotionRamp, 0, 1)
	end
	local step = math.min(Strike.turnStep(f.State, simTime - f.StateStart, startup, TICK), math.rad(limit) * TICK * ramp)
	local from = yawOf(e.Root.CFrame)
	local yaw = Strike.turn(from, Strike.yaw(direction.X, direction.Z) :: number, step)
	if math.abs(yaw - from) < 1e-5 then return end
	e.TurnedAt = simTime
	e.Root.CFrame = CFrame.new(origin) * CFrame.Angles(0, yaw, 0)
	-- Writing the root CFrame cancels the Humanoid's MoveTo (see Face): keep the walk going through the turn.
	local goal = e.LastMoveTo
	if goal.X < math.huge and Vector3.new(goal.X - origin.X, 0, goal.Z - origin.Z).Magnitude > 0.5 then
		e.Humanoid:MoveTo(goal)
	end
end

-- The attacker's frame for the current swing: its live root turned to the committed yaw. Without a
-- commit for this move it is the live root, so nothing changes until a swing is out.
local function strikeFrame(e: Entity): CFrame
	local omni, root = e.Omni, e.Root.CFrame
	if omni.Yaw == nil or omni.YawFor ~= e.Fighter.MoveStart then
		return root
	end
	return CFrame.new(root.Position) * CFrame.Angles(0, Strike.delta(yawOf(root), omni.Yaw :: number), 0) * root.Rotation
end

local function weaponRadius(f: Fighter): number
	return if f.Weapon == "Unarmed" then 0.55 else 0.3
end

-------------------------------------------------------------------------------------------------
-- Entity construction
-------------------------------------------------------------------------------------------------

-- Ground probe for bodies that can jump; anchored (scripted flight) roots never count as airborne.
local airParams = RaycastParams.new()
airParams.FilterType = Enum.RaycastFilterType.Exclude
airParams.RespectCanCollide = true
local function airborne(e: Entity): boolean
	local root = e.Root
	if root.Anchored then
		return false
	end
	airParams.FilterDescendantsInstances = { e.Model }
	local reach = e.Humanoid.HipHeight + root.Size.Y * 0.5 + Settings.Tracking.AirborneClearance
	return Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), airParams) == nil
end

local function ruleset(e: Entity): string?
	local value = e.Model:GetAttribute("AsuraRuleset")
	return if type(value) == "string" then value else nil
end

local function eligibleFor(e: Entity): InputBuffer.Filter
	return function(action: InputBuffer.BufferedAction, _variant: string): boolean
		local f = e.Fighter
		local now = simTime
		-- Air rules hold refused presses in the buffer, so a heavy pressed just before landing fires on touchdown.
		if not (Strike.airAllows(e.Omni.Air, action, ruleset(e))) then
			return false
		end
		if action == "Light" then
			local kind: Combat.MoveKind = if f.Sprinting and f.State == "Idle" then "RunningAttack" else "Light"
			local move = Combat.selectMove(f, kind, now)
			return (Schema.canAct(f.State, kind, f.Stamina, f.Posture, Combat.context(f, now, { StaminaCost = move.StaminaCost, ComboWindowOpen = Combat.comboWindowOpen(f, now, kind) })))
		elseif action == "Heavy" or action == "WeaponArt" then
			local move = Combat.selectMove(f, action :: Combat.MoveKind, now)
			local extra = { StaminaCost = move.StaminaCost, QiCost = if move.QiCost > 0 then move.QiCost else nil, TargetDeathblowable = true,
				CancelWindowOpen = Combat.cancelWindowOpen(f, now, action) }
			return (Schema.canAct(f.State, action, f.Stamina, f.Posture, Combat.context(f, now, extra)))
				or (action == "Heavy" and (Schema.canAct(f.State, "Deathblow", f.Stamina, f.Posture, Combat.context(f, now, extra))))
		end
		if (action == "Deflect" or action == "Block") and Combat.defenceLocked(f, now) then
			return false -- held until the recoil or the dodged recovery ends, as the rules would refuse it now
		end
		return (Schema.canAct(f.State, action, f.Stamina, f.Posture, Combat.context(f, now)))
	end
end

-- With Flow a light may wait a whole beat. One pressed before a guard or a dodge must not then swing the player out of it.
local function calmLights(e: Entity, pressedBefore: number)
	if e.Fighter.Flow then
		InputBuffer.discard(e.Buffer, "Light", pressedBefore)
	end
end

local function disconnectAll(list: { RBXScriptConnection })
	for _, connection in list do
		connection:Disconnect()
	end
	table.clear(list)
end

local function mirrorHealth(e: Entity)
	local f = e.Fighter
	-- A dead Humanoid's Animator stops stepping, so an actor with an authored Death clip stays nominally
	-- alive while the clip plays. The fighter's KO state, not this mirror, is what every rule reads.
	local health = if f.State == "KO" then (if e.Model:GetAttribute("AsuraAuthoredDeath") == true then 0.01 else 0) else math.max(f.ActiveHP, 0.01)
	local maximum = f.MaxHP
	if math.abs(e.Humanoid.MaxHealth - maximum) > 0.005 then
		e.Humanoid.MaxHealth = maximum
	end
	if math.abs(health - e.MirroredHealth) > 0.005 then
		e.MirroredHealth = health
		e.Humanoid.Health = health
	end
end

local dressArmor: (e: Entity, rebuilt: boolean?) -> ()
local function bindModel(e: Entity)
	local humanoid = e.Humanoid
	-- Whoever falls stays whole. A player's clothes are welded on and collide with nothing: when the engine broke his joints they
	-- dropped through the ground at once and only his bare head was left, rolling (film of 24 Dec).
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = e.Fighter.MaxHP
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = DEFAULT_JUMP
	humanoid.WalkSpeed = Settings.Movement.WalkSpeed
	e.WalkSpeed = Settings.Movement.WalkSpeed
	e.JumpHeight = DEFAULT_JUMP
	e.MirroredHealth = -1
	mirrorHealth(e)
	local regen = e.Model:FindFirstChild("Health")
	if regen and regen:IsA("Script") then
		regen:Destroy()
	end
	e.Model:SetAttribute(ID_ATTRIBUTE, e.Id)
	e.Model:SetAttribute("AsuraKind", e.Kind)
	e.Model:SetAttribute("AsuraStyle", e.Style)
	if e.Definition then
		e.Model:SetAttribute("AsuraDefinition", e.Definition)
		-- A foe with its own Death clip stays nominally alive through it (as bosses do, BossAppearance): at health 0 the
		-- Animator stopped, the rig stood upright and EnemyDissolve tipped it over (17 Dec Play, the finisher's stand-pop).
		local death = AnimationCatalog.character(e.Definition, "Death")
		if death and death.Custom then
			e.Model:SetAttribute("AsuraAuthoredDeath", true)
		end
	elseif e.Kind == "Player" and AnimationCatalog.Player.Down.Custom then
		e.Model:SetAttribute("AsuraAuthoredDeath", true)
	end
	byModel[e.Model] = e
	if e.Kind == "Player" then
		Appearance.Apply(e.Model, e.Connections)
		dressArmor(e)
		local player = e.Player
		local model = e.Model
		if player then
			table.insert(e.Connections, player.CharacterAppearanceLoaded:Connect(function(loaded: Model)
				if loaded == model and e.Model == model then
					Appearance.Apply(model, e.Connections)
					dressArmor(e)
					attachWeapon(e)
				end
			end))
		end
	end
	table.insert(e.Connections, humanoid.HealthChanged:Connect(function(health: number)
		-- Health only falls below the mirror through outside sources (void, hazards, scripts).
		if health < e.MirroredHealth - 0.5 and e.Fighter.State ~= "KO" then
			local loss = e.MirroredHealth - health
			e.MirroredHealth = health
			Combat.applyExternalDamage(e.Fighter, loss, simTime, frameEvents)
		end
	end))
	table.insert(e.Connections, humanoid.Died:Connect(function()
		Combat.knockOut(e.Fighter, simTime, frameEvents)
	end))
	attachWeapon(e)
	e.Packed = ""
end

local function newEntity(id: number, kind: EntityKind, player: Player?, model: Model, humanoid: Humanoid, root: BasePart, weapon: WeaponType): Entity
	local e: Entity = {
		Id = id,
		Kind = kind,
		Player = player,
		Model = model,
		Humanoid = humanoid,
		Root = root,
		Fighter = Combat.new(id, weapon, simTime),
		History = Lag.newHistory(),
		Buffer = InputBuffer.new(),
		IntentLog = {},
		Eligible = function()
			return false
		end,
		Actions = { tokens = Config.Network.ActionBurst, time = os.clock() },
		LastSeq = 0,
		Scratch = buffer.create(Combat.PACKET_SIZE),
		Packed = "",
		MirroredHealth = -1,
		WalkSpeed = 0,
		Pace = 1,
		JumpHeight = 0,
		AppliedDashSeq = 0,
		WeaponPart = nil,
		Connections = {},
		RespawnAt = math.huge,
		DespawnAt = math.huge,
		Respawning = false,
		Shrine = nil,
		Duel = nil,
		SpawnOverride = nil,
		Placement = nil,
		Definition = nil,
		Boss = false,
		LastMoveTo = Vector3.new(math.huge, 0, 0),
		MoveIssuedAt = 0,
		Style = "Unarmed",
		Elo = 1000,
		Vip = false,
		Cosmetics = nil,
		Omni = { Aim = nil, AimFor = -1, Yaw = nil, YawFor = -1, LastFace = 0, Air = Strike.newAir(), Blade = nil, BladeFor = nil, BladeScale = 1, SweepFor = nil, SweepAt = nil,
			Anchor = nil, AnchorFrom = nil, AnchorFor = nil },
	}
	e.Eligible = eligibleFor(e)
	e.Buffer.OnDrop = function(seq: number, action: string, status: string)
		terminal(e, seq, status, action)
	end
	return e
end

local function releaseModel(e: Entity)
	disconnectAll(e.Connections)
	byModel[e.Model] = nil
	if e.WeaponPart then
		e.WeaponPart:Destroy()
		e.WeaponPart = nil
	end
end

local function removeEntity(id: number, destroyModel: boolean)
	local e = entities[id]
	if not e then
		return
	end
	releaseModel(e)
	entities[id] = nil
	if destroyModel and e.Model.Parent then
		e.Model:Destroy()
	end
	for _, other in entities do
		if other.Fighter.DeathblowPartner == id then
			other.Fighter.DeathblowPartner = 0
		end
	end
	notify(removedListeners, id, e.Kind)
end

-------------------------------------------------------------------------------------------------
-- Spawning: players, enemies, duels
-------------------------------------------------------------------------------------------------

local function defaultSpawn(): CFrame
	local spawn = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return spawn.CFrame * CFrame.new(0, spawn.Size.Y * 0.5 + 3, 0)
	end
	return CFrame.new(0, Config.Movement.RootHeight + 2, 0)
end

local function duelSpawn(slot: number): CFrame
	local z = if slot == 1 then Config.Arena.SpawnDistance else -Config.Arena.SpawnDistance
	local position = Vector3.new(0, Config.Movement.RootHeight, z)
	return CFrame.lookAt(position, Vector3.new(0, Config.Movement.RootHeight, 0))
end

local function spawnCFrameFor(e: Entity): CFrame
	local override = e.SpawnOverride
	if override then
		e.SpawnOverride = nil
		return override
	end
	local duelId = e.Duel
	local active = if duelId then duels[duelId] else nil
	if active then
		local slot = if e.Id == active.A then 1 else 2
		local spawns = active.Spawns
		return if spawns and spawns[slot] then spawns[slot] else duelSpawn(slot)
	end
	local resolver = hooks.RespawnPoint
	if resolver and e.Kind == "Player" then
		local ok, point = pcall(resolver, e.Id)
		if ok and point then
			return point
		end
	end
	return e.Shrine or defaultSpawn()
end

-- Floor probe for respawn placement; ignores every fighter so nobody spawns on another's head.
local function groundProbe(model: Model): Recovery.Probe
	local ignore: { Instance } = { model, rootFolder("Entities") }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return function(origin: Vector3, direction: Vector3): Vector3?
		local hit = Workspace:Raycast(origin, direction, params)
		return if hit then hit.Position else nil
	end
end

local function placeBody(e: Entity, target: CFrame)
	e.Model:PivotTo(target)
	e.Root.AssemblyLinearVelocity = Vector3.zero
	e.LastMoveTo = Vector3.new(math.huge, 0, 0)
	Lag.clear(e.History)
end

-- LoadCharacter may move the body after CharacterAdded placed it; hold the target briefly.
local function settle(e: Entity, hold: Recovery.Hold, clock: number)
	local verdict = Recovery.check(hold, e.Root.Position, clock)
	if verdict == "Release" then
		e.Placement = nil
	elseif verdict == "Correct" then
		print(string.format("[CharacterService] Respawn of %d displaced to %s; restored to %s", e.Id, tostring(e.Root.Position), tostring(hold.Target.Position)))
		placeBody(e, hold.Target)
	end
end

local function loadProfile(e: Entity)
	local player = e.Player
	if not player or not Persistence then
		return
	end
	local ok, profile = pcall(Persistence.Get, player.UserId)
	if not ok or not profile then
		return
	end
	e.Elo = profile.elo or e.Elo
	e.Vip = profile.ownedCosmetics ~= nil and profile.ownedCosmetics.VIP_Pass == true
	e.Style = if type(profile.activeStyle) == "string" and profile.activeStyle ~= "" then profile.activeStyle else e.Style
	e.Cosmetics = profile.equippedCosmetics
end

local function applyPlayerProgression(e: Entity)
	local statsHook = hooks.Stats
	if statsHook then
		local ok, stats = pcall(statsHook, e.Id)
		if ok and stats then
			Combat.applyStats(e.Fighter, stats, true)
		end
	end
	dressArmor(e) -- the record may not have been ready when the rig was first bound
	local loadoutHook = hooks.Loadout
	if loadoutHook then
		local ok, mainhand = pcall(loadoutHook, e.Id)
		if ok and type(mainhand) == "string" and Weapons.Weapons[mainhand] then
			Combat.forceWeapon(e.Fighter, mainhand :: WeaponType)
		end
	end
end

local function onCharacter(player: Player, model: Model)
	local humanoid = model:WaitForChild("Humanoid", 10)
	local root = model:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") or not player.Parent then
		return
	end
	-- CharacterAdded can precede the body assembly. The outfit and held weapon need the limbs.
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local head = model:WaitForChild("Head", 10)
	local torso = model:WaitForChild(if r15 then "UpperTorso" else "Torso", 10)
	local hand = model:WaitForChild(if r15 then "RightHand" else "Right Arm", 10)
	if not head or not torso or not hand or player.Character ~= model then return end
	local id = player.UserId
	local existing = entities[id]
	local created = existing == nil
	local e: Entity
	if existing then
		releaseModel(existing)
		existing.Model = model
		existing.Humanoid = humanoid
		existing.Root = root
		e = existing
	else
		e = newEntity(id, "Player", player, model, humanoid, root, "Unarmed")
		entities[id] = e
		loadProfile(e)
	end
	Combat.restore(e.Fighter, simTime, true)
	applyPlayerProgression(e)
	Combat.restore(e.Fighter, simTime, true)
	e.Fighter.State = "Idle"
	e.Fighter.StateStart = simTime
	e.Fighter.StateEnd = math.huge
	e.RespawnAt = math.huge
	e.Respawning = false
	Lag.clear(e.History)
	InputBuffer.clear(e.Buffer)
	bindModel(e)
	Service.SetFlow(id, Settings.Flow.Enabled)
	model:SetAttribute("AsuraDuel", e.Duel)
	local target = Recovery.standing(spawnCFrameFor(e), Config.Movement.RootHeight, groundProbe(model))
	placeBody(e, target)
	e.Placement = Recovery.begin(target, os.clock())
	if e.Cosmetics then
		model:SetAttribute("Trunks", e.Cosmetics.Trunks)
		model:SetAttribute("Gloves", e.Cosmetics.Gloves)
		Appearance.Look(model, e.Cosmetics, e.Connections)
	end
	if created then
		notify(addedListeners, id, "Player")
	end
	notify(spawnedListeners, id, "Player")
end

local function requestCharacter(player: Player)
	local id = player.UserId
	if pendingSpawn[id] or not player.Parent then
		return
	end
	pendingSpawn[id] = true
	task.spawn(function()
		local ok, problem = pcall(function()
			player:LoadCharacter()
			-- Avatar assembly may replace early cosmetic parts while applying its description.
			local current = entities[id]
			if current and current.Model == player.Character then
				Appearance.Apply(current.Model, current.Connections)
				dressArmor(current)
				attachWeapon(current)
			end
		end)
		pendingSpawn[id] = nil
		if not ok then
			warn("[CharacterService] LoadCharacter failed for " .. tostring(id) .. ": " .. tostring(problem))
			retryAt[id] = os.clock() + 2
			local e = entities[id]
			if e then
				e.Respawning = false
			end
		end
	end)
end

local function trackPlayer(player: Player)
	local id = player.UserId
	if playerConnections[id] then
		return
	end
	local list: { RBXScriptConnection } = {}
	playerConnections[id] = list
	table.insert(list, player.CharacterAdded:Connect(function(model: Model)
		onCharacter(player, model)
	end))
	table.insert(list, player.CharacterRemoving:Connect(function(model: Model)
		local e = entities[id]
		if e and e.Model == model then
			releaseModel(e)
		end
	end))
end

local function profileReady(player: Player): boolean
	if not Persistence then
		return true
	end
	local ok, profile = pcall(Persistence.Get, player.UserId)
	return ok and profile ~= nil
end

local function ensurePlayer(player: Player)
	trackPlayer(player)
	local e = entities[player.UserId]
	if e and alive(e) then
		return
	end
	if player.Character and player.Character.Parent then
		task.spawn(onCharacter, player, player.Character)
		return
	end
	requestCharacter(player)
end

local function buildEnemyModel(spec: EnemySpec): Model?
	if spec.Template then
		return spec.Template:Clone()
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		warn("[CharacterService] Enemy rig creation failed: " .. tostring(model))
		return nil
	end
	return model
end

local function spawnEnemy(spec: EnemySpec, existing: Model?): number?
	local model = existing or buildEnemyModel(spec)
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		warn("[CharacterService] Enemy model lacks Humanoid/HumanoidRootPart: " .. spec.Name)
		if not existing then
			model:Destroy()
		end
		return nil
	end
	local id = nextEnemyId
	nextEnemyId -= 1
	model.Name = spec.Name
	humanoid.DisplayName = spec.Name
	humanoid.BreakJointsOnDeath = false -- no physics breakup; EnemyDissolve authors the death
	-- Authored enemy looks (EnemyAppearance) replace the flat body tint for known mobs.
	local dressed = model:FindFirstChild("AsuraAttire") ~= nil or EnemyAppearance.Apply(model, spec.Definition)
	if spec.BodyColor and not dressed then
		tint(model, spec.BodyColor)
	end
	-- A production enemy mesh (AsuraBoss_<Definition> in AsuraAssets) skins the rig over the authored
	-- look, which stays as the fallback; mobs without a template are untouched.
	local assets = game:GetService("ServerStorage"):FindFirstChild("AsuraAssets")
	if spec.Definition and not spec.Boss and assets and assets:FindFirstChild("AsuraBoss_" .. spec.Definition) then
		model:SetAttribute("AsuraLookKey", spec.Definition)
		local Skin = require(script.Parent:WaitForChild("BossSkin") :: ModuleScript) :: any
		local ok, err = pcall(Skin.attach, model)
		if not ok then
			warn("[CharacterService] skin failed for " .. spec.Name .. ": " .. tostring(err))
		end
	end
	if not existing then
		model.Parent = rootFolder("Entities")
	end
	model:PivotTo(spec.CFrame)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local e = newEntity(id, "Enemy", nil, model, humanoid, root, spec.Weapon)
	e.Style = spec.Weapon
	e.Definition = spec.Definition
	e.Boss = spec.Boss == true
	e.Ordinary = spec.Ordinary == true
	if spec.Stats then
		Combat.applyStats(e.Fighter, spec.Stats, true)
	end
	entities[id] = e
	bindModel(e)
	model:SetAttribute("AsuraBoss", e.Boss)
	notify(addedListeners, id, "Enemy")
	return id
end

local function registerTagged(instance: Instance)
	if not instance:IsA("Model") or byModel[instance] or not instance:IsDescendantOf(Workspace) then
		return
	end
	local weaponName = instance:GetAttribute("Weapon")
	local weapon: WeaponType = if type(weaponName) == "string" and Weapons.Weapons[weaponName] then weaponName :: WeaponType else "Unarmed"
	local definition = instance:GetAttribute("Definition")
	spawnEnemy({
		Name = instance.Name,
		Weapon = weapon,
		CFrame = instance:GetPivot(),
		Definition = if type(definition) == "string" then definition else nil,
	}, instance)
end

-------------------------------------------------------------------------------------------------
-- Intent handling
-------------------------------------------------------------------------------------------------

local function validIntent(packet: any, lastSeq: number): boolean
	if type(packet) ~= "table" then
		return false
	end
	local count = 0
	for key, value in packet do
		count += 1
		if count > 7 or type(key) ~= "string" then
			return false
		end
		local expected = INTENT_KEYS[key]
		if expected == nil or type(value) ~= expected then
			return false
		end
		if expected == "number" and (value ~= value or math.abs(value) == math.huge) then
			return false
		end
	end
	local seq, action = packet.seq, packet.action
	if type(seq) ~= "number" or seq % 1 ~= 0 or seq <= lastSeq or seq > lastSeq + MAX_SEQUENCE_GAP then
		return false
	end
	if type(action) ~= "string" or not INTENT_ACTIONS[action] or type(packet.time) ~= "number" then
		return false
	end
	if packet.variant ~= nil and #packet.variant > 32 then
		return false
	end
	if packet.x ~= nil and math.abs(packet.x) > 1.001 then
		return false
	end
	if packet.z ~= nil and math.abs(packet.z) > 1.001 then
		return false
	end
	return true
end

-- Terminal intent records (combat recovery Stage 2): every client intent ends exactly once as
-- `seq:status:reason:tick` with status Executed | Rejected | Expired | Stale | Superseded | Cancelled |
-- Flushed | Evicted. AsuraIntent carries the latest INTENT_RECORDS of them (`;`-separated): ticks run in
-- bursts between replication frames, so one attribute write per record would lose all but the last to
-- coalescing. Clients key them by seq. AsuraResult keeps its HUD meaning (a reason, "!" = refused).
local INTENT_RECORDS = 8
function terminal(e: Entity, seq: number, status: string, reason: string)
	local player = e.Player
	if not player or seq == 0 then
		return
	end
	local log = e.IntentLog
	table.insert(log, string.format("%d:%s:%s:%d", seq, status, reason, tickCount))
	if #log > INTENT_RECORDS then
		table.remove(log, 1)
	end
	player:SetAttribute("AsuraIntent", table.concat(log, ";"))
end

local function report(e: Entity, seq: number, ok: boolean, reason: string)
	local player = e.Player
	if player then
		player:SetAttribute("AsuraAck", seq)
		player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
	end
	terminal(e, seq, if ok then "Executed" else "Rejected", reason)
end

local function findDeathblowTarget(attacker: Entity, now: number): Entity?
	local best: Entity? = nil
	local bestDistance = math.huge
	for _, other in entities do
		if other.Fighter.State == "StanceBroken" and hostile(attacker, other) and alive(other) then
			local distance = Bodies.deathblowDistance(other.Model, other.Root.Position, attacker.Root.Position)
			if distance < bestDistance then
				local ok = Combat.canDeathblow(attacker.Fighter, other.Fighter, distance, facingDot(attacker, other), now)
				if ok then
					best, bestDistance = other, distance
				end
			end
		end
	end
	return best
end

local function applyDash(e: Entity)
	local f = e.Fighter
	-- A foe that fights by a list is moved on every tick of its step or leap back, or its legs, which stand still through a dash, would
	-- brake it short. A blow that stops the dash stops the body with it, and so does the end of the floor.
	local carried = e.Kind == "Enemy" and f.State == "Dashing" and e.Model:GetAttribute("AsuraFoeTactics") == true
	if e.Carried and not carried then e.Root.AssemblyLinearVelocity *= Vector3.yAxis end
	e.Carried = carried
	if f.DashSeq == e.AppliedDashSeq and not carried then
		return
	end
	e.AppliedDashSeq = f.DashSeq
	if e.Kind ~= "Enemy" or f.DashDuration <= 0 then
		-- Players own their assembly; the client executes the granted displacement from the replicated record.
		return
	end
	local direction = Vector3.new(f.DashDirX, 0, f.DashDirZ)
	if direction.Magnitude < 1e-3 then
		direction = -flatUnit(e.Root.CFrame.LookVector)
	end
	local velocity = direction * (f.DashDistance / f.DashDuration)
	if carried then
		airParams.FilterDescendantsInstances = { e.Model }
		if not Workspace:Raycast(e.Root.Position + velocity * TICK + direction, Vector3.new(0, -6 * e.Model:GetScale(), 0), airParams) then velocity = Vector3.zero end
	end
	e.Root.AssemblyLinearVelocity = Vector3.new(velocity.X, e.Root.AssemblyLinearVelocity.Y, velocity.Z)
end

-- Press aim for a swing that just started (StrikeGeometry): the sent direction (players), else the
-- body's facing (AI turns through Face). A combo follow-up turns from the last committed yaw: a
-- player's by its weapon's link allowance (Strike.linkBudget), an enemy's at the shared rate only, the
-- same budget its Face gets while recovering.
local function aimStrike(e: Entity, prevState: string, prevYaw: number?, prevEnd: number, dirX: number, dirZ: number)
	local f, omni = e.Fighter, e.Omni
	local sent = Strike.yaw(dirX, dirZ)
	local aim = Strike.yaw(dirX, dirZ) or yawOf(e.Root.CFrame)
	if prevState == "Recovery" and prevYaw then
		local elapsed = math.max(0, simTime - prevEnd)
		local budget = if sent then Strike.linkBudget(Weapons.Weapons[f.Weapon].Weight, elapsed) else Strike.turnStep("Recovery", 0, 0, elapsed)
		aim = Strike.turn(prevYaw, aim, budget)
	elseif prevState ~= "Recovery" and prevState ~= "Dashing" and Strike.turnStep(prevState, 0, 0, 1) ~= math.huge then
		-- Out of a guard the swing leaves along the body (guards turn at the shared rate, never snap).
		-- Out of a dodge it goes where it was pointed: the dodge took the body off the line, and the
		-- counter has to come back at the foe.
		aim = yawOf(e.Root.CFrame)
	end
	omni.Aim, omni.AimFor = aim, f.MoveStart
	-- Settle: a swing with no windup turn notes the foe this line points at and where both stand, so its first active
	-- frame can turn the line for the attacker's own travel (a dash still carrying the body).
	omni.AnchorFor = nil
	local move = f.Move
	if move and Strike.settles(move.Timing.StartupSeconds, simTime - f.DashPressedAt, f.DashDuration) then
		local from, reach, nearest = e.Root.Position, move.Reach + f.ReachBonus + move.Lunge * 0.35, math.huge
		for _, other in entities do
			if other ~= e and other.Fighter.State ~= "KO" and alive(other) and hostile(e, other) then
				local to = other.Root.Position
				local off = Strike.pointedAt(aim, to.X - from.X, to.Z - from.Z, reach)
				if off and off < nearest then
					nearest, omni.Anchor, omni.AnchorFrom, omni.AnchorFor = off, to, from, f.MoveStart
				end
			end
		end
	end
end

local function attack(e: Entity, kind: Combat.MoveKind, now: number, dirX: number, dirZ: number): (boolean, string)
	local f = e.Fighter
	local prevState, prevYaw = f.State, if e.Omni.YawFor == f.MoveStart then e.Omni.Yaw else nil
	local prevEnd = Combat.recoveryStart(f)
	local ok, reason = Combat.tryAttack(f, kind, now)
	if ok then
		aimStrike(e, prevState, prevYaw, prevEnd, dirX, dirZ)
		Strike.airSpend(e.Omni.Air, if kind == "RunningAttack" then "Light" else kind)
	end
	return ok, reason
end

local function perform(e: Entity, action: string, pressTime: number, dirX: number, dirZ: number): (boolean, string)
	local f = e.Fighter
	local now = simTime
	local airOk, airReason = Strike.airAllows(e.Omni.Air, action, ruleset(e))
	if not airOk then
		return false, airReason
	end
	if action == "Light" then
		local kind: Combat.MoveKind = if f.Sprinting and f.State == "Idle" and not e.Omni.Air.Airborne then "RunningAttack" else "Light"
		return attack(e, kind, now, dirX, dirZ)
	elseif action == "Heavy" then
		local victim = findDeathblowTarget(e, now)
		if victim then
			local dealt = Combat.executeDeathblow(f, victim.Fighter, now, frameEvents, victim.Ordinary == true)
   if f.SignatureFinisher then Service.Cue("SignatureFinisher",e.Id,{target=victim.Id,weapon=f.Weapon,position=victim.Root.Position}) end
			eventPoints[frameEvents[#frameEvents]] = victim.Root.Position
			awardXp(e, 60)
			local look = flatUnit(victim.Root.Position - e.Root.Position)
			if e.Kind == "Enemy" and look.Magnitude > 0 then
				e.Root.CFrame = CFrame.lookAt(e.Root.Position, e.Root.Position + look)
			end
			return true, "Deathblow:" .. string.format("%.1f", dealt)
		end
		return attack(e, "Heavy", now, dirX, dirZ)
	elseif action == "WeaponArt" then
		return attack(e, "WeaponArt", now, dirX, dirZ)
	elseif action == "Roll" or action == "Dash" then
		local grant, reason = Combat.tryDash(f, action :: "Roll" | "Dash", now, dirX, dirZ, frameEvents, pressTime)
		if grant then
			Strike.airSpend(e.Omni.Air, action)
			applyDash(e)
			-- What the fixed-shape Dash event cannot carry (VFX kit): which dodge it was, its heading, and how long it is
			-- untouchable. iframeDuration is 0 when repeated dodges have worn the window away.
			Service.Cue("DashDetail", e.Id, { kind = action, at = now, distance = grant.Distance, duration = grant.Duration,
				dirX = f.DashDirX, dirZ = f.DashDirZ, iframeStart = grant.IFrameStart,
				iframeDuration = math.max(0, grant.IFrameEnd - grant.IFrameStart) })
			return true, reason
		end
		return false, reason
	elseif action == "Deflect" then
		return Combat.tryDeflect(f, now, pressTime)
	end
	return false, "UnknownAction"
end

local function callHook(name: string, ...: any): (boolean, string)
	local hook = (hooks :: any)[name]
	if hook == nil then
		return false, "Unavailable"
	end
	local ok, accepted, reason = pcall(hook, ...)
	if not ok then
		warn("[CharacterService] " .. name .. " hook failed: " .. tostring(accepted))
		return false, "Error"
	end
	return accepted == true, if type(reason) == "string" then reason else name
end

local function immediate(e: Entity, packet: any): (boolean, string)
	local f = e.Fighter
	local now = simTime
	local action: string = packet.action
	if action == "Block" then
		local ok, reason = Combat.setGuard(f, packet.held == true, now)
		if ok and packet.held == true then calmLights(e, math.min(Tempo.reconcile(packet.time, now, Lag.MAX_REWIND), now)) end
		return ok, reason
	elseif action == "Sprint" then
		local ok = Combat.setSprint(f, packet.held == true, now)
		return ok, if ok then "Sprint" else "SprintRefused"
	elseif action == "Feint" then
		return Combat.tryFeint(f, now, frameEvents)
	elseif action == "Equip" then
		local weapon = packet.variant
		if type(weapon) ~= "string" or Weapons.Weapons[weapon] == nil then
			return false, "UnknownWeapon"
		end
		local guard = hooks.CanEquip
		if guard and not guard(e.Id, weapon) then
			return false, "WeaponLocked"
		end
		local ok, reason = Combat.tryEquip(f, weapon :: WeaponType, now)
		if ok then
			attachWeapon(e)
		end
		return ok, reason
	elseif action == "Swap" then
		return callHook("Swap", e.Id)
	elseif action == "Rest" then
		if e.Duel then
			return false, "InDuel"
		end
		return callHook("Rest", e.Id)
	elseif action == "Heal" then
		return callHook("Heal", e.Id)
	elseif action == "Interact" then
		return callHook("Interact", e.Id)
	elseif action == "LevelUp" then
		return callHook("LevelUp", e.Id, packet.variant or "")
	elseif action == "Travel" then
		if e.Duel then
			return false, "InDuel"
		end
		return callHook("Travel", e.Id, packet.variant or "")
	elseif action == "Skip" then
		return callHook("Skip", e.Id, packet.variant) -- ends this player's boss cutscene lock (EncounterHandoff)
	end
	return false, "UnknownAction"
end

-- When a press was made, and the tick that would have received it had the server not stalled. While the fight makes a stall good that tick lies
-- ahead of simTime, and the press waits for it: run at once it would count as made too early, end a dodge before the blow, or drop a guard that
-- had already met it. `ready` is the last tick due by now.
local function dueAt(player: Player, sentAt: number): (number, number)
	local ready = simTime + math.floor(math.max(serverNow() - simTime, 0) / TICK + 1e-4) * TICK
	local pressTime = math.min(Tempo.reconcile(sentAt, ready, Lag.MAX_REWIND + ready - simTime), ready)
	return pressTime, math.max(simTime, pressTime, math.min(ready - 2 * TICK, pressTime + player:GetNetworkPing() * 0.5 + TICK))
end

local function onIntent(player: Player, packet: any)
	if not running then
		return
	end
	local e = entities[player.UserId]
	if not e or e.Respawning then
		return
	end
	if not Protocol.Take(e.Actions, os.clock(), 1, Config.Network.ActionsPerSecond, Config.Network.ActionBurst) then
		return
	end
	if not validIntent(packet, e.LastSeq) then
		return
	end
	e.LastSeq = packet.seq
	local action: string = packet.action
	local pressTime, due = dueAt(player, packet.time)
	if BUFFERED[action] then
		-- The press time is accepted (rewound at most Lag.MAX_REWIND) for defense timing; the queue lifetime
		-- starts at receipt (`due`), so transit no longer eats the buffer window (Stage 2, defect #1).
		player:SetAttribute("AsuraAck", packet.seq)
		InputBuffer.push(e.Buffer, action :: InputBuffer.BufferedAction, pressTime, packet.variant, packet.x, packet.z, due, packet.seq)
		return
	end
	if action == "Block" then
		e.GuardOff = if packet.held ~= true and due > simTime then due else nil
		if e.GuardOff then return report(e, packet.seq, true, "Released") end
	end
	local ok, reason = immediate(e, packet)
	report(e, packet.seq, ok, reason)
end

local function drainBuffer(e: Entity)
	if InputBuffer.count(e.Buffer) == 0 then
		return
	end
	local action, pressTime, _variant, dirX, dirZ, seq = InputBuffer.pop(e.Buffer, simTime, e.Eligible)
	if action == nil then
		return
	end
	local ok, reason = perform(e, action, pressTime or simTime, dirX or 0, dirZ or 0)
	local player = e.Player
	if player then
		player:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)
	end
	terminal(e, seq or 0, if ok then "Executed" else "Rejected", reason)
	if ok then
		Combat.markIntent(e.Fighter, seq or 0) -- the snapshot of this action names its intent (prediction confirm)
		-- One action start per tick; lower-priority presses still waiting may run later, else leave Superseded.
		InputBuffer.outrank(e.Buffer, InputBuffer.priority(action))
		if action == "Deflect" or action == "Dash" or action == "Roll" then
			calmLights(e, pressTime or simTime)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- Simulation step
-------------------------------------------------------------------------------------------------

-- First active frame of a swing: fix its yaw (StrikeGeometry.commit) for the server sweep, turn an
-- AI body to it so the body agrees, and publish the record the client draws (AsuraStrike).
-- A later cut of the same swing (WeaponSchema.Cut) keeps the yaw, has its own blade, may strike everybody again and is published in turn.
local function commitStrike(e: Entity)
	local f, omni = e.Fighter, e.Omni
	local cut = Combat.striking(f, simTime)
	local move, later = f.Move, if cut and cut > 1 then cut else nil
	if move == nil or (omni.YawFor == f.MoveStart and (later == nil or omni.Cut == later)) then
		return
	end
	if later and move.Cuts then
		omni.SweepAt = nil -- the blade was not cutting on the way here
		table.clear(f.HitRegistry)
	else
		local actual = yawOf(e.Root.CFrame)
		local aim = if omni.AimFor == f.MoveStart and omni.Aim then omni.Aim :: number else actual
		omni.Yaw, omni.YawFor = Strike.commit(aim, actual, move.Timing.StartupSeconds), f.MoveStart
		if omni.AnchorFor == f.MoveStart and omni.Anchor and omni.AnchorFrom then
			local point, from, at = omni.Anchor, omni.AnchorFrom, e.Root.Position
			omni.Yaw = Strike.settle(omni.Yaw :: number, point.X - from.X, point.Z - from.Z, point.X - at.X, point.Z - at.Z)
		end
	end
	omni.Cut = later
	local definition = e.Model:GetAttribute("AsuraDefinition")
	-- A boss plays its own clips (BossAnimations), so a weapon's baked blade does not describe its swing.
	omni.Blade = if e.Boss then nil else Trajectories.forFighter(if later then move.Id .. "_" .. later else move.Id, if type(definition) == "string" then definition else nil)
	omni.BladeFor, omni.BladeScale = move.Id, e.Model:GetScale()
	-- Several cuts reach whomever the weapon's own art would (resolveContacts), by that art's baked blade.
	omni.Cover = if move.Cuts and omni.Blade then { Blade = Trajectories.forMove(Weapons.Weapons[f.Weapon].WeaponArt.Id), BladeFor = move.Id, BladeScale = omni.BladeScale } else nil
	if e.Kind == "Enemy" then
		e.Root.CFrame = strikeFrame(e)
	end
	if not Combat.RangedEffects[move.Effect or ""] then
		local low = if e.StrikeLow then Strike.drop(e) else 0
		e.Model:SetAttribute("AsuraStrikeDrop", if low > 0 then low else nil) -- studs below his root, for whoever draws the blade's path
		e.Model:SetAttribute("AsuraStrike", Strike.encode({ Arc = move.Arc, Reach = move.Reach + f.ReachBonus, Lunge = move.Lunge,
			Yaw = omni.Yaw :: number, Start = f.MoveStart + (if later and move.Cuts then Tempo.framesToSeconds(move.Cuts[later].From) else move.Timing.StartupSeconds), Active = move.Timing.ActiveSeconds, Weapon = f.Weapon,
			Bonus = f.ReachBonus, Scale = omni.BladeScale, Move = move.Id, Baked = omni.Blade ~= nil }))
	end
end

-- Contacts (combat recovery Stage 2, TIMING_CONTRACT §4-5). Every active volume is swept before any of the
-- tick's outcomes apply, and each contact keeps the defender's state and facing at the contact instant t_c:
-- the order fighters are visited in never changes an outcome (two fighters striking each other trade). A
-- contact on a player who could still deflect or dash waits up to that player's grace for a press stamped
-- at or before t_c; nothing pressed after t_c changes it, and nothing waits longer than GRACE_CAP.
-- Which clock governs what (TIMING_CONTRACT §5.1, Stage 3): the sweep is the attacker's view, the attacker's live
-- swing against the defender as that attacker saw it (`at`, at most Lag.MAX_REWIND back). Guard facing is one real
-- instant, `at`: where the defender faced and where the attacker stood at that same moment, both from history. A
-- bearing built from a rewound defender and a present attacker never existed, and let a circling attacker read as
-- flanking a defender who was still square to them. Falls back to present-time readings only without history.
local function facingAt(defender: Entity, attacker: Entity, at: number): number
	local defenderThen = Lag.samplePoseAt(defender.History, at)
	if defenderThen == nil then
		return facingDot(defender, attacker)
	end
	local attackerThen = Lag.samplePoseAt(attacker.History, at)
	local attackerPosition = if attackerThen then attackerThen.Position else attacker.Root.Position
	return flatUnit(defenderThen.LookVector):Dot(flatUnit(attackerPosition - defenderThen.Position))
end

type Contact = {
	Attacker: Entity,
	Defender: Entity,
	Move: any,
	At: number, -- t_c
	State: string, -- the defender's state at t_c
	Snapshot: Combat.ContactSnapshot, -- everything else the outcome reads, frozen at t_c
	Facing: boolean,
	Region: string,
	Point: Vector3,
	Share: number?, -- of a move of several cuts (WeaponSchema.Cut)
	Bonus: number?,
	Until: number,
	Presentation: { [string]: any }?,
}
local GRACE_CAP = 0.1
local pendingContacts: { Contact } = {}

-- Moves whose confirmed results carry presentation metadata to clients, so a result is shown against the swing that
-- caused it even when it resolves late. Presentation only: no outcome reads it.
local PRESENTED: { [string]: boolean } = { Jian_Heavy = true }
local eventPresentation: { [Event]: { [string]: any } } = {}

-- Who swung which move from when, at whom (0 for a whiff), and when it touched; captured when the contact is made,
-- before any grace can hold it past the attacker's next action.
local function presentationOf(attacker: Entity, defender: Entity?, move: any, at: number?): { [string]: any }?
	if not PRESENTED[move.Id] then
		return nil
	end
	return { a = attacker.Id, d = if defender then defender.Id else 0, mv = move.Id, st = attacker.Fighter.MoveStart, c = at }
end

-- Upstream half of the defender's round trip plus a tick, capped; NPC defenders resolve at once.
local function graceFor(defender: Entity): number
	local player = defender.Player
	if not player then
		return 0
	end
	return math.min(player:GetNetworkPing() * 0.5 + TICK, GRACE_CAP)
end

local function resolveContact(c: Contact, now: number)
	local attacker, defender = c.Attacker, c.Defender
	local before = #frameEvents
	local outcome = Combat.resolveHit(attacker.Fighter, defender.Fighter, now, {
		Facing = c.Facing,
		NoRearBonus = attacker.Kind == "Enemy",
		Region = c.Region :: any,
		PostureBonus = c.Bonus,
		Move = c.Move,
		DefenderState = c.State :: any,
		At = c.At,
		Snapshot = c.Snapshot,
	}, frameEvents)
	for index = before + 1, #frameEvents do
		frameEvents[index].Move = c.Move
		eventPoints[frameEvents[index]] = c.Point
		eventPresentation[frameEvents[index]] = c.Presentation
	end
	if outcome == "Deflected" then
		awardXp(defender, 15)
	elseif outcome == "Hit" or outcome == "CounterHit" or outcome == "Armored" then
		awardXp(attacker, (if outcome == "CounterHit" then 20 else 10) * (c.Share or 1))
	elseif outcome == "KO" then
		awardXp(attacker, 100)
	end
end

-- Sweeps the attacker's blade over this tick. Each defender is contacted once per cut (the HitRegistry
-- claim). Contacts go to `found` when given, else resolve at once.
local MAX_SWEEP_TRAVEL = 6 -- studs in one tick: faster than any dash

local function resolveContacts(attacker: Entity, now: number, found: { Contact }?)
	local f = attacker.Fighter
	local move = f.Move
	if move and Combat.RangedEffects[move.Effect or ""] then return end
	local cut, progress, seconds = Combat.striking(f, now)
	if move == nil or cut == nil then
		return
	end
	local previous = math.max(0, progress - TICK / math.max(seconds, TICK))
	local rootCFrame = strikeFrame(attacker)
	-- The previous sample stands where the body was one tick ago, so the sweep covers what the blade crossed while the
	-- root moved (a dash-cancelled swing, an arena push). A teleport is not a sweep.
	local omni: any = attacker.Omni
	local rootBefore = rootCFrame
	if omni then
		if omni.SweepFor == f.MoveStart and omni.SweepAt and (omni.SweepAt - rootCFrame.Position).Magnitude < MAX_SWEEP_TRAVEL then
			rootBefore = rootCFrame.Rotation + omni.SweepAt
		end
		omni.SweepFor, omni.SweepAt = f.MoveStart, rootCFrame.Position
	end
	local low = if attacker.StrikeLow then Strike.drop(attacker) else 0
	if low > 0 then rootBefore, rootCFrame = rootBefore - Vector3.yAxis * low, rootCFrame - Vector3.yAxis * low end
	local prevA, prevB = weaponSegment(rootBefore, move, previous, f.ReachBonus, omni)
	local curA, curB = weaponSegment(rootCFrame, move, progress, f.ReachBonus, omni)
	-- A baked blade starts at its hilt, ahead of the body: the arm behind it is swept too, so a foe standing inside
	-- the blade is struck (Studio item 18r: 0 of 48 lights from 2.5 studs touched a knot captain).
	local armBefore, armNow = armRoot(rootBefore, move, omni), armRoot(rootCFrame, move, omni)
	-- The path of the art these cuts stand in for counts too: for the first cut always, or low foes would slip under its higher blade; for
	-- a later one only on whom an earlier cut has met, because the drawn body has slid back by then and its blade ends 2 studs shorter.
	local cover = if omni then omni.Cover else nil
	local coverPrevA, coverPrevB, coverA, coverB
	if cover then
		coverPrevA, coverPrevB = weaponSegment(rootBefore, move, previous, f.ReachBonus, cover)
		coverA, coverB = weaponSegment(rootCFrame, move, progress, f.ReachBonus, cover)
	end
	local radius = weaponRadius(f)
	local player = attacker.Player
	local rewindTo = if player then Lag.rewindTime(now, nil, player:GetNetworkPing()) else now
	for _, defender in entities do
		if defender ~= attacker and not f.HitRegistry[defender.Id] and defender.Fighter.State ~= "KO" and alive(defender) and hostile(attacker, defender) then
			local hit = Lag.queryHit(prevA, prevB, curA, curB, radius, defender.History, rewindTo, TICK)
			if not hit and armBefore and armNow then
				hit = Lag.queryHit(armBefore, prevA, armNow, curA, radius, defender.History, rewindTo, TICK)
			end
			if not hit and cover and (cut == 1 or (f.Struck and f.Struck[defender.Id])) then
				hit = Lag.queryHit(coverPrevA, coverPrevB, coverA, coverB, radius, defender.History, rewindTo, TICK)
					or Lag.queryHit(armBefore, coverPrevA, armNow, coverA, radius, defender.History, rewindTo, TICK)
			end
			if hit then
				f.HitRegistry[defender.Id] = true
				local ankleTarget = defender.Model:GetAttribute("AsuraVisceralTarget") == "Ankles"
				local ankleHit = ankleTarget and (hit.Region == "LeftLeg" or hit.Region == "RightLeg")
				local contact: Contact = {
					Attacker = attacker, Defender = defender, Move = move, At = now, State = defender.Fighter.State,
					Snapshot = Combat.contactSnapshot(f, defender.Fighter, now, move, cut),
					Facing = facingAt(defender, attacker, rewindTo) >= FACING_DOT, Region = hit.Region, Point = hit.Point,
					Share = if move.Cuts then move.Cuts[cut].Share else nil,
					Bonus = if ankleHit then move.PostureDamage * 1.8 else nil, Until = now,
					Presentation = presentationOf(attacker, defender, move, now),
				}
				if found then
					table.insert(found, contact)
				else
					resolveContact(contact, now)
				end
			end
		end
	end
end

-- The contact's outcome no longer depends on a press still in flight: evaded (invulnerable at t_c, or a dash
-- pressed by t_c whose press-anchored i-frames cover it) or deflected as of t_c.
local function contactSettled(c: Contact): boolean
	local df = c.Defender.Fighter
	return c.Snapshot.Invulnerable or Combat.dashCovers(df, c.At)
		or (c.Facing and c.Move.Deflectable == true
			and (if c.Move.Unblockable then Combat.isPerilousDeflectTimed(df, c.At) else Combat.isDeflectTimed(df, c.At)))
end

-- Holds a fresh contact for the defender's grace when a deflect or dash could still legally answer it.
local function deferContact(c: Contact, now: number): boolean
	local grace = graceFor(c.Defender)
	if grace <= 0 or contactSettled(c) or not Combat.couldDefend(c.Defender.Fighter, now) then
		return false
	end
	c.Until = now + grace
	table.insert(pendingContacts, c)
	return true
end

-- Runs after the tick's intents drain: a held contact resolves once a deflect or dash covering t_c has
-- started, when its grace runs out, or as soon as the defender starts something new (overridden by the hit).
local function settleContacts(now: number)
	local index = 1
	while index <= #pendingContacts do
		local c = pendingContacts[index]
		local df = c.Defender.Fighter
		local live = entities[c.Attacker.Id] == c.Attacker and entities[c.Defender.Id] == c.Defender and alive(c.Defender)
		local acted = df.StateStart > c.At and (df.State == "Startup" or df.State == "Active")
		if not live or contactSettled(c) or now >= c.Until - 1e-6 or acted then
			table.remove(pendingContacts, index)
			if live then
				resolveContact(c, now)
			end
		else
			index += 1
		end
	end
end

-- Whiffs (batch 09): name the foe a contact-less swing was nearest to and how many studs short it
-- fell, and place the cue at the weapon tip, so a miss reads as distance rather than a broken hit.
local function annotateWhiffs(from: number)
	for index = from, #frameEvents do
		local event = frameEvents[index]
		local e = if event.Kind == "Whiff" then entities[event.Source] else nil
		local move = e and e.Fighter.Move
		if e and move then
			local omni: any = e.Omni
			local blade = if omni.BladeFor == move.Id then omni.Blade else nil
			local reach = if blade then Trajectories.reach(blade, e.Fighter.ReachBonus, omni.BladeScale)
				else move.Reach + e.Fighter.ReachBonus + move.Lunge * 0.35
			local best, gap = nil :: Entity?, math.huge
			for _, other in entities do
				if other ~= e and other.Fighter.State ~= "KO" and alive(other) and hostile(e, other) then
					local g = Contact.gap(e.Root.Position, other.Root.Position, reach)
					if g < gap then best, gap = other, g end
				end
			end
			if best and gap <= Contact.NoticeRange then
				event.Target, event.Value = best.Id, gap
			end
			local _, tip = weaponSegment(strikeFrame(e), move, 1, e.Fighter.ReachBonus, omni)
			eventPoints[event] = tip
			eventPresentation[event] = presentationOf(e, nil, move, nil)
		end
	end
end

-- Enemy deaths are authored on clients (EnemyDissolve): the fallen body is pinned where it fell,
-- keeps its joints (BreakJointsOnDeath is off) and stops colliding or answering queries, so it
-- never blocks a walkway, a camera probe or a later swing while it collapses and burns away.
local function settleCorpse(e: Entity)
	-- A boss felled mid-flight or mid-pounce comes down to the floor before it dissolves.
	local params = RaycastParams.new()
	local ignore: { Instance } = { e.Model, rootFolder("Entities") }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(ignore, player.Character) end
	end
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, ignore
	local floor = Workspace:Raycast(e.Root.Position, Vector3.new(0, -400, 0), params)
	local stand = e.Humanoid.HipHeight + e.Root.Size.Y * 0.5
	if floor and e.Root.Position.Y - floor.Position.Y > stand + 1 then
		e.Model:PivotTo(e.Model:GetPivot() - Vector3.yAxis * (e.Root.Position.Y - floor.Position.Y - stand))
	end
	e.Root.Anchored = true
	for _, d in e.Model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
	e.Model:SetAttribute("AsuraDissolve", simTime)
end

-- A fallen player lies where he came down until he wakes: with ground under him and at rest he is held there, in nobody's way.
-- Over a drop he goes on falling. After Roblox's "Reset Character" his Humanoid is really dead and no clip plays: he tips over
-- first, or he would be held upright like a statue.
local function layDown(e: Entity)
	if e.Root.Anchored or airborne(e) or e.Root.AssemblyLinearVelocity.Magnitude > 1 then
		return
	end
	if e.Humanoid:GetState() == Enum.HumanoidStateType.Dead and e.Root.CFrame.UpVector.Y > 0.5 then
		return
	end
	e.Root.Anchored = true
	for _, d in e.Model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
end

local function finishDuel(loser: Entity)
	local duelId = loser.Duel
	local active = if duelId then duels[duelId] else nil
	if not active or active.Finished then
		return
	end
	active.Finished = true
	local winner = if loser.Id == active.A then active.B else active.A
	local results = table.clone(active.Xp)
	local complete = active.Complete
	local matchId = active.Id
	task.spawn(function()
		local ok, problem = pcall(complete, matchId, winner, false, 1, results)
		if not ok then
			warn("[CharacterService] Duel completion failed: " .. tostring(problem))
		end
	end)
end

-- A fallen fighter wakes only where there is ground. One woken elsewhere (the Lift: where they fell) stood on it already.
local function wakeReady(e: Entity): boolean
	local hook = hooks.WakeReady
	if not hook or e.SpawnOverride then return true end
	local ok, ready = pcall(hook, e.Id)
	return not ok or ready
end

local function handleDefeat(e: Entity, now: number)
	local f = e.Fighter
	if f.State ~= "KO" then
		return
	end
	if e.Kind == "Enemy" then
		if e.DespawnAt == math.huge then
			e.DespawnAt = now + Settings.Respawn.EnemyCorpseTime
			e.Humanoid:MoveTo(e.Root.Position)
			settleCorpse(e)
		elseif e.Model:GetAttribute("AsuraLies") then -- a Twin whose brother still stands (BossDuo): the time starts when that one falls
			e.DespawnAt = now + Settings.Respawn.EnemyCorpseTime
		elseif now >= e.DespawnAt then
			removeEntity(e.Id, true)
		end
		return
	end
	layDown(e)
	if e.Duel then
		finishDuel(e)
		return
	end
	if e.RespawnAt == math.huge then
		e.RespawnAt = now + Settings.Respawn.PlayerDelay
	elseif now >= e.RespawnAt and not e.Respawning and wakeReady(e) then
		local player = e.Player
		if player and player.Parent then
			e.Respawning = true
			requestCharacter(player)
		end
	end
end

local function applyLocomotion(e: Entity)
	local f = e.Fighter
	e.Model:SetAttribute("JadeAegisUntil",f.WardUntil)
	local speed = if f.RootUntil > simTime then 0 else Settings.Movement.WalkSpeed * Combat.speedMultiplier(f) * e.Pace
	if e.MoveCap and speed > e.MoveCap then speed = e.MoveCap end
	local free = e.Kind == "Enemy" and Strike.turnStep(f.State, 0, 0, 1) == math.huge
	-- A body with a turn limit turns before it walks: in neutral, while it faces more than 60 degrees off the way it is going,
	-- it stands and steps round (Face, at its limit), so its walk never carries it sideways or backwards.
	-- It never stands for longer than PIVOT_MAX: if nothing has turned it onto its path by then, it walks as it stands.
	if turnLimit(e) and free and speed > 0 then
		local goal, at = e.LastMoveTo, e.Root.Position
		local dx, dz = goal.X - at.X, goal.Z - at.Z
		local far = dx * dx + dz * dz
		local look = e.Root.CFrame.LookVector
		if goal.X < math.huge and far > 0.25 and look.X * dx + look.Z * dz < 0.5 * math.sqrt(far) then
			e.PivotSince = e.PivotSince or simTime
			if simTime - e.PivotSince <= PIVOT_MAX then speed = 0 end
		else
			e.PivotSince = nil
		end
	else
		e.PivotSince = nil -- an attack, a stun or a rooted beat ends the stand; the next one is timed afresh
	end
	-- A body with a MotionRamp eases from a stand to its walk, so its gait clip's first steps carry it instead of a slide. A stand is
	-- read from the goal, not WalkSpeed: StopMoving leaves the goal on its feet and WalkSpeed at full (Drust's standoff, 20 Dec review).
	local full = speed
	e.FullSpeed = full
	if e.MotionRamp or e.StopRamp then
		local goal, at = e.LastMoveTo, e.Root.Position
		local dx, dz = goal.X - at.X, goal.Z - at.Z
		local far = dx * dx + dz * dz
		if e.MotionRamp then
			if not free or speed <= 0 or far <= 0.25 then e.MoveSince = simTime end -- standing, pivoting, attacking or stunned
			if free and speed > 0 then
				e.MoveSince = e.MoveSince or simTime
				speed *= math.clamp((simTime - (e.MoveSince :: number) + TICK) / e.MotionRamp, 0, 1)
			end
			-- the speed the server is taking him to, so his client starts the gait it ends in (a run's own step, not a walk's)
			local intent = if free and full > 0 and far > 0.25 then math.round(full * 10) / 10 else 0
			if intent ~= e.GaitIntent then
				e.GaitIntent = intent
				e.Model:SetAttribute("AsuraGaitIntent", intent)
				-- and which way, in his own frame (x right, z forward, unit; zero standing), so a strafe or back-step starts as one
				local look, r = e.Root.CFrame.LookVector, math.sqrt(far)
				local x, z = if intent > 0 then (dz * look.X - dx * look.Z) / r else 0, if intent > 0 then (dx * look.X + dz * look.Z) / r else 0
				e.Model:SetAttribute("AsuraGaitDir", Vector3.new(math.round(x * 10) / 10, 0, math.round(z * 10) / 10))
			end
		end
		-- A StopRamp brakes a neutral walk to a stand on its goal at an even rate (full speed over StopRamp seconds), so his stop step
		-- carries him instead of a dead stop dragging planted paws. Windups and swings are not braked (free is false), except
		-- a boss move's own lead-in brake (BrakeTo), which runs at the speed he had at the cast.
		local braking = e.BrakeUntil ~= nil and simTime < e.BrakeUntil
		if e.BrakeUntil and not braking then e.BrakeUntil = nil end
		local from = if braking then e.BrakeFull or 0 else full
		if e.StopRamp and (free or braking) and from > 0 and far < (from * e.StopRamp) ^ 2 then
			speed = math.min(if braking then from else speed, math.sqrt(2 * math.sqrt(far) * from / e.StopRamp))
		end
	end
	-- One cut takes a player through four speeds (22.4, 7.8, 5.6, 11.2): he eases between them, a full walk in 0.1 s. A stand is still at once.
	if e.Kind == "Player" and speed > 0 and e.WalkSpeed > 0 then
		local step = Settings.Movement.WalkSpeed * TICK / 0.1
		speed = math.clamp(speed, e.WalkSpeed - step, e.WalkSpeed + step)
	end
	if math.abs(speed - e.WalkSpeed) > 0.01 then
		e.WalkSpeed = speed
		e.Humanoid.WalkSpeed = speed
	end
	local jump = if speed > 0 and (f.State == "Idle" or f.State == "Blocking") then DEFAULT_JUMP else 0
	if jump ~= e.JumpHeight then
		e.JumpHeight = jump
		e.Humanoid.JumpHeight = jump
	end
	-- AI bodies walk during windups (0.35x) and swings (0.25x); only Face may turn them then.
	if e.Kind == "Enemy" then
		-- A body with a turn limit is never turned by the Humanoid: only Face turns it, at its limit.
		local limited = turnLimit(e) ~= nil
		if limited or e.Steered then free = false end
		if e.Humanoid.AutoRotate ~= free then
			e.Humanoid.AutoRotate = free
		end
		if limited then stepTurn(e) end
	end
end

local function replicate(e: Entity, now: number, stamp: number)
	local packed = Combat.packString(e.Fighter, now, e.Scratch, tickCount, stamp)
	if packed ~= e.Packed then
		e.Packed = packed
		e.Model:SetAttribute(STATE_ATTRIBUTE, packed)
	end
end

-- A ward that absorbed and a drink that landed or was cancelled are recorded on the fighter by the rules, which keep no
-- event for them. Each new record is sent once as a cue; the entry for a fighter goes with it.
local reportedMarks: { [any]: { Ward: number, Done: number, Cut: number } } = setmetatable({}, { __mode = "k" }) :: any
local function reportMarks(e: Entity)
	local f = e.Fighter
	local seen = reportedMarks[f]
	if not seen then
		seen = { Ward = 0, Done = 0, Cut = 0 }
		reportedMarks[f] = seen
	end
	-- `or 0`: a fighter built by hand (an offline harness) may not carry the marks; it then reports nothing.
	local ward, done, cut = f.WardBreakAt or 0, f.HealDoneAt or 0, f.HealCutAt or 0
	if ward ~= seen.Ward then
		seen.Ward = ward
		e.Model:SetAttribute("JadeAegisUntil", 0) -- the ward is spent now; do not wait for the next locomotion write
		Service.Cue("WardBreak", e.Id, { at = ward, reason = f.WardBreakKind })
	end
	if done ~= seen.Done then
		seen.Done = done
		Service.Cue("HealComplete", e.Id, { at = done })
	end
	if cut ~= seen.Cut then
		seen.Cut = cut
		Service.Cue("HealInterrupted", e.Id, { at = cut })
	end
end

local function flushEvents(now: number)
	if #frameEvents == 0 then
		return
	end
	local batch = table.create(#frameEvents)
	for index, event in frameEvents do
		local point = eventPoints[event]
		local presentation = eventPresentation[event]
		for _, listener in eventListeners do
			local ok, problem = pcall(listener, event, point)
			if not ok then
				warn("[CharacterService] Event listener failed: " .. tostring(problem))
			end
		end
		batch[index] = {
			k = Combat.EventCodes[event.Kind],
			s = event.Source,
			t = event.Target,
			v = math.floor(event.Value * 100 + 0.5) / 100,
			r = event.Region,
			p = point,
			m = if presentation then table.clone(presentation) else nil,
		}
	end
	table.clear(frameEvents)
	table.clear(eventPoints)
	table.clear(eventPresentation)
	eventRemote:FireAllClients({ v = PROTOCOL_TAG, t = now, e = batch })
end

local function stepFighter(e: Entity, now: number)
	local f = e.Fighter
	if e.GuardOff and now >= e.GuardOff then
		e.GuardOff = nil
		Combat.setGuard(f, false, now)
	end
	Combat.step(f, now, TICK, frameEvents)
	if f.GuardHeld and (f.State == "Idle" or f.State == "Hitstun") then
		Combat.setGuard(f, true, now) -- a held guard rises again once allowed (light hitstun defend window)
	end
	drainBuffer(e)
end

local function step()
	tickCount += 1
	simTime += TICK
	local now = simTime

	local live: { Entity } = {}
	local clock = os.clock()
	for _, e in entities do
		if alive(e) then
			local hold = e.Placement
			if hold then
				settle(e, hold, clock)
			end
			table.insert(live, e)
			Lag.record(e.History, now, e.Root.CFrame, e.Root.AssemblyLinearVelocity)
		elseif e.Kind == "Player" and not e.Respawning and not pendingSpawn[e.Id] and clock >= (retryAt[e.Id] or 0) and wakeReady(e) then
			-- Character vanished outside the combat flow (destroyed, reset): restore one.
			local player = e.Player
			if player and player.Parent then
				e.Respawning = true
				requestCharacter(player)
			end
		end
	end
	table.sort(live, function(a: Entity, b: Entity): boolean
		return a.Id > b.Id
	end)

	for _, listener in stepListeners do
		local ok, problem = pcall(listener, now, TICK)
		if not ok then
			warn("[CharacterService] Step listener failed: " .. tostring(problem))
		end
	end

	-- Stage 2 phase order (TIMING_CONTRACT §4): timers and this tick's intents first, then every contact.
	-- F07: an active window that closes this tick is swept to full extension before its fighter steps, so a
	-- move reaches its authored length; that fighter's step and intents run after the contacts. So with each later cut.
	local stepped = #frameEvents + 1
	local threeCuts = if Workspace:GetAttribute("AsuraThreeCuts") == true then "TwinDaggers_ArtThree" else nil -- off until its clip is uploaded
	local closing: { Entity } = {}
	for _, e in live do
		if entities[e.Id] == e then
			local f = e.Fighter
			local air = e.Omni.Air
			if e.Kind == "Player" then
				Strike.airUpdate(air, airborne(e))
				f.ArtMove = threeCuts
			end
			if air.Landing and not air.Airborne and Combat.landingRecovery(f, now, Settings.Tracking.LandingRecoverySeconds) ~= "Wait" then
				air.Landing = false
			end
			local cut, progress = Combat.striking(f, now)
			if f.State == "Active" and f.Move and now >= f.StateEnd then
				table.insert(closing, e)
			elseif cut and cut > 1 and progress >= 1 then
				table.insert(closing, e)
			else
				stepFighter(e, now)
			end
		end
	end

	settleContacts(now)
	local found: { Contact } = {}
	for _, e in live do
		if entities[e.Id] == e and Combat.striking(e.Fighter, now) then
			commitStrike(e)
			resolveContacts(e, now, found)
		end
	end
	for _, c in found do
		if not deferContact(c, now) then
			resolveContact(c, now)
		end
	end
	resolveBossContacts()
	for _, e in closing do
		if entities[e.Id] == e then
			stepFighter(e, now)
		end
	end
	annotateWhiffs(stepped)

	local replicateNow = tickCount % SNAPSHOT_INTERVAL == 0
	local stamp = if replicateNow then serverNow() else 0
	for _, e in live do
		if entities[e.Id] == e then
			handleDefeat(e, now)
		end
		if entities[e.Id] == e then
			applyDash(e)
			applyLocomotion(e)
			reportMarks(e)
			mirrorHealth(e)
			if replicateNow then
				replicate(e, now, stamp)
			end
		end
	end

	flushEvents(now)
end

-------------------------------------------------------------------------------------------------
-- Lifecycle
-------------------------------------------------------------------------------------------------

function Service.Start()
	assert(not running, "CharacterService already started")
	running = true
	tickCount = 0
	simTime = serverNow()
	clockWorst, clockLate, clockTold = 0, 0, 0
	Players.CharacterAutoLoads = false
	rootFolder("Entities")

	table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
		trackPlayer(player)
		if not Persistence then
			ensurePlayer(player)
		end
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		local id = player.UserId
		removeEntity(id, false)
		pendingSpawn[id] = nil
		retryAt[id] = nil
		awaited[id] = nil
		local list = playerConnections[id]
		if list then
			disconnectAll(list)
			playerConnections[id] = nil
		end
	end))
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
		if profileReady(player) and not awaited[player.UserId] then
			ensurePlayer(player)
		end
	end

	for _, instance in CollectionService:GetTagged(ENEMY_TAG) do
		registerTagged(instance)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(ENEMY_TAG):Connect(registerTagged))
	table.insert(connections, actionRemote.OnServerEvent:Connect(onIntent))
	-- The fight's clock follows the server's own, which the players' screens and presses go by. Every tick that is due is run, at most
	-- MAX_CATCHUP a frame, and the rest stays due: a stall is made good within a few frames and a blow lands at the moment it was announced
	-- for. (Until 26 Dec 2026 whatever a stall had over 0.1 s was lost, so the fight ran late for good and every press counted as made too early.)
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		local real, read = serverNow(), frameAt
		frameAt = real
		local due = real - simTime
		if math.abs(due) > BREAK then
			droppedSteps += math.max(0, math.floor(due / TICK) - 1)
			simTime += due - TICK
			due = TICK
		end
		for _ = 1, math.min(math.floor(due / TICK + 1e-4), MAX_CATCHUP) do
			local started = os.clock()
			step()
			stepTimeIndex = stepTimeIndex % 7200 + 1
			stepTimes[stepTimeIndex] = (os.clock() - started) * 1000
			-- While a blow waits for its answer (graceFor) the fight stops at the last frame: a press made since then may not have been handed out yet.
			if simTime > read and #pendingContacts + #bossContacts > 0 then break end
		end
		-- For films and tests, in ms: how far behind the server's clock the fight is after this frame, the most it ever was, and for how
		-- long in all it was more than two ticks away.
		local apart = serverNow() - simTime
		clockWorst = math.max(clockWorst, math.abs(apart))
		if math.abs(apart) > 2 * TICK then clockLate += dt end
		if real >= clockTold then
			clockTold = real + 1
			Workspace:SetAttribute("AsuraClockApart", math.round(apart * 1000))
			Workspace:SetAttribute("AsuraClockWorst", math.round(clockWorst * 1000))
			Workspace:SetAttribute("AsuraClockLate", math.round(clockLate * 1000))
		end
	end))
end

function Service.Destroy()
	running = false
	disconnectAll(connections)
	for id, e in entities do
		removeEntity(id, e.Kind == "Enemy")
	end
	for id, list in playerConnections do
		disconnectAll(list)
		playerConnections[id] = nil
	end
	table.clear(frameEvents)
	table.clear(eventPoints)
	table.clear(eventPresentation)
	table.clear(duels)
end

-------------------------------------------------------------------------------------------------
-- Extension points
-------------------------------------------------------------------------------------------------

function Service.SetHooks(newHooks: Hooks)
	hooks = newHooks
end

function Service.GetHooks(): Hooks
	return hooks
end

function Service.Subscribe(listener: EventListener): () -> ()
	return subscribe(eventListeners, listener)
end

function Service.OnStep(listener: StepListener): () -> ()
	return subscribe(stepListeners, listener)
end

function Service.OnEntityAdded(listener: EntityListener): () -> ()
	return subscribe(addedListeners, listener)
end

function Service.OnEntityRemoved(listener: EntityListener): () -> ()
	return subscribe(removedListeners, listener)
end

-- Fires after every player character admission (first spawn and each respawn), once placed.
function Service.OnCharacterSpawned(listener: EntityListener): () -> ()
	return subscribe(spawnedListeners, listener)
end

-- True while a fresh body is held at its respawn point; recovery safeguards must ignore it.
function Service.IsSettling(id: number): boolean
	local e = entities[id]
	return e ~= nil and e.Placement ~= nil
end

-- The fight's clock. `seen`: the moment a new warning counts from. While a stall is made good the fight is behind what the players' screens
-- show, and a warning counted from its own clock would be that much shorter for them.
function Service.Now(seen: boolean?): number
	local real = if seen then serverNow() else simTime
	return if real - simTime > 2 * TICK then real else simTime
end

function Service.GetEntity(id: number): Entity?
	local e = entities[id]
	if e and alive(e) then
		return e
	end
	return nil
end

function Service.Entities(): { [number]: Entity }
	return entities
end

function Service.IsHostile(a: number, b: number): boolean
	local first, second = entities[a], entities[b]
	return first ~= nil and second ~= nil and hostile(first, second)
end

function Service.IsInDuel(id: number): boolean
	local e = entities[id]
	return e ~= nil and e.Duel ~= nil
end

function Service.GetDuel(id: number): string?
	local e = entities[id]
	return if e then e.Duel else nil
end

-------------------------------------------------------------------------------------------------
-- Control surface for AI and world services
-------------------------------------------------------------------------------------------------

-- The stance-broken fighter this one's Heavy would finish right now, if any.
function Service.DeathblowTarget(id: number): Entity?
	local e = entities[id]
	return if e then findDeathblowTarget(e, simTime) else nil
end

function Service.PushIntent(id: number, action: InputBuffer.BufferedAction, variant: string?, dirX: number?, dirZ: number?): boolean
	local e = entities[id]
	if not e or not alive(e) then
		return false
	end
	return InputBuffer.push(e.Buffer, action, simTime, variant, dirX, dirZ)
end

function Service.SetGuard(id: number, held: boolean): boolean
	local e = entities[id]
	if not e then
		return false
	end
	return (Combat.setGuard(e.Fighter, held, simTime))
end

function Service.SetSprint(id: number, on: boolean): boolean
	local e = entities[id]
	if not e then
		return false
	end
	return Combat.setSprint(e.Fighter, on, simTime)
end

function Service.MoveTo(id: number, position: Vector3)
	local e = entities[id]
	if not e or not alive(e) or e.Kind ~= "Enemy" then
		return
	end
	-- F08: Humanoid:MoveTo gives up after 8 s, so a chase toward a foe standing still stalled for good
	-- (the Sparring Phantom never closed on a player who waited). Renew it before the engine does.
	if (position - e.LastMoveTo).Magnitude > 0.75 or simTime - e.MoveIssuedAt > MOVE_RENEW then
		e.LastMoveTo, e.MoveIssuedAt = position, simTime
		e.Humanoid:MoveTo(position)
	end
	-- A body with a turn limit has its AutoRotate off. When the AI walks it without facing it (the walk home, a patrol),
	-- it turns toward where it is going.
	if turnLimit(e) and simTime - e.Omni.LastFace > 0.2 then
		Service.Face(id, position)
	end
end

-- A boss body's own limits, so its authored clips keep their feet planted: the fastest it moves over the ground (studs per second)
-- and the fastest it turns (degrees per second; this replaces the skin's AsuraTurnRate for it). nil leaves a limit off. Its attacks'
-- reach, timing and damage do not change. Set once at spawn (AIService, from the boss definition's MoveSpeedCap and TurnRate).
-- `neutralTurnRate` caps the turn outside its attacks only (NeutralTurnRate): its windups keep the turn they have.
-- `ramp` (MotionRamp, seconds) eases walk speed and turn rate up from a stand; nil starts at full rate.
-- `stopRamp` (StopRamp, seconds) brakes a neutral walk to a stand on its goal; nil stops dead, as before.
function Service.SetMotionLimits(id: number, moveCap: number?, turnRate: number?, strikeLow: boolean?, neutralTurnRate: number?, ramp: number?, stopRamp: number?)
	local e = entities[id]
	if e and e.Kind == "Enemy" then
		e.StrikeLow = if strikeLow == true then true else nil
		e.MoveCap = if type(moveCap) == "number" and moveCap > 0 then moveCap else nil
		e.TurnLimit = if type(turnRate) == "number" and turnRate > 0 then turnRate else nil
		e.NeutralTurnLimit = if type(neutralTurnRate) == "number" and neutralTurnRate > 0 then neutralTurnRate else nil
		e.MotionRamp = if type(ramp) == "number" and ramp > 0 then ramp else nil
		e.StopRamp = if type(stopRamp) == "number" and stopRamp > 0 then stopRamp else nil
	end
end

-- A foe whose own mind turns it: the Humanoid no longer swings the body into the way it walks, so it can go round somebody with its eyes on them.
function Service.Steer(id: number, on: boolean)
	local e = entities[id]
	if e and e.Kind == "Enemy" then
		e.Steered = if on then true else nil
	end
end

function Service.SetPace(id: number, pace: number)
	local e = entities[id]
	if e and e.Kind == "Enemy" then
		e.Pace = math.clamp(pace, 0, 2) -- past 1: a leap (FoeTactics Leap)
	end
end

-- eased: a neutral halt. A body with a StopRamp brakes to a stand where its braking takes it, along its travel; any other
-- stops where it stands. An attack's start stops it plainly, so a windup cuts a brake short at once and drops what speed is left.
-- Where an even brake from his speed now ends (StopRamp), along his travel; nil when he has no StopRamp or stands.
local function brakeEnd(e: Entity): Vector3?
	local full = e.FullSpeed or 0
	if not e.StopRamp or full <= 0 then return nil end
	local v = e.Root.AssemblyLinearVelocity
	local flatV = Vector3.new(v.X, 0, v.Z)
	if flatV.Magnitude <= 0.1 then return nil end
	return e.Root.Position + flatV.Unit * (math.min(flatV.Magnitude, full) ^ 2 * e.StopRamp / (2 * full))
end
function Service.BrakeEnd(id: number): Vector3?
	local e = entities[id]
	return if e and alive(e) and e.Kind == "Enemy" then brakeEnd(e) else nil
end
-- A boss move's lead-in (BossAttackService): he brakes to `point` over StopRamp, through the windup's first StopRamp seconds.
function Service.BrakeTo(id: number, point: Vector3)
	local e = entities[id]
	if e and alive(e) and e.Kind == "Enemy" and e.StopRamp then
		e.LastMoveTo, e.BrakeUntil, e.BrakeFull = point, simTime + e.StopRamp, e.FullSpeed
		e.Humanoid:MoveTo(point)
	end
end

function Service.StopMoving(id: number, eased: boolean?)
	local e = entities[id]
	if e and alive(e) and e.Kind == "Enemy" then
		local at = (eased and brakeEnd(e)) or e.Root.Position
		e.LastMoveTo, e.BrakeUntil = at, nil
		e.Humanoid:MoveTo(at)
	end
end

function Service.Face(id: number, position: Vector3)
	local e = entities[id]
	if not e or not alive(e) or e.Kind ~= "Enemy" then
		return
	end
	local f = e.Fighter
	if f.State == "Dashing" or f.State == "Active" or Schema.isStunned(f.State) or Schema.isLocked(f.State) then
		return
	end
	if turnLimit(e) then
		-- A body with a turn limit turns every tick, not every think (stepTurn): Face only says where to.
		e.FaceAim, e.FaceAimAt = position, simTime
		e.Omni.LastFace = simTime
		return
	end
	local origin = e.Root.Position
	local direction = flatUnit(position - origin)
	if direction.Magnitude > 0 then
		-- StrikeGeometry: instant in neutral, the shared rate while winding up or recovering, and no
		-- tracking in the commit lead, so a late sidestep makes the swing whiff.
		local omni = e.Omni
		local dt = math.clamp(simTime - omni.LastFace, TICK, 0.25)
		omni.LastFace = simTime
		local startup = if f.Move then f.Move.Timing.StartupSeconds else 0
		local step = Strike.turnStep(f.State, simTime - f.StateStart, startup, dt)
		-- A skinned body with live cloth turns at a body's rate, never a snap (BossSkin: AsuraTurnRate); what it can do in combat is unchanged.
		local limit = e.Model:GetAttribute("AsuraTurnRate")
		if type(limit) == "number" then step = math.min(step, math.rad(limit) * dt) end
		local yaw = Strike.turn(yawOf(e.Root.CFrame), Strike.yaw(direction.X, direction.Z) :: number, step)
		e.Root.CFrame = CFrame.new(origin) * CFrame.Angles(0, yaw, 0)
		-- Writing the root CFrame cancels the Humanoid's MoveTo. MoveTo only renewed it when the goal
		-- moved or every MOVE_RENEW s, so a chasing foe froze and then lurched a whole think tick into
		-- the player (Studio trace 2026-11-01). Keep the walk going through every turn.
		local goal = e.LastMoveTo
		if goal.X < math.huge and Vector3.new(goal.X - origin.X, 0, goal.Z - origin.Z).Magnitude > 0.5 then
			e.Humanoid:MoveTo(goal)
		end
	end
end

function Service.Teleport(id: number, cframe: CFrame)
	local e = entities[id]
	if e and alive(e) then
		e.Placement = nil
		-- Callers expect an immediate pivot, so the stream request is fired without waiting; the
		-- PauseOutsideLoadedArea contract holds the client until the destination has loaded.
		local player = e.Player
		if player and (e.Root.Position - cframe.Position).Magnitude > 128 then
			task.spawn(function()
				pcall(player.RequestStreamAroundAsync, player, cframe.Position, 5)
			end)
		end
		e.Model:PivotTo(cframe)
		e.Root.AssemblyLinearVelocity = Vector3.zero
		e.LastMoveTo = Vector3.new(math.huge, 0, 0)
		Lag.clear(e.History)
	end
end

-- Expansion M2-04 (LiftService): moves a knocked-out player's respawn to `at` (Service.Now time) and, given `spawn`,
-- wakes them there instead of at their altar. Refused for a standing fighter, a duel or a respawn already under way.
function Service.HoldRespawn(id: number, at: number, spawn: CFrame?): boolean
	local e = entities[id]
	if not e or e.Kind ~= "Player" or e.Fighter.State ~= "KO" or e.Duel ~= nil or e.Respawning then
		return false
	end
	e.RespawnAt = at
	if spawn then
		e.SpawnOverride = spawn
	end
	return true
end

function Service.SetRespawnPoint(id: number, cframe: CFrame)
	local e = entities[id]
	if e then
		e.Shrine = cframe
	end
end

function Service.ApplyStats(id: number, stats: Combat.Stats, refill: boolean?)
	local e = entities[id]
	if e then
		Combat.applyStats(e.Fighter, stats, refill)
		mirrorHealth(e)
	end
end

function Service.ForceWeapon(id: number, weapon: WeaponType)
	local e = entities[id]
	if e then
		Combat.forceWeapon(e.Fighter, weapon)
		attachWeapon(e)
		e.Style = weapon
	end
end

-- Keep rewound hurtboxes aligned with large boss bodies. `shape` (BossBodies) replaces the upright
-- humanoid capsules for creatures, so the hurtbox follows the body players actually see.
function Service.ScaleEnemy(id: number, scale: number, shape: any?)
	local e = entities[id]
	if not e or e.Kind ~= "Enemy" then return end
	if scale ~= 1 then e.Model:ScaleTo(scale) end
	local base = Lag.HumanoidProfile
	if shape then
		local list: { Lag.Capsule } = {}
		for _, c in shape.Capsules do
			table.insert(list, { Region = c.Region, A = Vector3.new(c.A[1], c.A[2], c.A[3]), B = Vector3.new(c.B[1], c.B[2], c.B[3]), Radius = c.Radius })
		end
		local box = shape.Box
		base = { Capsules = list, BoxOffset = CFrame.new(0, box[1], 0), BoxHalfSize = Vector3.new(box[2], box[3], box[4]), Reach = shape.Reach }
	end
	local capsules: { Lag.Capsule } = {}
	for _, capsule in base.Capsules do
		table.insert(capsules, { Region = capsule.Region, A = capsule.A * scale, B = capsule.B * scale, Radius = capsule.Radius * scale })
	end
	e.History.Profile = { Capsules = capsules, BoxOffset = CFrame.new(base.BoxOffset.Position * scale), BoxHalfSize = base.BoxHalfSize * scale, Reach = base.Reach * scale, Shaped = shape ~= nil }
	Lag.clear(e.History)
end

function Service.Tint(id: number, rgb: { number })
	local e = entities[id]
	if e and alive(e) then
		tint(e.Model, rgb)
	end
end

-- Turns the rhythm (CombatSettings.Flow) on or off for one player. Their own client reads the attribute.
function Service.SetFlow(id: number, on: boolean)
	local e = entities[id]
	if e and e.Kind == "Player" then
		e.Fighter.Flow = if on then true else nil
		e.Buffer.LightWindow = if on then Settings.Flow.LightWait else nil
		e.Model:SetAttribute("AsuraFlow", e.Fighter.Flow)
	end
end

-- Full restore outside the shrine flow (leash reset, encounter reset).
function Service.RestoreFighter(id: number)
	local e = entities[id]
	if not e or e.Fighter.State == "KO" then
		return
	end
	Combat.restore(e.Fighter, simTime, true)
	e.Fighter.State = "Idle"
	e.Fighter.StateStart = simTime
	e.Fighter.StateEnd = math.huge
	e.Model:SetAttribute("AsuraFoeHurt", nil)
	InputBuffer.clear(e.Buffer)
end

function Service.Rest(id: number): (boolean, string)
	local e = entities[id]
	if not e or not alive(e) then
		return false, "Unavailable"
	end
	return Combat.tryRest(e.Fighter, simTime, true, frameEvents)
end

function Service.TryHeal(id: number, fraction: number?): (boolean, string)
	local e = entities[id]
	if not e or not alive(e) then
		return false, "Unavailable"
	end
	local ok, reason = Combat.tryHeal(e.Fighter, simTime, fraction)
	if ok then
		local f = e.Fighter
		-- The drink is the Recovery state it just entered: it ends, and the heal lands, at StateEnd.
		Service.Cue("HealDrink", id, { at = simTime, completeAt = f.StateEnd, duration = f.StateEnd - f.StateStart })
	end
	return ok, reason
end

function Service.Cinematic(id: number, duration: number)
	local e = entities[id]
	if e then
		Combat.cinematic(e.Fighter, simTime, duration)
		InputBuffer.clear(e.Buffer)
		if e.Kind == "Enemy" and alive(e) then
			e.Humanoid:MoveTo(e.Root.Position)
		end
	end
end

-- A scene begins: no blow that touched one of these before it, and was only waiting for a late parry, lands inside it.
function Service.CallOff(ids: { number })
	for i = #pendingContacts, 1, -1 do
		if table.find(ids, pendingContacts[i].Defender.Id) then table.remove(pendingContacts, i) end
	end
	for i = #bossContacts, 1, -1 do
		if table.find(ids, bossContacts[i].Target) then table.remove(bossContacts, i) end
	end
end

-- Chain and launch attacks resolve defense before applying displacement.
function Service.ResolveWeaponHit(sourceId: number, targetId: number): string
 local source,target=entities[sourceId],entities[targetId]
 if not source or not target or not hostile(source,target) then return "Ignored" end
 local move=source.Fighter.Move
 if not move or (source.Root.Position-target.Root.Position).Magnitude>move.Reach+source.Fighter.ReachBonus then return "Whiff" end
 local before=#frameEvents
 local result=Combat.resolveHit(source.Fighter,target.Fighter,simTime,{Facing=facingDot(target,source)>=FACING_DOT,NoRearBonus=source.Kind=="Enemy",Region="Torso"},frameEvents)
 for index=before+1,#frameEvents do eventPoints[frameEvents[index]]=target.Root.Position end
 return result
end

-- `at`: where it touched a body too large to be one point.
function Service.ApplyArea(sourceId: number, targetId: number, damage: number, posture: number, unblockable: boolean, at: Vector3?): string
	local source, target = entities[sourceId], entities[targetId]
	if not source or not target or not alive(target) or not hostile(source, target) then
		return "Ignored"
	end
	local before = #frameEvents
	local outcome = Combat.applyArea(source.Fighter, target.Fighter, simTime, damage, posture, unblockable, facingDot(target, source) >= FACING_DOT, frameEvents)
	for index = before + 1, #frameEvents do
		eventPoints[frameEvents[index]] = at or target.Root.Position
	end
	return outcome
end

-- A foe's own rule ends its stance (FoeTactics, the last exchange).
function Service.BreakStance(id: number, by: number)
	local e = entities[id]
	if not e or not alive(e) then return end
	local before = #frameEvents
	Combat.addPosture(e.Fighter, Combat.maxPosture(e.Fighter), simTime, frameEvents, by)
	for index = before + 1, #frameEvents do
		eventPoints[frameEvents[index]] = e.Root.Position
	end
end

-- Geometry is evaluated by the boss scheduler; combat remains authoritative here. `above`: it falls from straight overhead, so it can be met
-- whichever way the player looks; nobody can face the sky. `escaped`: whether a spot is shelter from this blow. Half the player's delay later, no more
-- than a late roll is given, whoever has reached shelter is not struck: on their own screen they were there in time.
function Service.ApplyBossAttack(sourceId: number, targetId: number, damage: number, posture: number, kind: string, above: boolean?,
	escaped: ((Vector3) -> boolean)?, cut: Combat.Cut?): string -- `cut`: Combat.applyArea
	table.insert(bossContacts, { Source = sourceId, Target = targetId, Damage = damage, Posture = posture, Kind = kind, Above = above, Escaped = escaped, Cut = cut })
	return "Queued"
end

-- The deflect or dodge that would answer this contact has already arrived: no reason to hold it.
local function bossContactSettled(c: BossContact, target: Entity): boolean
	local f, at = target.Fighter, c.At :: number
	return c.Invulnerable == true or Combat.dashCovers(f, at)
		or (c.Facing == true and (c.Kind == "PerilousThrust" or c.Kind == "PerilousCut")
			and Combat.isPerilousDeflectTimed(f, at))
		or (c.Facing == true and (c.Kind == "Barrage" or c.Kind == "ShieldCharge" or c.Kind == "Hurl") and Combat.isDeflectTimed(f, at))
end

local function resolveBossContact(c: BossContact): string
	local sourceId, targetId, kind = c.Source, c.Target, c.Kind
	local source, target = entities[sourceId], entities[targetId]
	-- A boss that was felled or removed after queueing a contact does not land it.
	if not source or not target or not alive(source) or source.Fighter.State == "KO" or not alive(target) or not hostile(source, target) then return "Ignored" end
	if c.Slipped then return "Whiff" end
	local before = #frameEvents
	local result = Combat.applyBossAttack(source.Fighter, target.Fighter, simTime, c.Damage, c.Posture, kind,
		c.Facing == true, frameEvents, { At = c.At :: number, State = c.State :: any, Invulnerable = c.Invulnerable == true }, c.Cut)
	for index = before + 1, #frameEvents do eventPoints[frameEvents[index]] = target.Root.Position end
	if kind == "PerilousGrab" and result == "Hit" then
		target.Root.AssemblyLinearVelocity = Vector3.new(0, 24, 0)
		InputBuffer.clear(target.Buffer)
		Service.Cue("BossGrab", sourceId, { target = targetId, duration = 1.2 })
	end
	return result
end

function resolveBossContacts()
	local queued = table.clone(bossContacts)
	table.clear(bossContacts)
	for _, c in queued do
		local source, target = entities[c.Source], entities[c.Target]
		if target and c.Escaped and c.Escaped(target.Root.Position) then continue end
		if source and target and c.At == nil then
			-- First sight: the contact's instant, and what it met.
			local velocity = target.Root.AssemblyLinearVelocity
			c.At, c.State = simTime, target.Fighter.State
			c.Invulnerable = Combat.isInvulnerable(target.Fighter, simTime)
			c.Facing = c.Above == true or facingDot(target, source) >= FACING_DOT
			c.Slipped = c.Kind == "PerilousGrab" and Vector3.new(velocity.X, 0, velocity.Z).Magnitude >= 24
			local grace = graceFor(target)
			if grace > 0 and not c.Slipped and (c.Escaped or Combat.couldDefend(target.Fighter, simTime)) then
				c.Until = simTime + grace
			end
		end
		local hold = false
		if source and target and c.Until and simTime < c.Until - 1e-6 and alive(target) then
			local f = target.Fighter
			local acted = f.StateStart > (c.At :: number) and (f.State == "Startup" or f.State == "Active")
			hold = (c.Escaped ~= nil or not acted) and not bossContactSettled(c, target)
		end
		if hold then
			table.insert(bossContacts, c)
		else
			local result = resolveBossContact(c)
			if c.Cut and c.Cut.Met then c.Cut.Met(result) end
		end
	end
end

-- Broadcast a presentation cue (telegraph, boss phase, fog gate) on the shared event stream.
function Service.Cue(kind: string, sourceId: number, payload: { [string]: any })
	eventRemote:FireAllClients({ v = PROTOCOL_TAG, t = simTime, cue = kind, s = sourceId, d = payload })
end

-- The same cue, sent to one player only (expansion C-01: the reward line only its earner sees). A player who has left gets none.
function Service.CueTo(player: Player, kind: string, sourceId: number, payload: { [string]: any })
	if player.Parent == nil then return end
	eventRemote:FireClient(player, { v = PROTOCOL_TAG, t = simTime, cue = kind, s = sourceId, d = payload })
end

function Service.SpawnEnemy(spec: EnemySpec): number?
	assert(Weapons.Weapons[spec.Weapon] ~= nil, "Unknown enemy weapon")
	return spawnEnemy(spec, nil)
end

function Service.DespawnEnemy(id: number)
	local e = entities[id]
	if e and e.Kind == "Enemy" then
		removeEntity(id, true)
	end
end

function Service.EquipWeapon(id: number, weapon: WeaponType): (boolean, string)
	local e = entities[id]
	if not e then
		return false, "Entity not found"
	end
	local ok, reason = Combat.tryEquip(e.Fighter, weapon, simTime)
	if ok then
		attachWeapon(e)
	end
	return ok, reason
end

function Service.GetFighter(id: number): Fighter?
	local e = entities[id]
	return if e then e.Fighter else nil
end

function Service.GetActor(id: number): any
	return entities[id]
end

function Service.GetEntityByModel(model: Model): number?
	local e = byModel[model]
	return if e then e.Id else nil
end

-------------------------------------------------------------------------------------------------
-- Account, progression and match API used by Bootstrap and Matchmaking
-------------------------------------------------------------------------------------------------

-- A player whose record is loaded but whose ground is not written yet gets no body, whoever else calls for the roster meanwhile.
function Service.Await(id: number, waiting: boolean)
	awaited[id] = if waiting then true else nil
end

function Service.RefreshRoster()
	for id, e in entities do
		local player = e.Player
		if e.Kind == "Player" and player and not profileReady(player) then
			removeEntity(id, false)
			if player.Character then
				player.Character:Destroy()
			end
		end
	end
	for _, player in Players:GetPlayers() do
		if profileReady(player) and not awaited[player.UserId] then
			ensurePlayer(player)
		end
	end
end

local function wornArmor(e: Entity): string?
	local player = e.Player
	if not player or not Persistence then return nil end
	local ok, profile = pcall(Persistence.Get, player.UserId)
	return if ok and profile and profile.equippedLoadout then profile.equippedLoadout.ArmorSet else nil
end

-- Puts the saved suit on the live rig. Called after the wanderer attire is (re)built, so a replaced limb, a respawn or a late avatar
-- load all end with the same body; a change of suit rebuilds the attire so setting armour aside gives the wanderer back whole.
dressArmor = function(e: Entity, rebuilt: boolean?)
	local set = wornArmor(e)
	if set == nil then return end
	if rebuilt then
		ArmorSkin.Remove(e.Model)
		local attire = e.Model:FindFirstChild("AsuraAttire")
		if attire then attire:Destroy() end
		Appearance.Apply(e.Model, e.Connections)
	end
	ArmorSkin.Apply(e.Model, set)
end

Appearance.OnRedress(function(model: Model)
	local e = byModel[model]
	if e and e.Kind == "Player" then dressArmor(e) end
end)

-- A suit changed at the smith (ForgeService): dress the rig and carry the new values into the fighter at once.
function Service.ApplyArmor(id: number)
	local e = entities[id]
	if not e or e.Kind ~= "Player" then return end
	dressArmor(e, true)
	attachWeapon(e)
	Service.RefreshProgression(id)
end

function Service.RefreshProgression(id: number)
	local e = entities[id]
	if not e or not Persistence then
		return
	end
	loadProfile(e)
	e.Model:SetAttribute("AsuraStyle", e.Style)
	local statsHook = hooks.Stats
	if statsHook and e.Kind == "Player" then
		local ok, stats = pcall(statsHook, id)
		if ok and stats then
			Combat.applyStats(e.Fighter, stats, false)
		end
	end
end

function Service.UpdateCosmetics(userId: number, trunks: string?, gloves: string?, cosmetics: any?)
	local e = entities[userId]
	if not e then
		return
	end
	if cosmetics then
		e.Cosmetics = cosmetics
		Appearance.Look(e.Model, cosmetics, e.Connections)
	end
	if trunks then
		e.Model:SetAttribute("Trunks", trunks)
	end
	if gloves then
		e.Model:SetAttribute("Gloves", gloves)
	end
end

function Service.CanSetStyle(id: number): boolean
	local e = entities[id]
	return e == nil or (e.Duel == nil and (e.Fighter.State == "Idle" or e.Fighter.State == "RestingAtShrine"))
end

-- Profile style is kept as an identity tag; combat moves come from the equipped weapon.
function Service.SetPlayerStyle(userId: number, styleName: string): (boolean, string?)
	local e = entities[userId]
	if not e then
		return false, "Player entity not found"
	end
	local profile = if Persistence then Persistence.Get(userId) else nil
	if Persistence and (not profile or not profile.styles or not profile.styles[styleName] or not profile.styles[styleName].unlocked) then
		return false, "Style is locked"
	end
	e.Style = styleName
	e.Model:SetAttribute("AsuraStyle", styleName)
	return true, nil
end

function Service.GetPerformance()
	local times = table.clone(stepTimes)
	table.sort(times)
	local count = 0
	for _ in entities do
		count += 1
	end
	return {
		samples = #times,
		p95StepMs = times[math.max(1, math.ceil(#times * 0.95))] or 0,
		maxStepMs = times[#times] or 0,
		droppedSteps = droppedSteps,
		entities = count,
	}
end

function Service.GetMatchXp(id: string?): { [number]: number }
	local active = if id then duels[id] else nil
	return if active then table.clone(active.Xp) else {}
end

function Service.GetRound(): number
	return 1
end

-- Seals two players into a duel. `spawns` places them (slot 1, slot 2); duels run concurrently.
function Service.StartAllocatedMatch(id: string, p1: number, p2: number, mode: string, complete: any, spawns: { CFrame }?): boolean
	if duels[id] or p1 == p2 then
		return false
	end
	local a, b = entities[p1], entities[p2]
	if not a or not b or a.Kind ~= "Player" or b.Kind ~= "Player" or a.Duel ~= nil or b.Duel ~= nil then
		return false
	end
	if not alive(a) or not alive(b) or a.Respawning or b.Respawning then
		return false
	end
	if Persistence and (not Persistence.Get(p1) or not Persistence.Get(p2)) then
		return false
	end
	duels[id] = { Id = id, Mode = mode, A = p1, B = p2, Complete = complete, Finished = false, Spawns = spawns, Xp = {} }
	for _, e in { a, b } do
		e.Duel = id
		e.SpawnOverride = nil
		Combat.restore(e.Fighter, simTime, true)
		e.Fighter.State = "Idle"
		e.Fighter.StateStart = simTime
		e.Fighter.StateEnd = math.huge
		InputBuffer.clear(e.Buffer)
		Lag.clear(e.History)
		e.RespawnAt = math.huge
		e.Model:SetAttribute("AsuraDuel", id)
		e.Placement = nil
		e.Model:PivotTo(spawnCFrameFor(e))
		e.Root.AssemblyLinearVelocity = Vector3.zero
	end
	return true
end

-- Releases a duel. Standing fighters are restored and moved to `returns[userId]`; fallen ones
-- respawn there (or at their respawn point when no destination is given).
function Service.EndAllocatedMatch(id: string, returns: { [number]: CFrame }?)
	local active = duels[id]
	if not active then
		return
	end
	duels[id] = nil
	for _, userId in { active.A, active.B } do
		local e = entities[userId]
		if e and e.Duel == id then
			e.Duel = nil
			e.Model:SetAttribute("AsuraDuel", nil)
			local destination = if returns then returns[userId] else nil
			local player = e.Player
			if destination and alive(e) and e.Fighter.State ~= "KO" then
				Combat.restore(e.Fighter, simTime, true)
				e.Fighter.State = "Idle"
				e.Fighter.StateStart = simTime
				e.Fighter.StateEnd = math.huge
				InputBuffer.clear(e.Buffer)
				e.RespawnAt = math.huge
				e.Placement = nil
				e.Model:PivotTo(destination)
				e.Root.AssemblyLinearVelocity = Vector3.zero
				e.LastMoveTo = Vector3.new(math.huge, 0, 0)
				Lag.clear(e.History)
			elseif player and player.Parent then
				e.SpawnOverride = destination
				e.Respawning = true
				requestCharacter(player)
			end
		end
	end
end

return Service
