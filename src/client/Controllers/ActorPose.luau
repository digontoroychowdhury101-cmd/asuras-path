--!strict
-- The one writer of a fighter's joint Transform after the Animator (TIMING_CONTRACT §8; RunService.PreSimulation,
-- once per frame, after animations were evaluated). Three corrections, always in this order, on the clip's output:
--   1. Inertialization. A new occurrence switches clip at full weight at once and the difference from the pose last
--      shown decays by a critically damped spring, so a link keeps its follow-through and momentum with no cross-fade
--      and no neutral between clips (Orange Duck spring.h inertialize_transition/update @ 57b7250; offset form as in
--      JLPM22 Inertialization.cs @ 35fc8ee).
--   2. Presentation step. A swing's body travels toward its blade path without moving the root: gameplay position,
--      collision and hurtboxes stay with the root, one movement owner per actor (StrikeTrajectories).
--   3. Foot contact. FootStep's plant or swing is solved onto the legs with an analytic two-bone IK, and the pelvis
--      drops only as far as the planted feet need (ALS-Refactored foot lock and pelvis offset @ b754d6f; see FootStep).
-- Cosmetic and local: Transform does not replicate and nothing here reaches authority.
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Timing = require(Shared.Simulation.AnimationTiming)
local Foot = require(Shared.Simulation.FootStep)
local SfxCues = require(Shared.Shared.SfxCues)

local Pose = {}
Pose.__index = Pose
-- Called when a foot lands from a swing (Footsteps sets it): the model, its root, "Left" or "Right" and where the foot
-- came down. Releases, teleports and knockback re-seats are not landings.
Pose.OnPlant = nil :: ((model: Model, root: BasePart, side: string, at: Vector3) -> ())?
-- The effects twin of OnPlant (GroundFx dust), so a sound hook and a dust hook never displace each other.
Pose.OnPlantFx = nil :: ((model: Model, root: BasePart, side: string, at: Vector3) -> ())?

local JOINTS: { { Part: string, Joint: string } } = {
	{ Part = "LowerTorso", Joint = "Root" }, { Part = "UpperTorso", Joint = "Waist" }, { Part = "Head", Joint = "Neck" },
	{ Part = "LeftUpperArm", Joint = "LeftShoulder" }, { Part = "LeftLowerArm", Joint = "LeftElbow" }, { Part = "LeftHand", Joint = "LeftWrist" },
	{ Part = "RightUpperArm", Joint = "RightShoulder" }, { Part = "RightLowerArm", Joint = "RightElbow" }, { Part = "RightHand", Joint = "RightWrist" },
	{ Part = "LeftUpperLeg", Joint = "LeftHip" }, { Part = "LeftLowerLeg", Joint = "LeftKnee" }, { Part = "LeftFoot", Joint = "LeftAnkle" },
	{ Part = "RightUpperLeg", Joint = "RightHip" }, { Part = "RightLowerLeg", Joint = "RightKnee" }, { Part = "RightFoot", Joint = "RightAnkle" },
}

local JOLT_HALFLIFE = 0.09 -- a struck chest is turned furthest at 0.06 s and home by about 0.3
local HOME_SPEED = 6 -- studs/s: the quickest steps a lunge's way home is taken in
local SLOPE_REACH, SLOPE_MAX, SLOPE_RATE = 2, math.rad(38), 12 -- studs ahead and behind a slide feels the ground; radians; per second
local REEL_BRACE = 26 -- studs/s: turning a blow drops the hips as a landing at this speed does
local JOLT_MAX = math.rad(32) -- however many blows land together
local HALFLIFE = 0.045 -- seconds for a transition's pose offset to halve
local REST_ANGLE, REST_RATE = 1e-3, 1e-2 -- an offset below these has finished
local MAX_OFFSET_RATE = 25 -- radians/s of carried joint speed: a one-frame pop is not momentum
local MAX_PELVIS_DROP = 0.8 -- studs at scale 1
local LEG_MAX = 0.995 -- fraction of the full leg a solved leg may reach
local KNEE_MIN = 0.1 -- fraction of the shorter bone the hip-to-ankle span keeps, so the knee never folds through
local RAY_RANGE = 6
local STANCE_X, STANCE_Z = 0.55, 0.15 -- moving stance at scale 1: hip width, sword-side foot a little forward
local STRIDE_X = 0.3 -- a gait cycle's own foot line at scale 1: what a stride turned off the hips' line turns about
local STANCE_BLEND_SPEED = 4 -- studs/s at which the clip's foot placement has fully given way to the moving stance
local LIFT_FLOOR = 0.02 -- studs: a clip's foot higher than its rest by more than this is lifted on purpose
local UPPER_AT_SCALE_1 = 0.9207 -- a standard R15 upper leg, hip joint to knee joint
local LEAN_MAX = math.rad(9) -- the body's tilt into its travel at full speed, relative to its facing
local LEAN_SPEED = 16 -- studs/s of travel that reaches LEAN_MAX
local LEAN_RATE = 12 -- how quickly the lean follows, per second
-- A stride (SetStride): the hips turn toward the travel and the chest turns back, so a strafe or a diagonal runs on
-- legs that point where they go; what the hips cannot reach the footfalls themselves are turned by.
local HIPS_MAX = math.rad(62)
local HIPS_RATE = 10
local HIPS_SPEED = math.rad(600) -- per second at most, so a change of direction swings the hips round
local CHEST_BACK = 0.85 -- share of the hips' turn the chest takes back
local SLOW_RATE = 5 -- per second: how long a change of speed or direction keeps leaning the body
local PUSH_LEAN = math.rad(20) / 22 -- radians per stud/s the velocity has just changed by: into a start or a turn, back off a stop
local PUSH_MAX = math.rad(16)
local SEED_MAX = 3 -- studs at scale 1 a foot may be from its clip when a stride takes it over and still be eased across
local HIGH_FADE = 22 -- per second: a taken-over foot's height easing to its clip's
local HOLD_MAX = 1.1 -- studs at scale 1 a planted toe may trail its clip before it lets go
local TOUCH = 0.05 -- share of the cycle before its plant that a foot coming down already holds its spot, so it never skids in
local SWING_CLEAR = 0.16 -- studs at scale 1 a swinging sole clears the floor by in mid swing, whatever the clip is fading from
local HOLD_FADE = 16 -- per second: the plant's leftover offset fading while the foot swings
local LANDING_KICK = 30 -- studs/s: a full jump's landing drops the hips about 0.4 studs

-- A rig joint: a Motor6D, or the AnimationConstraint the avatar joint upgrade puts in its place
-- (StarterPlayer.AvatarJointUpgrade; Default means Enabled from its phase 2). Both take Transform the same way; a constraint's C0 and C1 are its
-- attachments' frames, so Part1 = Part0 * C0 * Transform * C1:Inverse() holds for either.
type RigJoint = Motor6D | AnimationConstraint
local function rigJoint(instance: Instance?): RigJoint?
	if instance and instance:IsA("Motor6D") then
		return instance
	end
	if instance and instance:IsA("AnimationConstraint") and instance.Attachment0 and instance.Attachment1 then
		return instance
	end
	return nil
end
local function frames(joint: RigJoint): (CFrame?, CFrame?)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	local constraint = joint :: AnimationConstraint
	local a0, a1 = constraint.Attachment0, constraint.Attachment1
	if not a0 or not a1 then
		return nil, nil -- a rig being torn down: keep the frames already measured
	end
	return a0.CFrame, a1.CFrame
end

-- The gait cycle whose clip moves the legs: its track, the share of the cycle a foot is planted (the left foot lands at
-- phase 0, the right at 0.5), how much longer or shorter than the clip's this ground speed makes the stride, and
-- whether it plays backward under a body backing away. Lean is the forward lean the clip itself carries, degrees;
-- Travel the velocity all of this was chosen for.
export type Stride = { Track: AnimationTrack, Duty: number, Reach: number, Back: boolean, Lean: number, Travel: Vector3,
	Right: { From: number, Duty: number }? } -- the right foot's own plant, in a limp; otherwise the left's, half a cycle on

type Joint = {
	Motor: RigJoint, C0: CFrame, C1: CFrame,
	Input: CFrame, -- the Animator's value this frame
	Written: CFrame, -- what this module last wrote (an Animator that did not run leaves it in place)
	Out: CFrame, -- this frame's result
	Shown: CFrame, ShownPrevious: CFrame, -- the last two results written
	-- pose offset: rotation vector and its rate, plus translation for the root
	X: Vector3, V: Vector3, PX: Vector3, PV: Vector3, Active: boolean,
}

export type ActorPose = typeof(setmetatable({} :: {
	Model: Model, Root: BasePart,
	Joints: { [string]: Joint }, Order: { Joint },
	Transitioned: boolean,
	Step: Vector3,
	Feet: boolean, Plant: any, Ray: RaycastParams,
	Drop: number, DropV: number, Weight: number, LeanX: number, LeanZ: number,
	Upper: number, Lower: number, AnkleHeight: number, RestAnkleY: number,
	LastDt: number, RootWas: Vector3?, Velocity: Vector3,
	Push: { By: Vector3, Hips: CFrame?, Share: number, Legs: { [Joint]: CFrame }? }?, -- a parry in which the blades meet has his body (ParryClash)
	StepWas: Vector3, -- the presented step a frame ago
	Reel: { At: number, Side: number }?, -- a blow of his was turned: since when (seconds), and the side its arm is thrown to (1 right, -1 left)
	Sliding: boolean, Tilt: number, -- on a slide the whole body lies along the ground: how far it is tilted, radians
	Kept: { [string]: { [Joint]: CFrame } }, Keeping: string?, Arm: { [Joint]: CFrame }?, -- arms remembered from a pose, and the one held out now
	Released: boolean, Idle: boolean,
	Jolt: Vector3, JoltV: Vector3, -- a blow turning the chest and head, over whatever the clip does with them
	Stock: boolean, Low: string?, -- Roblox's own run has the legs; the foot last heard landing
	Owner: boolean, -- the client's own character: physics moves its root after this write, so contact targets lead it
	ClipFeet: boolean, -- an action owns the stance: the clip's foot placement stays the neutral while moving
	Stats: { Transitions: number, Excess: number, Drift: number },
	Ground: { [string]: { At: Vector3, Y: number, Clock: number } },
	Stride: Stride?,
	Striding: boolean, -- last frame's feet came from the stride
	Hips: number, -- the pelvis's turn toward the travel, radians
	Slow: Vector3, -- the velocity a moment ago: what the body has not yet leaned away from
	Placed: boolean, -- last frame's feet were written here: where they stand is known
	WasBack: boolean, -- the last stride ran backward
	WasTurn: number, -- and the angle it ran at
	Holds: { [string]: any }, -- per foot in a stride: where its toe holds the ground, and the offset that keeps it there
}, Pose))

local function rotationVector(c: CFrame): Vector3
	local axis, angle = c:ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	return axis * angle
end

local function fromRotationVector(x: Vector3): CFrame
	local angle = x.Magnitude
	if angle < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(x / angle, angle)
end

local function decayVector(x: Vector3, v: Vector3, dt: number, halflife: number?): (Vector3, Vector3)
	local half = halflife or HALFLIFE
	local xx, vx = Timing.decay(x.X, v.X, half, dt)
	local xy, vy = Timing.decay(x.Y, v.Y, half, dt)
	local xz, vz = Timing.decay(x.Z, v.Z, half, dt)
	return Vector3.new(xx, xy, xz), Vector3.new(vx, vy, vz)
end

-- Every R15 joint this model has, or nil when it is not an R15 fighter (a creature, a partial rig).
local attached: { [Instance]: Joint } = setmetatable({}, { __mode = "v" }) :: any -- weak values: an entry goes with its pose
-- Another writer layered a value on one of these joints after Apply (the jump spin on the waist). Counting it as the
-- last write keeps a frame the Animator skips from reading that layer back as the clip's pose.
function Pose.noteWrite(motor: Instance, value: CFrame)
	local joint = attached[motor]
	if joint then
		joint.Written = value
	end
end

local bodies: { [Model]: ActorPose } = setmetatable({}, { __mode = "kv" }) :: any
-- A blow lands on this body: its chest and head turn the way the blow drives them and come back. `from` is where it came
-- from and `along` the way it travels (world); a cut across turns the chest round, a thrust or a punch tips it back.
function Pose.struck(model: Model, from: Vector3, along: Vector3, angle: number)
	local self = bodies[model]
	if not self or self.Released then
		return
	end
	local toward = Vector3.new(from.X - self.Root.Position.X, 0, from.Z - self.Root.Position.Z)
	if toward.Magnitude < 1e-3 or along.Magnitude < 1e-3 then
		return
	end
	local hips = self.Joints.Root.Motor.Parent :: BasePart -- the waist turns in the hips' space, and a stride or a swing has them turned
	local turn = hips.CFrame:VectorToObjectSpace((toward.Unit + Vector3.new(0, 0.8, 0)):Cross(along.Unit))
	if turn.Magnitude > 1e-3 then
		self.JoltV += turn.Unit * angle * 1.386 / JOLT_HALFLIFE * math.exp(1) -- the critically damped spring's own peak
	end
end

-- His blow is turned: the arm that struck is knocked wide and back and his chest is dragged open after it, whatever clip the
-- state plays. Over inside the 0.32 s he reels (CombatSettings.Stun.DeflectRecoil).
function Pose.reel(model: Model, side: string)
	local self = bodies[model]
	if self and not self.Released then
		local s, was = if side == "Left" then -1 else 1, self.Reel
		self.Reel = { At = if was and was.Side == s then math.min(was.At, 0.05) else 0, Side = s } -- turned by a second player: the arm stays out
	end
end

-- He turned a blow: his weight drops into his legs under it.
function Pose.brace(model: Model)
	local self = bodies[model]
	if self and self.Feet and not self.Released then self:Land(REEL_BRACE) end -- without planted feet he would sink through the floor
end

-- A parry in which the blades meet has his body: his hips are held as they were in the blow, by `share`, and give way by `by` (studs, his own space);
-- his feet answer with steps. His legs stay as they were on the first picture, by the same share, or his clip would walk them on under held hips.
-- Without `by` he has it back.
function Pose.push(model: Model, by: Vector3?, hips: CFrame?, share: number?, skid: boolean?)
	local self = bodies[model]
	if not self then return end
	if not by or self.Released then self.Push = nil; return end
	local legs = self.Push and self.Push.Legs
	if hips and not legs then
		legs = {}
		for _, side in { "Left", "Right" } do
			for _, name in { "Hip", "Knee", "Ankle" } do
				local joint = self.Joints[side .. name]
				legs[joint] = joint.Motor.Transform
			end
		end
	end
	self.Push = { By = by, Hips = hips, Share = share or 0, Legs = legs, Skid = skid }
end

-- How far into the reel's pose he is `t` seconds after his blow was turned: there in 0.05 s, held, and let go.
function Pose.reeling(t: number): number
	local up, down = math.clamp(t / 0.05, 0, 1), math.clamp((0.32 - t) / 0.17, 0, 1)
	return (1 - (1 - up) ^ 2) * down * down * (3 - 2 * down)
end

function Pose.attach(model: Model, root: BasePart, owner: boolean): ActorPose?
	local joints: { [string]: Joint } = {}
	local order: { Joint } = {}
	for _, spec in JOINTS do
		local part = model:FindFirstChild(spec.Part)
		local motor = rigJoint(part and part:FindFirstChild(spec.Joint))
		if not motor then
			return nil
		end
		local identity = CFrame.identity
		local c0, c1 = frames(motor)
		if not c0 or not c1 then
			return nil
		end
		local joint: Joint = { Motor = motor, C0 = c0, C1 = c1, Input = identity, Written = identity, Out = identity, Shown = identity, ShownPrevious = identity,
			X = Vector3.zero, V = Vector3.zero, PX = Vector3.zero, PV = Vector3.zero, Active = false }
		joints[spec.Joint] = joint
		attached[motor] = joint
		table.insert(order, joint)
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { model }
	ray.IgnoreWater = true
	local self = setmetatable({ Model = model, Root = root, Joints = joints, Order = order, Transitioned = false, Step = Vector3.zero, Kept = {}, Keeping = nil, Arm = nil, Reel = nil, StepWas = Vector3.zero,
		Feet = false, Plant = Foot.new(), Ray = ray, Drop = 0, DropV = 0, Weight = 0, LeanX = 0, LeanZ = 0, Upper = 0, Lower = 0, AnkleHeight = 0, RestAnkleY = 0,
		LastDt = 1 / 60, RootWas = nil, Velocity = Vector3.zero, Released = false, Idle = false, Sliding = false, Tilt = 0, Jolt = Vector3.zero, JoltV = Vector3.zero, Stock = false, Low = nil, Owner = owner, ClipFeet = false,
		Stats = { Transitions = 0, Excess = 0, Drift = 0 }, Ground = {}, Stride = nil, Striding = false, Placed = false, WasBack = false, WasTurn = 0, Hips = 0, Slow = Vector3.zero,
		Holds = { Left = { Planted = false, Spent = false, At = Vector3.zero, Off = Vector3.zero, Rise = 0, Floor = 0, High = 0, Clear = 0 }, Right = { Planted = false, Spent = false, At = Vector3.zero, Off = Vector3.zero, Rise = 0, Floor = 0, High = 0, Clear = 0 } } }, Pose)
	self:Measure()
	bodies[model] = self
	return self
end

-- Bone lengths, ankle height and the rest ankle height from the rig's own joints: they all scale with the model.
function Pose.Measure(self: ActorPose)
	local j = self.Joints
	for _, joint in self.Order do
		local c0, c1 = frames(joint.Motor)
		if c0 and c1 then
			joint.C0, joint.C1 = c0, c1
		end
	end
	self.Upper = (j.LeftKnee.C0.Position - j.LeftHip.C1.Position).Magnitude
	self.Lower = (j.LeftAnkle.C0.Position - j.LeftKnee.C1.Position).Magnitude
	local foot = j.LeftAnkle.Motor.Parent
	self.AnkleHeight = j.LeftAnkle.C1.Y + (if foot and foot:IsA("BasePart") then foot.Size.Y * 0.5 else 0)
	local pelvis = j.Root.C0 * j.Root.C1:Inverse()
	local upper = pelvis * j.LeftHip.C0 * j.LeftHip.C1:Inverse()
	local lower = upper * j.LeftKnee.C0 * j.LeftKnee.C1:Inverse()
	self.RestAnkleY = (lower * j.LeftAnkle.C0).Y
end

-- The next Apply starts a pose transition (a new occurrence, a seat, or anything else that jumps the clip).
function Pose.Transition(self: ActorPose)
	self.Transitioned = true
end

-- Root-space offset of the body from the root this frame (a swing's presentation step).
function Pose.SetStep(self: ActorPose, step: Vector3)
	self.Step = step
end

-- The real body was moved under the drawn one (a kept step): that is no travel for the feet or the lean to answer.
function Pose.Carry(self: ActorPose, by: Vector3)
	if self.RootWas then
		self.RootWas += by
	end
	local root = self.Joints.Root
	local back = CFrame.new(-self.Root.CFrame:VectorToObjectSpace(by))
	root.Shown, root.ShownPrevious = back * root.Shown, back * root.ShownPrevious
end

-- While `name` is given, the clip on show is that pose and both its arms are remembered under it.
function Pose.KeepArms(self: ActorPose, name: string?)
	self.Keeping = name
end

-- One arm stays as it was in the pose `name` whatever clip plays, carried by the chest; nil lets it go. False if that pose was never seen.
function Pose.HoldArm(self: ActorPose, name: string?, side: string?): boolean
	local arm = if name and side then self.Kept[name .. side] else nil
	if arm ~= self.Arm then
		self.Arm = arm
		self:Transition()
	end
	return arm ~= nil
end

-- Feet follow contact states when true; follow the clip (dodge, airborne, teleport, KO) when false.
function Pose.SetFeet(self: ActorPose, enabled: boolean)
	self.Feet = enabled
end

-- Roblox's own run moves the legs (a player with no gait clips): nothing is written to them, but their steps are still heard.
function Pose.SetStock(self: ActorPose, stock: boolean)
	self.Stock = stock
end

-- A slide's legs reach far ahead: on stairs they lie along them, or they would go through the next steps.
function Pose.SetSliding(self: ActorPose, sliding: boolean)
	self.Sliding = sliding
end

-- Whether the current action's clip decides where the feet stand even while the body moves (a swing's authored step).
function Pose.SetClipFeet(self: ActorPose, clip: boolean)
	self.ClipFeet = clip
end

-- The gait cycle that moves the legs this frame, nil for footwork that steps for itself (FootStep).
function Pose.SetStride(self: ActorPose, stride: Stride?)
	self.Stride = stride
end

-- A landing drives the hips down and lets them rise again, whatever the legs are doing. `fall` is the speed it hit at.
function Pose.Land(self: ActorPose, fall: number)
	self.Placed = false
	self.Weight = 1 -- the ground has the feet at once, or the sinking hips would push them through it
	self.DropV = math.max(self.DropV, math.clamp(fall / 53, 0, 1.4) * LANDING_KICK * self.Upper / UPPER_AT_SCALE_1)
end

-- Stops every write once any offset has finished: a released body belongs to whatever comes next (dissolve, ragdoll).
function Pose.Release(self: ActorPose, released: boolean)
	self.Released = released
	if released then
		self.Feet, self.Step = false, Vector3.zero
		self.Arm, self.Keeping = nil, nil -- a dying man lets go of the pose his hand was held in
	end
end

local function startTransition(self: ActorPose)
	self.Stats.Transitions += 1
	local span = math.max(self.LastDt, 1 / 240)
	-- The lean, the hips' turn and the step are written on top of the offset, so they must not be counted in it too.
	local root, waist = self.Joints.Root, self.Joints.Waist
	local bare = (CFrame.Angles(self.LeanX, 0, self.LeanZ) * CFrame.Angles(0, self.Hips, 0)):Inverse()
	root.Shown, root.ShownPrevious = bare * root.Shown, bare * root.ShownPrevious
	local chest = CFrame.Angles(0, self.Hips * CHEST_BACK, 0)
	waist.Shown, waist.ShownPrevious = chest * waist.Shown, chest * waist.ShownPrevious
	for _, joint in self.Order do
		-- The pose last shown against this frame's new clip pose. Its speed comes from the last two frames shown; the new
		-- clip's own speed is in its pose from here on.
		joint.X = rotationVector((joint.Shown * joint.Input:Inverse()).Rotation)
		local rate = rotationVector((joint.Shown * joint.ShownPrevious:Inverse()).Rotation) / span
		joint.V = if rate.Magnitude > MAX_OFFSET_RATE then rate.Unit * MAX_OFFSET_RATE else rate
		joint.PX = joint.Shown.Position - joint.Input.Position
		joint.PV = (joint.Shown.Position - joint.ShownPrevious.Position) / span
		joint.Active = true
	end
	root.PX -= self.Step
end

local function groundBelow(self: ActorPose, key: string, x: number, y: number, z: number, now: number): number?
	-- One cast per foot per a few frames: a planted foot's ground does not change, a moving one's is re-read.
	local cached = self.Ground[key]
	local at = Vector3.new(x, y, z)
	if cached and now - cached.Clock < 0.05 and (cached.At - at).Magnitude < 0.5 then
		return cached.Y
	end
	local hit = Workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -RAY_RANGE - 2, 0), self.Ray)
	if not hit then
		return nil
	end
	self.Ground[key] = { At = at, Y = hit.Position.Y, Clock = now }
	return hit.Position.Y
end

-- Two-bone solve in root space: hip H, ankle target A. Writes the three leg joints. The knee stays on the side the
-- clip's own knee was on, so it can never flip, and the span is clamped so the leg neither locks out nor folds.
local function solveLeg(self: ActorPose, side: string, pelvis: CFrame, target: Vector3, footRotation: CFrame, blend: number)
	local j = self.Joints
	local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
	local hipAt = (pelvis * hip.C0).Position
	local upperPart = pelvis * hip.C0 * hip.Input * hip.C1:Inverse()
	local lowerPart = upperPart * knee.C0 * knee.Input * knee.C1:Inverse()
	local clipKnee = (upperPart * knee.C0).Position
	local clipAnkle = (lowerPart * ankle.C0).Position

	local toTarget = target - hipAt
	local span = toTarget.Magnitude
	local upper, lower = self.Upper, self.Lower
	local longest = (upper + lower) * LEG_MAX
	local shortest = math.max(math.abs(upper - lower), math.min(upper, lower) * KNEE_MIN)
	if span > longest then
		self.Stats.Excess = math.max(self.Stats.Excess, span - longest)
	end
	span = math.clamp(span, shortest, longest)
	local direction = if toTarget.Magnitude > 1e-4 then toTarget.Unit else Vector3.new(0, -1, 0)

	-- The knee's side: the clip's own bend, or forward along the foot when the clip's leg is straight.
	local clipLeg = clipAnkle - hipAt
	local pole = clipKnee - (hipAt + clipLeg * ((clipKnee - hipAt):Dot(clipLeg) / math.max(clipLeg:Dot(clipLeg), 1e-4)))
	local forward = footRotation.LookVector
	if pole.Magnitude < 0.05 or pole.Unit:Dot(forward) < -0.2 then
		pole = forward
	end
	pole -= direction * pole:Dot(direction)
	pole = if pole.Magnitude > 1e-3 then pole.Unit else forward

	local along = (upper * upper - lower * lower + span * span) / (2 * span)
	local out = math.sqrt(math.max(upper * upper - along * along, 0))
	local kneeAt = hipAt + direction * along + pole * out
	local ankleAt = hipAt + direction * span

	local function aim(partCF: CFrame, fromLocal: Vector3, to: Vector3): CFrame
		-- Shortest rotation of the bone's current direction onto the wanted one; the bone keeps its twist.
		local current = partCF:VectorToWorldSpace(fromLocal).Unit
		local wanted = to.Unit
		local axis = current:Cross(wanted)
		local sine = axis.Magnitude
		local angle = math.atan2(sine, current:Dot(wanted))
		local turn = if sine > 1e-5 then CFrame.fromAxisAngle(axis / sine, angle) else CFrame.identity
		return turn * partCF.Rotation
	end
	local upperLocal = knee.C0.Position - hip.C1.Position
	local lowerLocal = ankle.C0.Position - knee.C1.Position
	local upperRotation = aim(upperPart, upperLocal, kneeAt - hipAt)
	local upperSolved = CFrame.new(hipAt) * upperRotation * CFrame.new(-hip.C1.Position)
	local kneeWorld = (upperSolved * knee.C0).Position
	local lowerRotation = aim(lowerPart, lowerLocal, ankleAt - kneeWorld)
	local lowerSolved = CFrame.new(kneeWorld) * lowerRotation * CFrame.new(-knee.C1.Position)
	local ankleWorld = (lowerSolved * ankle.C0).Position
	local footSolved = CFrame.new(ankleWorld) * footRotation * CFrame.new(-ankle.C1.Position)

	-- Part1 = Part0 * C0 * Transform * C1:Inverse(), so Transform = (Part0 * C0):Inverse() * Part1 * C1.
	local function transform(parent: CFrame, joint: Joint, part: CFrame): CFrame
		local solved = ((parent * joint.C0):Inverse() * part * joint.C1).Rotation
		return if blend >= 0.999 then solved else joint.Input.Rotation:Lerp(solved, blend)
	end
	hip.Out = transform(pelvis, hip, upperSolved)
	knee.Out = transform(upperSolved, knee, lowerSolved)
	ankle.Out = transform(lowerSolved, ankle, footSolved)
end

local function plantedAt(self: ActorPose, side: string, at: Vector3)
	for _, hook in { Pose.OnPlant or false, Pose.OnPlantFx or false } do -- the step's sound, then its dust, on the same landings
		if hook then
			pcall(hook :: any, self.Model, self.Root, side, at) -- a hook must never stop the pose writer: a failure here costs one footstep
		end
	end
end

-- The stock run's footfalls: a foot lands as it becomes the lower of the two.
local function heardStock(self: ActorPose, rootCF: CFrame)
	local j = self.Joints
	local pelvis = rootCF * j.Root.C0 * j.Root.Out * j.Root.C1:Inverse()
	local function ankle(side: string): Vector3
		local hip, knee = j[side .. "Hip"], j[side .. "Knee"]
		return (pelvis * hip.C0 * hip.Out * hip.C1:Inverse() * knee.C0 * knee.Out * knee.C1:Inverse() * j[side .. "Ankle"].C0).Position
	end
	local left, right = ankle("Left"), ankle("Right")
	if math.abs(left.Y - right.Y) > 0.15 then
		local low = if left.Y < right.Y then "Left" else "Right"
		if self.Low and self.Low ~= low then
			plantedAt(self, low, if low == "Left" then left else right)
		end
		self.Low = low
	end
end

-- The body tilts toward its travel relative to its facing: forward, back and sideways read differently above the same legs.
local function leanTo(self: ActorPose, rootCF: CFrame, dt: number, share: number)
	local travel = if share > 0 then rootCF:VectorToObjectSpace(self.Velocity) else Vector3.zero
	local follow, amount = math.clamp(dt * LEAN_RATE, 0, 1), LEAN_MAX * share / LEAN_SPEED
	self.LeanX += (math.clamp(travel.Z * amount, -LEAN_MAX, LEAN_MAX) - self.LeanX) * follow
	self.LeanZ += (math.clamp(-travel.X * amount, -LEAN_MAX, LEAN_MAX) - self.LeanZ) * follow
	self.Joints.Root.Out = CFrame.Angles(self.LeanX, 0, self.LeanZ) * self.Joints.Root.Out
end

-- One frame. `now` is os.clock(). Everything is written once, after the Animator evaluated, before physics.
function Pose.Apply(self: ActorPose, dt: number, now: number)
	dt = math.max(dt, 1 / 240)
	local active = false
	for _, joint in self.Order do
		local value = joint.Motor.Transform
		-- An Animator with nothing to evaluate leaves the last write in place: that is not this frame's pose.
		if value ~= joint.Written then
			joint.Input = value
		end
		if self.Arm and self.Arm[joint] then
			joint.Input = self.Arm[joint]
		end
		local held = self.Push and self.Push.Legs and self.Push.Legs[joint]
		if held then joint.Input = joint.Input:Lerp(held, self.Push.Share) end
		joint.Out = joint.Input
		active = active or joint.Active
	end
	if self.Keeping then
		for _, side in { "Left", "Right" } do
			local arm = self.Kept[self.Keeping .. side] or {}
			for _, name in { "Shoulder", "Elbow", "Wrist" } do
				local joint = self.Joints[side .. name]
				arm[joint] = joint.Input
			end
			self.Kept[self.Keeping .. side] = arm
		end
	end
	if self.Transitioned then
		self.Transitioned = false
		if not self.Released then
			startTransition(self)
			active = true
		end
	end
	if self.Released and not active and self.Weight <= 0 and self.Jolt == Vector3.zero and self.JoltV == Vector3.zero and self.Tilt == 0 then
		self.Idle = true -- nothing of ours is left on this body
		self.LastDt = dt
		return
	end
	self.Idle = false
	local rootJoint = self.Joints.Root
	for _, joint in self.Order do
		if joint.Active then
			joint.X, joint.V = decayVector(joint.X, joint.V, dt)
			if joint == rootJoint then
				joint.PX, joint.PV = decayVector(joint.PX, joint.PV, dt)
			end
			if joint.X.Magnitude < REST_ANGLE and joint.V.Magnitude < REST_RATE and joint.PX.Magnitude < REST_ANGLE then
				joint.Active, joint.X, joint.V, joint.PX, joint.PV = false, Vector3.zero, Vector3.zero, Vector3.zero, Vector3.zero
			else
				joint.Out = fromRotationVector(joint.X) * joint.Out
				if joint == rootJoint then
					joint.Out = CFrame.new(joint.PX) * joint.Out
				end
			end
		end
	end
	local push = self.Push
	if push and push.Hips then rootJoint.Out = rootJoint.Out:Lerp(push.Hips, push.Share) end
	local step = if push then self.Step + push.By else self.Step
	if step.Magnitude > 1e-3 then
		rootJoint.Out = CFrame.new(step) * rootJoint.Out
	end

	local kneeC0 = frames(self.Joints.LeftKnee.Motor)
	if kneeC0 and kneeC0 ~= self.Joints.LeftKnee.C0 then
		self:Measure() -- the rig was scaled
	end
	local rootCF = self.Root.CFrame
	local was = self.RootWas
	self.RootWas = rootCF.Position
	if was and (rootCF.Position - was).Magnitude < Foot.TELEPORT then
		self.Velocity = self.Velocity:Lerp((rootCF.Position - was) / dt, math.clamp(dt * 14, 0, 1))
	end
	local wantFeet = self.Feet and not self.Released
	if wantFeet or self.Weight > 0 then
		self.Weight = math.clamp(self.Weight + (if wantFeet then dt else -dt) / 0.08, 0, 1)
	end
	if self.Weight > 0 then
		self:ApplyFeet(rootCF, dt, now, not wantFeet)
	else
		self.Placed, self.Striding, self.Hips = false, false, 0
		leanTo(self, rootCF, dt, if self.Stock then 1 else 0)
	end
	if self.Stock then
		heardStock(self, rootCF)
	else
		self.Low = nil
	end
	local jolt: Vector3? = nil
	if self.Jolt ~= Vector3.zero or self.JoltV ~= Vector3.zero then
		self.Jolt, self.JoltV = decayVector(self.Jolt, self.JoltV, dt, JOLT_HALFLIFE)
		if self.Jolt.Magnitude < REST_ANGLE and self.JoltV.Magnitude < REST_RATE then
			self.Jolt, self.JoltV = Vector3.zero, Vector3.zero
		elseif self.Jolt.Magnitude > JOLT_MAX then
			self.Jolt, self.JoltV = self.Jolt.Unit * JOLT_MAX, Vector3.zero
		end
		jolt = self.Jolt
	end
	local slope = 0
	if self.Sliding and not self.Released then
		local at, look = rootCF.Position, rootCF.LookVector
		local ahead = groundBelow(self, "Ahead", at.X + look.X * SLOPE_REACH, at.Y, at.Z + look.Z * SLOPE_REACH, now)
		local behind = groundBelow(self, "Behind", at.X - look.X * SLOPE_REACH, at.Y, at.Z - look.Z * SLOPE_REACH, now)
		if ahead and behind then slope = math.clamp(math.atan2(ahead - behind, SLOPE_REACH * 2), 0, SLOPE_MAX) end -- uphill only: down a stair the level pose clears the edges best
	end
	self.Tilt += (slope - self.Tilt) * math.clamp(dt * SLOPE_RATE, 0, 1)
	if math.abs(self.Tilt) < 1e-3 then self.Tilt = 0 end
	local reel, thrown = self.Reel, 0
	if reel then
		reel.At += dt
		thrown = Pose.reeling(reel.At)
		if self.Released or reel.At >= 0.32 then self.Reel, thrown = nil, 0 end
	end
	for _, joint in self.Order do
		local drawn = joint.Out
		if self.Tilt ~= 0 then -- kept out of Shown, as the jolt is
			if joint == rootJoint then
				drawn = CFrame.new(drawn.Position) * CFrame.Angles(self.Tilt, 0, 0) * drawn.Rotation -- about his hips, low as the slide has them
			elseif joint == self.Joints.Waist then
				drawn = CFrame.Angles(-self.Tilt * 0.5, 0, 0) * drawn -- his chest stays half upright over it
			end
		end
		if reel and thrown > 0 then -- kept out of Shown, as the jolt is
			local s, joints = reel.Side, self.Joints
			if joint == (if s > 0 then joints.RightShoulder else joints.LeftShoulder) then
				drawn = drawn:Lerp(CFrame.Angles(0, math.rad(-12) * s, 0) * CFrame.Angles(0, 0, math.rad(98) * s), thrown)
			elseif joint == (if s > 0 then joints.RightElbow else joints.LeftElbow) then
				drawn = drawn:Lerp(CFrame.Angles(math.rad(28), 0, 0), thrown)
			elseif joint == (if s > 0 then joints.LeftShoulder else joints.RightShoulder) then -- the other hand comes off its guard
				drawn = drawn:Lerp(CFrame.Angles(math.rad(20), 0, math.rad(-38) * s), thrown)
			elseif joint == (if s > 0 then joints.LeftElbow else joints.RightElbow) then
				drawn = drawn:Lerp(CFrame.Angles(math.rad(40), 0, 0), thrown)
			elseif joint == joints.Waist then
				drawn = CFrame.Angles(math.rad(13) * thrown, math.rad(-30) * s * thrown, 0) * drawn
			elseif joint == joints.Neck then
				drawn = CFrame.Angles(math.rad(-6) * thrown, math.rad(18) * s * thrown, 0) * drawn -- his eyes stay on the other
			end
		end
		if jolt and (joint == self.Joints.Waist or joint == self.Joints.Neck) then
			drawn = fromRotationVector(if joint == self.Joints.Neck then jolt * 0.5 else jolt) * drawn -- kept out of Shown: it is no part of the pose
		end
		if drawn ~= joint.Input or joint.Written ~= joint.Input or self.Arm and self.Arm[joint] then -- a held arm is not what the clip wrote
			joint.Motor.Transform = drawn
			joint.Written = drawn
		end
		joint.ShownPrevious, joint.Shown = joint.Shown, joint.Out
	end
	self.LastDt = dt
end

local function yawOf(c: CFrame): number
	local look = c.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function wrapped(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

-- Pelvis: down only as far as the feet need to stay reachable, never up, on a critically damped spring.
function Pose.Reach(self: ActorPose, pelvis: CFrame, leftTarget: Vector3, rightTarget: Vector3, dt: number): CFrame
	local j = self.Joints
	local rootOut = j.Root
	local scale = self.Upper / UPPER_AT_SCALE_1
	local longest = (self.Upper + self.Lower) * LEG_MAX
	local function need(hipAt: Vector3, at: Vector3): number
		local flat = (at.X - hipAt.X) ^ 2 + (at.Z - hipAt.Z) ^ 2
		if flat >= longest * longest then
			return 0
		end
		return math.max(0, hipAt.Y - (at.Y + math.sqrt(longest * longest - flat)))
	end
	local wanted = math.min(math.max(need((pelvis * j.LeftHip.C0).Position, leftTarget), need((pelvis * j.RightHip.C0).Position, rightTarget)) * self.Weight, MAX_PELVIS_DROP * scale)
	local x, v = Timing.decay(self.Drop - wanted, self.DropV, 0.05, dt)
	self.Drop, self.DropV = math.max(x + wanted, 0), v
	if self.Drop > 1e-3 then
		rootOut.Out = CFrame.new(0, -self.Drop, 0) * rootOut.Out
		pelvis = rootOut.C0 * rootOut.Out * rootOut.C1:Inverse()
	end
	return pelvis
end

-- The legs in a gait cycle. The clip swings them; this only turns the stride toward the travel, fits it to the ground
-- speed and pins each planted toe to the ground it landed on, so nothing slides whatever the speed or the turn.
-- Returns the two ankle targets, their frames in root space, and the pelvis they hang from; nil over open air.
local function stride(self: ActorPose, cycle: Stride, rootCF: CFrame, dt: number, now: number): (CFrame?, any)
	local j = self.Joints
	local rootOut = j.Root
	local scale = self.Upper / UPPER_AT_SCALE_1
	local travel = rootCF:VectorToObjectSpace(cycle.Travel)
	local speed = math.sqrt(travel.X * travel.X + travel.Z * travel.Z)
	-- The angle from the way the legs run (forward, or backward under a retreat) to the way the body goes, left positive.
	local side = if cycle.Back then -1 else 1
	local turn = if speed > 1 then math.atan2(-travel.X * side, -travel.Z * side) else 0
	local swivel = (math.clamp(turn, -HIPS_MAX, HIPS_MAX) - self.Hips) * math.clamp(dt * HIPS_RATE, 0, 1)
	self.Hips += math.clamp(swivel, -HIPS_SPEED * dt, HIPS_SPEED * dt)
	local hips = CFrame.Angles(0, self.Hips, 0)
	local rest = CFrame.Angles(0, turn - self.Hips, 0)
	-- Lean: into the start, the stop and the turn (what the velocity has changed by lately), plus the clip's own forward
	-- lean taken off the hips' line and laid along the travel. Backing away the body stays nearly upright.
	self.Slow = self.Slow:Lerp(self.Velocity, math.clamp(dt * SLOW_RATE, 0, 1))
	local push = rootCF:VectorToObjectSpace(self.Velocity - self.Slow) * PUSH_LEAN
	push = if push.Magnitude > PUSH_MAX then push.Unit * PUSH_MAX else push
	local along = if speed > 1 then Vector3.new(travel.X, 0, travel.Z) / speed else Vector3.zero
	local want = push + (along * (if cycle.Back then 0.25 else 1) - hips.LookVector) * math.rad(cycle.Lean)
	local follow = math.clamp(dt * LEAN_RATE, 0, 1)
	self.LeanX += (want.Z - self.LeanX) * follow
	self.LeanZ += (-want.X - self.LeanZ) * follow
	local waist = j.Waist
	waist.Out = CFrame.Angles(0, -self.Hips * CHEST_BACK, 0) * waist.Out
	local upright = rootOut.C0 * (hips * rootOut.Out) * rootOut.C1:Inverse()
	rootOut.Out = CFrame.Angles(self.LeanX, 0, self.LeanZ) * hips * rootOut.Out
	local pelvis = rootOut.C0 * rootOut.Out * rootOut.C1:Inverse()

	local length = cycle.Track.Length
	local phase = if length > 0 then (cycle.Track.TimePosition / length) % 1 else 0
	local expected = rootCF.Position.Y + self.RestAnkleY - self.AnkleHeight -- the floor the clip was drawn on
	-- Physics carries the client's own body on after this write: the feet are placed from where it will be drawn.
	local exact = self.Root.AssemblyLinearVelocity
	local drawn = if self.Owner then rootCF + Vector3.new(exact.X, 0, exact.Z) * dt else rootCF
	local found = false
	local feet = {}
	-- The feet are taken over from FootStep, or the travel has turned sharply under them: they ease across, never jump.
	local taken = self.Placed and (not self.Striding or self.WasBack ~= cycle.Back or math.abs((turn - self.WasTurn + math.pi) % (2 * math.pi) - math.pi) > 0.35)
	self.WasBack, self.WasTurn = cycle.Back, turn
	for name, half in { Left = 0, Right = 0.5 } do
		local own = if name == "Right" then cycle.Right else nil
		local lands, duty = if own then own.From else half, if own then own.Duty else cycle.Duty
		local hip, knee, ankle = j[name .. "Hip"], j[name .. "Knee"], j[name .. "Ankle"]
		local lower = upright * hip.C0 * hip.Input * hip.C1:Inverse() * knee.C0 * knee.Input * knee.C1:Inverse()
		local frame = lower * ankle.C0 * ankle.Input
		local middle = hips * Vector3.new((if name == "Left" then -1 else 1) * STRIDE_X * scale, 0, 0)
		local step = rest * Vector3.new(frame.X - middle.X, 0, frame.Z - middle.Z) * cycle.Reach
		local at = drawn:PointToWorldSpace(Vector3.new(middle.X + step.X, frame.Y, middle.Z + step.Z))
		local floor = groundBelow(self, name, at.X, at.Y, at.Z, now)
		found = found or floor ~= nil
		local toe = rootCF:VectorToWorldSpace(frame.Rotation * Vector3.new(0, -self.AnkleHeight, -0.5 * scale)) + at
		local hold = self.Holds[name]
		local along = (phase - lands) % 1
		if cycle.Back then
			along = (duty - along) % 1 -- played backward, a plant ends where it began
		end
		local down = along < duty or along > 1 - TOUCH
		hold.Spent = hold.Spent and down and self.Striding
		local planted = down and not hold.Spent
		local foot = self.Plant[name]
		local seeded = false
		if taken then
			local from = Vector3.new(foot.X - at.X, 0, foot.Z - at.Z)
			seeded = from.Magnitude < SEED_MAX * scale
			hold.Off = if seeded then from else Vector3.zero
			hold.Planted = false
		end
		if planted then
			if not hold.Planted or not self.Striding then
				hold.At = toe + hold.Off
			end
			local off = Vector3.new(hold.At.X - toe.X, 0, hold.At.Z - toe.Z)
			if off.Magnitude > HOLD_MAX * scale then
				-- a start or a shove has left it behind: it steps, never drags or stretches
				planted, hold.Spent = false, true
			end
			hold.Off = off
		else
			hold.Off *= math.exp(-HOLD_FADE * dt)
		end
		-- The ground under a planted foot stays where it landed while the body climbs or drops past it on a slope; a swinging
		-- foot follows the ground passing below it, closely by the time it lands.
		if floor and not (planted and hold.Planted) then
			local near = if planted then 1 elseif self.Striding then math.clamp(dt * (20 + 60 * math.clamp((along - 0.6) / 0.35, 0, 1)), 0, 1) else 1
			hold.Floor += (floor - hold.Floor) * near
		end
		hold.Rise = math.clamp(hold.Floor - expected, -2 * scale, 2 * scale)
		hold.Planted = planted
		-- The sole's lowest point as the clip has it: never under the floor, and clear of it while the foot swings, where a
		-- fade from a stance or a fall would push it through or drag it along.
		local tilt = frame.Rotation
		local sole = frame.Y + math.min((tilt * Vector3.new(0, -self.AnkleHeight, -0.5 * scale)).Y, (tilt * Vector3.new(0, -self.AnkleHeight, 0.5 * scale)).Y)
		local clear = 0
		if planted then
			hold.Clear = 0
		else
			hold.Clear = math.min(1, hold.Clear + dt * 30)
			local before = if hold.Spent then 1 else (1 - TOUCH - along) / 0.12 -- it comes down again over the swing's last part
			clear = SWING_CLEAR * scale * math.clamp(before, 0, hold.Clear)
		end
		at += Vector3.new(0, math.max(self.RestAnkleY - self.AnkleHeight + clear - sole, 0), 0)
		at += hold.Off + Vector3.new(0, hold.Rise, 0)
		hold.High = if seeded then foot.Y - at.Y else hold.High * math.exp(-HIGH_FADE * dt)
		at += Vector3.new(0, hold.High, 0)
		-- The contact state goes on describing these feet: the step sound and dust read it, and FootStep takes over from it.
		foot.Swinging = not planted
		foot.X, foot.Y, foot.Z, foot.ToX, foot.ToZ, foot.Lock = at.X, at.Y, at.Z, at.X, at.Z, 1
		foot.Yaw = yawOf(rootCF)
		if name == "Left" then
			-- FootStep must not read the ground covered in the stride as a teleport when it takes the feet back.
			self.Plant.LastLeftX, self.Plant.LastLeftZ, self.Plant.Seeded = at.X, at.Z, true
		end
		feet[name] = { At = drawn:PointToObjectSpace(at), Frame = frame }
	end
	return if found then pelvis else nil, feet
end

local function sounded(self: ActorPose, leftWas: boolean, rightWas: boolean)
	for side, was in { Left = leftWas, Right = rightWas } do
		local foot = self.Plant[side]
		if SfxCues.landed(was, foot) then
			plantedAt(self, side, Vector3.new(foot.X, foot.Y, foot.Z))
		end
	end
end

function Pose.ApplyFeet(self: ActorPose, rootCF: CFrame, dt: number, now: number, release: boolean)
	local j = self.Joints
	local cycle = if release then nil else self.Stride
	if cycle and cycle.Track.IsPlaying then
		local leftWas, rightWas = self.Plant.Left.Swinging, self.Plant.Right.Swinging
		local pelvis, feet = stride(self, cycle, rootCF, dt, now)
		if pelvis then
			if self.Striding then
				sounded(self, leftWas, rightWas)
			end
			self.Striding, self.Placed = true, true
			pelvis = self:Reach(pelvis, feet.Left.At, feet.Right.At, dt)
			solveLeg(self, "Left", pelvis, feet.Left.At, feet.Left.Frame.Rotation, self.Weight)
			solveLeg(self, "Right", pelvis, feet.Right.At, feet.Right.Frame.Rotation, self.Weight)
			return
		end
		self.Striding = false
		return
	end
	if self.Striding then
		-- FootStep takes over mid-stride: a foot in the air comes down from where it is, a planted one stays planted.
		self.Striding, self.Plant.Released = false, false
		for _, side in { "Left", "Right" } do
			local foot = self.Plant[side]
			if foot.Swinging or foot.Y > self.Holds[side].Floor + self.AnkleHeight + 0.05 then -- in the air, or up on its toe
				foot.Swinging = true
				foot.T, foot.Duration, foot.Lift = 0, 0.12, 0
				foot.FromX, foot.FromY, foot.FromZ, foot.FromYaw = foot.X, foot.Y, foot.Z, foot.Yaw
			end
			self.Holds[side].Planted = false
			self.Holds[side].Off = Vector3.zero
		end
	end
	self.Slow = self.Velocity
	if math.abs(self.Hips) > 1e-3 then
		if not release then
			self.Hips -= self.Hips * math.clamp(dt * HIPS_RATE, 0, 1)
		end
		local shown = if release then self.Hips * self.Weight else self.Hips -- a jump or a dodge takes the legs in 0.08 s
		j.Root.Out = CFrame.Angles(0, shown, 0) * j.Root.Out
		j.Waist.Out = CFrame.Angles(0, -shown * CHEST_BACK, 0) * j.Waist.Out
	end
	local rootOut = j.Root
	local scale = self.Upper / UPPER_AT_SCALE_1
	local speed = math.sqrt(self.Velocity.X ^ 2 + self.Velocity.Z ^ 2)
	-- An action's clip keeps the torso it authored.
	leanTo(self, rootCF, dt, if self.Stock then 1 elseif self.ClipFeet or release then 0 else self.Weight)
	local pelvis = rootOut.C0 * rootOut.Out * rootOut.C1:Inverse()
	-- Neutral: where the clip stands the foot while it owns the stance, a plain moving stance otherwise. A locomotion
	-- clip's swinging foot is not a neutral: the contact state replaces its stride, which is what lets the same feet
	-- run forward, back, sideways or turn.
	local clipShare = if self.ClipFeet then 1 else math.clamp(1 - speed / STANCE_BLEND_SPEED, 0, 1)
	local function neutral(side: string, sign: number): (Vector3, CFrame, number)
		local hip, knee, ankle = j[side .. "Hip"], j[side .. "Knee"], j[side .. "Ankle"]
		local upper = pelvis * hip.C0 * hip.Input * hip.C1:Inverse()
		local lower = upper * knee.C0 * knee.Input * knee.C1:Inverse()
		local ankleFrame = lower * ankle.C0 * ankle.Input
		local stance = Vector3.new(sign * STANCE_X * scale, ankleFrame.Y, -sign * STANCE_Z * scale)
		local at = stance:Lerp(ankleFrame.Position, clipShare)
		local clipLift = math.max(ankleFrame.Y - self.RestAnkleY, 0) * clipShare
		return at, ankleFrame, if clipLift > LIFT_FLOOR then clipLift else 0
	end
	local leftAt, leftClip, leftLift = neutral("Left", -1)
	local rightAt, rightClip, rightLift = neutral("Right", 1)
	local leftWorld, rightWorld = rootCF:PointToWorldSpace(leftAt), rootCF:PointToWorldSpace(rightAt)
	local leftFloor = groundBelow(self, "Left", leftWorld.X, leftWorld.Y, leftWorld.Z, now)
	local rightFloor = groundBelow(self, "Right", rightWorld.X, rightWorld.Y, rightWorld.Z, now)
	release = release or leftFloor == nil or rightFloor == nil
	local rootYaw = yawOf(rootCF)
	local plant = self.Plant
	local height = self.AnkleHeight
	-- A lunge coming home carries the drawn body back over a root that stands still: the feet step to that, or they are left
	-- out in front of him and then float after him together. The way out is the clip's own, a thrown leg.
	local home = Vector3.zero
	local step = if self.Push then self.Step + self.Push.By else self.Step
	if step.Magnitude < self.StepWas.Magnitude then
		home = rootCF:VectorToWorldSpace((step - self.StepWas) / dt)
		if home.Magnitude > HOME_SPEED then home = home.Unit * HOME_SPEED end
	end
	if self.Push and self.Push.Skid and step.Magnitude > self.StepWas.Magnitude then -- shoved: both soles are dragged over the ground with him, the front one less
		local drag = rootCF:VectorToWorldSpace((step - self.StepWas) * Vector3.new(1, 0, 1))
		local front = if leftAt.Z < rightAt.Z then "Left" else "Right"
		for _, side in { "Left", "Right" } do
			local foot, share = self.Plant[side], if side == front then 0.75 else 1
			if not foot.Swinging then foot.X += drag.X * share; foot.Z += drag.Z * share end
		end
	end
	self.StepWas = step
	local leftWas, rightWas = plant.Left.Swinging, plant.Right.Swinging
	Foot.update(plant, {
		LeftX = leftWorld.X, LeftZ = leftWorld.Z, LeftGround = (leftFloor or leftWorld.Y) + height,
		LeftYaw = rootYaw + wrapped(yawOf(rootCF * leftClip) - rootYaw) * clipShare,
		RightX = rightWorld.X, RightZ = rightWorld.Z, RightGround = (rightFloor or rightWorld.Y) + height,
		RightYaw = rootYaw + wrapped(yawOf(rootCF * rightClip) - rootYaw) * clipShare,
		VX = self.Velocity.X + home.X, VZ = self.Velocity.Z + home.Z, Homeward = home ~= Vector3.zero, Scale = scale, Release = release,
		Aloft = if self.ClipFeet then math.clamp((math.min(leftLift, rightLift) / scale - 0.15) / 0.2, 0, 1) else 0,
	}, dt)
	if not release then
		sounded(self, leftWas, rightWas)
	end
	-- A contact point is world space; physics moves an owned root after this write, so it leads by this frame's motion.
	local lead = if self.Owner then self.Velocity * dt else Vector3.zero
	local function target(foot: any, lift: number): Vector3
		return rootCF:PointToObjectSpace(Vector3.new(foot.X, foot.Y + lift, foot.Z) - lead)
	end
	local leftTarget, rightTarget = target(plant.Left, leftLift), target(plant.Right, rightLift)
	pelvis = self:Reach(pelvis, leftTarget, rightTarget, dt)
	local function solve(side: string, at: Vector3, foot: any, clipFrame: CFrame)
		local lock = foot.Lock * self.Weight
		if lock <= 0 then
			return
		end
		-- The contact holds the foot's world yaw; a clip that owns the stance keeps its own pitch and roll, a moving foot sits flat.
		local flat = CFrame.Angles(0, foot.Yaw - rootYaw, 0)
		local authored = flat * CFrame.Angles(0, yawOf(clipFrame), 0):Inverse() * clipFrame.Rotation
		solveLeg(self, side, pelvis, at, flat:Lerp(authored, clipShare), lock)
	end
	solve("Left", leftTarget, plant.Left, leftClip)
	solve("Right", rightTarget, plant.Right, rightClip)
	self.Placed = true
end

function Pose.Destroy(self: ActorPose)
	for _, joint in self.Order do
		if joint.Motor.Parent and joint.Written ~= joint.Input then
			joint.Motor.Transform = joint.Input
		end
	end
	table.clear(self.Ground)
end

-- The presented step alone, for a fighter with no full pose writer (past POSE_RANGE or the budget): the server's blade
-- includes the step, so the body has to show it whoever writes the joint. Writes the root joint only, the same way Apply
-- does. Handed back before a pose writer takes over, so there is still one writer.
local StepWriter = {}
StepWriter.__index = StepWriter

function Pose.stepWriter(model: Model): any
	local pelvis = model:FindFirstChild("LowerTorso")
	local motor = rigJoint(pelvis and pelvis:FindFirstChild("Root"))
	if not motor then
		return nil
	end
	return setmetatable({ Motor = motor, Input = CFrame.identity, Written = nil }, StepWriter)
end

function StepWriter.Apply(self: any, step: Vector3)
	local value = self.Motor.Transform
	if value ~= self.Written then
		self.Input = value
	end
	if step.Magnitude > 1e-3 then
		self.Written = CFrame.new(step) * self.Input
		self.Motor.Transform = self.Written
	elseif self.Written and self.Written ~= self.Input then
		self.Motor.Transform = self.Input
		self.Written = self.Input
	end
end

function StepWriter.Destroy(self: any)
	if self.Written and self.Written ~= self.Input and self.Motor.Parent then
		self.Motor.Transform = self.Input
	end
end

return Pose
