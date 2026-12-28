--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Schema = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.MoveSchema) :: any
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Strike = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.StrikeGeometry) :: any
local Weapons = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.WeaponSchema) :: any
local Trajectories = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.StrikeTrajectories) :: any
local PlaybackScale = require(script.Parent.PlaybackScale)
local Audio = require(script.Parent.SpatialAudio) :: any
local ActorPose = require(script.Parent.ActorPose) :: any
local ParryClash = require(script.Parent.ParryClash)
local Assets = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.PresentationAssets) :: any
local Names = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.CombatCueNames) :: any
local Voices = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossVoiceCues) :: any
local GroundFx = require(script.Parent.GroundFx) :: any
local Feedback = {}
Feedback.__index = Feedback
-- Hit-freeze profile B (orchestrator 11 Dec): the one table of hold lengths; GameFeel's authored contact hold reads it too.
-- Sounds any fight can call for at once, whoever fights.
local SHARED_SOUNDS = { "Deflect", "ParryBass", "BladeClash", "Clash", "Flesh", "Deathblow", "HeavyImpactArmour", "StanceBreak", "PlayerHurt", "EnemyDefeat", "GithubHeavyImpact", "GithubLightImpact", "Dodge_Player" }
local HITSTOP: { [string]: number } = {
	Hit = 0.05,
	Armored = 0.05,
	CounterHit = 0.067,
	DeflectSpark = 0.05,
	GuardBreak = 0.083,
	StanceBreak = 0.083,
	Deathblow = 0.16, -- every fight ends on it: the longest stop there is
}
Feedback.Holds = HITSTOP
local DUPLICATE_CUE = 0.03 -- one contact can raise several events; between the same two bodies they are one stop
local WEIGHT: { [string]: number } = {
	Hit = 0.18,
	Armored = 0.12,
	Block = 0.1,
	CounterHit = 0.4,
	DeflectSpark = 0.25,
	GuardBreak = 0.5,
	StanceBreak = 0.55,
	Deathblow = 3,
	KO = 0.6,
}
local FOV_PUNCH: { [string]: number } = {
	CounterHit = 2.5,
	GuardBreak = 3,
	StanceBreak = -3,
	Deathblow = -8,
	DeflectSpark = 1.2,
}
-- A blow that lands weighs what its move does (DIRECTION.md section 6, 24 Dec). The tables above are the floor.
local BLOWS: { [string]: boolean } = { Hit = true, CounterHit = true, Armored = true }
type Blow = { Hold: number, Kick: number, Fov: number? }
local BLOW: { [string]: Blow } = {
	Light = { Hold = 0.05, Kick = 0.6 },
	RunningAttack = { Hold = 0.07, Kick = 1.2, Fov = 1 },
	WeaponArt = { Hold = 0.07, Kick = 1.2, Fov = 1 },
	Heavy = { Hold = 0.09, Kick = 2, Fov = 2 },
}
local JOLT: { [string]: number } = { Heavy = math.rad(28), RunningAttack = math.rad(22), WeaponArt = math.rad(24) } -- how far the struck chest turns
local JOLT_LIGHT = math.rad(15)
local LONG_HAND = "Unarmed_HangingPalm"
local LONG_HAND_HOLD = 0.12 -- a counter into the Monk's long hand is the longest stop before the end
local BLUR_BY_TIER: { [string]: number } = { None = 0, Impaired = 4, Injured = 8, Severe = 14 }
local FOV_CLAMP_BY_TIER: { [string]: number } = { None = 0, Impaired = 4, Injured = 8, Severe = 14 }
local SWAY_BY_TIER: { [string]: number } = { None = 0, Impaired = 0.004, Injured = 0.009, Severe = 0.016 }
local function vignetteEdge(parent: Instance, name: string, size: UDim2, position: UDim2, rotation: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = Color3.fromRGB(8, 0, 0)
	frame.BorderSizePixel = 0
	frame.BackgroundTransparency = 1
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = parent
	return frame
end
function Feedback.new(state: any, camera: any): any
	local blur = Instance.new("BlurEffect")
	blur.Name = "AsuraConcussion"
	blur.Size = 0
	blur.Parent = Lighting
	local gui = Instance.new("ScreenGui")
	gui.Name = "AsuraVignette"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local edges = {
		vignetteEdge(gui, "Left", UDim2.fromScale(0.28, 1), UDim2.fromScale(0, 0), 0),
		vignetteEdge(gui, "Right", UDim2.fromScale(0.28, 1), UDim2.fromScale(0.72, 0), 180),
		vignetteEdge(gui, "Top", UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0), 90),
		vignetteEdge(gui, "Bottom", UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7), 270),
	}
	return setmetatable({ State=state, Camera=camera, Blur=blur, Vignette=gui, VignetteEdges=edges, Stops={}, LongHands=setmetatable({}, { __mode="k" }) :: any, Tier="None" }, Feedback)
end
-- Asks each body's playback owner to freeze its action layer. The owner keeps the clip on the server's timeline, so
-- the frozen time is repaid afterward at a bounded rate; the server's clocks and the body's movement do not stop.
function Feedback.HitStop(self: any, models: { Model }, duration: number, pair: string?)
	local now = os.clock()
	if pair then
		local stop = self.Stops[pair]
		if stop and now - stop.At < DUPLICATE_CUE then
			duration = math.max(duration, stop.Duration)
			now = stop.At
		else
			self.Stops[pair] = { At = now, Duration = duration }
		end
	end
	for _, model in models do
		PlaybackScale.request(model, "HitStop", 0, now + duration)
	end
end
-- Bare-hand blows thrown with the left; every other blow, and every weapon, is the right's.
local LEFT_FISTS: { [string]: { [string]: boolean } } = {
	Player = { Unarmed_L2 = true, Unarmed_L4 = true }, -- tools/animation/families/fists.py
	Monk = { Unarmed_L1 = true, Unarmed_L3 = true }, -- the Monk's lead hand, tools/animation/opening_cast/monk_clips.py
}
-- The move behind a blow: its strike must have been live when the event was stamped (batches settle up to 0.15 s late).
-- Start is written to a thousandth, so half the blows that land on their first tick are stamped just before it.
local function moveOf(attacker: any, time: number): (any, number?)
	local strike = attacker and Strike.decode(attacker.Model:GetAttribute("AsuraStrike"))
	if not strike or not strike.Move or time < strike.Start - 0.002 or time > strike.Start + strike.Active + 0.15 then
		return nil
	end
	local weapon = Weapons.Weapons[strike.Weapon]
	return weapon and Weapons.findMove(weapon, strike.Move), strike.Start
end
-- Which way the blow shoves the picture: along the blade's travel across the attacker's body. The kick drops its depth,
-- so a thrust or a punch, which travels straight ahead, dips the view instead.
local function shove(attacker: any, move: any): Vector3
	local data = Trajectories.forFighter(move.Id, attacker.Model:GetAttribute("AsuraDefinition"))
	if data and attacker.Root then
		local _, _, _, ax, ay, az = Trajectories.segment(data, 0, 0)
		local _, _, _, bx, by, bz = Trajectories.segment(data, 1, 0)
		local across = Vector3.new(bx - ax, by - ay, 0)
		if across.Magnitude > math.abs(bz - az) then
			return attacker.Root.CFrame:VectorToWorldSpace(across.Unit)
		end
	end
	return -Vector3.yAxis
end
-- When each foe's last announced long hand lands. The server clears the warning before it sends the counter that breaks it.
local function watchLongHands(self: any)
	for _, entity in self.State.Entities do
		local told = entity.Kind == "Enemy" and entity.Model:GetAttribute("AsuraTelegraph")
		if type(told) == "string" then
			local move, impact = string.match(told, "^%a+|([^|]*)|([%d%.]+)$")
			if move then self.LongHands[entity.Model] = if move == LONG_HAND then tonumber(impact) else nil end
		end
	end
end
function Feedback.Event(self: any, event: any, direction: Vector3)
 local id = self.State.LocalId
 local source, target = self.State:Get(event.Source), self.State:Get(event.Target)
 local dealt, began
 if BLOWS[event.Kind] then dealt, began = moveOf(source, event.Time) end
 local way = if dealt then shove(source, dealt) else -Vector3.yAxis
 if event.Kind == "DeflectSpark" then -- Source turned Target's blow
  local turned = moveOf(target, event.Time)
  local left = turned and (if target.Model:GetAttribute("AsuraDefinition") == "CorruptWanderingMonk" then LEFT_FISTS.Monk else LEFT_FISTS.Player)[turned.Id]
  if target and not ParryClash.showing(target.Model) then ActorPose.reel(target.Model, if left then "Left" else "Right") end
  if source then ActorPose.brace(source.Model) end
 end
 local slam = not dealt and BLOWS[event.Kind] and source and source.Boss -- a boss's stomp or wave has no strike of its own to read
 if (dealt or slam) and event.Kind ~= "Armored" and source.Root and target and target.Root and not Comfort.reducedMotion() then
  local through = source.Root.CFrame.LookVector * 0.6 -- every blow drives in as well as across
  if slam then ActorPose.struck(target.Model, source.Root.Position, target.Root.Position - source.Root.Position, JOLT.Heavy)
  else ActorPose.struck(target.Model, source.Root.Position, if way.Y < -0.9 then through else way + through, JOLT[dealt.Kind] or JOLT_LIGHT) end
 end
 if event.Kind == "Deathblow" then direction = way end -- a blow driven home dips the view, as a thrust does
 if event.Source ~= id and event.Target ~= id and event.Source ~= self.Camera.Locked and event.Target ~= self.Camera.Locked then return end
 local models: {Model} = {}
 for _, actorId in {event.Source, event.Target} do
  local e = self.State:Get(actorId); if e then table.insert(models, e.Model) end
 end
 if event.Kind == "DeflectSpark" and target and ParryClash.showing(target.Model) then return end -- it held them and shook the view as the blades touched
 local hold, kick, fov = HITSTOP[event.Kind], WEIGHT[event.Kind], FOV_PUNCH[event.Kind]
 local move = if event.Source == id or event.Target == id then dealt else nil -- an ally's blow on your foe stays light
 local blow = move and BLOW[move.Kind]
 if blow then
  hold, kick, fov, direction = math.max(hold, blow.Hold), math.max(kick, blow.Kick), fov or blow.Fov, way
  local lands = if event.Kind == "CounterHit" and target then self.LongHands[target.Model] else nil
  if lands and math.abs(lands - event.Time) < 1.5 then
   hold = LONG_HAND_HOLD
   if target.Root then Audio.at("GithubHeavyImpact", target.Root.Position, 1.2) end -- under the usual hit: the loudest blow in the fight
  end
 end
 if event.Kind == "Deathblow" and event.Source ~= id and event.Target ~= id then kick = 0.9 end -- an ally's finish on your foe stays light
 if event.Kind == "Deathblow" and target and target.Root then Audio.at("HeavyImpactArmour", target.Root.Position, 0.6) end -- the finisher's own sound is all edge after its first thump: this is the weight under it
 if event.Kind == "Deathblow" and target and target.Root then GroundFx.kick(target.Model, target.Root.Position - Vector3.new(0, 3 * target.Model:GetScale(), 0), 3.2) end -- the ground answers it
 if hold then self:HitStop(models, hold, event.Source .. ":" .. event.Target) end
 local swing = if blow then event.Source .. ":" .. tostring(began) else nil
 if kick and (not swing or self.Kicked ~= swing) then self.Camera:Impulse(direction, kick * (if event.Target == id then 1 else 0.6), fov) end
 self.Kicked = swing or self.Kicked -- one kick a swing, however many it strikes
end
-- A fighter's own short sounds (Hit_, Swing_, Block_ ... <who>, and a boss's grunts) are fetched when he comes into view, not at
-- the blow: a heavy's sound, and the grunt under it, came up to 0.9 s after the blow landed.
local function readySounds(self: any)
	local ready = self.Ready
	if not ready then
		ready = {}
		self.Ready = ready
		Audio.preload(SHARED_SOUNDS)
	end
	for _, entity in self.State.Entities do
		local model = entity.Model
		local who = if entity.Kind == "Player" then entity.Snapshot and entity.Snapshot.Weapon else model and model:GetAttribute("AsuraDefinition")
		if type(who) == "string" and who ~= "" and not ready[who] then
			ready[who] = true
			local keys = {}
			for key in Assets.Audio do
				if Names.Actions[string.match(key, "^%a+") or ""] and string.find(key .. "_", "_" .. who .. "_", 1, true) then table.insert(keys, key) end
			end
			Audio.preload(keys)
		end
		local boss = model and model:GetAttribute("AsuraEncounter")
		if type(boss) == "string" and Voices.Cues[boss] and not ready[Voices.Cues[boss]] then
			ready[Voices.Cues[boss]] = true
			local keys = {}
			for beat, cue in Voices.Cues[boss] do
				local kind, whose = string.match(beat, "^(%a+):?(%w*)$")
				if kind == "Hit" or kind == "Break" then table.move(cue, 1, #cue, #keys + 1, keys); table.insert(keys, "StanceBreak_" .. whose) end
			end
			Audio.preload(keys)
		end
	end
end
function Feedback.Update(self: any, dt: number)
	local now = os.clock()
	watchLongHands(self)
	readySounds(self)
	for pair, stop in self.Stops do
		if now - stop.At > 1 then
			self.Stops[pair] = nil
		end
	end
	local snapshot = self.State:OwnSnapshot()
	local tier = "None"
	local blur = 0
	local vignette = 0
	if snapshot and snapshot.State ~= "KO" then
		tier = snapshot.Injuries.Head
		local penalties = Schema.penalties(snapshot.Injuries, false, "Right")
		local vision = if penalties.VisionBlur > 0 then 4 + (penalties.VisionBlur - 0.2) / 0.55 * 10 else 0
		blur = math.max(BLUR_BY_TIER[tier] or 0, vision)
		vignette = penalties.EyeVignette
	end
	if tier ~= self.Tier then
		self.Tier = tier
		self.Camera:SetHeadTrauma(tier)
		self.Camera:SetFovClamp(FOV_CLAMP_BY_TIER[tier] or 0)
		self.Camera:SetSway(SWAY_BY_TIER[tier] or 0)
	end
	local pulse = if blur > 0 and not Comfort.reducedMotion() then 1 + 0.15 * math.sin(now * 1.4) else 1
	self.BlurTarget = math.clamp(blur * pulse, 0, 14)
	self.Blur.Size += (self.BlurTarget - self.Blur.Size) * math.min(1, dt * 4)
	local transparency = 1 - math.clamp(vignette * 1.1, 0, 0.85)
	for _, edge in self.VignetteEdges do
		edge.BackgroundTransparency += (transparency - edge.BackgroundTransparency) * math.min(1, dt * 3)
	end
end
function Feedback.Destroy(self: any)
 PlaybackScale.clear("HitStop")
 table.clear(self.Stops); self.Blur:Destroy(); self.Vignette:Destroy()
 self.Camera:SetHeadTrauma("None"); self.Camera:SetFovClamp(0); self.Camera:SetSway(0)
end
return Feedback
