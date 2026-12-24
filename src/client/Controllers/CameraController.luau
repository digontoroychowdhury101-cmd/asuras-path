--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CameraController
-- Third-person over-the-shoulder camera with lock-on. Yaw/pitch/distance are driven by critically
-- damped springs; a spherecast cast as the CameraProbe collision group (which only collides with
-- WorldGeometry) pulls the camera in front of walls and cage bars.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Config = require(Shared:WaitForChild("Config") :: ModuleScript) :: any
local WorldState = require(script.Parent:WaitForChild("WorldStateController") :: ModuleScript)
local BossCinematics = require(script.Parent.BossCinematics)
local Portrait = require(script.Parent.PortraitCamera)
local Effects = require(Shared:WaitForChild("Shared"):WaitForChild("EffectsPreference") :: ModuleScript) :: any
local Strike = require(Shared:WaitForChild("Simulation"):WaitForChild("StrikeGeometry") :: ModuleScript)
local Clearance = require(script.Parent.CameraClearance)
local Bodies = require(Shared:WaitForChild("Shared"):WaitForChild("BossBodies") :: ModuleScript) :: any

type WorldState = WorldState.WorldState
type Entity = WorldState.Entity

local Controller = {}
Controller.__index = Controller

local BASE_OFFSET = Vector3.new(1.8, 1.4, 10.5)
local CORRECTION_SPEED = 22
local MIN_DISTANCE, MAX_DISTANCE = 8, 16
local FINISH_YAW, FINISH_BACK = math.rad(35), 0.65 -- the player's own finishing blow is seen from his shoulder's side, and the view is on its way back this long after it began
-- Locked on up close, the lens steps out to the side and turns a little off the line, or the foe stands hidden behind the
-- player's own body and hat (24 Dec: a fifth of him showed at sword's reach; now his head and most of him do).
local DUEL_SIDE, DUEL_YAW = 4, math.rad(12)
local DUEL_NEAR, DUEL_FAR = 8, 12 -- studs: all of it within the first, none past the second
local LEAP = 2 -- seconds he may be overhead before he counts as flying: a leap up and down beside you must not swing the view
local DUEL_IN, DUEL_OUT = 5, 2 -- the spring's pace: slow to let go, or a dodge out and a step back in would swing the view both ways
-- Out there the pair would stand in one third of the picture, so the lens also turns where it is, most of the way to the middle.
-- Turning in place hides nobody; walking goes by the foe, not by the lens (Heading). Not all the way: the further the picture
-- stands off the line, the less "up" on it means "at him", and the less is seen on the lens's own side.
local CENTRE_SHARE, CENTRE_MAX = 0.6, math.rad(15)
local SHOT_HOME = 0.35 -- seconds: BossHandoff.Blend, the end of the server's protection after a boss shot
local SPRINT_FOV, SPRINT_PACE = 5, 12 -- degrees wider at a sprint, once the body is really moving this fast (studs/s)
local BIG_ROOM = 8 -- studs further back per 1 of scale over 1, for a big boss close by that is not the locked one
local BIG_NEAR, BIG_FAR = 9, 13 -- all of it within the first, none past the second
local BIG_ABOVE = 4 -- studs per 1 of scale: higher than this he is flying over, not standing beside the player
local LOCK_RANGE = 60
local LOCK_BREAK_RANGE = 80 -- not for the boss of the player's own fight: Skarn's lap runs 180 studs out (sameFight)
-- shortcut: a raised guard ignores a foe whose middle is further above or below than this, as on another floor (studs).
-- A giant's middle is higher; measure from his feet before Flow reaches the bosses.
local GUARD_HEIGHT = 6
local LOCK_PITCH_NEAR = 6 -- half-separation floor for the lock pitch (studs)
local PITCH_MIN, PITCH_MAX = math.rad(-70), math.rad(55)
-- Locked on a foe overhead, the lens stays behind him at about head height and only looks up: swinging the whole boom up put it
-- on the ground. No further up than keeps the player in the picture, over the bars.
local LOCK_STAND, LOCK_LOOK = math.rad(4), math.rad(18)
-- Nearly over his head a foe would still leave the top of the picture. Then the lens comes in close and tilts on, as far as keeps
-- it off the ground: LOCK_CLOSE studs behind him, LOCK_STEEP up, the foe no more than LOCK_TOP over the middle.
local LOCK_CLOSE, LOCK_STEEP, LOCK_TOP = 9, math.rad(36), math.rad(32)
-- A foe far off (from LOCK_RANGE on, wholly LOCK_FAR further out) is looked up at no more than puts him this high over the
-- middle, just under the boss's bar: the player and the ground he stands on, where the marks appear, stay in the picture.
local LOCK_FAR, LOCK_FAR_TOP = 40, math.rad(18)
local OVER_UP, OVER_DOWN = 12, 4 -- the spring's pace: up in time to miss a sweeping neck, down without a bob
-- A foe who runs past you is suddenly behind you: the view comes round to him in half a second, not in a tenth.
local LOCK_TURN = math.rad(400) -- per second
local LOCK_LEAD = math.rad(24)
local LINE_JUMP = math.rad(30) -- in one step of his body
local LEAD_PACE = 22 -- slow enough to smooth those steps, quick enough to give the lead up when the circling stops
local DEFAULT_PITCH = math.rad(-12)
local PROBE_RADIUS = 0.6
local PROBE_GROUP = "CameraProbe"
local OCCLUSION_RECOVER = 6
local SWITCH_COOLDOWN = 0.25
local SWITCH_MOUSE = 45
local SWITCH_STICK = 0.85
local FACE_RATE = math.rad(1000) -- per second: how fast a locked body comes round in neutral, 180 degrees in 0.18 s

-- Rotational drag on lock tracking per head injury tier (concussion / eye trauma).
local TRAUMA_DRAG: { [string]: number } = { None = 1, Impaired = 0.75, Injured = 0.5, Severe = 0.3 }
local TRAUMA_WOBBLE: { [string]: number } = { None = 0, Impaired = 0.004, Injured = 0.01, Severe = 0.02 }

type Spring = { Value: number, Velocity: number }

type Fields = {
	BossShotState: BossCinematics.Shot?,
	Return: { From: CFrame, Fov: number, Start: number }?, -- the glide home from a boss shot; Start -1 while the shot is still up
	State: WorldState,
	Camera: Camera,
	Yaw: Spring,
	Pitch: Spring,
	Distance: Spring,
	Line: number?, LineOf: number?, -- the line to the locked foe last frame, and whose it was
	Circling: Spring, -- how fast the line to the locked foe turns, smoothed
	Level: Spring, -- 1 while locked on: the boom stays level however high the view looks
	Room: Spring, -- further back for a big boss at the player's side; the wall tilt is judged without it
	TargetYaw: number,
	TargetPitch: number,
	Occluded: number,
	Shoulder: number,
	ShoulderSpring: Spring,
	Locked: number?,
	StrikeAim: number?, -- yaw of a strike sent at a foe other than the locked one (Strike.heldAim)
	StrikeAimAt: number,
	GuardFoe: number?, -- the foe an unlocked guard is facing (Strike.guardFoe)
	FollowRoot: BasePart?, -- the body being framed; a new one (respawn) recentres the view
	LastSwitch: number,
	SwitchAccumulator: number,
	Fov: number,
	MovementFov: Spring,
	SideYaw: Spring,
	Duel: Spring,
	Centre: Spring,
	Aloft: number?, -- since when the locked foe has been overhead
	Steered: CFrame?, -- the view as it is, while Steer has turned it for the controls to read
	MovementDrop: Spring,
	MovementTilt: Spring,
	Gliding: boolean,
	Sliding: boolean,
	SlideTurn: number,
	Sensitivity: number,
	FovPunch: Spring,
	Crane: Spring, -- extra downward pitch while the boom is squeezed (CameraClearance.crane)
	Over: Spring, OverBack: Spring, -- the rise and the step back that keep the lens out of a big boss (CameraClearance.over)
	BoomRatio: number,
	FovClamp: number,
	Shake: Vector3,
	ShakeVelocity: Vector3,
	Roll: number,
	Sway: number,
	HeadTier: string,
	Clock: number,
	Params: RaycastParams,
	Grouped: boolean, -- Params is set for the CameraProbe group
	Ignore: { Instance }, -- the fighter models (and roofs) Params excludes until CameraProbe is registered
	RoofVersion: number, -- the CameraClearance.roofFilter count Params last took its roofs from
	Bodies: { Clearance.Body }, -- the clearance pass's list, refilled each frame
	Enabled: boolean,
 DialogueFrame: CFrame?,
	OnLockChanged: ((id: number?) -> ())?,
}

export type CameraController = typeof(setmetatable({} :: Fields, Controller))

local function spring(value: number): Spring
	return { Value = value, Velocity = 0 }
end

-- Critically damped spring step (semi-implicit, stable at any frame rate up to 1/15 s).
local function stepSpring(s: Spring, target: number, omega: number, dt: number)
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		local acceleration = omega * omega * (target - s.Value) - 2 * omega * s.Velocity
		s.Velocity += acceleration * h
		s.Value += s.Velocity * h
	end
end

-- Camera shake: a damped oscillator in camera space, sub-stepped like the springs. One explicit
-- step per frame is unstable above ~33 ms frames: at 7 FPS in Studio one hit impulse grew to 1e35,
-- froze the camera and hid every line-of-sight prompt (altars, portals).
local function stepShake(fields: Fields, dt: number)
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		local acceleration = -fields.Shake * 900 - fields.ShakeVelocity * 30
		fields.ShakeVelocity += acceleration * h
		fields.Shake += fields.ShakeVelocity * h
	end
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

-- A new body to frame (spawn or respawn). A lock held over a KO'd body pitches the view up toward
-- the killer; the respawned body starts behind its own facing instead of staring at the sky until
-- the mouse moves (F03; tools/test_camera_shake.luau).
local function followRoot(self: Fields, root: BasePart)
	self.FollowRoot = root
	self.TargetPitch, self.Pitch.Value, self.Pitch.Velocity = DEFAULT_PITCH, DEFAULT_PITCH, 0
	local facing = root.CFrame.LookVector
	local flat = Vector3.new(facing.X, 0, facing.Z)
	if flat.Magnitude > 1e-3 then
		self.TargetYaw = yawOf(flat)
		self.Yaw.Value, self.Yaw.Velocity = self.TargetYaw, 0
	end
end

function Controller.new(state: WorldState): CameraController
	local camera = Workspace.CurrentCamera
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local fields: Fields = {
		State = state,
		BossShotState = nil, Return = nil,
		Camera = camera,
		Yaw = spring(0),
		Pitch = spring(DEFAULT_PITCH),
		Distance = spring(BASE_OFFSET.Z), Level = spring(0), Circling = spring(0), Room = spring(0),
		TargetYaw = 0,
		TargetPitch = DEFAULT_PITCH,
		Occluded = BASE_OFFSET.Z,
		Shoulder = 1,
		ShoulderSpring = spring(1),
		Locked = nil,
		StrikeAim = nil,
		StrikeAimAt = 0,
		FollowRoot = nil,
		LastSwitch = 0,
		SwitchAccumulator = 0,
		Fov = Config.Camera.FOV,
		MovementFov = spring(0), SideYaw = spring(0), Duel = spring(0), Centre = spring(0), Steered = nil, MovementDrop = spring(0), MovementTilt = spring(0),
		Gliding = false, Sliding = false, SlideTurn = 0,
		Sensitivity = 1,
		FovPunch = spring(0),
		Crane = spring(0), Over = spring(0), OverBack = spring(0), BoomRatio = 1,
		FovClamp = 0,
		Shake = Vector3.zero,
		ShakeVelocity = Vector3.zero,
		Roll = 0,
		Sway = 0,
		HeadTier = "None",
		Clock = 0,
		Params = params,
		Grouped = false,
		Ignore = {},
		RoofVersion = -1,
		Bodies = {},
		Enabled = true,
		OnLockChanged = nil,
	}
	local self = setmetatable(fields, Controller)
	camera.CameraType = Enum.CameraType.Scriptable
	return self
end

-------------------------------------------------------------------------------------------------
-- Lock-on
-------------------------------------------------------------------------------------------------

local function targetPoint(entity: Entity): Vector3?
	local root = entity.Root
	if not root then
		return nil
	end
	local height = if entity.Boss then 2.4 else 1.2
	return root.Position + Vector3.new(0, height, 0)
end

-- Whether he is the boss of the fight the player is in: then he can be locked, and stays locked, however far he flies.
local function sameFight(entity: Entity): boolean
	local fight = if entity.Boss then Players.LocalPlayer:GetAttribute("AsuraEncounter") else nil
	return fight ~= nil and entity.Model:GetAttribute("AsuraEncounter") == fight
end

function Controller.Candidates(self: CameraController): { Entity }
	local own = self.State:Own()
	local origin = if own and own.Root then own.Root.Position else self.Camera.CFrame.Position
	local list: { Entity } = {}
	for _, entity in self.State.Entities do
		if self.State:IsHostile(entity) and self.State:IsAlive(entity) and entity.Root then
			local root = entity.Root :: BasePart
			if (root.Position - origin).Magnitude <= LOCK_RANGE or sameFight(entity) then
				local at, onScreen = self.Camera:WorldToViewportPoint(root.Position)
				if onScreen or (self.Locked and at.Z > 0) then -- locked on, a foe just past the picture's edge can still be switched to
					table.insert(list, entity)
				end
			end
		end
	end
	return list
end

function Controller.SetLock(self: CameraController, id: number?)
	if self.Locked == id then
		return
	end
	self.Locked = id
	local callback = self.OnLockChanged
	if callback then
		callback(id)
	end
end

function Controller.ToggleLock(self: CameraController)
	if self.Locked then
		self:SetLock(nil)
		return
	end
	local viewport = self.Camera.ViewportSize
	local center = Vector2.new(viewport.X * 0.5, viewport.Y * 0.5)
	local best: Entity? = nil
	local bestScore = math.huge
	for _, entity in self:Candidates() do
		local screen = self.Camera:WorldToViewportPoint((entity.Root :: BasePart).Position)
		local score = (Vector2.new(screen.X, screen.Y) - center).Magnitude + screen.Z * 4
		if score < bestScore then
			best, bestScore = entity, score
		end
	end
	if best then
		self:SetLock(best.Id)
	end
end

-- Switch to the nearest candidate on the requested screen side (-1 left, +1 right).
function Controller.SwitchTarget(self: CameraController, side: number)
	local current = if self.Locked then self.State:Get(self.Locked) else nil
	if not current or not current.Root then
		return
	end
	local now = os.clock()
	if now - self.LastSwitch < SWITCH_COOLDOWN then
		return
	end
	local origin = self.Camera:WorldToViewportPoint(current.Root.Position)
	local best: Entity? = nil
	local bestGap = math.huge
	for _, entity in self:Candidates() do
		if entity.Id ~= current.Id then
			local screen = self.Camera:WorldToViewportPoint((entity.Root :: BasePart).Position)
			local dx = screen.X - origin.X
			if dx * side > 0 and math.abs(dx) < bestGap then
				best, bestGap = entity, math.abs(dx)
			end
		end
	end
	if best then
		self.LastSwitch = now
		self:SetLock(best.Id)
	end
end

-- A strike just sent while locked on: `yaw` if it was aimed at some other foe, nil if at the lock.
-- The locked body turn follows it until the strike is over, so the body agrees with the arc.
function Controller.HoldStrikeAim(self: CameraController, yaw: number?)
	self.StrikeAim = yaw
	self.StrikeAimAt = os.clock()
end

function Controller.LockedEntity(self: CameraController): Entity?
	local id = self.Locked
	if not id then
		return nil
	end
	return self.State:Get(id)
end

-------------------------------------------------------------------------------------------------
-- Input, feel and trauma hooks
-------------------------------------------------------------------------------------------------

-- Mouse/stick delta in pixels (or stick units scaled by the caller). While locked, horizontal
-- flicks switch targets instead of rotating.
function Controller.Look(self: CameraController, delta: Vector2, fromStick: boolean?)
	if self.Locked then
		if fromStick then
			if math.abs(delta.X) >= SWITCH_STICK then
				self:SwitchTarget(if delta.X > 0 then 1 else -1)
			end
			return
		end
		self.SwitchAccumulator = self.SwitchAccumulator * 0.85 + delta.X
		if math.abs(self.SwitchAccumulator) >= SWITCH_MOUSE then
			self:SwitchTarget(if self.SwitchAccumulator > 0 then 1 else -1)
			self.SwitchAccumulator = 0
		end
		return
	end
	local scale = Config.Camera.MouseSensitivity * self.Sensitivity
	self.TargetYaw -= delta.X * scale
	self.TargetPitch = math.clamp(self.TargetPitch - delta.Y * scale, PITCH_MIN, PITCH_MAX)
end

function Controller.ToggleShoulder(self: CameraController)
	self.Shoulder = -self.Shoulder
end

-- Directional shake and FOV punch. `direction` is world-space (the shake pushes along it).
-- Snaps the orbit behind a facing (portal arrival, batch 07) so the view matches the body.
function Controller.Face(self: CameraController, look: Vector3)
	if Vector3.new(look.X, 0, look.Z).Magnitude < 1e-3 then return end
	self.TargetYaw = yawOf(look)
	self.Yaw.Value = self.TargetYaw
end

function Controller.Impulse(self: CameraController, direction: Vector3?, magnitude: number, fovPunch: number?)
	if self.BossShotState then return end -- a staged shot holds the lens: a kick saved up would go off as it ends
	local push = if direction and direction.Magnitude > 1e-3 then direction.Unit else Vector3.new(0, 1, 0)
	local localPush = self.Camera.CFrame:VectorToObjectSpace(push)
	magnitude = Effects.motion(magnitude) -- reduced motion keeps a quarter of the kick (batch 25)
	self.ShakeVelocity += Vector3.new(localPush.X, localPush.Y, 0) * magnitude * 6
	self.Roll += (math.random() - 0.5) * magnitude * 0.05
	if fovPunch then
		self.FovPunch.Velocity += Effects.motion(fovPunch) * 18
	end
end

function Controller.SetHeadTrauma(self: CameraController, tier: string)
	self.HeadTier = if TRAUMA_DRAG[tier] then tier else "None"
end

function Controller.SetSway(self: CameraController, amplitude: number)
	self.Sway = Effects.motion(amplitude)
end

function Controller.SetFovClamp(self: CameraController, degrees: number)
	self.FovClamp = math.max(degrees, 0)
end

-------------------------------------------------------------------------------------------------
-- Frame update
-------------------------------------------------------------------------------------------------

function Controller.SetMovement(self: CameraController, gliding: boolean, sliding: boolean, turn: number)
	self.Gliding, self.Sliding, self.SlideTurn = gliding, sliding, turn
end

function Controller.BossShot(self: CameraController, id: number, duration: number, finish: boolean?, partner: number?)
	BossCinematics.restore(self.BossShotState)
	self.BossShotState = BossCinematics.begin(self.Camera, self.State, id, duration, finish == true, partner)
end

-- Ends any boss shot now (skip, reset, leaving, death) and restores slowed tracks.
function Controller.EndBossShot(self: CameraController)
	BossCinematics.restore(self.BossShotState)
	self.BossShotState = nil
end

-- The probe passes through the walk-in roofs (CameraClearance fades them instead) and, until the server
-- registers CameraProbe, through every fighter model. The engine copies FilterDescendantsInstances on
-- assignment, so the filter is set only when one of those lists changes.
local function probeFilter(self: Fields, params: RaycastParams)
	local roofs, version = Clearance.roofFilter()
	if PhysicsService:IsCollisionGroupRegistered(PROBE_GROUP) then
		if not self.Grouped then
			self.Grouped = true
			table.clear(self.Ignore)
			params.CollisionGroup = PROBE_GROUP
			self.RoofVersion = -1
		end
		if self.RoofVersion ~= version then
			self.RoofVersion = version
			params.FilterDescendantsInstances = roofs
		end
		return
	end
	local ignore, count, changed = self.Ignore, 0, self.Grouped
	for _, entity in self.State.Entities do
		count += 1
		if ignore[count] ~= entity.Model then
			ignore[count], changed = entity.Model, true
		end
	end
	for _, roof in roofs do
		count += 1
		if ignore[count] ~= roof then
			ignore[count], changed = roof, true
		end
	end
	while #ignore > count do
		table.remove(ignore)
		changed = true
	end
	if changed then
		self.Grouped = false
		params.FilterDescendantsInstances = ignore
	end
end

-- The hostile, living bodies other than the player's own, written into one list reused every frame. A fallen beast or giant
-- stays in it, marked Dead, while his body is there: only the lens still keeps out of him.
local function hostileBodies(self: Fields, own: Entity): { Clearance.Body }
	local bodies, count = self.Bodies, 0
	for _, entity in self.State.Entities do
		local root = entity.Root
		if not root or entity == own or not self.State:IsHostile(entity) then continue end
		local shape = if entity.Boss then Bodies.Shapes[entity.Model:GetAttribute("AsuraBody")] else nil
		local dead = not self.State:IsAlive(entity)
		if not dead or shape and entity.Model.Parent then
			count += 1
			local body = bodies[count]
			if body then
				body.Model, body.Root, body.Locked, body.Boss = entity.Model, root, entity.Id == self.Locked, entity.Boss
			else
				body = { Model = entity.Model, Root = root, Locked = entity.Id == self.Locked, Boss = entity.Boss }
				bodies[count] = body
			end
			body.Shape, body.Dead = shape, dead
		end
	end
	while #bodies > count do
		table.remove(bodies)
	end
	return bodies
end

-- How far back the lens should stand for the big bosses close to the player and not locked, 0 for none.
local function bigDistance(bodies: { Clearance.Body }, at: Vector3): number
	local furthest = 0
	for _, body in bodies do
		if body.Boss and not body.Locked and not body.Dead then
			local flat = Vector3.new(body.Root.Position.X - at.X, 0, body.Root.Position.Z - at.Z).Magnitude
			local scale = if flat < BIG_FAR then body.Model:GetScale() else 1
			if scale > 1 and body.Root.Position.Y - at.Y < BIG_ABOVE * scale then
				local room = (scale - 1) * BIG_ROOM * math.clamp((BIG_FAR - flat) / (BIG_FAR - BIG_NEAR), 0, 1)
				furthest = math.max(furthest, math.min(BASE_OFFSET.Z + room, MAX_DISTANCE))
			end
		end
	end
	return furthest
end

function Controller.Update(self: CameraController, dt: number)
	local camera = Workspace.CurrentCamera
	self.Camera = camera
	camera.CameraType = Enum.CameraType.Scriptable
	self.Clock += dt
 if self.DialogueFrame then
  self.Return = nil
  Clearance.clear()
  camera.CFrame=camera.CFrame:Lerp(self.DialogueFrame,math.min(1,dt*9));camera.FieldOfView=Portrait.Fov;return
 end
	if self.BossShotState then
		if BossCinematics.step(self.BossShotState, self.State, camera) then
			Clearance.clear()
			self.Return = { From = camera.CFrame, Fov = camera.FieldOfView, Start = -1 }
			return
		end
		self.BossShotState = nil
	end
	local own = self.State:Own()
	local root = own and own.Root
	if not own or not root then
		self.Return = nil
		return
	end
	if root ~= self.FollowRoot then
		followRoot(self, root)
		self.Over, self.OverBack = spring(0), spring(0)
	end

	local target = self:LockedEntity()
	if self.Locked and (not target or not self.State:IsAlive(target) or not target.Root
		or ((target.Root :: BasePart).Position - root.Position).Magnitude > LOCK_BREAK_RANGE and not sameFight(target)) then
		self:SetLock(nil)
		target = nil
	end

	local pace, snap = root.AssemblyLinearVelocity, own.Snapshot
	local sprinting = snap ~= nil and snap.Sprinting and snap.State == "Idle" and Vector3.new(pace.X, 0, pace.Z).Magnitude > SPRINT_PACE
	stepSpring(self.MovementFov, if self.Gliding then 10 elseif sprinting then Effects.motion(SPRINT_FOV) else 0, 10, dt)
	local finishing = snap ~= nil and snap.State == "DeathblowAttacker" and snap.StateElapsed + (own.Age or 0) + os.clock() - (own.UpdatedAt or 0) < FINISH_BACK
	local apart = if target and target.Root then ((target.Root :: BasePart).Position - root.Position) * Vector3.new(1, 0, 1) else nil
	local above = apart and target and (target.Root :: BasePart).Position.Y - root.Position.Y > BIG_ABOVE * target.Model:GetScale()
	self.Aloft = if above then self.Aloft or self.Clock else nil
	if self.Aloft and self.Clock - self.Aloft > LEAP then apart = nil end -- flying over, not close
	local close = if apart then math.clamp((DUEL_FAR - apart.Magnitude) / (DUEL_FAR - DUEL_NEAR), 0, 1) else 0
	stepSpring(self.Duel, close, if close < self.Duel.Value then DUEL_OUT else DUEL_IN, dt)
	stepSpring(self.SideYaw, (if finishing then Effects.motion(FINISH_YAW) elseif target then self.Duel.Value * DUEL_YAW else 0) * self.Shoulder, 9, dt)
	stepSpring(self.MovementDrop, if self.Sliding then -0.6 else 0, 14, dt)
	stepSpring(self.MovementTilt, if self.Sliding then -math.clamp(self.SlideTurn, -1, 1) * math.rad(4) else 0, 12, dt)
	local pivot = root.Position + Vector3.new(0, BASE_OFFSET.Y + self.MovementDrop.Value, 0)
	local omega = CORRECTION_SPEED
	local circling = 0 -- how fast the line to the foe turns, radians/s
	local desiredDistance = BASE_OFFSET.Z
	local humanoid = own.Humanoid
	if target and target.Root then
		local point = targetPoint(target) :: Vector3
		local midpoint = pivot:Lerp(point, 0.5)
		local flat = Vector3.new(midpoint.X - pivot.X, 0, midpoint.Z - pivot.Z)
		if flat.Magnitude > 0.1 then
			local turn = math.clamp(wrap(yawOf(flat) - self.TargetYaw), -LOCK_TURN * dt, LOCK_TURN * dt)
			self.TargetYaw += turn
			-- From the line itself, not the capped turn: a foe's body arrives in steps, 11 to 26 a second. A jump is no circling.
			local line = yawOf(flat)
			local moved = if self.Line and self.LineOf == target.Id then wrap(line - self.Line) else 0
			circling = if math.abs(moved) < LINE_JUMP then moved / math.max(dt, 1e-3) else 0
			self.Line, self.LineOf = line, target.Id
		end
		local separation = (point - pivot).Magnitude
		local elevation = point.Y - pivot.Y
		-- Pitch toward a tall target as if it stood at least 2 x LOCK_PITCH_NEAR away: a 1.7x Bull at
		-- 7 studs pitched the lens up 16 degrees from floor height and filled the frame (post-F26 Step 4).
		self.TargetPitch = math.clamp(math.atan2(elevation * 0.5, math.max(flat.Magnitude, LOCK_PITCH_NEAR)) - math.rad(10), PITCH_MIN, LOCK_LOOK)
		desiredDistance = math.clamp(MIN_DISTANCE + separation * 0.28 + math.max(elevation, 0) * 0.6, MIN_DISTANCE, MAX_DISTANCE)
		local steep = math.min(math.atan2(elevation, flat.Magnitude * 2 + LOCK_CLOSE) - LOCK_TOP, LOCK_STEEP)
		if steep > LOCK_LOOK then
			self.TargetPitch = steep
			desiredDistance += (LOCK_CLOSE - desiredDistance) * math.min((steep - LOCK_LOOK) / (LOCK_STEEP - LOCK_LOOK) * 2, 1)
		end
		local out = flat.Magnitude * 2
		local low = math.clamp(math.atan2(elevation, out) - LOCK_FAR_TOP, DEFAULT_PITCH, LOCK_LOOK)
		self.TargetPitch += math.min(low - self.TargetPitch, 0) * math.clamp((out - LOCK_RANGE) / LOCK_FAR, 0, 1)
		omega = CORRECTION_SPEED * TRAUMA_DRAG[self.HeadTier]
		if humanoid then
			humanoid.AutoRotate = false
		end
		self.GuardFoe = target.Id -- let go of the lock with the guard up and it stays on him
		-- StrikeGeometry: face the target freely in neutral, at the shared rate while winding up or
		-- recovering, and not at all once a swing commits (the server sweeps the committed yaw).
		-- A strike sent at another foe keeps the body on that foe until it is over (Strike.heldAim).
		local snapshot = own.Snapshot
		local look = Vector3.new(point.X - root.Position.X, 0, point.Z - root.Position.Z)
		local held = Strike.heldAim(self.StrikeAim, if snapshot then snapshot.State else nil, os.clock() - self.StrikeAimAt)
		self.StrikeAim = held
		local desired, current = held or Strike.yaw(look.X, look.Z), Strike.yaw(root.CFrame.LookVector.X, root.CFrame.LookVector.Z)
		if desired and current and flat.Magnitude > 0.1 then
			local step = if snapshot then Strike.turnStep(snapshot.State, snapshot.StateElapsed, snapshot.StateDuration, dt) else math.huge
			local yaw = Strike.turn(current, desired, math.min(step, FACE_RATE * dt))
			if yaw ~= current then
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
			end
		end
	elseif humanoid then
		-- Unlocked, walking turns the body only in neutral; a committed swing keeps its facing.
		local snapshot = own.Snapshot
		humanoid.AutoRotate = snapshot == nil or Strike.turnStep(snapshot.State, 0, 0, 1) == math.huge
		-- With Flow on, a raised guard turns to face a foe, at the guard's own rate.
		local facing: number? = nil
		if snapshot and (snapshot.State == "Blocking" or snapshot.State == "Blockstun" or snapshot.State == "Deflecting") and own.Model:GetAttribute("AsuraFlow") == true then
			local foes, move = {}, humanoid.MoveDirection
			for _, entity in self.State.Entities do
				if entity.Root and entity ~= own and self.State:IsHostile(entity) and self.State:IsAlive(entity) then
					local offset = (entity.Root :: BasePart).Position - root.Position
					if math.abs(offset.Y) < GUARD_HEIGHT then table.insert(foes, { entity.Id, offset.X, offset.Z }) end
				end
			end
			self.GuardFoe, facing = Strike.guardFoe(move.X, move.Z, foes, self.GuardFoe)
			local current = Strike.yaw(root.CFrame.LookVector.X, root.CFrame.LookVector.Z)
			if facing and current then
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, Strike.turn(current, facing, Strike.turnStep(snapshot.State, 0, 0, dt)), 0)
			end
		else
			self.GuardFoe = nil
		end
	end

	self.Yaw.Value = self.TargetYaw + wrap(self.Yaw.Value - self.TargetYaw)
	-- A spring trails a steady turn by 2 / omega seconds of it: circling him at a run that is 19 degrees, which brings him out
	-- from behind the player one way round and puts him behind the player's hat the other way. The view leads by as much.
	stepSpring(self.Circling, circling, LEAD_PACE, dt)
	stepSpring(self.Yaw, self.TargetYaw + math.clamp(self.Circling.Value * 2 / CORRECTION_SPEED, -LOCK_LEAD, LOCK_LEAD), omega, dt)
	stepSpring(self.Pitch, self.TargetPitch, omega, dt)
	stepSpring(self.Distance, desiredDistance, 8, dt)
	stepSpring(self.Level, if target then 1 else 0, 8, dt)
	local bodies = hostileBodies(self, own)
	stepSpring(self.Room, math.max(bigDistance(bodies, root.Position) - desiredDistance, 0), 8, dt)
	stepSpring(self.ShoulderSpring, self.Shoulder, 10, dt)
	stepSpring(self.FovPunch, 0, 14, dt)

	stepShake(self, dt)
	self.Roll *= math.exp(-dt * 8)

	local wobble = TRAUMA_WOBBLE[self.HeadTier]
	local swayRoll = self.Sway * math.sin(self.Clock * 0.6) + wobble * math.sin(self.Clock * 2.3)
	local swayPitch = self.Sway * 0.5 * math.sin(self.Clock * 0.45 + 1.3) + wobble * math.cos(self.Clock * 1.7)
	-- Occlusion: snap in immediately, ease back out. CameraProbe only collides with WorldGeometry;
	-- before the server registers the groups, fall back to excluding every fighter model. Walk-in roofs
	-- are excluded either way.
	local params = self.Params
	probeFilter(self, params)
	-- Crane (post-F26 step 6): probe the un-craned boom; the more a wall squeezes it, the more the lens
	-- swings up and looks down over the player (Studio: the sealed fog gate held it 4.5 studs off the head).
	local shoulder = (BASE_OFFSET.X + (DUEL_SIDE - BASE_OFFSET.X) * self.Duel.Value) * self.ShoulderSpring.Value
	local heading = self.Yaw.Value + self.SideYaw.Value
	local function stand(pitch: number): number
		local level = math.min(pitch, LOCK_STAND) + math.max(pitch - LOCK_LOOK, 0)
		return pitch + (level - pitch) * self.Level.Value
	end
	local plain = CFrame.fromEulerAnglesYXZ(stand(self.Pitch.Value), heading, 0)
	local plainOrigin = plain:VectorToWorldSpace(Vector3.new(shoulder * 0.35, 0, 0))
	local plainBoom = plain:VectorToWorldSpace(Vector3.new(shoulder, 0, self.Distance.Value)) - plainOrigin
	local plainHit = Workspace:Spherecast(pivot + plainOrigin, PROBE_RADIUS, plainBoom, params)
	self.BoomRatio = if plainHit then plainHit.Distance / math.max(plainBoom.Magnitude, 1e-3) else 1
	stepSpring(self.Crane, Clearance.crane(self.BoomRatio), 6, dt)
	local craned = self.Pitch.Value - self.Crane.Value
	local reach = math.min(self.Distance.Value + self.Room.Value, self.Occluded) -- a wall behind the player already holds it in
	local clear: number? = nil
	local over, back = Clearance.over(bodies, root.Position, function(rise: number, away: number): Vector3
		if not clear then -- a big boss is near: how far the lens could step back before a wall
			local way = CFrame.fromEulerAnglesYXZ(stand(math.max(craned, PITCH_MIN)), heading, 0)
			local start = way:VectorToWorldSpace(Vector3.new(shoulder * 0.35, 0, 0))
			local behind = way:VectorToWorldSpace(Vector3.new(shoulder, 0, self.Distance.Value + self.Room.Value + Clearance.OverBacks[#Clearance.OverBacks])) - start
			local hit = Workspace:Spherecast(pivot + start, PROBE_RADIUS, behind, params)
			clear = if hit then math.max(hit.Distance - 0.15, 0.5) else math.huge
		end
		return pivot + CFrame.fromEulerAnglesYXZ(stand(math.max(craned - rise, PITCH_MIN)), heading, 0):VectorToWorldSpace(Vector3.new(shoulder, 0, math.min(reach + away, clear :: number)))
	end, self.Over.Value, self.OverBack.Value, dt)
	local stepped = self.OverBack.Value
	stepSpring(self.OverBack, back, if back > stepped then OVER_UP else OVER_DOWN, dt)
	self.Occluded += math.max(self.OverBack.Value - stepped, 0) -- at once: the slow way back out is for walls, and a wall still stops it below
	stepSpring(self.Over, over, if over > self.Over.Value then OVER_UP else OVER_DOWN, dt)
	local pitch = math.max(craned - self.Over.Value, PITCH_MIN)
	local rotation = CFrame.fromEulerAnglesYXZ(pitch + swayPitch, heading, self.Roll + swayRoll + self.MovementTilt.Value)
	local boom = CFrame.fromEulerAnglesYXZ(stand(pitch) + swayPitch, heading, self.Roll + swayRoll + self.MovementTilt.Value)
	local origin = pivot + boom:VectorToWorldSpace(Vector3.new(shoulder * 0.35, 0, 0))
	local desired = pivot + boom:VectorToWorldSpace(Vector3.new(shoulder, 0, self.Distance.Value + self.Room.Value + self.OverBack.Value))

	local offset = desired - origin
	local length = offset.Magnitude
	local allowed = length
	if length > 1e-3 then
		local hit = Workspace:Spherecast(origin, PROBE_RADIUS, offset, params)
		if hit then
			allowed = math.max(hit.Distance - 0.15, 0.5)
		end
	end
	if allowed < self.Occluded then
		self.Occluded = allowed
	else
		self.Occluded = math.min(allowed, self.Occluded + (allowed - self.Occluded) * math.min(1, dt * OCCLUSION_RECOVER) + dt)
	end
	local position = if length > 1e-3 then origin + offset.Unit * math.min(self.Occluded, length) else desired

	local turn = 0
	if target and target.Root then
		local a, b = rotation:VectorToObjectSpace(root.Position - position), rotation:VectorToObjectSpace((target.Root :: BasePart).Position - position)
		if a.Z < -1 and b.Z < -1 then
			turn = math.clamp(-(math.atan2(a.X, -a.Z) + math.atan2(b.X, -b.Z)) / 2, -CENTRE_MAX / CENTRE_SHARE, CENTRE_MAX / CENTRE_SHARE)
			turn *= CENTRE_SHARE * Effects.motion(1) * self.Duel.Value
		end
	end
	stepSpring(self.Centre, turn, 8, dt)
	rotation = CFrame.Angles(0, self.Centre.Value, 0) * rotation

	local shake = rotation:VectorToWorldSpace(Vector3.new(self.Shake.X, self.Shake.Y, 0))
	camera.CFrame = CFrame.new(position + shake) * rotation
	camera.Focus = CFrame.new(pivot)
	Clearance.step(bodies, position + shake, root.Position, dt)
	Clearance.own(own.Model, (position - pivot).Magnitude, position + shake, dt)
	Clearance.roofs(position + shake, pivot)
	local fov = math.clamp(self.Fov + self.MovementFov.Value + self.FovPunch.Value - self.FovClamp, Config.Camera.MinFOV - 20, Config.Camera.MaxFOV + 10)
	-- A shot that ends, runs out or is skipped glides home while the server still protects the player; it used to cut. Reduced
	-- motion cuts.
	local home = self.Return
	if home then
		home.Start = if home.Start < 0 then self.Clock - dt else home.Start
		local t = (self.Clock - home.Start) / SHOT_HOME
		if t >= 1 or Effects.motion(1) < 1 then
			self.Return = nil
		else
			t = t * t * (3 - 2 * t)
			camera.CFrame = home.From:Lerp(camera.CFrame, t)
			fov = home.Fov + (fov - home.Fov) * t
		end
	end
	camera.FieldOfView = fov
end

-- The view as the player's moves should read it: turned to the foe while locked on, wherever the lens stands, so forward goes at
-- him and sideways round him. Just after a lock ends, or a boss shot, it is the heading the lens is on its way home to, or the
-- feet would follow the picture round. Its tilt is the view's own (swimming, a slide jump). Everything that moves the player
-- by the camera reads this.
function Controller.Heading(self: CameraController): CFrame
	local view = Workspace.CurrentCamera.CFrame
	local own, target = self.State:Own(), self:LockedEntity()
	local root, look = own and own.Root, view.LookVector * Vector3.new(1, 0, 1)
	if not root or look.Magnitude < 1e-3 or self.BossShotState or self.DialogueFrame then return view end
	local up = if target and target.Root then (target.Root :: BasePart).Position - root.Position else Vector3.zero
	local to = up * Vector3.new(1, 0, 1)
	-- flying straight over the player he turns the line to him round in a frame: the way the lens is turned holds until it has come round
	local yaw: number? = if self.Aloft and (to.Magnitude < up.Y / 2 or math.abs(wrap(yawOf(to) - self.Yaw.Value)) > math.rad(10)) then self.Yaw.Value
		elseif to.Magnitude >= 1 then yawOf(to)
		elseif self.Return or math.abs(self.SideYaw.Value) + math.abs(self.Centre.Value) > 0.01 then self.Yaw.Value else nil
	if not yaw then return view end
	return CFrame.new(view.Position) * CFrame.Angles(0, wrap(yaw - yawOf(look)), 0) * view.Rotation
end

-- Roblox's own controls turn the keys, the stick and the thumb by the camera's heading once a frame, at RenderPriority.Input:
-- Steer shows them that Heading just before and Unsteer puts the view back just after, so nothing else ever sees it.
function Controller.Steer(self: CameraController)
	local camera, heading = Workspace.CurrentCamera, self:Heading()
	if heading ~= camera.CFrame then
		self.Steered, camera.CFrame = camera.CFrame, heading
	end
end

function Controller.Unsteer(self: CameraController)
	if self.Steered then
		Workspace.CurrentCamera.CFrame, self.Steered = self.Steered, nil
	end
end

function Controller.Destroy(self: CameraController)
	BossCinematics.restore(self.BossShotState)
	Clearance.clear()
	self.Enabled = false
	self:SetLock(nil)
	local own = self.State:Own()
	if own and own.Humanoid then
		own.Humanoid.AutoRotate = true
	end
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local player = Players.LocalPlayer
	if player.Character then
		camera.CameraSubject = player.Character:FindFirstChildOfClass("Humanoid")
	end
end

return Controller
