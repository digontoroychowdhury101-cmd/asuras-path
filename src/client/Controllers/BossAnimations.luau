--!strict
-- Client playback for the shared boss animation contract (BossAnimationRules, F10): every boss
-- actor resolves its own look, phase and attack to an authored override/custom track or a stock
-- stand-in. A creature with nothing authored keeps CreatureMotion's procedural pose; when an
-- authored track plays on it, AsuraAuthoredMotion (local to this client) makes CreatureMotion
-- release its welds so the two never transform the same joints. Cosmetic only.
-- An authored attack is phase-locked to the cue's server impact time (Rules.Contacts): it starts,
-- speeds up, slows or holds so its contact lands on the impact; a repeat cue for the same move (the
-- Lightning Spear's later thrusts, a deferred impact) re-times the running track instead of
-- restarting it. A cancelling server state stops the attack and plays its reaction, if authored.
local Rules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossAnimationRules)
local Flight = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossFlight)
local Timing = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.AnimationTiming)
local PlaybackScale = require(script.Parent.PlaybackScale)
local GaitVelocity = require(script.Parent.GaitVelocity)
local WyrmSoundPlayer = require(script.Parent.WyrmSoundPlayer)
local Animations = {}
type Playing = { Signature: string, Key: string, Source: string, Track: AnimationTrack?, Move: string?, Contacts: { number }?,
	First: number?, Target: number?, Speed: number?, HoldUntil: number?, Rate: number?, Debt: number?, WrittenAt: number?,
	PhaseTimeline: string?, Seek: boolean?, Step: string? }
local playing: { [Model]: Playing } = {}
local reacted: { [Model]: string } = setmetatable({}, { __mode = "k" }) :: any
local struck: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when this finisher began (Rules.VictimWait)
local broken: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when the stance or guard that broke is his again
local answered: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- the stagger (Snapshot.ActionSeq) last flinched for
-- The gait layer: one Movement-priority track per actor, chosen from his planted root velocity and fighter state. It runs under the idle's joints and
-- stands down while any attack, transform or reaction owns the body, so a joint always has one owner and the root is never moved twice: the server slides the
-- root, this only matches the feet to it.
type Gait = { Standing: boolean?, Action: string?, Id: string?, Track: AnimationTrack?, Last: Vector3?, At: number?, Velocity: Vector3, Rate: number,
	Yaw: number?, YawRate: number?, Vy: number?, Air: boolean?, EdgeAt: number?, TravelSince: number?, Stunned: boolean?, Caught: boolean? }
local gaits: { [Model]: Gait } = {}
-- A flying look's attack that would hold its first frame for long waits here (BossFlight.deferredStart) while the flight gait
-- carries the body; it starts at StartAt so its first contact lands on Impact at speed 1.
type Pending = { Action: string, Kind: string?, Impact: number, StartAt: number }
local pending: { [Model]: Pending } = {}
-- Clips the server times itself (Rules.Sequence; his model's AsuraBossClips): each starts once, at its moment, unless a stagger took the body.
type Sequence = { Stamp: string, Done: number, List: { Rules.Step } }
local sequences: { [Model]: Sequence } = setmetatable({}, { __mode = "k" }) :: any
local warming: { [string]: boolean } = {}
local warmedModels: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Server clock, the time base of every cue's impact (overridable for tests).
function Animations.now(): number return workspace:GetServerTimeNow() end

local function rigOf(model: Model, humanoid: Humanoid?): string
	if model:GetAttribute("AsuraRig") == "Creature" then return "Creature" end
	return if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15"
end

local function signature(model: Model): (string, number, string)
	local look, phase = model:GetAttribute("AsuraLookKey"), model:GetAttribute("AsuraBossPhase")
	local key = if type(look) == "string" then look else model.Name
	local index = if type(phase) == "number" then phase else 1
	return key, index, key .. "|" .. index .. "|" .. tostring(model:GetAttribute("AsuraAnimationSet"))
end

local function fadeTrack(track: AnimationTrack, seconds: number)
	if track.Ended and (track.IsPlaying or track.WeightCurrent > 0) then
		track.Ended:Once(function() track:Destroy() end)
		track:Stop(seconds)
	else
		track:Stop(seconds)
		track:Destroy()
	end
end

local function stop(model: Model, fade: number?)
	local previous = playing[model]
	if previous and previous.Track then fadeTrack(previous.Track, fade or 0.15) end
	playing[model] = nil
end

local function play(model: Model, action: string, kind: string?, impact: number?, authoredOnly: boolean?, fade: number?, out: number?): Rules.Resolved?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local look, phase, sig = signature(model)
	local resolved = Rules.resolve(look, phase, action, kind, rigOf(model, humanoid), function(name) return model:GetAttribute(name) end)
	local authored = resolved.Source == "Override" or resolved.Source == "Custom"
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if authoredOnly and (not authored or not animator) then return nil end
	model:SetAttribute("AsuraAnimationPlaying", resolved.Key .. "|" .. resolved.Source)
	stop(model, out)
	if not resolved.Id or not animator then
		model:SetAttribute("AsuraAuthoredMotion", nil)
		playing[model] = { Signature = sig, Key = resolved.Key, Source = resolved.Source, Track = nil }
		return resolved
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = resolved.Id
	local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
	animation:Destroy()
	if not ok then return nil end
	track.Priority = (Enum.AnimationPriority :: any)[resolved.Priority]
	track.Looped = resolved.Looped
	track.Name = resolved.Key -- BossCloth finds the clip's table of joint turns by it
	local entry: Playing = { Signature = sig, Key = resolved.Key, Source = resolved.Source, Track = track }
	-- a light blow of a look with one Strike clip for all of them meets that clip's contact, also when a turned back is given longer warning
	local own = Rules.Contacts[look] or {}
	local contacts = authored and impact and ((if string.sub(resolved.Key, -7) == "_Strike" then own.Strike else nil) or own[action] or Flight.contacts(look, action))
	if contacts then
		local now = Animations.now()
		local position, speed, hold = Rules.startPlan(contacts[1], impact - now)
		entry.Rate = if hold > 0 then 0 else speed
		track:Play(fade or 0.1, 1, entry.Rate * (PlaybackScale.of(model, os.clock())))
		track.TimePosition = position
		entry.Move, entry.Contacts, entry.First, entry.Target, entry.Speed = action, contacts, impact, contacts[1], speed
		entry.HoldUntil = if hold > 0 then now + hold else nil
	else
		entry.Rate = resolved.Speed
		track:Play(if out then fade else 0.15, 1, entry.Rate * (PlaybackScale.of(model, os.clock())))
	end
	model:SetAttribute("AsuraAuthoredMotion", if authored then true else nil)
	playing[model] = entry
	return resolved
end
Animations.play = play

function Animations.preview(model: Model, action: string, impact: number): (() -> ())?
	if not play(model, action, nil, impact, true) then return nil end
	local entry = playing[model]
	return function()
		-- Combat can take over this actor before the preview's cleanup runs.
		if playing[model] ~= entry then return end
		stop(model)
		if model.Parent then
			model:SetAttribute("AsuraAuthoredMotion", nil)
			model:SetAttribute("AsuraAnimationPlaying", nil)
		end
	end
end

-- An entrance clip (TwinsPresentation, M4-05): the look's own authored clip for `action`, started `from` seconds in, at
-- `priority`. Never a stand-in: Rules.resolve falls back to the Strike keys for an action a look lacks, so a look
-- without its own clip plays nothing here and keeps its idle. The clip ends into the idle through syncFrame.
function Animations.present(model: Model, action: string, from: number, priority: string?, fade: number?): AnimationTrack?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local look, phase = signature(model)
	local resolved = Rules.resolve(look, phase, action, nil, rigOf(model, humanoid), function(name) return model:GetAttribute(name) end)
	if not (resolved.Key == look .. "_P" .. phase .. "_" .. action or resolved.Key == look .. "_" .. action) then return nil end
	if not play(model, action, nil, nil, true, fade, fade) then return nil end
	local entry = playing[model]
	local track = entry and entry.Track
	if not track then return nil end
	if priority then track.Priority = (Enum.AnimationPriority :: any)[priority] end
	track.TimePosition = math.max(0, from)
	return track
end

-- The one write of a boss track's speed: the rate the contact plan wants, times the scale hitstop and cinematics asked
-- for. The clip time a slowdown costs (its debt) is repaid at MAX_RATE once it lifts, so the next contact is not late.
local function writeRate(model: Model)
	local entry = playing[model]
	local track = entry and entry.Track
	if not entry or not track or not track.IsPlaying then
		return
	end
	local clock = os.clock()
	local dt = math.max(clock - (entry.WrittenAt or clock), 0)
	entry.WrittenAt = clock
	local rate = entry.Rate or 1
	local scale = PlaybackScale.of(model, clock)
	local debt = entry.Debt or 0
	if scale < 1 then
		debt += rate * (1 - scale) * dt
	elseif debt > 0 and rate > 0 then
		local boost = rate * (Timing.MAX_RATE - 1)
		debt = math.max(debt - boost * dt, 0)
		rate += boost
	end
	entry.Debt = debt
	local speed = rate * scale
	if math.abs(track.Speed - speed) > 0.005 then
		track:AdjustSpeed(speed)
	end
end

-- Whoever sets a clip's picture by hand (AnselmScene) holds it first: it no longer runs by itself, or a long frame would let it run out.
function Animations.hold(model: Model)
	local entry = playing[model]
	if entry then entry.Rate = 0 end
	writeRate(model)
end

local function stopGait(gait: Gait, fade: number?)
	if gait.Track then fadeTrack(gait.Track, fade or 0.2) end
	gait.Track, gait.Action, gait.Id = nil, nil, nil
end

-- A flying look's gait clip must be its own: Rules.resolve treats a flight action as an attack (no loop, a Strike fallback).
local function flightClip(model: Model, humanoid: Humanoid, look: string, phase: number, action: string): Rules.Resolved?
	local resolved = Rules.resolve(look, phase, action, nil, rigOf(model, humanoid), function(name) return model:GetAttribute(name) end)
	if resolved.Key ~= look .. "_P" .. phase .. "_" .. action and resolved.Key ~= look .. "_" .. action then return nil end
	return resolved
end

-- Whether every clip of a look's leaps is in the place: with some of them missing he would fly in the pose of the last, so then none plays (today's look).
local function whole(model: Model, look: string, phase: number): boolean
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or not Rules.Sequence[look] then return false end
	for name in Rules.Sequence[look] do
		local clip = flightClip(model, humanoid, look, phase, name)
		if not clip or not clip.Id then return false end
	end
	return true
end

-- True while one of the server's timed clips has the body. It stands on its last frame until the next one is due.
local function syncSequence(model: Model): boolean
	local stamp = model:GetAttribute("AsuraBossClips")
	local entry = playing[model]
	if type(stamp) ~= "string" then
		sequences[model] = nil
		if entry and entry.Step then play(model, "Idle") end
		return false
	end
	local own = sequences[model]
	if not own or own.Stamp ~= stamp then
		own = { Stamp = stamp, Done = 0, List = if whole(model, signature(model)) then Rules.readSequence(stamp) else {} }
		sequences[model] = own
	end
	local sequence = own :: Sequence
	local now, due = Animations.now(), sequence.Done
	while sequence.List[due + 1] and now >= sequence.List[due + 1].At do due += 1 end
	if due > sequence.Done then
		sequence.Done = due
		local step = sequence.List[due]
		local look, phase = signature(model)
		local humanoid, fade = model:FindFirstChildOfClass("Humanoid"), Rules.Sequence[look] and Rules.Sequence[look][step.Name]
		local clip = if humanoid and fade then flightClip(model, humanoid, look, phase, step.Name) else nil
		if not clip or not clip.Id then return false end
		if not (entry and entry.Step == step.Name and entry.Track and entry.Track.IsPlaying) then
			if not play(model, step.Name, nil, nil, true, fade, fade) then return false end
			entry = playing[model]
			if entry then entry.Step = step.Name end
		end
		local track = entry and entry.Track
		if entry and track then
			local at = step.From + (now - step.At) * step.Rate
			if math.abs(track.TimePosition - at) > 0.05 then track.TimePosition = at end
			entry.Rate = step.Rate
		end
	end
	local track = entry and entry.Track
	if not entry or not entry.Step or not track or not track.IsPlaying then return false end
	if sequence.Done == 0 then -- another list, and nothing of it is due: what is left of the last one ends here
		play(model, "Idle")
		return false
	end
	if sequence.List[sequence.Done + 1] and not track.Looped and track.Length > 0 and track.TimePosition >= track.Length - 0.04 then entry.Rate = 0 end
	return true
end

local function syncGait(model: Model, state: string?)
	local root, humanoid = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
	local look, phase = signature(model)
	local flying = Flight.Looks[look]
	if not root or not root:IsA("BasePart") or not humanoid or not (Rules.Locomotion[look] or flying) then return end
	local gait = gaits[model]
	if not gait then
		gait = { Velocity = Vector3.zero, Rate = 1 }
		gaits[model] = gait
	end
	local clock = os.clock()
	local _, yaw = root.CFrame:ToOrientation()
	-- measured over a window, not a frame: replicated positions arrive in steps (GaitVelocity); over the limit is a teleport
	GaitVelocity.step(gait, clock, root.Position, yaw, if flying then flying.MaxSpeed else 60)
	local entry = playing[model]
	-- a flying look's light-hit flinch keys only his chest, neck and tail, so its beat runs on underneath and recovers rather
	-- than restarting (wyrm_clips.py c_hit); every other reaction or attack owns the whole body
	local flinch = flying ~= nil and reacted[model] == "Hitstun"
	local busy = (reacted[model] ~= nil and not flinch) or (entry ~= nil and entry.Track ~= nil and entry.Track.IsPlaying
		and not string.find(entry.Key, "_Idle", 1, true) and not (flying and string.find(entry.Key, "_HitLight", 1, true)))
	-- aloft: anchored by BossMotion, or climbing or falling fast (BossBones' rule). An edge the gait owns plays its take-off or
	-- landing; one inside an attack is the attack's own (each aerial clip launches and lands itself).
	local airborne = false
	if flying then
		-- a corpse is anchored on the floor (CharacterService.settleCorpse): anchored counts as aloft only until KO (an authored Death keeps Health at 0.01)
		gait.Standing = Flight.standing(gait.Standing, if model:GetAttribute("AsuraResting") then "Rest" else model:GetAttribute("AsuraBossAttack"), root.Anchored)
		airborne = (root.Anchored and state ~= "KO" and not gait.Standing) or math.abs(gait.Vy or 0) > flying.AirVy
		if gait.Air ~= airborne then
			gait.EdgeAt = if gait.Air ~= nil and not busy then clock else nil
			gait.Air = airborne
		end
	end
	-- his new fight's first form alone: today's clips play to their end
	local last = if busy and phase == 1 and entry and entry.Contacts and Rules.Freed[look] and not reacted[model] and not model:GetAttribute("AsuraBossAttack")
		and workspace:GetAttribute("AsuraAnselmStrings") == true then entry.Contacts[#entry.Contacts] else nil
	local tail = if last and entry then entry.Track else nil
	if tail and last and tail.TimePosition > last and tail.Length - tail.TimePosition > 0.15 and (state == "Blocking" or state == "Blockstun"
		or ((state == nil or state == "Idle") and gait.Velocity.Magnitude >= Rules.GaitRate.Stand)) then
		stop(model, Rules.Freed[look])
		busy = false
	end
	if busy then
		if gait.Track then stopGait(gait) end
		return
	end
	local speed = gait.Velocity.Magnitude
	local action: string?, rate: number
	if flying then
		local cruising = airborne and speed >= flying.GlideStand
		if cruising and not gait.TravelSince then gait.TravelSince = clock elseif not cruising then gait.TravelSince = nil end
		action, rate = Flight.gait(look, airborne, speed, model:GetScale(), gait.YawRate or 0, gait.Action, if gait.EdgeAt then clock - gait.EdgeAt else nil, gait.Vy,
			if gait.TravelSince then clock - gait.TravelSince else nil)
	else
		local look3 = root.CFrame.LookVector
		local forward, right = 0, 0
		if speed > 1e-3 then
			local travel = gait.Velocity / speed
			forward, right = travel:Dot(look3), travel:Dot(root.CFrame.RightVector)
		end
		local hold = model:GetAttribute("AsuraGlaiveCarry")
		local halt = if type(hold) == "string" and Rules.Stands[look] then Rules.Stands[look][hold] else nil
		local stands = if halt then flightClip(model, humanoid, look, phase, halt) else nil
		action, rate = Rules.gait(look, speed, model:GetScale(), forward, right, state, if gait.Action == halt then nil else gait.Action, phase)
		if not action and stands and stands.Id then -- he halts: the glaive stays where he carries it, and he turns round it
			action, rate = halt, 1
		elseif not action then -- standing still and being turned: he steps round rather than pivoting on planted feet
			local turning, turnRate = Rules.turning(look, gait.YawRate or 0, gait.Action)
			if turning then action, rate = turning, turnRate end
		end
		local step = model:GetAttribute("AsuraBossGait") -- he circles his prey: his own steps for it, once they are in the place
		if type(step) == "string" and type(hold) == "string" and Rules.Stalk[look] and Rules.Stalk[look][step .. hold] then step ..= hold end
		local stalk = if type(step) == "string" and action ~= "GuardLoop" and action ~= "GuardHit" then Rules.stalk(look, phase, step, speed, gait.YawRate or 0, gait.Action) else nil
		local clip = if stalk then flightClip(model, humanoid, look, phase, step :: string) else nil
		if stalk and clip and clip.Id then action, rate = step :: string, stalk end
		-- A struck guard: Blockstun is 0.18 s and the recoil 0.4, so it was cut before it showed. It plays out unless he walks off,
		-- and starts over for the next blow.
		local recoil, stunned = if gait.Action == "GuardHit" then gait.Track else nil, state == "Blockstun"
		if recoil and stunned and not gait.Stunned then
			if not recoil.IsPlaying then recoil:Play(0.05) end
			recoil.TimePosition = 0
		end
		if recoil and recoil.IsPlaying and (not action or action == "GuardLoop") then action, rate = "GuardHit", 1 end
		local times, way, up = Rules.Blocks[look], model:GetAttribute("AsuraGuardWay"), nil :: AnimationTrack?
		if times then
			if gait.Action and string.sub(gait.Action, 1, 5) == "Block" then up = gait.Track end
			local guarding = action == "GuardLoop" or action == "GuardHit"
			local own = if type(way) == "string" and guarding then flightClip(model, humanoid, look, phase, "Block" .. way) else nil
			if own and own.Id then
				local struck = stunned and not gait.Stunned
				if not up then gait.Caught = false end
				if struck then
					gait.Caught = true
					if up then up.TimePosition = times.Struck end
				end
				action = "Block" .. way :: string
				rate = if up and up.TimePosition >= (if gait.Caught then times.Held else times.Ready) then 0 else 1
			elseif up and up.IsPlaying and gait.Caught and up.TimePosition < times.Out then
				action, rate = gait.Action, 1 -- he lowers it: he shoves the sword off before he walks on
			elseif up and up.IsPlaying and guarding and way == nil then
				action = gait.Action -- the word that he lowers it comes in two parts, a moment apart
				rate = if up.TimePosition >= times.Ready then 0 else 1
			end
		end
		gait.Stunned = stunned
	end
	if not action then -- back to a stand
		if gait.Track then stopGait(gait, Rules.gaitBlend(look, "FadeOut")) end
		return
	end
	local resolved = if flying then flightClip(model, humanoid, look, phase, action)
			or (Flight.Fallback[action :: string] and flightClip(model, humanoid, look, phase, Flight.Fallback[action :: string]))
		else Rules.resolve(look, phase, action, nil, rigOf(model, humanoid), function(name) return model:GetAttribute(name) end)
	local id = resolved and resolved.Id
	if id ~= gait.Id then
		-- a change between beating clips keeps the stroke where it is (BossFlight.Beating)
		local carry = if flying and gait.Track and gait.Action and Flight.Beating[gait.Action] and Flight.Beating[action :: string]
			then gait.Track.TimePosition % flying.Beat
			elseif flying and gait.Action == "Takeoff" and Flight.Beating[action :: string] then flying.TakeoffBeat -- Takeoff ends mid-stroke there
			elseif gait.Track and Rules.carried(gait.Action, action) then gait.Track.TimePosition % Rules.Stride
			else nil
		local guards = string.sub(action :: string, 1, 5) == "Block"
		if guards and gait.Caught then carry = Rules.Blocks[look].Struck end -- struck before the shaft was up
		local fromStand = gait.Track == nil
		local fade = if guards then 0.1 elseif carry and not flying then Rules.CarryBlend else nil
		stopGait(gait, fade)
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not resolved or not id or not animator then
			gait.Action = action
			return
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
		animation:Destroy()
		if not ok then return end
		track.Priority = Enum.AnimationPriority.Movement
		track.Name = resolved.Key
		track.Looped = if flying then action ~= "Takeoff" and action ~= "Land" else resolved.Looped
		track:Play(if action == "GuardHit" then 0.05 elseif guards then 0.1 elseif fromStand then Rules.gaitBlend(look, "FadeIn") else fade or 0.2, 1, rate * PlaybackScale.of(model, clock))
		if carry then track.TimePosition = carry end
		-- from a stand, where the planted paws match the idle stance, so the blend from idle moves them least
		if not carry and fromStand and Rules.GaitStart[resolved.Key] then track.TimePosition = Rules.GaitStart[resolved.Key] end
		gait.Track, gait.Id, gait.Action, gait.Rate = track, id, action, rate
		return
	end
	gait.Action = action
	local track = gait.Track
	if track and track.IsPlaying then
		local want = rate * PlaybackScale.of(model, clock)
		if math.abs(track.Speed - want) > 0.02 then track:AdjustSpeed(want) end
	elseif track and action == "GuardHit" then
		-- the recoil finished; Blockstun holds its last frame until the state moves on
	end
end

local syncFrame: (model: Model, state: string?, snapshot: any?) -> ()

local function prewarm(model: Model)
	if warmedModels[model] or not model:GetAttribute("AsuraAnimationStatus") then return end
	local look, phase = signature(model)
	local Encounter = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossEncounterRules)
	local nextPhase = if model:GetAttribute("AsuraBossPhases") == 2 then Encounter.nextPhaseToWarm(look, phase) else nil
	warmedModels[model] = true
	-- Skarn's and Hester's effects wake with them, not with the first attack: their pictures and sounds came too late for it (24 Dec)
	local own = if look == "AzureWyrm" then "WyrmEffects" elseif look == "SovereignWu" then "WuEffects" else nil
	local effects = if own and script.Parent.FindFirstChild then script.Parent:FindFirstChild(own) else nil
	local root = model:FindFirstChild("HumanoidRootPart")
	if effects and effects:IsA("ModuleScript") and root then (require(effects) :: any).ready(root) end
	local rig = rigOf(model, model:FindFirstChildOfClass("Humanoid"))
	local clips, ids = {}, {}
	local function queue(index: number, action: string)
		local id = Rules.resolve(look, index, action, nil, rig, function(name) return model:GetAttribute(name) end).Id
		if not id or warming[id] then return end
		warming[id] = true
		local clip = Instance.new("Animation")
		clip.AnimationId = id
		table.insert(clips, clip)
		table.insert(ids, id)
	end
	local function queueMotion(index: number)
		for action in Rules.Locomotion[look .. "_P" .. index] or Rules.Locomotion[look] or {} do queue(index, action) end
		if Rules.Turns[look] then queue(index, "TurnLeft"); queue(index, "TurnRight") end
		for name in Rules.Stalk[look] or {} do queue(index, name) end
		for _, name in Rules.Stands[look] or {} do queue(index, name) end
		if Rules.Blocks[look] then for _, way in { "High", "Side", "Low" } do queue(index, "Block" .. way) end end
		for name in Rules.Sequence[look] or {} do queue(index, name) end
		-- a flying look's gait lives in BossFlight, not Rules.Locomotion: Skarn's first run skated 1.0 s on the idle (W49b, 20 Dec)
		local flying = Flight.Looks[look]
		if flying then
			for action in flying.Ground do queue(index, action) end
			for action in Flight.Beating do queue(index, action) end
			queue(index, "Takeoff"); queue(index, "Land")
		end
		for _, action in Rules.Reactions do queue(index, action) end
		for _, action in { "StaggerLoop", "GuardLoop", "GuardHit" } do queue(index, action) end
		for light, heavy in Rules.HeavyHits do queue(index, light); queue(index, heavy) end -- Reactions names the front flinch only
	end
	-- This phase's gait first: a first walk or turn held the paws in the idle pose while its clip downloaded, so the body
	-- glided 0.7-2 s (Drust take 4, 15 Dec 2026). Then its attacks: a first play froze on frame 0 for 0.45-1.0 s and its
	-- contact landed that late (w29s, 11 Dec 2026: Skarn's DescendingThunder, Orbit and StormVanish).
	queueMotion(phase)
	for _, action in { "Arrival", "Awaken", "ComeStraight" } do -- his entrance scene, in no list of moves
		if model:GetAttribute("AsuraBossAnimation_" .. look .. "_P" .. phase .. "_" .. action) then queue(phase, action) end
	end
	for _, action in Rules.slots(look, phase) do queue(phase, action) end
	for action in Rules.Contacts[look] or {} do queue(phase, action) end -- a running charge's clip is no slot of its own
	if nextPhase then
		queue(phase, "Transform")
		for _, action in Rules.slots(look, nextPhase) do queue(nextPhase, action) end
		queueMotion(nextPhase)
	end
	if #clips == 0 then return end
	task.spawn(function()
		local ok = pcall(function() game:GetService("ContentProvider"):PreloadAsync(clips, function(id, status)
			if status ~= Enum.AssetFetchStatus.Success then warming[id] = nil end
		end) end)
		if not ok then for _, id in ids do warming[id] = nil end end
		for _, clip in clips do clip:Destroy() end
	end)
end

local function syncPhase(model: Model, state: string?): boolean
	local stamp = model:GetAttribute("AsuraBossPhaseTimeline")
	if type(stamp) ~= "string" or state == "KO" then return false end
	local Encounter = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossEncounterRules)
	local timeline = Encounter.readPhaseTimeline(stamp)
	if not timeline then return false end
	local look, phase, sig = signature(model)
	local now = Animations.now()
	local elapsed = Encounter.phaseTrackTime(timeline, phase, now)
	if elapsed == nil then return false end
	if look == "VenerableBaize" then
		local Effects = require(script.Parent.BossEffects)
		Effects.phaseCover(model, now - timeline.Start)
	end
	reacted[model] = nil
	local entry = playing[model]
	if not entry or entry.PhaseTimeline ~= stamp or entry.Signature ~= sig then
		if not entry or entry.Signature ~= sig or string.sub(entry.Key, -10) ~= "_Transform" then
			play(model, "Transform")
			entry = playing[model]
		end
		if entry then entry.PhaseTimeline, entry.Seek = stamp, true end
	end
	local track = entry and entry.Track
	if entry and track and track.Length > 0 and track.IsPlaying then
		if entry.Seek then
			track.TimePosition = math.min(elapsed * (entry.Rate or 1), math.max(track.Length - 0.04, 0))
			entry.Seek = nil
		end
		if track.TimePosition >= track.Length - 0.04 then entry.Rate = 0 end
	end
	return true
end

-- Every frame: see syncFrame, then the one speed write.
function Animations.sync(model: Model, state: string?, snapshot: any?)
	prewarm(model)
	if syncPhase(model, state) then
		local gait = gaits[model]
		if gait and gait.Track then stopGait(gait) end
		writeRate(model)
		return
	end
	syncFrame(model, state, snapshot)
	writeRate(model)
	syncGait(model, state)
	if model:GetAttribute("AsuraLookKey") == "AzureWyrm" then WyrmSoundPlayer.step(model) end
end

-- Releases a held windup, returns to speed 1 once a contact passes, answers a cancelling
-- server state (`state`: the actor's replicated fighter state) and otherwise keeps the idle for the
-- current look and phase; a phase change re-resolves (and re-reads overrides).
syncFrame = function(model: Model, state: string?, snapshot: any?)
	if state ~= "DeathblowVictim" then
		struck[model] = nil
	else
		if not struck[model] then
			local look, phase = signature(model)
			local own = Rules.resolve(look, phase, "DeathblowVictim", nil, rigOf(model, model:FindFirstChildOfClass("Humanoid")), function(name) return model:GetAttribute(name) end)
			struck[model] = if own.Id then Animations.now() else math.huge
			-- no clip of his own (Hester, Drust): he stays broken through the whole finisher, not up again as the blade goes in
			if not own.Id then broken[model] = Animations.now() + (tonumber(snapshot and snapshot.StateDuration) or 0) end
		end
		if Animations.now() - struck[model] < Rules.VictimWait then state, snapshot = reacted[model], nil end -- the blade is not in yet
	end
	local reaction = state and Rules.Reactions[state]
	if reaction or state == "KO" then
		pending[model] = nil
		local sequence = sequences[model]
		if sequence then sequence.Done = #sequence.List end
	end
	if not reaction then
		-- A heavy flinch outlasts the stagger it plays for (0.8 s on 0.48): once he is free he straightens out of it, or he would
		-- walk or guard while still reeling.
		local entry = playing[model]
		local flinch = reacted[model] == "Hitstun" and state ~= "KO" and entry
		if entry and entry.Track and state ~= "KO" and reacted[model] and Rules.Reactions[reacted[model]] == "PostureBreak"
			and (string.find(entry.Key, "_StaggerLoop", 1, true) or string.find(entry.Key, "_PostureBreak", 1, true)) then
			fadeTrack(entry.Track, 0.25) -- up off his knee, not in one step; longer and he would walk off half kneeling
			entry.Track = nil
			play(model, "Idle")
		end
		reacted[model] = nil
		if flinch and string.find(flinch.Key, "_HitHeavy", 1, true) then play(model, "Idle") end
	elseif reacted[model] ~= state or (state == "Hitstun" and snapshot and answered[model] ~= snapshot.ActionSeq) then
		-- a blow landing inside the last one's stagger is a new stagger, and gets its own flinch
		reacted[model], answered[model] = state, snapshot and snapshot.ActionSeq
		if reaction == "HitLightFront" then -- the flinch answers the side the blow came from (AIService: AsuraHitFrom)
			local from = model:GetAttribute("AsuraHitFrom")
			local root = model:FindFirstChild("HumanoidRootPart")
			if typeof(from) == "Vector3" and root and root:IsA("BasePart") then
				local away = root.CFrame:VectorToObjectSpace(from)
				reaction = Rules.hitAction(away.X, -away.Z)
			end
		end
		local heavy = snapshot and Rules.heavyHit(reaction, snapshot.StateDuration)
		local resolved = (heavy and play(model, heavy, nil, nil, true)) or play(model, reaction)
		if not resolved or not resolved.Id then
			play(model, "Idle")
		elseif state == "DeathblowVictim" then
			local entry = playing[model]
			entry.Rate = (entry.Rate or 1) * Rules.VictimRate
		end
		if reaction == "PostureBreak" then broken[model] = Animations.now() + (tonumber(snapshot and snapshot.StateDuration) or 0) end
		return
	end
	if reaction == "PostureBreak" then
		local entry = playing[model]
		local track = entry and entry.Track
		if entry and track and track.IsPlaying and track.Length > 0 and string.find(entry.Key, "_PostureBreak", 1, true) then
			local at, open = track.TimePosition, Rules.BreakOpen[(signature(model))]
			if at >= track.Length - 0.1 and play(model, "StaggerLoop", nil, nil, true) then return end
			if open then
				local rest = math.max(open[2] - at, 0)
				local left = (broken[model] or 0) - Animations.now() - (track.Length - open[2]) -- until he has to be up again
				entry.Rate = if left <= 0 then 1 else math.min(1, rest / (if at < open[1] then 0.1 else math.max(left, 0.1)))
			end
		end
	end
	local due = pending[model]
	if due and Animations.now() >= due.StartAt then
		pending[model] = nil
		play(model, due.Action, due.Kind, due.Impact, nil, Flight.DeferFade)
		return
	end
	if not reaction and state ~= "KO" and syncSequence(model) then return end
	local _, _, sig = signature(model)
	local previous = playing[model]
	local track = previous and previous.Track
	if state == "KO" then -- the fall ends on its last frame; a corpse never goes back to idle
		if previous and track and track.IsPlaying and track.Length > 0 and track.TimePosition >= track.Length - 0.12 then previous.Rate = 0 end
		return
	end
	if previous and track and previous.Move and track.IsPlaying then
		if previous.HoldUntil and Animations.now() >= previous.HoldUntil then
			previous.HoldUntil = nil
			previous.Rate = previous.Speed or 1
		elseif not previous.HoldUntil and previous.Target and track.TimePosition >= previous.Target - 1e-3 then
			previous.Target = nil
			previous.Rate = 1
		end
	end
	if previous and previous.PhaseTimeline == nil and previous.Signature == sig and (track == nil or track.IsPlaying) then return end
	-- the server revealed the new form mid-transition: its own Transform carries on from the shared handoff pose
	local look = signature(model)
	if previous and previous.PhaseTimeline == nil and previous.Signature ~= sig and Rules.RevealContinues[look] and string.sub(previous.Key, -10) == "_Transform" then
		play(model, "Transform")
		return
	end
	play(model, "Idle")
end

-- A telegraphed move (its catalogue id, kind and server impact time) or the phase/oath transform. A
-- cue for the move already playing re-times it toward the contact this impact belongs to.
function Animations.action(model: Model, transform: boolean, move: string?, kind: string?, impact: number?, ends: string?)
	if syncPhase(model, nil) then return end
	-- The wave of a change of form (AIService.scheduleShockwave) belongs to the Transform it rides on. No look has a clip of that name,
	-- so it fell back to Strike and started the change over (heard in the Play of 24 Dec: Transform, Strike, Transform at one moment).
	local changing = playing[model]
	if move == "Shockwave" and changing and string.sub(changing.Key, -10) == "_Transform" and changing.Track and changing.Track.IsPlaying then return end
	local action = if transform then "Transform" elseif move and move ~= "" then move else "Strike"
	local actor, form = signature(model)
	if Rules.Sequenced[actor] and Rules.Sequenced[actor][action] and whole(model, actor, form) then return end -- the server times its clips (syncSequence)
	local waiting = pending[model]
	if waiting and waiting.Action == action and type(impact) == "number" then
		-- a later cue of the waiting move (the Orbit's dive): the clip plays on to it at speed 1 from the first contact
		if impact < waiting.Impact then waiting.Impact, waiting.StartAt = impact, waiting.StartAt - (waiting.Impact - impact) end
		return
	end
	pending[model] = nil
	local running = playing[model]
	local again = running ~= nil and running.Move == action and running.Track ~= nil and running.Track.IsPlaying
	if not transform and not again and type(impact) == "number" then -- a repeat cue of a playing move re-times it below
		local look = signature(model)
		local startAt = Flight.deferredStart(look, action, impact, Animations.now())
		if startAt then
			stop(model) -- what is left of his last move would hold the body and keep the take-off's wing-beat from playing
			pending[model] = { Action = action, Kind = kind, Impact = impact, StartAt = startAt }
			return
		end
	end
	local current = playing[model]
	local track = current and current.Track
	local own = if ends and type(impact) == "number" and Rules.Contacts[actor] then Rules.Contacts[actor][action .. "_" .. ends] else nil
	local humanoid = if own then model:FindFirstChildOfClass("Humanoid") else nil
	local whole = if own and humanoid then flightClip(model, humanoid, actor, form, action .. "_" .. ends) else nil
	if own and impact and whole and whole.Id then -- he has chosen how it ends: that end's clip is the whole attack, so it takes over wherever he is in it
		local contact, left = own[#own], impact - Animations.now()
		local at = if again and track then track.TimePosition else math.max(contact - left, 0)
		play(model, action .. "_" .. ends, kind, impact, true, 0.1, 0.1)
		local entry = playing[model]
		if entry and entry.Track then
			local speed = Rules.retime(contact, at, left)
			entry.Track.TimePosition = at
			entry.Move, entry.First, entry.Target, entry.Speed, entry.Rate, entry.HoldUntil = action, impact - (contact - own[1]), contact, speed, speed, nil
			writeRate(model)
		end
		return
	end
	local target = if ends then model:FindFirstChildOfClass("Humanoid") else nil
	local begun = if target then flightClip(model, target, actor, form, action) else nil
	if begun and begun.Id and type(impact) == "number" then -- an end nobody has drawn yet: his general stroke, never the whole attack once more
		play(model, "Strike", kind, impact)
		return
	end
	local chain = Rules.Chain[actor]
	if chain and type(model:GetAttribute("AsuraBossClips")) == "string" and current and track and track.IsPlaying and current.Contacts and track.TimePosition >= current.Contacts[#current.Contacts] - 0.05 and type(impact) == "number" then
		play(model, action, kind, impact, nil, chain, chain) -- he struck, and the next blow comes out of the swing
		return
	end
	if current and track and track.IsPlaying and current.Move == action and current.Contacts and current.First and type(impact) == "number" then
		local contacts = current.Contacts :: { number }
		local index = Rules.contactFor(contacts, impact - current.First)
		current.First = impact - (contacts[index] - contacts[1])
		local now = Animations.now()
		local position = track.TimePosition
		local speed = Rules.retime(contacts[index], position, impact - now)
		current.Target, current.Speed = if contacts[index] > position then contacts[index] else nil, speed
		if current.HoldUntil then -- still holding the windup: move the release so the contact lands on time
			current.HoldUntil = math.max(now, impact - (contacts[index] - position) / speed)
		else
			current.Rate = speed
			writeRate(model)
		end
		return
	end
	play(model, action, kind, if type(impact) == "number" then impact else nil)
end

-- Drops tracks of actors that have left the world (defeat, reset); called with the boss cues.
Animations.warm = prewarm -- before a clip is needed at once

-- Whoever has moved a foe on this client alone (AnselmScene) hands him back: his steps end and he stands in his idle.
function Animations.settle(model: Model)
	local gait = gaits[model]
	if gait then stopGait(gait) end
	gaits[model] = nil
	local entry = playing[model]
	if not entry or not string.find(entry.Key, "_Idle", 1, true) then play(model, "Idle") end
end

function Animations.prune()
	for model, entry in playing do
		if not model.Parent then
			if entry.Track then entry.Track:Destroy() end
			playing[model] = nil
		end
	end
	for model, gait in gaits do
		if not model.Parent then
			stopGait(gait)
			gaits[model] = nil
		end
	end
	for model in reacted do
		if not model.Parent then
			reacted[model] = nil
		end
	end
	for model in pending do
		if not model.Parent then
			pending[model] = nil
		end
	end
end
function Animations.clear()
	for model in playing do
		stop(model)
		if model.Parent then model:SetAttribute("AsuraAuthoredMotion", nil) end
	end
	for model, gait in gaits do
		stopGait(gait)
		gaits[model] = nil
	end
	table.clear(reacted)
	table.clear(pending)
end
return Animations
