--!strict
-- Fighter animation playback for players and ordinary enemies (bosses keep BossAnimations, creatures
-- CreatureMotion). Every frame each fighter's replicated combat state (the AsuraState snapshot) picks
-- an AnimationCatalog slot: the weapon's ready stance or arms-only carry underneath, and on top its
-- attacks, guard, deflect, dodges, hit reactions, posture break and recovery. Cosmetic only: damage
-- and timing stay on the server and no animation marker reports contact.
-- This module is the one writer of its tracks' speed (TIMING_CONTRACT §8). An action is one occurrence, named by the
-- intent behind it where there is one, so the server's start of a press the owner already shows is adopted without a
-- restart. Attacks are phase-locked through AnimationTiming: the action's server timeline (state elapsed + snapshot
-- age, or the owner's press clock while it leads) maps to clip time by per-move phase data, and a bounded rate pulls
-- the clip toward it. Clips start without a fade: ActorPose inertializes the pose change, so the first frame already
-- moves from where the body was. Hitstop and cinematics reach a clip only through PlaybackScale; time lost to them is
-- repaid by the same correction.
-- Only authored slots play (a Custom id, or in Studio a review override set as the LocalPlayer
-- attribute AsuraAnimReview_<slot name>); stock stand-ins stay off, so a slot without an authored clip
-- looks exactly as before. Every client animates every fighter it sees from the server state: the owner's
-- tracks reach observers by Animator replication only after the owner has seen its own state and a
-- second hop, which cut remote windups short (Studio two-client test), so on other players' characters
-- the replicated copies of authored clips are stopped locally and this client's own tracks show instead.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Workspace = game:GetService("Workspace")
local Catalog = require(Shared.Shared.AnimationCatalog)
local Weapons = require(Shared.Simulation.WeaponSchema)
local Prediction = require(Shared.Simulation.LocalPrediction)
local World = require(Shared.Shared.WorldDefinitions)
local Bodies = require(Shared.Shared.BossBodies)
local Timing = require(Shared.Simulation.AnimationTiming)
local Trajectories = require(Shared.Shared.StrikeTrajectories)
local Settings = require(Shared.Shared.CombatSettings)
local Comfort = require(Shared.Shared.EffectsPreference)
local PlaybackScale = require(script.Parent.PlaybackScale)
local ActorPose = require(script.Parent.ActorPose)
local FallenArms = require(script.Parent.FallenArms)

local Animations = {}
Animations.__index = Animations

local FADE_IN, FADE_OUT = 0.06, 0.12 -- only for an actor without a pose writer (beyond POSE_RANGE)
local POSE_ACTORS, POSE_RANGE = 8, 70 -- the nearest fighters get transitions, planted feet and a strike step
local AIRBORNE = { [Enum.HumanoidStateType.Jumping] = true, [Enum.HumanoidStateType.Freefall] = true }
local MOVING_SPEED = 2 -- studs/s of horizontal root speed that swaps the ready stance for the carry
local ATTACK = { Startup = true, Active = true, Recovery = true }
local BROKEN = { GuardBroken = true, StaminaBroken = true, StanceBroken = true }
-- A foe's own clips for its tells (AnimationCatalog, the Monk).
local TELLS = { "LongHand", "RaisedElbow", "Listening", "Reach", "OpenBack", "OpenOver", "LightLead", "RunningLead", "WeaponArtLead",
	"Last", "HurtStance", "HurtWalk" }
-- Poses with no end of their own: neutral lets them go.
local POSES = { Guard = true, StanceBroken = true, AltarRest = true, Listening = true, Reach = true, Last = true }
local LEAD_GRACE = 0.5 -- seconds a step-in holds past its due start before the blow counts as dropped
local CLIP_FEET = { Guard = true, Listening = true, Reach = true } -- poses whose own foot placement is kept
local SILENT = { KO = true, DeathblowAttacker = true, DeathblowVictim = true, RestingAtShrine = true }
-- The authored clip a silent state plays, where one is published. Its keys own the whole body, feet included.
local SET_PIECE: { [string]: any } = { DeathblowAttacker = "Deathblow_Attacker", DeathblowVictim = "Deathblow_Victim", RestingAtShrine = "AltarRest" }
-- Clip second of each presented release beat (the Jian heavy's frame 18 at 60 fps). The clip carries no marker, so
-- the beat is read off the clip's own clock as it crosses this time.
local RELEASE: { [string]: number } = { Jian_Heavy = 0.3 }

-- Every authored id, so replicated copies on other players' characters can be recognised.
local AUTHORED: { [string]: boolean } = {}
for _, group in { { Catalog.Universal, Catalog.Player }, Catalog.Weapons, Catalog.Characters } :: { any } do
	for _, set in group do
		for _, entry in set do
			if entry.Custom then
				AUTHORED[entry.Custom] = true
			end
		end
	end
end

-- Move id -> (weapon slot key, built move with its tempo-scaled Timing). An alternate heavy or art (WeaponSchema Alternates,
-- thrown through CombatRules Stats.HeavyMove, ArtMove) also names the fighter's own clip for it, the suffix of its Animation
-- ("Unarmed.HangingPalm" -> HangingPalm); a fighter without that clip plays the weapon's Heavy or art.
local MOVES: { [string]: { Key: string, Own: string?, Move: any } } = {}
for _, spec in Weapons.Weapons :: { [string]: any } do
	for index, move in spec.Light do
		MOVES[move.Id] = { Key = "Light" .. math.min(index, 4), Move = move }
	end
	MOVES[spec.Heavy.Id] = { Key = "Heavy", Move = spec.Heavy }
	MOVES[spec.RunningAttack.Id] = { Key = "Running", Move = spec.RunningAttack }
	MOVES[spec.WeaponArt.Id] = { Key = "WeaponArt", Move = spec.WeaponArt }
	for id, move in spec.Moves do
		if not MOVES[id] and (move.Kind == "Heavy" or move.Kind == "WeaponArt") then
			MOVES[id] = { Key = move.Kind, Own = string.match(move.Animation or "", "%.(%w+)$"), Move = move }
		end
	end
end

-- One occurrence's release beat: its key, the clip time seen last frame (nil after a seat), and whether it has fired.
type ReleaseWatch = { Key: string?, At: number?, Fired: boolean }

type Actor = {
	Model: Model,
	Animator: Animator,
	Root: BasePart,
	Tracks: { [string]: AnimationTrack },
	Base: AnimationTrack?,
	Action: AnimationTrack?,
	ActionKey: string?,
	Attack: boolean,
	Finished: string?,
	Serial: number,
	AttackSerial: number,
	AttackMove: string?,
	AttackSeq: number?,
	AttackIntent: number?,
	LocalBegan: number?, -- owner's press clock of the shown action while it leads the server's (never pulled back)
	Timeline: number?, -- this frame's seconds into the action on the server's clock, nil when it has no sync
	Phases: Timing.Phases?,
	Duration: number?, -- a clip stretched evenly over its action (dodge): its phases once the clip's length is known
	Nominal: number?,
	BaseRate: number,
	Held: boolean, -- the action layer holds its last frame (a corpse)
	Dropped: any?, -- the weapon a fallen player let go of, on its way down; false once it lies (FallenArms)
	Pose: ActorPose.ActorPose?,
	Step: Vector3, -- this frame's presented step, whichever writer shows it
	Room: number?, -- the free ground in front of it during a swing, and which swing that was read for
	RoomOf: number?,
	Lacks: number?, -- what a bare hand's step in came to as its blow began, and which blow
	LacksOf: number?,
	Short: number?, -- how much of its authored step this swing is held back
	Out: number?, -- studs the clip had the body out last frame, and what the real body still has to walk up (kept step)
	Kept: number?,
	Stepper: any?,
	LastSeq: number?,
	LastState: string?,
	Weapon: string?,
	Definition: string?, -- AsuraDefinition: a production enemy's own clips replace its weapon's
	Set: string?, -- whose clips those are: AsuraClipSet when the body it wears has a set of its own, else its definition's
	Ground: Vector3, -- smoothed planar root speed measured from its replicated positions (gait playback)
	GroundPos: Vector3?,
	GroundAt: number?,
	Replicated: RBXScriptConnection?,
	Release: ReleaseWatch,
	Stance: string?, -- the last AsuraFoeStance other than Open: what a foe was doing when it was caught
	Over: boolean?, -- caught by its own missed blow or reach (it falls forward), not by a heavy (thrown back)
	Body: AnimationTrack?, -- a player's own body movement under the weapon's arms (Catalog.Player), and its key
	BodyKey: string?,
	BodyRate: number,
	Stride: ActorPose.Stride?, -- the gait cycle that moves the legs this frame
	Back: boolean?, -- the cycle runs backward: the body is backing away
	Brisk: number?, -- the fastest this body went in its last moment of movement: what a stop has to brake
	Climb: number?, -- last frame's vertical speed, to see a second jump
	Fell: number?, -- how fast it was falling a moment ago: how hard the landing is
	Gait: boolean?, -- the layer under the action is a foe's walk or run cycle
	SteppedAt: number?, -- when this was last updated
	AirAt: number?, -- when it left the ground
	Thrown: string?, -- the AsuraTelegraph whose blow has already begun
}

local function review(slot: Catalog.Slot): string?
	if RunService:IsStudio() then -- first, so a new take can be filmed over the published one
		local id = Players.LocalPlayer:GetAttribute("AsuraAnimReview_" .. slot.Name)
		if type(id) == "string" and id ~= "" then
			return id
		end
	end
	return slot.Custom
end

local function track(actor: Actor, slot: Catalog.Slot?): AnimationTrack?
	if not slot then
		return nil
	end
	local id = review(slot)
	if not id then
		return nil
	end
	local cached = actor.Tracks[id]
	if cached then
		return cached
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local ok, loaded = pcall(function()
		return actor.Animator:LoadAnimation(animation)
	end)
	animation:Destroy()
	if not ok then
		return nil
	end
	loaded.Priority = (Enum.AnimationPriority :: any)[slot.Priority]
	loaded.Looped = slot.Looped
	actor.Tracks[id] = loaded
	return loaded
end

-- The fighter's own authored clip for a key when its character set has one, else the shared slot.
local function pick(actor: Actor, key: string, shared: Catalog.Slot?): Catalog.Slot?
	local own = Catalog.character(actor.Set, key)
	return if own and review(own) then own else shared
end

local function weaponSlot(actor: Actor, weapon: string, key: Catalog.WeaponKey): Catalog.Slot?
	return pick(actor, key, Catalog.weapon(weapon, key))
end

local function universalSlot(actor: Actor, key: Catalog.UniversalKey): Catalog.Slot?
	return pick(actor, key, Catalog.universal(key))
end

-- The victim of a killing finish holds its clip's last frame into the KO fall (creator 15 Dec, "Kill outright"): the
-- clip is shorter than the 1.6 s execution, and releasing it showed the idle stance for about 0.5 s before the fall.
local function heldFinish(actor: Actor): boolean
	return actor.Held and actor.ActionKey ~= nil and string.sub(actor.ActionKey, 1, 16) == "Deathblow_Victim"
end
-- Where the monk, guard and warden Death clips are already on their knees (0.55 of 0.9 s, 0.6 of 1.0 s): a fall that
-- follows a held finish joins there, so nothing stands up between the kneel and the fall.
local KNEELING = 0.6
local KNEES = 0.42 -- and the player's own: his knees land at 0.72 of 1.7 s

local dodgeKey: (actor: Actor, dirX: number, dirZ: number) -> any

local function fadeOf(actor: Actor, fade: number): number
	return if actor.Pose then 0 else fade
end

local function stopAction(actor: Actor, fade: number?)
	if actor.Action and actor.Action.IsPlaying then
		actor.Action:Stop(fadeOf(actor, fade or FADE_OUT))
		if actor.Pose then
			actor.Pose:Transition()
		end
	end
	actor.Action, actor.ActionKey, actor.Attack, actor.LocalBegan, actor.Timeline, actor.Phases, actor.Duration, actor.Nominal, actor.Held =
		nil, nil, false, nil, nil, nil, nil, nil, false
end

local function setSpeed(playing: AnimationTrack, speed: number)
	if math.abs(playing.Speed - speed) > 0.005 then
		playing:AdjustSpeed(speed)
	end
end

-- Starts (or keeps) the action layer. `key` identifies one occurrence: a repeat of the same clip (a second heavy,
-- another hit) has a new key and restarts it, while the same occurrence only updates its timeline.
-- `elapsed` is the server's seconds into the action (nil: no sync); `began` the owner's press clock when it leads.
-- A swing first seen after it started keeps as much windup as the bounded rate allows (Timing.plan).
local function action(actor: Actor, key: string, slot: Catalog.Slot?, elapsed: number?, attack: boolean, phases: Timing.Phases?, duration: number?, began: number?)
	if actor.Finished == key then
		return -- this occurrence already played out; the server state just outlasted the clip
	end
	if actor.ActionKey == key then
		-- The same occurrence goes on playing. Once its prediction is confirmed `began` is nil, and drive() follows the
		-- server's timeline from here: the clip was never restarted, and the bounded correction closes the difference.
		actor.Timeline, actor.LocalBegan = elapsed, began
		return
	end
	local nextTrack = track(actor, slot)
	if actor.Action and actor.Action ~= nextTrack and actor.Action.IsPlaying then
		actor.Action:Stop(fadeOf(actor, FADE_IN))
	end
	actor.Action, actor.ActionKey, actor.Attack, actor.Finished = nextTrack, key, attack, nil
	actor.Timeline, actor.Phases, actor.Duration, actor.LocalBegan, actor.Nominal, actor.Held = elapsed, phases, duration, began, nil, false
	if nextTrack then
		local seat = 0
		if elapsed then
			seat = if phases then (Timing.plan(phases, elapsed)) else elapsed
		end
		nextTrack:Play(fadeOf(actor, FADE_IN), 1, 1)
		if seat > 0 then
			nextTrack.TimePosition = math.clamp(seat, 0, math.max(nextTrack.Length - 1 / 60, 0))
		end
		if actor.Pose then
			actor.Pose:Transition()
		end
	end
end

-- The raised blade (off until workspace.AsuraRaisedBlade): after a parry that worked, a player's blade stays where it
-- turned the blow until the cut begins, instead of going home and waiting there. An empty press goes home as before, so
-- a blade that is up never means a guard that is still open. Only a picture: no window, state or input is touched.
local RAISED = "Raised"
local RAISED_AT = 0.2 -- seconds into the Deflect clip: the blade is up from 0.13 to 0.22, then on its way home
local RAISED_FOR = 0.4 -- since the parry; the soonest cuts are under way by 0.31
local LOWERING = 0.5 -- with no cut, the clip's own way home at half speed

-- Whether this frame belongs to the raised blade; it then has the action layer.
local function raised(self: any, actor: Actor, entity: any, state: string, elapsed: number, own: boolean, walking: boolean): boolean
	local at = self.Parried[entity.Id]
	if not at or actor.Definition or Workspace:GetAttribute("AsuraRaisedBlade") ~= true then
		return false
	end
	local since = os.clock() - at
	local up = actor.ActionKey == RAISED
	local walks = if own and entity.Humanoid then entity.Humanoid.MoveDirection.Magnitude > 0.1 else walking
	-- It starts in the press that parried (a parry older than this press belongs to the one before) and may outlast it.
	if walks or not (if state == "Deflecting" then since <= elapsed else up and state == "Idle") then
		return false
	end
	if not up then
		local shown = if actor.Action and actor.ActionKey and string.sub(actor.ActionKey, 1, 7) == "Deflect" then actor.Action.TimePosition else RAISED_AT
		actor.Finished = nil
		action(actor, RAISED, universalSlot(actor, "Deflect"), math.min(shown, RAISED_AT), false)
		actor.Timeline = nil -- its own clock from here, not the press's
	end
	local clip = actor.Action
	if clip and clip.TimePosition >= RAISED_AT then
		actor.Held, actor.Nominal = since < RAISED_FOR, LOWERING
	end
	return true
end

-- Kept step (off until workspace.AsuraKeptStep): as a swing's drawn step goes home, the player's real body walks up under
-- it instead, so a cut gains the ground it showed. The server judges the blow at full stretch, before any of this.
local KEEP_RATE = 30 -- studs/s
local KEEPS = { Idle = true, Startup = true, Active = true, Recovery = true } -- a struck, broken or dead body gains nothing
local KEEP_GAP = 4 -- studs left between this body and a foe's, centre to centre at scale 1
local function clearAhead(self: any, actor: Actor, travel: Vector3): boolean
	local own = self.State:Own()
	local root = actor.Root
	if not own or not own.Humanoid or AIRBORNE[own.Humanoid:GetState()] or os.clock() < self.State.DashEnds then
		return false
	end
	local at, to = root.Position, root.Position + travel
	for _, entity in self.State.Entities do
		local foe = entity.Id ~= own.Id and entity.Root
		if foe then
			local gap = Vector3.new(foe.Position.X - at.X, 0, foe.Position.Z - at.Z)
			if gap:Dot(travel) > 0 and gap.Magnitude < KEEP_GAP * math.max(entity.Model:GetScale(), 1) and math.abs(foe.Position.Y - at.Y) < 8 then
				return false
			end
		end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { actor.Model }
	params.RespectCanCollide = true
	local ahead = travel.Unit
	if Workspace:Blockcast(root.CFrame, Vector3.new(2, 2, 1), ahead * (travel.Magnitude + 0.75), params) then
		return false
	end
	return Workspace:Raycast(to + ahead, Vector3.new(0, -6, 0), params) ~= nil -- never off a ledge
end

-- How far a swing's drawn step may carry this body: it stops an arm short of whoever stands in front, or the two bodies
-- would share one place at sword's reach (film 204, the jian's last cut). The blade still goes in; the server judges as before.
local OWN_ROOM, FOE_ROOM = 1.4, 1.6 -- studs per 1 of scale, centre to centre between them
-- The free ground in front of this body before that, FAR at most. Read afresh as a swing begins; a foe who slips aside or is
-- thrown back during it changes it at a walk, so the body never jumps.
local FAR, EASE = 6, 15 -- studs at scale 1, studs/s
local function room(self: any, actor: Actor, dt: number): number
	local look, at, scale = actor.Root.CFrame.LookVector, actor.Root.Position, actor.Model:GetScale()
	local free = FAR * scale
	local ground = at.Y - Bodies.RootHeight * scale
	for _, entity in self.State.Entities do
		local foe = entity.Model ~= actor.Model and entity.Root
		if foe and self.State:IsAlive(entity) then
			local gap = Vector3.new(foe.Position.X - at.X, 0, foe.Position.Z - at.Z)
			local ahead, size = gap:Dot(look), entity.Model:GetScale()
			local key = entity.Model:GetAttribute("AsuraBody") -- a boss with a sculpt of its own is measured from its front
			local sculpt = if type(key) == "string" then (Bodies.Shapes :: any)[key] else nil
			local keep = OWN_ROOM * scale + (if sculpt then Bodies.front(sculpt, size) else FOE_ROOM * size)
			if ahead > 0 and ahead - keep < free and (gap - look * ahead).Magnitude < keep * 0.6
				and math.abs(foe.Position.Y - Bodies.RootHeight * size - ground) < 5 then
				free = math.max(ahead - keep, 0)
			end
		end
	end
	if actor.Room and actor.RoomOf == actor.AttackSerial then
		free = actor.Room + math.clamp(free - actor.Room, -EASE * dt, EASE * dt)
	end
	actor.Room, actor.RoomOf = free, actor.AttackSerial
	return free
end

-- A bare hand reaches 3 studs and its blow lands from nearly 6: the lunge in its rules was never drawn, so the fist stopped
-- a stud short of the foe it hit. The player steps in by just what the fist lacks, out by the contact and home after it.
-- Studs at scale 1: the most he steps, how near to `room` a fist already touches, and what a fist lacks where the last of his
-- blows still lands (the palm, 6.7 between them); past that he does not chase.
local STEP_IN, TOUCHES, LANDS = 2.6, 0.3, 3.5
local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
local function stepIn(self: any, actor: Actor, clip: number, dt: number): number
	local phases = actor.Phases
	if actor.Definition or actor.Weapon ~= "Unarmed" or not phases then
		return 0
	end
	local scale = actor.Model:GetScale()
	local lacks = room(self, actor, dt) / scale - TOUCHES
	if actor.LacksOf ~= actor.AttackSerial then
		actor.Lacks, actor.LacksOf = math.min(lacks, STEP_IN) * (1 - smooth(lacks - LANDS)), actor.AttackSerial
	end
	lacks = math.min(lacks, actor.Lacks :: number) -- decided as the blow begins; a foe thrown back is not chased
	-- On the clip's own clock, so a hit's stop holds the body with the fist, and the server's start never shifts it.
	local share = if clip < phases.ClipContact then smooth(clip / math.max(phases.ClipContact, 0.01))
		else 1 - smooth((clip - phases.ClipActiveEnd) / math.max((phases.ClipLength - phases.ClipActiveEnd) * 0.8, 0.01))
	return math.max(lacks, 0) * share * scale
end

local function keepStep(self: any, actor: Actor, out: number, dt: number): number
	local fell = (actor.Out or 0) - out
	actor.Out = out
	local own = self.State:Own()
	local rooted = actor.Model:GetAttribute("RootUntil")
	if Workspace:GetAttribute("AsuraKeptStep") ~= true or not own or actor.Model ~= own.Model or not KEEPS[own.Snapshot and own.Snapshot.State]
		or (type(rooted) == "number" and rooted > Workspace:GetServerTimeNow()) then
		actor.Kept = 0
		return out
	end
	local kept = (actor.Kept or 0) + math.max(fell, 0)
	local walk = math.min(kept, KEEP_RATE * dt)
	actor.Kept = kept - walk
	if walk > 1e-4 then
		local look = actor.Root.CFrame.LookVector
		local travel = Vector3.new(look.X, 0, look.Z).Unit * walk
		if clearAhead(self, actor, travel) then
			actor.Root.CFrame += travel
			actor.GroundPos = if actor.GroundPos then actor.GroundPos + travel else nil
			if actor.Pose then
				actor.Pose:Carry(travel)
			end
		end
	end
	return out + kept - walk
end

-- The one write of this actor's track speeds, once a frame: the phase's rate with its correction, times the scale.
local function drive(self: any, actor: Actor, now: number, dt: number)
	local scale, body = PlaybackScale.of(actor.Model, now)
	local current = actor.Action
	if current and current.IsPlaying then
		local rate = if actor.Held then 0 else actor.Nominal or 1
		local length = current.Length
		local elapsed = if actor.LocalBegan then now - actor.LocalBegan else actor.Timeline
		if actor.Duration and not actor.Phases and length > 0 then
			actor.Phases = Timing.uniform(actor.Duration, length)
		end
		if elapsed and length > 0 and not actor.Held then
			local phases = actor.Phases
			local target = if phases then Timing.clipTime(phases, elapsed) else math.min(elapsed, length)
			local nominal = if phases then Timing.nominalRate(phases, elapsed) else 1
			actor.Nominal = nominal
			rate = nominal
			-- While slowed nothing is corrected: the time lost is the debt the correction repays afterward.
			if scale >= 1 then
				local factor, seat = Timing.correct(current.TimePosition, target, nominal, dt)
				if seat then
					current.TimePosition = math.clamp(target, 0, math.max(length - 1 / 60, 0))
					actor.Release.At = nil -- a beat the seat jumps over is stale
					self.Stats.Seats += 1
					if actor.Pose then
						actor.Pose:Transition()
					end
				else
					rate = nominal * factor
				end
			end
		elseif elapsed and length <= 0 then
			self.Stats.Unloaded += 1 -- first use: the track reports a length once loaded, and is seated then
		end
		setSpeed(current, rate * scale)
	end
	local under = actor.Base
	if under and under.IsPlaying then
		setSpeed(under, actor.BaseRate * body)
	end
	if actor.Body and actor.Body.IsPlaying then
		setSpeed(actor.Body, actor.BodyRate * body)
	end
	-- The server's blade includes this step at the model's scale, so every fighter shows it, whichever writer it has.
	local out = 0
	local data = actor.Attack and actor.AttackMove and Trajectories.forFighter(actor.AttackMove, actor.Definition)
	if data and current and current.IsPlaying then
		local clip = if current.Length > 0 then current.TimePosition else Timing.clipTime(data, actor.Timeline or 0)
		out = Trajectories.stepAt(data, clip) * actor.Model:GetScale()
		if out > 0 then
			local authored = out
			out = math.min(out, room(self, actor, dt))
			actor.Short = authored - out
		else
			actor.Short = 0
		end
	elseif actor.Attack and actor.AttackMove and current and current.IsPlaying then
		out = stepIn(self, actor, current.TimePosition, dt)
	end
	local stepped = Vector3.new(0, 0, -keepStep(self, actor, out, dt))
	actor.Step = stepped
	if actor.Pose then
		actor.Pose:SetStep(stepped)
	end
end

local function base(actor: Actor, slot: Catalog.Slot?, fade: number?)
	local nextTrack = track(actor, slot)
	if actor.Base == nextTrack then
		if nextTrack and not nextTrack.IsPlaying then
			nextTrack:Play(0.2)
		end
		return
	end
	if actor.Base and actor.Base.IsPlaying then
		actor.Base:Stop(fade or 0.2)
	end
	actor.Base, actor.BaseRate = nextTrack, 1
	if nextTrack then
		nextTrack:Play(0.2)
	end
end

-- How a gait cycle covers this ground: its rate (negative while the body backs away), and how much longer or shorter
-- than the clip's each stride is. Past the rates a walk or run looks right at, the stride gives instead.
local function pace(actor: Actor, planar: Vector3, authored: number): (number, number)
	local look = actor.Root.CFrame.LookVector
	local along = planar.Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit)
	if along < -0.3 then
		actor.Back = true
	elseif along > -0.05 then
		actor.Back = false -- a strafe wavering about a right angle keeps the legs it has
	end
	local ratio = planar.Magnitude / (authored * actor.Model:GetScale())
	if not actor.Pose or Comfort.reducedMotion() then
		return (if actor.Back then -1 else 1) * math.clamp(ratio, 0.4, 2), 1 -- nothing fits the stride to the ground: the rate has to
	end
	-- Sideways and backward the legs take quicker, shorter steps: a full running stride overreaches there.
	local rate = math.clamp(ratio * (1 + 0.3 * (1 - math.max(along, 0))), 0.75, 1.45)
	return if actor.Back then -rate else rate, math.clamp(ratio / rate, 0.15, 1.5)
end

-- A wounded foe's own standing and walking clips (AsuraFoeHurt), where its set has them. Only while his stance says nothing
-- (none, or Guard): Listening, Reach, Open and Last tell the player what he can do next, and a wound may not hide that.
local function hurt(actor: Actor, key: string): Catalog.Slot?
	local stance = actor.Model:GetAttribute("AsuraFoeStance")
	local quiet = stance == nil or stance == "" or stance == "Guard"
	local slot = if quiet and actor.Model:GetAttribute("AsuraFoeHurt") == true then Catalog.character(actor.Set, key) else nil
	return if slot and review(slot) then slot else nil
end

-- Plays the foe's walk or run cycle at its ground speed over the speed the cycle was authored for at the model's
-- scale. False when it has no gait.
local function gait(actor: Actor, planar: Vector3): boolean
	local speeds = if actor.Set then Catalog.Gaits[actor.Set] else nil
	local walk = if speeds then Catalog.character(actor.Set, "Walk") else nil
	if not speeds or not walk or not review(walk) then
		return false
	end
	local limp = if speeds.Hurt then hurt(actor, "HurtWalk") else nil
	walk = limp or walk
	local run = Catalog.character(actor.Set, "Run")
	-- The overlap keeps a pace on the line between them, or a root that arrives in steps, from flickering; the cycle that
	-- takes over joins in step.
	local was = actor.Base
	local line = if speeds.Run then (speeds.Walk + speeds.Run) * 0.5 + (if run and was and was == track(actor, run) then -1.5 else 1.5) else math.huge
	local running = run ~= nil and review(run) ~= nil and planar.Magnitude > line * actor.Model:GetScale()
	local phase = if actor.Gait and was and was.IsPlaying and was.Length > 0 then was.TimePosition / was.Length else nil
	base(actor, if running then run else walk)
	actor.Gait = true
	local cycle = actor.Base
	if cycle then
		if phase and cycle ~= was then
			cycle.TimePosition = phase * cycle.Length
		end
		local wound = if limp and not running then speeds.Hurt else nil
		local rate, reach = pace(actor, planar, if running then speeds.Run :: number elseif wound then wound.Walk else speeds.Walk)
		actor.BaseRate = rate
		actor.Stride = { Track = cycle, Duty = if running then speeds.RunDuty or speeds.WalkDuty elseif wound then wound.Duty else speeds.WalkDuty, Reach = reach,
			Back = actor.Back == true, Travel = planar, Lean = if running then speeds.RunLean or speeds.WalkLean else speeds.WalkLean, Right = if wound then wound.Right else nil }
	end
	return true
end

-- The layer under a player's weapon: one body clip at a time. A cycle that follows a cycle joins it in step.
local function body(actor: Actor, key: string?, fade: number?)
	if actor.BodyKey == key and (key == nil or (actor.Body and actor.Body.IsPlaying)) then
		return
	end
	local was = actor.Body
	local phase = if was and was.IsPlaying and was.Looped and was.Length > 0 then was.TimePosition / was.Length else 0
	local nextTrack = if key then track(actor, Catalog.Player[key]) else nil
	if was and was ~= nextTrack and was.IsPlaying then
		was:Stop(fade or 0.12)
	end
	actor.Body, actor.BodyKey, actor.BodyRate = nextTrack, key, 1
	if nextTrack then
		nextTrack:Play(fade or 0.12)
		if nextTrack.Looped and nextTrack.Length > 0 then
			nextTrack.TimePosition = phase * nextTrack.Length
		end
	end
end

local STANDING = { Idle = true, Blocking = true, Blockstun = true } -- states whose legs are the body's own movement
local SLIDE_SPEED = 48 -- studs/s
local BRAKE_SPEED = 14 -- studs/s: a stop from slower than this skips the hard lean and only settles
local SETTLE = 0.22 -- where in the brake clip that is
-- The trailing jian is carried by the run's arms. Through a brake and a slide its tip would plough the floor, so there the
-- body's own arms take the sword and bring it round (seconds to hand over).
local OWN_ARMS = { Stop = 0.3, Slide = 0.12 }
-- The redrawn jump, fall and landing (24 Dec) hold the sword themselves too; under the live ones its tip would go through the
-- floor. On with their ids (Catalog.SwordArms), and in Studio for a take that wears them.
local OWN_AIR = { Jump = 0.05, Fall = 0.1, Land = 0.06 }
local function ownArms(key: string?): number?
	if not key then
		return nil
	end
	local worn = Catalog.SwordArms or RunService:IsStudio() and Players.LocalPlayer:GetAttribute("AsuraAnimReview_Player.Jump") ~= nil
	return OWN_ARMS[key] or (if worn then OWN_AIR[key] else nil)
end

-- A player's walk, run, sprint, stop, jump, fall, landing and slide, by what the body is doing. False when the clips are
-- not there (not uploaded yet) or the state's own clip has the body, and the stock movement shows as before.
local function carried(actor: Actor, state: string, planar: Vector3, dt: number): boolean
	if actor.Definition or not (review(Catalog.Player.Run) and review(Catalog.Player.Walk) and review(Catalog.Player.Sprint)) then
		return false
	end
	local humanoid = actor.Model:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return false
	end
	local climb = actor.Root.AssemblyLinearVelocity.Y
	local before = actor.Climb or 0
	actor.Climb = climb
	local speed = planar.Magnitude
	local moving = actor.Model:GetAttribute("AsuraMoving")
	local aloft = moving == "Gliding" or (humanoid ~= nil and AIRBORNE[humanoid:GetState()] == true)
	actor.AirAt = if aloft then actor.AirAt or os.clock() else nil
	-- A step down off a kerb or a stair is not a fall.
	if aloft and (climb > 12 or actor.BodyKey == "Jump" or actor.BodyKey == "Fall" or os.clock() - (actor.AirAt :: number) > 0.12) then
		actor.Fell = math.max(-climb, (actor.Fell or 0) - 400 * dt)
		if climb > 12 and (not (actor.BodyKey == "Jump" or actor.BodyKey == "Fall") or climb > before + 15) then
			body(actor, nil, 0) -- a second jump in the air is thrown again from its first frame
			body(actor, "Jump", 0.05)
		elseif not (actor.BodyKey == "Jump" and climb > 0) and actor.BodyKey ~= "Fall" then
			body(actor, "Fall", 0.18)
		end
		return true
	end
	local landed = actor.BodyKey == "Jump" or actor.BodyKey == "Fall"
	if landed and actor.Pose then
		actor.Pose:Land(actor.Fell or 0)
	end
	actor.Fell = nil
	-- Only the slider's own client is told of a slide; others know it by a speed no legs reach.
	if moving == "Sliding" or (moving == nil and speed > SLIDE_SPEED * actor.Model:GetScale()) then
		body(actor, "Slide", 0.1)
		return true
	end
	-- Wet ground carries him on after he let go of a sprint: he brakes from that moment, not once he has slowed down.
	if actor.Model:GetAttribute("AsuraSlipping") then
		actor.Brisk, actor.Ground = 0, planar -- the smoothed travel would still call him running once the brake is over
		body(actor, "Stop", 0.06)
		return true
	end
	-- A brake once begun is kept while nobody steers him, or a slip cut short at an edge would show a few steps of running in it.
	if actor.BodyKey == "Stop" and actor.Body and actor.Body.IsPlaying and actor.Model == Players.LocalPlayer.Character
		and humanoid and humanoid.MoveDirection.Magnitude < 0.05 then
		actor.Brisk = 0
		return true
	end
	if speed > MOVING_SPEED then
		local scale = actor.Model:GetScale()
		local pick = 1
		for index, cycle in Catalog.Strides do
			pick = index
			-- 1.5 studs/s of overlap, so a speed on the line between two cycles does not flicker between them.
			if speed < (cycle.UpTo + (if actor.BodyKey == cycle.Key then 1.5 else -1.5)) * scale then
				break
			end
		end
		local cycle = Catalog.Strides[pick]
		body(actor, cycle.Key, if landed then 0.06 else 0.12)
		local rate, reach = pace(actor, planar, cycle.Speed)
		actor.BodyRate = rate
		actor.Brisk = math.max(speed, (actor.Brisk or 0) - 30 * dt) -- a body brakes over a few frames; this remembers what from
		if actor.Body then
			actor.Stride = { Track = actor.Body, Duty = cycle.Duty, Reach = reach, Back = actor.Back == true, Travel = planar, Lean = cycle.Lean }
		end
		return true
	end
	local brisk = actor.Brisk or 0
	actor.Brisk = 0
	if landed then
		body(actor, "Land", 0.04)
	elseif brisk > BRAKE_SPEED and not actor.Back and state == "Idle" then
		body(actor, "Stop", 0.06)
	elseif not actor.Back and state == "Idle" and (actor.BodyKey == "Walk" or actor.BodyKey == "Run" or actor.BodyKey == "Sprint") then
		body(actor, "Stop", 0.15)
		if actor.Body and actor.Body.Length > SETTLE then
			actor.Body.TimePosition = SETTLE
		end
	end
	local once = actor.BodyKey == "Land" or actor.BodyKey == "Stop"
	if once and actor.Body and actor.Body.IsPlaying and actor.Body.TimePosition < actor.Body.Length - 0.12 then
		return true
	end
	return false
end

local function release(actor: Actor)
	if actor.Replicated then
		actor.Replicated:Disconnect()
	end
	if actor.Pose then
		actor.Pose:Destroy()
		actor.Pose = nil
	end
	if actor.Stepper then
		actor.Stepper:Destroy()
		actor.Stepper = nil
	end
	for _, playing in actor.Tracks do
		if playing.IsPlaying then
			playing:Stop(0.2)
		end
		playing:Destroy()
	end
	table.clear(actor.Tracks)
end

-- Loads every authored track a fighter with this weapon can need, so the first swing already knows its
-- length and is seated on the server's clock (a never-loaded track reports Length 0 and would start late).
local function warm(actor: Actor, weapon: string)
	for _, key in Catalog.WeaponKeys do
		track(actor, weaponSlot(actor, weapon, key))
	end
	for _, key in Catalog.UniversalKeys do
		track(actor, universalSlot(actor, key))
	end
	track(actor, Catalog.character(actor.Set, "Death"))
	for _, key in { "Signature", "Walk", "Run" } do
		track(actor, Catalog.character(actor.Set, key))
	end
	for _, key in TELLS do
		track(actor, Catalog.character(actor.Set, key))
	end
	if not actor.Definition then
		for _, entry in Catalog.Player do
			track(actor, entry)
		end
	end
end

-- What a foe that fights by tells (AsuraFoeTactics; the old Monk has none) shows beyond its state: the stance the server names on its body (AsuraFoeStance: Listening, Reach,
-- Open), or the step into a blow already warned of (AsuraTelegraph) but not begun. Returns the occurrence key, its slot,
-- the seconds into it and the length it is stretched to; nil when there is none, or its clip is not published.
local function tell(actor: Actor, state: string, elapsed: number, duration: number): (string?, Catalog.Slot?, number?, number?)
	if not actor.Model:GetAttribute("AsuraFoeTactics") or not Catalog.character(actor.Set, "Listening") then
		return nil
	end
	local stance = actor.Model:GetAttribute("AsuraFoeStance")
	if state == "Blockstun" then
		if actor.LastState ~= "Blockstun" then
			actor.Over = ATTACK[actor.LastState or ""] == true
		end
	end
	if stance ~= "Open" then
		actor.Stance = stance -- also during blockstun: a second attacker can bait him out of it
	end
	local raw = actor.Model:GetAttribute("AsuraTelegraph")
	if ATTACK[state] and state ~= "Recovery" then -- the next warning can arrive while he still recovers
		actor.Thrown = raw
	end
	local key: string?, at: number?, over: number? = nil, nil, nil
	if state == "Blockstun" and stance == "Open" then
		key, at, over = if actor.Over or actor.Stance == "Reach" then "OpenOver" else "OpenBack", elapsed, duration
	elseif state == "Blocking" and (stance == "Listening" or stance == "Reach") then
		key = stance
	elseif state == "Idle" and type(raw) == "string" and raw ~= actor.Thrown then
		local move, impact = string.match(raw, "^%a+|([%w_]+)|([%d%.]+)$")
		local due = tonumber(impact)
		local entry = if due then MOVES[move or ""] else nil
		local kind = if entry then (if entry.Move.Kind == "RunningAttack" then "Running" else entry.Move.Kind) else nil
		local slot = if kind then Catalog.character(actor.Set, kind .. "Lead") else nil
		local clip = if slot then track(actor, slot) else nil
		if clip and clip.Length > 0 then
			-- Seated so it ends as the blow begins; its last pose holds until the server's Startup arrives.
			local into = clip.Length - (due :: number - entry.Move.Timing.StartupSeconds - Workspace:GetServerTimeNow())
			if into >= 0 and into < clip.Length + LEAD_GRACE then
				if actor.ActionKey == "Lead" .. raw and clip.TimePosition >= clip.Length - 0.05 then
					actor.Held = true
				end
				return "Lead" .. raw, slot, math.min(into, clip.Length), nil
			end
		end
	end
	if state == "Idle" and (stance == "Last" or stance == "Listening" or stance == "Reach") then
		key = stance -- near death he waits with his guard down, or his hand is still out; a step into a blow, above, comes first
	end
	if key == "Reach" then -- the hand stays out for as long as the server says so
		local clip = track(actor, Catalog.character(actor.Set, key))
		if clip and clip.Length > 0 then
			if actor.ActionKey == key and clip.TimePosition >= clip.Length - 0.05 then
				actor.Held = true
			elseif actor.Finished == key then -- one long frame let the clip run out: back on its last pose
				actor.Finished = nil
				return key, Catalog.character(actor.Set, key), clip.Length - 1 / 60, nil
			end
		end
	end
	local slot = if key then Catalog.character(actor.Set, key) else nil
	if not slot or not review(slot) then
		return nil
	end
	local occurrence = if over then key :: string .. actor.Serial else key
	if over and actor.ActionKey == occurrence and actor.Duration ~= over then
		actor.Duration, actor.Phases = over, nil -- the block lands first and the opening lengthens it: stretch to the new end
	end
	return occurrence, slot, at, over
end

-- The arm a foe keeps out while the other one strikes (AsuraFoeStance still says Listening or Reach): the one this blow, or
-- the warning of it, does not use. Nil in any other state.
local LEFT_BLOWS = { Light1 = true, Light3 = true } -- his lead-hand blows; the rest are thrown with the right
local function heldArm(actor: Actor, state: string, move: string?): (string?, string?)
	local stance = actor.Model:GetAttribute("AsuraFoeStance")
	if stance ~= "Listening" and stance ~= "Reach" or not actor.Model:GetAttribute("AsuraFoeTactics") then return nil, nil end
	local id = if ATTACK[state] then move else nil
	if state == "Idle" and string.sub(actor.ActionKey or "", 1, 4) == "Lead" then
		id = string.match(actor.ActionKey :: string, "^Lead%a+|([%w_]+)|")
	end
	local entry = MOVES[id or ""]
	if not entry then return nil, nil end
	return stance, if LEFT_BLOWS[entry.Key] then "Right" else "Left"
end

-- An optional foe's signature (the Warden's Hollow Toll): while its Perilous shockwave telegraph
-- ("Perilous|Shockwave|impact") stands, the clip is seated on the server's clock so its authored
-- contact (the shockwave's Windup into the clip) lands at the impact, then plays its recovery out.
-- A foe with several signatures (the grave-robber captain) names the one under way in AsuraSignature, and each
-- borrows an existing authored attack (Signature.Clip): its phases are the move's own, with the windup standing in
-- for the move's startup, so the clip's contact frame lands at the impact.
-- Returns the elapsed time (the clip time for the Warden's own clip), the slot and any phases; nil when no
-- signature is under way.
local function signatureTime(actor: Actor, state: string): (number?, Catalog.Slot?, Timing.Phases?)
	local mob = if actor.Definition then World.Mobs[actor.Definition] else nil
	if not mob or state ~= "Idle" or not (mob.Signature or mob.Signatures) then
		return nil
	end
	local raw = actor.Model:GetAttribute("AsuraTelegraph")
	local impact = if type(raw) == "string" then tonumber(string.match(raw, "^Perilous|Shockwave|([%d%.]+)$")) else nil
	if not impact then
		return nil
	end
	if mob.Signature then
		local contact = mob.Signature.Shockwave.Windup
		local position = contact - (impact - Workspace:GetServerTimeNow())
		local slot = Catalog.character(actor.Set, "Signature")
		local loaded = track(actor, slot)
		local length = if loaded and loaded.Length > 0 then loaded.Length else contact
		return (if position < length then math.max(position, 0) else nil), slot, nil
	end
	local id = actor.Model:GetAttribute("AsuraSignature")
	local signature: any = nil
	for _, each in mob.Signatures :: { any } do
		if each.Id == id then
			signature = each
		end
	end
	local clip = signature and signature.Clip
	local entry = clip and MOVES[clip.Move]
	if not clip or not entry then
		return nil
	end
	local slot = Catalog.character(clip.Character, clip.Key)
	local loaded = track(actor, slot)
	if not loaded then
		return nil
	end
	local windup = signature.Shockwave.Windup
	local own = Trajectories.phases(clip.Move, entry.Move.Timing, loaded.Length)
	local phases: Timing.Phases = { Startup = windup, Active = own.Active, Total = windup + own.Total - own.Startup,
		ClipContact = own.ClipContact, ClipActiveEnd = own.ClipActiveEnd, ClipLength = own.ClipLength }
	local elapsed = windup - (impact - Workspace:GetServerTimeNow())
	return (if elapsed < phases.Total then math.max(elapsed, 0) else nil), slot, phases
end

function Animations.new(state: any): any
	task.spawn(function()
		local animations = {}
		for _, id in Catalog.allIds("R15") do
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			table.insert(animations, animation)
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(animations)
		end)
	end)
	local self = setmetatable({
		State = state, Actors = {} :: { [Model]: Actor }, Near = {}, Parried = {} :: { [number]: number }, Stats = { Seats = 0, Unloaded = 0 },
		OnRelease = nil :: ((model: Model, move: string, key: string, at: Vector3) -> ())?,
	}, Animations)
	if state.OnEvent then -- test scenes hand in a state without events
		self.Unlisten = state:OnEvent(function(event: any)
			if event.Kind == "DeflectSpark" then
				self.Parried[event.Source] = os.clock()
			end
		end)
	end
	return self
end

-- One frame of a release watch. True once per occurrence, on the frame its clip crosses `beat` from below. A clip first
-- seen (or seated) past the beat never fires, and a crossing that lands at or past `late` is dropped: by then the cue
-- would arrive after the blade it announces.
function Animations.releaseStep(watch: ReleaseWatch, key: string, clip: number, beat: number, late: number): boolean
	if watch.Key ~= key then
		watch.Key, watch.At, watch.Fired = key, clip, false
		return false
	end
	local previous = watch.At
	watch.At = clip
	if watch.Fired or previous == nil or previous >= beat or clip < beat then
		return false
	end
	watch.Fired = true
	return clip < late
end

-- Calls OnRelease when this actor's shown swing crosses its presented release beat on the clip's own clock.
local function watchRelease(self: any, actor: Actor)
	local move = actor.AttackMove
	local beat = move and RELEASE[move]
	local playing = actor.Action
	if not beat or not playing or not playing.IsPlaying or playing.Length <= 0 then
		return
	end
	local data, clip, key = self:Swing(actor.Model)
	if data and Animations.releaseStep(actor.Release, key, clip, beat, data.ClipActiveEnd) and self.OnRelease then
		self.OnRelease(actor.Model, move, key, actor.Root.Position)
	end
end

-- Which dodge clip a direction shows, relative to the fighter's facing. A direction with no authored clip of its own
-- falls back to the forward roll, or the backstep behind.
dodgeKey = function(actor: Actor, dirX: number, dirZ: number): any
	local look = actor.Root.CFrame.LookVector
	local right = actor.Root.CFrame.RightVector
	local along, across = dirX * look.X + dirZ * look.Z, dirX * right.X + dirZ * right.Z
	if along < -0.5 then
		return "Backdash"
	end
	local key = if math.abs(across) > math.abs(along) then (if across > 0 then "DashRight" else "DashLeft") else "DashForward"
	local slot = universalSlot(actor, key :: any)
	return if slot and review(slot) then key else "Roll"
end

local function eligible(entity: any): boolean
	local model = entity.Model :: Model
	if not model.Parent or entity.Boss or not entity.Snapshot or not entity.Root then
		return false
	end
	return model:GetAttribute("AsuraRig") ~= "Creature" and model:GetAttribute("AsuraAnimationPlaying") == nil
end

-- On another player's character, an authored clip this client did not start is the owner's replicated
-- copy, which arrives late: stop it here so only this client's state-driven track shows.
local function suppress(actor: Actor, playing: AnimationTrack)
	if not AUTHORED[playing.Animation and playing.Animation.AnimationId or ""] then
		return
	end
	for _, own in actor.Tracks do
		if own == playing then
			return
		end
	end
	playing:Stop(0)
end

function Animations.Step(self: any, entity: any, actor: Actor)
	local s = entity.Snapshot
	local state: string = s.State
	local weapon: string = s.Weapon
	local elapsed = s.StateElapsed + (entity.Age or 0) + math.max(0, os.clock() - entity.UpdatedAt)
	local move: string? = s.Move
	local actionSeq: number = s.ActionSeq
	-- The owner's unconfirmed press (LocalPrediction via WorldState.Predict) shows its windup or guard pose at
	-- once over the Idle snapshot it was predicted on. ActionSeq -1 marks it so the server's start is adopted.
	local own = entity.Id == self.State.LocalId
	local presented = if own then self.State:Presented(s) else nil
	local began: number? = nil
	if presented and presented.Move then
		began = presented.Started
		state, move, actionSeq, elapsed = "Startup", presented.Move, -1, os.clock() - presented.Started
	elseif presented and presented.DashSeq then
		began = presented.Started
		state, actionSeq, elapsed = "Dashing", -1, os.clock() - presented.Started
	elseif own and state == "Idle" and self.State.GuardPredicted then
		state = "Blocking"
	end
	-- The intent behind what is shown (0: none, an NPC's or a server-side action).
	local intent: number = if presented then presented.Seq else s.IntentSeq
	-- ActionSeq (codec v4) names each action, so a repeat of the same state or move between two snapshots,
	-- with the in-between update skipped, still starts a fresh occurrence.
	local entered = actor.LastState ~= state or actor.LastSeq ~= actionSeq
	actor.LastSeq = actionSeq
	if entered then
		actor.Serial += 1
		if own then
			-- Diagnostic only: the intent behind this occurrence (the prediction's own seq while it is shown).
			Prediction.trace(intent, "Occurrence", state .. ":" .. (move or ""))
		end
	end
	if actor.Weapon ~= weapon then
		local first = actor.Weapon == nil
		actor.Weapon = weapon
		warm(actor, weapon)
		if not first and state == "Idle" then
			action(actor, "Equip" .. actor.Serial, weaponSlot(actor, weapon, "Equip"), nil, false)
		end
	end
	local death = if state ~= "KO" then nil elseif actor.Definition then Catalog.character(actor.Set, "Death") else Catalog.Player.Down
	if death and review(death) then
		-- A production enemy falls with its own death and holds the last frame while the corpse dissolves; a player lies there until he wakes.
		base(actor, nil)
		body(actor, nil)
		-- An executed foe joins its fall where it already kneels. Its clip decides, not Held: a KO can land before the
		-- last frame was held (16 Dec Play: the guard stood upright about 0.3 s between the kneel and the fall).
		local victimKey = actor.ActionKey or actor.Finished
		local joined = victimKey ~= nil and string.sub(victimKey, 1, 16) == "Deathblow_Victim"
		local dying = if joined then track(actor, death) else nil
		if dying and dying.Length <= 0 then
			-- shortcut: a fall still loading would show the bare rig standing, so the kneel waits frozen; if it never
			-- loads the body stays knelt and EnemyDissolve folds it
			actor.Held = true
			actor.LastState = state
			return
		end
		local late = not actor.Definition and actor.ActionKey ~= "Death" and elapsed > 0.5 -- he fell before this client saw him: he lies there already
		action(actor, "Death", death, nil, false)
		if late and not joined and actor.Action then
			actor.Action.TimePosition = math.max(math.min(elapsed, actor.Action.Length - 1 / 60), 0)
		end
		if joined and actor.Action and actor.Action.Length > 0 then
			actor.Action.TimePosition = actor.Action.Length * (if actor.Definition then KNEELING else KNEES)
		end
		local dying = actor.Action
		if dying and dying.Length > 0 then
			if not dying.IsPlaying and not actor.Held then -- one long frame let the clip run out: back on its last pose
				dying:Play(0, 1, 1)
				dying.TimePosition = dying.Length - 1 / 60
			end
			if not actor.Definition and dying.TimePosition >= dying.Length * FallenArms.From then
				if actor.Dropped == nil then
					actor.Dropped = FallenArms.drop(actor.Model, actor.Root, os.clock())
				end
				if actor.Dropped and FallenArms.step(actor.Dropped, os.clock()) then
					actor.Dropped = false
				end
			end
			if dying.TimePosition >= dying.Length - 0.05 then
				actor.Held = true
			end
		end
		actor.LastState = state
		return
	end
	if SILENT[state] and not (SET_PIECE[state] and universalSlot(actor, SET_PIECE[state])) then
		if not (state == "KO" and heldFinish(actor)) then -- no own Death clip: the held kneel is what EnemyDissolve folds
			stopAction(actor, 0.2)
		end
		base(actor, nil)
		body(actor, nil)
		actor.LastState = state
		return
	end
	if state ~= "DeathblowVictim" and heldFinish(actor) then
		stopAction(actor) -- a body that rises on the same model (a revived player) lets the held kneel go
	end
	-- Underneath: the full-body ready stance while standing, the arms-only carry while moving (or a production
	-- foe's own full-body gait, which it needs because no Animate script moves its legs).
	local velocity = actor.Root.AssemblyLinearVelocity
	local moving = Vector3.new(velocity.X, 0, velocity.Z).Magnitude > MOVING_SPEED
	-- A gait follows the root's measured travel: a remote root's replicated velocity can read a stride while it is
	-- held in place, which would walk it on the spot.
	local clock, position = os.clock(), actor.Root.Position
	-- A remote root arrives in steps (11 to 26 a second): the speed is read from step to step, not from the still frames
	-- between, until it has been still for longer than any step.
	local apart = if actor.GroundPos then Vector3.new(position.X - actor.GroundPos.X, 0, position.Z - actor.GroundPos.Z) else Vector3.zero
	local waiting = actor.GroundAt ~= nil and apart.Magnitude < 0.01 and clock - actor.GroundAt < 0.15
	if actor.GroundPos and actor.GroundAt and clock > actor.GroundAt and not waiting then
		local dt = clock - actor.GroundAt
		local travel = apart / dt
		if travel.Magnitude < 60 then -- a teleport or strike snap is not a stride
			actor.Ground = actor.Ground:Lerp(travel, math.clamp(dt * 8, 0, 1))
		end
	end
	if not waiting then
		actor.GroundPos, actor.GroundAt = position, clock
	end
	local walking = actor.Ground.Magnitude > MOVING_SPEED
	actor.Stride = nil
	local since = math.clamp(clock - (actor.SteppedAt or clock), 0, 0.1)
	actor.SteppedAt = clock
	-- The owner's own velocity is exact and a frame earlier than its measured travel.
	local planar = if own then Vector3.new(velocity.X, 0, velocity.Z) else actor.Ground
	local bodied = STANDING[state] == true and carried(actor, state, planar, since)
	if bodied or not (walking and gait(actor, actor.Ground)) then
		actor.Gait = false
		local paced = bodied or (if actor.Set and Catalog.Gaits[actor.Set] then walking else moving)
		local handover = if bodied and weapon == "Jian" then ownArms(actor.BodyKey) else nil
		base(actor, if handover then nil else hurt(actor, "HurtStance") or weaponSlot(actor, weapon, if paced then "Move" else "Idle"), handover)
		if not bodied then
			body(actor, nil, 0.2)
		elseif actor.Stride and actor.Base and actor.Base.Length > 0 then
			-- The arms keep step with the legs: the carry runs one cycle to the stride's one, from the same phase.
			local legs = actor.Stride.Track
			if legs.Length > 0 then
				actor.BaseRate = actor.BodyRate * actor.Base.Length / legs.Length
				local apart = (actor.Base.TimePosition / actor.Base.Length - legs.TimePosition / legs.Length + 0.5) % 1 - 0.5
				if math.abs(apart) > 0.08 then
					actor.Base.TimePosition = legs.TimePosition / legs.Length * actor.Base.Length
				end
			end
		else
			actor.BaseRate = 0.3
		end
	end
	local signature, signatureSlot, signaturePhases = signatureTime(actor, state)
	local told, tellSlot, tellAt, tellOver = tell(actor, state, elapsed, s.StateDuration)
	local impact = actor.Action and actor.ActionKey and string.sub(actor.ActionKey, 1, 11) == "GuardImpact" and actor.Action.IsPlaying
	if told and not (impact and state == "Blocking") then -- the blow he just turned finishes its rebound first
		action(actor, told, tellSlot, tellAt, false, nil, tellOver)
		if told == "Reach" and tellAt then actor.Held = true end -- it came back on its last pose
	elseif signature then
		local raw = actor.Model:GetAttribute("AsuraTelegraph")
		action(actor, "Signature" .. tostring(raw), signatureSlot, signature, true, signaturePhases)
	elseif ATTACK[state] and move and MOVES[move] then
		local entry = MOVES[move]
		local timing = entry.Move.Timing
		local into = elapsed
		if not began then
			if state == "Active" then
				into += timing.StartupSeconds
			elseif state == "Recovery" then
				into += timing.StartupSeconds + timing.ActiveSeconds
			end
		end
		-- One swing keeps one key from Startup through Recovery. The same intent showing the same move is the same
		-- occurrence (the server's start of the owner's press, adopted on its clock); a new action restarts.
		local adopted = intent > 0 and actor.AttackIntent == intent and actor.AttackMove == move
		if adopted then
			actor.AttackSeq = actionSeq
		elseif actor.AttackMove ~= move or actor.AttackSeq ~= actionSeq then
			actor.AttackSerial += 1
			actor.AttackMove, actor.AttackSeq, actor.AttackIntent = move, actionSeq, intent
		end
		local told = if entry.Own == "HangingPalm" and actor.Model:GetAttribute("AsuraFoeTactics") then pick(actor, "LongHand", nil) else nil
		local slot = told or (entry.Own and pick(actor, entry.Own, nil)) or weaponSlot(actor, weapon, entry.Key :: any)
		local key = move .. "#" .. actor.AttackSerial
		local phases: Timing.Phases? = nil
		if actor.ActionKey ~= key then
			local clip = track(actor, slot)
			phases = Trajectories.phases(move, timing, if clip then clip.Length else 0)
		end
		action(actor, key, slot, into, true, phases, nil, began)
	elseif state == "Blocking" then
		if not impact and hurt(actor, "HurtStance") then
			stopAction(actor) -- his wounded stance is his guard: one hand still up
		elseif not impact then
			action(actor, "Guard", weaponSlot(actor, weapon, "Guard"), nil, false)
		end
	elseif state == "Blockstun" then
		action(actor, "GuardImpact" .. actor.Serial, weaponSlot(actor, weapon, "GuardImpact"), elapsed, false)
	elseif raised(self, actor, entity, state, elapsed, own, walking) then
		-- held up from the parry into the cut
	elseif state == "Deflecting" then
		action(actor, "Deflect" .. actor.Serial, universalSlot(actor, "Deflect"), elapsed, false)
	elseif state == "Dashing" then
		-- One dodge keeps one key from the owner's press through the server's grant, whatever samples arrive between.
		local key = if intent > 0 then "Dodge:i" .. intent else "Dodge#" .. actor.Serial
		local dirX: number = if presented then presented.DirX or 0 else s.DashDirX
		local dirZ: number = if presented then presented.DirZ or 0 else s.DashDirZ
		local duration: number = if not presented then s.DashDuration
			elseif presented.Kind == "Roll" then Settings.Movement.RollDuration
			else Settings.Movement.DashDuration
		local slot = if actor.ActionKey == key then nil else universalSlot(actor, dodgeKey(actor, dirX, dirZ))
		action(actor, key, slot, elapsed, false, nil, if duration > 0 then duration else nil, began)
	elseif state == "Hitstun" then
		local key = if s.StateDuration >= 0.4 then "Hitstun_Heavy" else "Hitstun_Light"
		action(actor, key .. actor.Serial, universalSlot(actor, key :: any), elapsed, false)
	elseif state == "RestingAtShrine" then
		action(actor, "AltarRest", universalSlot(actor, "AltarRest"), nil, false)
	elseif SET_PIECE[state] then
		local key, slot = SET_PIECE[state] .. actor.Serial, universalSlot(actor, SET_PIECE[state])
		action(actor, key, slot, elapsed, false)
		if state == "DeathblowVictim" and s.ActiveHP <= 0 then
			base(actor, nil) -- a survivor keeps the stance underneath and stands back up at the clip's end, as before
			if not actor.Action and actor.Finished == key then
				-- A long frame ran the clip out before it was held: seat it again on its last frame.
				actor.Finished = nil
				action(actor, key, slot, nil, false)
				if actor.Action and actor.Action.Length > 0 then
					actor.Action.TimePosition = math.max(actor.Action.Length - 1 / 60, 0)
				end
			end
			local clip = actor.Action
			if clip and actor.ActionKey == key and clip.Length > 0 and clip.TimePosition >= clip.Length - 0.1 then
				actor.Held = true
			end
		end
	elseif BROKEN[state] then
		action(actor, "StanceBroken", universalSlot(actor, "StanceBroken"), nil, false)
	elseif actor.LastState and BROKEN[actor.LastState] then
		action(actor, "Recover" .. actor.Serial, universalSlot(actor, "Recover"), nil, false)
	elseif actor.Action and actor.LocalBegan and not presented and actor.ActionKey and string.sub(actor.ActionKey, 1, 7) == "Dodge:i" then
		-- A predicted dodge that never became the server's (refused, timed out, or left behind) ends now.
		stopAction(actor)
	elseif actor.Action and (actor.Attack or actor.ActionKey == RAISED or POSES[actor.ActionKey or ""] or string.sub(actor.ActionKey or "", 1, 4) == "Lead") then
		-- Back to neutral: an attack plays out its last recovery frames, held poses release.
		if not actor.Attack or not actor.Action.IsPlaying or actor.Action.Length - actor.Action.TimePosition > 0.15 then
			stopAction(actor)
		end
	end
	if not ATTACK[state] then
		actor.AttackMove, actor.AttackIntent = nil, nil
	end
	-- A finished one-shot releases the layer and remembers its occurrence, so a clip that ends a frame
	-- before the server leaves the state (a swing's Recovery, a hitstun) is not restarted on its last frame.
	if actor.Action and not actor.Action.IsPlaying and not actor.Action.Looped then
		actor.Finished = actor.ActionKey
		actor.Action, actor.ActionKey, actor.Attack, actor.LocalBegan, actor.Timeline, actor.Phases, actor.Duration, actor.Nominal =
			nil, nil, false, nil, nil, nil, nil, nil
		if actor.Pose then
			actor.Pose:Transition() -- the clip let go of the body on its last frame
		end
	end
	if actor.Pose then
		actor.Pose:KeepArms(if actor.ActionKey == "Listening" or actor.ActionKey == "Reach" then actor.ActionKey else nil)
		actor.Pose:HoldArm(heldArm(actor, state, move))
	end
	actor.LastState = state
end

-- Whether this body's feet are planted by ActorPose this frame. Dodges, breaks and reactions that throw the body keep
-- their clip's legs; jumps and falls release in ActorPose when no ground is under the feet.
local PLANTED = { Idle = true, Startup = true, Active = true, Recovery = true, Blocking = true, Blockstun = true, Deflecting = true, Hitstun = true }

-- A player without gait clips of its own runs on Roblox's legs: FootStep is footwork, and at a run its strides are longer
-- than the leg (10 a second at 22 studs/s). It keeps the slow steps, and the sideways and backward ones the stock run lacks.
local STOCK_RUN = 8 -- studs/s at scale 1
local function stockLegs(actor: Actor, state: string, already: boolean): boolean
	local travel = actor.Ground
	local speed = travel.Magnitude
	local slack = if already then 0.8 else 1 -- kept a little below where it was taken, or a speed near the line flickers
	return STANDING[state] == true and speed > STOCK_RUN * slack * actor.Model:GetScale() and travel:Dot(actor.Root.CFrame.LookVector) > 0.5 * slack * speed
end

function Animations.Update(self: any, dt: number)
	local seen: { [Model]: boolean } = {}
	local now = os.clock()
	for _, entity in self.State.Entities do
		if not eligible(entity) then
			continue
		end
		local model = entity.Model :: Model
		local actor = self.Actors[model]
		if not actor then
			local humanoid = entity.Humanoid or model:FindFirstChildOfClass("Humanoid")
			local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
			if not animator or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
				continue
			end
			actor = { Model = model, Animator = animator, Root = entity.Root, Tracks = {}, Base = nil, Action = nil,
				ActionKey = nil, Attack = false, Finished = nil, Serial = 0, AttackSerial = 0, AttackMove = nil, AttackSeq = nil, AttackIntent = nil,
				LocalBegan = nil, Timeline = nil, Phases = nil, Duration = nil, Nominal = nil, BaseRate = 1, BodyRate = 1, Held = false, Pose = nil, Step = Vector3.zero, Stepper = nil,
				LastSeq = nil, LastState = nil, Ground = Vector3.zero, Weapon = nil, Definition = nil, Set = nil, Replicated = nil,
				Release = { Key = nil, At = nil, Fired = false } }
			local owner = Players:GetPlayerFromCharacter(model)
			if owner and owner ~= Players.LocalPlayer then
				local created = actor :: Actor
				created.Replicated = animator.AnimationPlayed:Connect(function(playing: AnimationTrack)
					suppress(created, playing)
				end)
				for _, playing in animator:GetPlayingAnimationTracks() do
					suppress(created, playing)
				end
			end
			self.Actors[model] = actor
		end
		local current = actor :: Actor
		current.Root = entity.Root
		local definition = model:GetAttribute("AsuraDefinition")
		current.Definition = if type(definition) == "string" then definition else nil
		local set = model:GetAttribute("AsuraClipSet")
		current.Set = if type(set) == "string" and Catalog.Characters[set] then set else current.Definition
		seen[model] = true
		self:Step(entity, current)
		drive(self, current, now, dt)
		watchRelease(self, current)
		local pose = current.Pose
		if pose then
			local state = entity.Snapshot.State
			local presented = entity.Id == self.State.LocalId and self.State:Presented(entity.Snapshot)
			pose:SetFeet(PLANTED[state] == true and not (presented and presented.DashSeq) and not Comfort.reducedMotion())
			pose:SetClipFeet(current.Attack or CLIP_FEET[current.ActionKey or ""] == true or string.sub(current.ActionKey or "", 1, 4) == "Open"
				or current.BodyKey == "Stop" or current.BodyKey == "Land")
			-- A clip that owns the legs (a swing, a dodge, a hit) steps for itself; a guard is arms and chest, and so is Last, so it walks.
			local busy = current.Action and current.Action.IsPlaying and current.ActionKey ~= "Guard" and current.ActionKey ~= "Last" and string.sub(current.ActionKey or "", 1, 11) ~= "GuardImpact"
			pose:SetStride(if STANDING[state] and not busy then current.Stride else nil)
			if current.BodyKey == "Slide" or current.BodyKey == "Jump" or current.BodyKey == "Fall" or model:GetAttribute("AsuraSlipping") then
				pose:SetFeet(false) -- the slide and the jump own their legs, and on wet ground both feet glide; the ground takes them back after
			end
			pose:SetSliding(current.BodyKey == "Slide")
			local stock = false
			if not current.Definition and not current.BodyKey and entity.Humanoid then
				local aloft = AIRBORNE[entity.Humanoid:GetState()] == true
				stock = not aloft and not (busy and current.Attack) and stockLegs(current, state, pose.Stock == true)
				if stock and busy then
					stopAction(current) -- a sword drawn, or the end of a hit: its standing legs would glide along on a run
				end
				if aloft or stock then
					pose:SetFeet(false)
				end
			end
			pose:SetStock(stock)
			pose:Release(SILENT[state] == true and not (SET_PIECE[state] and current.ActionKey))
		end
		model:SetAttribute("AsuraFighterAnimation", current.ActionKey)
	end
	for model, actor in self.Actors do
		if not seen[model] then
			release(actor)
			self.Actors[model] = nil
		end
	end
	self:AssignPoses()
end

-- The nearest fighters within range get a pose writer; the owner always does. A fighter leaving the set hands its
-- joints back and falls back to fades; its presented step goes on through a step writer (PostAnimate).
function Animations.AssignPoses(self: any)
	local near = self.Near
	table.clear(near)
	local own = self.State:Own()
	local origin = own and own.Root and own.Root.Position
	for model, actor in self.Actors do
		local mine = own ~= nil and own.Model == model
		local distance = if origin then (actor.Root.Position - origin).Magnitude else math.huge
		if mine or distance <= POSE_RANGE then
			table.insert(near, { Actor = actor, Distance = if mine then -1 else distance })
		end
	end
	if #near > POSE_ACTORS then
		table.sort(near, function(a: any, b: any)
			return a.Distance < b.Distance
		end)
	end
	local chosen: { [any]: boolean } = {}
	for index = 1, math.min(#near, POSE_ACTORS) do
		chosen[near[index].Actor] = true
	end
	for _, actor in self.Actors do
		if chosen[actor] and not actor.Pose then
			if actor.Stepper then
				actor.Stepper:Destroy()
				actor.Stepper = nil
			end
			actor.Pose = ActorPose.attach(actor.Model, actor.Root, own ~= nil and own.Model == actor.Model)
			if actor.Pose then
				actor.Pose:SetStep(actor.Step)
			end
		elseif actor.Pose and not chosen[actor] then
			actor.Pose:Destroy()
			actor.Pose = nil
		end
	end
end

-- The baked swing this model is showing, for its trail: the data, the clip time (frozen with the clip in hitstop),
-- and a key naming the occurrence. nil when it shows none, or its clip has no baked blade.
-- And, last, how far short of its authored step the body is held (`room`): the trail belongs on the blade that is seen.
function Animations.Swing(self: any, model: Model): (any, number, string, string?, number?)
	local actor = self.Actors[model]
	local playing = actor and actor.Action
	if not actor or not playing or not actor.Attack or not actor.AttackMove or not actor.ActionKey then
		return nil, 0, "", nil
	end
	return Trajectories.forFighter(actor.AttackMove, actor.Definition), playing.TimePosition, actor.ActionKey, actor.AttackMove, actor.Short
end

-- After the Animator wrote this frame's clip pose, before physics (Bootstrap's PreSimulation).
function Animations.PostAnimate(self: any, dt: number)
	local now = os.clock()
	for _, actor in self.Actors do
		if actor.Pose then
			actor.Pose:Apply(dt, now)
		elseif actor.Stepper or actor.Step.Magnitude > 1e-3 then
			actor.Stepper = actor.Stepper or ActorPose.stepWriter(actor.Model)
			if actor.Stepper then
				actor.Stepper:Apply(actor.Step)
			end
		end
	end
end

function Animations.Destroy(self: any)
	if self.Unlisten then
		self.Unlisten()
	end
	for _, actor in self.Actors do
		release(actor)
	end
	table.clear(self.Actors)
end

return Animations
