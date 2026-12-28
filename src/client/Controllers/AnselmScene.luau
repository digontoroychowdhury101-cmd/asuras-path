--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/AnselmScene
-- Plays Anselm's two scenes (Shared.AnselmScenes) on this client. The awakening (Wake, at the end of this file) moves his body itself, here alone. The long change: the camera's marks, his line, the hush before it, and his sting and
-- second music held back until the fight goes on. His body needs nothing from here: BossAnimations plays both Transform clips on the
-- server's clock. The reflections, the red lake and the beads are LakeLook's and Effects'. The server owns the hold and its length;
-- EncounterHandoffController owns the shot, the closed input and the skip.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local Rules = require(Shared:WaitForChild("AnselmScenes")) :: any
local Stings = require(Shared:WaitForChild("StingerCues")) :: any
local Audio = require(script.Parent:WaitForChild("SpatialAudio")) :: any
local BossMusic = require(script.Parent:WaitForChild("BossMusic")) :: any
local Effects = require(Shared:WaitForChild("EffectsPreference")) :: any
local Overworld = require(Shared:WaitForChild("Overworld")) :: any
local Assets = require(Shared:WaitForChild("PresentationAssets")) :: any
local Voices = require(Shared:WaitForChild("BossVoiceCues")) :: any
local Anim = require(script.Parent:WaitForChild("BossAnimations")) :: any
local UiKit = require(script.Parent:WaitForChild("UiKit")) :: any
local lakeFile = script.Parent:FindFirstChild("LakeLight") -- the wide lake's light, where that has landed
local Lake = if lakeFile then require(lakeFile) :: any else nil

local Scene = {}
Scene.__index = Scene

local STING, VOICE = "Stinger_Phase_Shen", "Voice_Anselm_Phase"
local HUSH = 40 -- decibels his first music falls as he breaks
local BOW = math.rad(28) -- his second head hangs until his first word, and rises with his lids
local READ = 3.4 -- seconds the line stands
local NOD = math.rad(9) -- his head goes with his words: this far down at a jaw of 1, so four degrees at the most; on a head without a jaw it carries the line alone


local function sting()
	Audio.group(Audio.play(STING, SoundService, Stings.Volume, false, 1, "ClipLength"), "Music")
end
Scene.toll = sting -- for a player whose body of him is missing: the cue sounds no sting of its own on a scene

-- The joint his head turns on.
-- shortcut: a skin first built in the second he nods measures his neck a few degrees low (BossRigs.rest); write the joint's Transform as BossFooting does if that is ever seen.
local function pivotOf(model: Model): Attachment?
	local head = model:FindFirstChild("Head")
	local neck = head and head:FindFirstChild("Neck")
	return if neck and neck:IsA("AnimationConstraint") and neck.Attachment0 and neck.Attachment1 then neck.Attachment0 else nil
end

-- His second body, from the picture in which it is his: its neck as the server set it, which this player's machine bends and gives back. That he stands in the lake is BossFooting's work.
local function second(self: any): any
	local skin = self.Model:FindFirstChild("AsuraBossSkin")
	-- a cue so late that he had changed already: a second after the change whatever he wears is his second
	if self.Second or not skin or skin:GetAttribute("Template") == self.First and self:time() < Rules.Change.Body + 1 then return self.Second end
	local neck = pivotOf(self.Model)
	self.Second = { Neck = neck, Bowed = neck and neck.CFrame }
	return self.Second
end

-- His lids and his jaw, for this player alone. BossCloth reads them on a body that has them (Workspace AsuraBossJoints); without a scene they are the sculptor's again.
local function features(model: Model, scene: any?, t: number?): (number, number)
	local lids: number?, jaw: number? = nil, nil
	if scene then lids, jaw = Rules.face(scene, t) end
	model:SetAttribute("AsuraLids", lids)
	model:SetAttribute("AsuraJaw", jaw)
	return jaw or 0, lids or 0
end

local Wake = setmetatable({}, Scene)
Wake.__index = Wake
local wake: (any, any, ((Vector3) -> ())?) -> any

-- nil when this is not a scene of his, or his body is not here for his change.
function Scene.begin(cue: any, state: any, layer: ScreenGui, ui: any, face: ((Vector3) -> ())?, shoulder: number?): any
	local data = cue.Data or {}
	if data.scene == Rules.Wake.Id then return wake(cue, state, face) end
	if data.scene ~= Rules.Change.Id then return nil end
	local entity = state:Get(cue.Source)
	local model, root = entity and entity.Model, entity and entity.Root
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return nil end
	Audio.preload({ STING, VOICE })
	BossMusic.duck(ui.BossScore, HUSH, Rules.Change.Fight, 0.3)
	local floor = root.Position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y * 0.5)
	local front = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	local lens = workspace.CurrentCamera
	local shots = Rules.shots((lens.CFrame.Position - floor):Dot(front) < 0)
	local skin = model:FindFirstChild("AsuraBossSkin")
	return setmetatable({ First = skin and skin:GetAttribute("Template"), Shots = shots, State = state, Source = cue.Source, Model = model, Root = root, Ui = ui, Layer = layer, Start = tonumber(cue.Time) or workspace:GetServerTimeNow(),
		Court = CFrame.lookAt(floor, floor + front), Eye = lens.CFrame, Fov = lens.FieldOfView, Still = Effects.motion(1) < 1,
		Said = false, Stung = false, Hidden = {}, Face = face, Side = shoulder or 1 }, Scene)
end

function Scene.time(self: any): number
	return workspace:GetServerTimeNow() - self.Start
end

-- The player's own lens as he gets it back (CameraController: Side its shoulder), turned so far that Anselm stands clear beside the hat: AWAY from the middle on the
-- other side, however near he is. Straight at him, the hat hid all of him in the first pictures of the fight (film 1231).
local AWAY, BACK, OUT = math.rad(9.5), 10.5, 1.8
local function aside(self: any, feet: Vector3): Vector3
	local to = Vector3.new(self.Court.X - feet.X, 0, self.Court.Z - feet.Z)
	local far = math.max(to.Magnitude, 5)
	local turn = AWAY + math.asin(math.cos(AWAY) * (OUT + BACK * math.tan(AWAY)) / far)
	return CFrame.Angles(0, turn * self.Side, 0) * (if to.Magnitude > 1 then to.Unit else -self.Court.LookVector)
end

-- Where a mark lies in the world: the lens and the point it looks at.
local function place(self: any, mark: any): (Vector3, Vector3, number?)
	local court: CFrame = self.Court
	if mark.Own == "Start" then return self.Eye.Position, self.Eye.Position + self.Eye.LookVector * 20, self.Fov end
	local own = self.State:Own()
	if (mark.Own or mark.Way) and own and own.Root then
		local at = court.Position + Vector3.yAxis * 5
		local feet = own.Root.Position - Vector3.yAxis * 3
		local away = Vector3.new(feet.X - court.X, 0, feet.Z - court.Z)
		local back = if away.Magnitude > 1 then away.Unit else court.LookVector
		if mark.Own == "Aside" then
			local way = aside(self, feet)
			local eye = feet - way * BACK + way:Cross(Vector3.yAxis) * (OUT * self.Side) + Vector3.yAxis * 6.2
			return eye, eye + way * 20 - Vector3.yAxis * 4
		end
		if mark.Way or mark.Own == "Over" then
			local from, to = mark.From, mark.To
			local eye = if mark.Way then court.Position + away * mark.Way else feet - back * from[1]
			return eye + Vector3.yAxis * from[3], court:PointToWorldSpace(Vector3.new(-to[2], to[3], -to[1]))
		end
		return feet + back * 10 + Vector3.yAxis:Cross(back) * 1.8 + Vector3.yAxis * 6.2, at
	end
	local from, to = mark.From or { 12, 0, 5 }, mark.To or { 0, 0, 5 }
	return court:PointToWorldSpace(Vector3.new(-from[2], from[3], -from[1])), court:PointToWorldSpace(Vector3.new(-to[2], to[3], -to[1]))
end

-- Everybody but Anselm, where the lens stands among them. Whoever was hidden already (PartySafety) stays so afterwards.
local function alone(self: any, on: boolean)
	if on == (#self.Hidden > 0) then return end
	for _, part in self.Hidden do part.LocalTransparencyModifier = 0 end
	self.Hidden = {}
	if not on then return end
	for id, entity in self.State.Entities do
		if id == self.Source or not entity.Model then continue end
		for _, part in entity.Model:GetDescendants() do
			if part:IsA("BasePart") and part.LocalTransparencyModifier < 1 then part.LocalTransparencyModifier = 1; table.insert(self.Hidden, part) end
		end
	end
end

-- One frame of the picture (BossCinematics calls it while the shot is up).
function Scene.frame(self: any, camera: Camera)
	local eye, look, fov, mark = Rules.view(self.Shots, self:time(), function(m)
		local a, b, degrees = place(self, m)
		return { a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, degrees
	end, self.Still)
	alone(self, mark.Alone == true)
	local at, target = Vector3.new(eye[1], eye[2], eye[3]), Vector3.new(look[1], look[2], look[3])
	camera.CFrame = CFrame.lookAt(at, target)
	camera.Focus = CFrame.new(target)
	camera.FieldOfView = fov
end

local function say(self: any)
	self.Said = true
	if self.Root.Parent then Audio.play(VOICE, self.Root, 1, false, 1, "ClipLength") end
end

local function unword(self: any)
	if self.Label then self.Label:Destroy(); self.Label = nil end
	if self.Shade then self.Shade:Destroy(); self.Shade = nil end
end

-- Each frame of the shot; `score` starts his second music.
function Scene.update(self: any, score: () -> ()): boolean
	local t, change = self:time(), Rules.Change
	local jaw, lids = features(self.Model, change, t)
	local his = second(self)
	if his and his.Neck then his.Neck.CFrame = his.Bowed * CFrame.Angles(-(NOD * jaw + (if t > change.Body + 0.5 then BOW * lids else 0)), 0, 0) end -- half a second for his skin to be measured upright, still in the dark
	local dark = Rules.dark(t)
	if dark > 0 and not self.Dark then
		local black = Instance.new("Frame")
		black.Name, black.Size, black.BackgroundColor3, black.BorderSizePixel, black.ZIndex = "AnselmDark", UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0, 0
		black.Parent = self.Layer
		self.Dark = black
	end
	if self.Dark then self.Dark.BackgroundTransparency = 1 - dark end
	if not self.Said and t >= change.Words then
		say(self)
		local label = self.Ui.BannerSub:Clone() -- the game's own letters, at the foot of the picture and large enough for a phone
		label.Name, label.Text, label.TextSize, label.TextColor3 = "AnselmLine", change.Line, 28, Color3.fromRGB(236, 228, 212)
		label.AnchorPoint, label.Position, label.Size, label.ZIndex = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.95), UDim2.new(0.66, 0, 0, 72), 2
		label.TextWrapped, label.TextTransparency, label.TextStrokeTransparency = true, 0, 0.2
		self.Shade = UiKit.shade(self.Layer)
		label.Parent = self.Layer
		self.Label = label
	end
	if self.Shade then self.Shade.BackgroundTransparency = 1 - math.clamp((t - change.Words) / 0.3, 0, 1) end
	if t >= change.Words + READ then unword(self) end
	if not self.Stung and t >= change.Fight - (Stings.Lead[STING] or 0) then
		self.Stung = true
		sting()
		score()
	end
	return true
end

-- The shot is over. Cut short, he is heard all the same: his line and the sting come at once.
function Scene.finish(self: any, cut: boolean)
	unword(self)
	features(self.Model)
	if self.Dark then self.Dark:Destroy(); self.Dark = nil end
	local his = self.Second
	if his and his.Neck then his.Neck.CFrame = his.Bowed end
	alone(self, false)
	BossMusic.duck(self.Ui.BossScore, 0, 0)
	local own = self.State:Own()
	if self.Face and own and own.Root then self.Face(aside(self, own.Root.Position)) end
	if not cut or not own or not own.Snapshot or own.Snapshot.State == "KO" or not self.Root:IsDescendantOf(workspace) then return end
	if not self.Said then say(self) end
	if not self.Stung then self.Stung = true; sting() end
end

-- THE AWAKENING. His body on the server waits in its place, held there, and nobody can fight it yet: what this player sees of the rise is this client's alone.
local WAKE = "Awaken" -- his own clip from Rules.Wake.Clip to his first step: he straightens, counts, lifts his face, stands and shoulders the blade. Without it:
local KNEEL = "DeathblowVictim" -- he kneels all through it: at its end bowed over the haft, at its first picture upright with a bowed head
local COME = "ComeStraight" -- his walk to his place, the blade on his shoulder, on the spot, a stride of Rules.Wake.Pace studs to the second; without it his everyday walk
local LIFT = math.rad(24) -- his face, from bowed to looking at the player
local GLOW = Color3.fromRGB(96, 108, 98) -- dull (amber was a patch of orange paint on the lake, film 1231), and never brighter than he is: his head comes up dark against it (film 1127 had a white glare there)
local WATER = Color3.fromRGB(120, 134, 138)

local function soft(peak: number): NumberSequence -- comes and goes; peak: how much of it is seen at its most
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 1 - peak), NumberSequenceKeypoint.new(1, 1) })
end

-- The water over him: rags of it heave up and fall back, drops jump out of them. A plain stand-in until Effects' own water hangs on him.
local function torn(bed: Part, name: string, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Rate, e.Color, e.LightEmission, e.LightInfluence = name, Assets.Textures.Smoke, 0, ColorSequence.new(WATER), 0, 0.8
	e.EmissionDirection, e.Rotation = Enum.NormalId.Top, NumberRange.new(0, 360)
	for key, value in props do (e :: any)[key] = value end
	e.Parent = bed
	return e
end

-- Quiet air and low mist behind him, against the bare rock; `solid`: the water is not to be seen through (film 1127 showed him under it, a glassy ghost).
local function ground(self: any, solid: boolean)
	self.Solid = solid
	if Lake then Lake.behind(self.Court, solid) end
end

wake = function(cue: any, state: any, face: ((Vector3) -> ())?): any
	local spot = Overworld.shenLake().BossSpawn
	local home = CFrame.new(spot.X, spot.Y - 3, spot.Z) * CFrame.Angles(0, math.rad(spot.Yaw), 0)
	Audio.preload({ "ShenBeadClick", "ShenBowedMetal", "ShenClothRustle", "Voice_Anselm_Intro" })
	-- the light over the place where he lies: soft torn smoke on the water, no ring and no clean edge
	local bed = Instance.new("Part")
	bed.Name, bed.Anchored, bed.CanCollide, bed.CanQuery, bed.CanTouch, bed.CastShadow, bed.Transparency = "AnselmGlow", true, false, false, false, false, 1
	bed.Size, bed.CFrame = Vector3.new(5, 0.2, 3), home * CFrame.new(0, 0.15, Rules.woken(Rules.Wake.Stop).Walked - 2.5) -- under his head: he bows that far before his root
	local glow = Instance.new("ParticleEmitter")
	glow.Name, glow.Texture, glow.Rate, glow.Lifetime, glow.Speed = "Glow", Assets.Textures.Smoke, 5, NumberRange.new(2.4, 3.6), NumberRange.new(0.05, 0.3)
	glow.Orientation, glow.Rotation, glow.RotSpeed = Enum.ParticleOrientation.VelocityPerpendicular, NumberRange.new(0, 360), NumberRange.new(-6, 6)
	glow.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 6, 2), NumberSequenceKeypoint.new(1, 13, 4) })
	glow.Transparency = NumberSequence.new(1)
	glow.Color, glow.LightEmission, glow.LightInfluence, glow.ZOffset, glow.Parent = ColorSequence.new(GLOW), 0.2, 0, -2, bed
	local under = Instance.new("Attachment") -- the lamp hangs under him, so that it finds the chin and the hands and leaves the crown dark
	under.Position, under.Parent = Vector3.new(0, -1.5, 0), bed
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows, lamp.Parent = GLOW, 16, 0, false, under
	local heave = torn(bed, "Heave", { Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(1.2, 3.4), SpreadAngle = Vector2.new(24, 24), Acceleration = Vector3.new(0, -5, 0),
		RotSpeed = NumberRange.new(-20, 20), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4, 0.2), NumberSequenceKeypoint.new(1, 1.3, 0.5) }), Transparency = soft(0.3) })
	local drops = torn(bed, "Drops", { Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(4, 8.5), SpreadAngle = Vector2.new(32, 32), Acceleration = Vector3.new(0, -24, 0),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Rotation = NumberRange.new(0), Size = NumberSequence.new(0.14, 0.05), Transparency = soft(0.7) })
	bed.Parent = workspace
	Players.LocalPlayer:SetAttribute(Rules.Woke, true)
	local self = setmetatable({ Shots = Rules.Wake.Shots, State = state, Source = cue.Source, Start = tonumber(cue.Time) or workspace:GetServerTimeNow(), Home = home,
		Court = home * CFrame.new(0, 0, Rules.woken(Rules.Wake.Stop).Walked), Still = Effects.motion(1) < 1, Hidden = {}, Bed = bed, Glow = glow, Lamp = lamp, Heave = heave, Drops = drops, Clicked = 0, Face = face }, Wake)
	Audio.play("ShenBowedMetal", bed, 0.5, false, 0.5, "ClipLength")
	ground(self, true)
	return self
end

-- His body, once it is here and as long as he waits; the fight takes it back the moment it begins.
local function body(self: any): any
	if self.Lost then return nil end
	local his = self.Body
	if his then
		if his.Model:GetAttribute("AsuraBossAwaiting") == true and his.Root:IsDescendantOf(workspace) then return his end
		self.Lost = true
		return nil
	end
	local entity = self.State:Get(self.Source)
	local model, root = entity and entity.Model, entity and entity.Root
	if not model or not root or model:GetAttribute("AsuraBossAwaiting") ~= true then return nil end
	local pivot = pivotOf(model)
	his = { Model = model, Root = root, Home = root.CFrame, Found = self:time(), Neck = pivot, Bowed = pivot and pivot.CFrame }
	Anim.warm(model)
	self.Body = his
	return his
end

-- Hands his body back as the server has it.
local function release(self: any)
	local his = self.Body
	self.Lost = true
	if not his or not his.Model.Parent then return end
	features(his.Model)
	if his.Neck then his.Neck.CFrame = his.Bowed end
	his.Root.CFrame = his.Home -- also when the fight has just begun: the server has him there, held for the entry
	Anim.settle(his.Model)
end

local function move(self: any)
	local his = body(self)
	if not his then return end
	local t = self:time()
	local now, all = Rules.woken(t), Rules.woken(Rules.Wake.Stop).Walked
	features(his.Model, Rules.Wake, t)
	his.Root.CFrame = his.Home * CFrame.new(0, -now.Deep, all - now.Walked)
	if not his.Knelt and t >= math.min(his.Found + Rules.Wake.Dress, Rules.Wake.Rise[1] - 0.3) then
		his.Knelt = true
		local own = Anim.present(his.Model, WAKE, 0, "Action4")
		his.Own, his.Track = own ~= nil, own or Anim.present(his.Model, KNEEL, 0, "Action4")
		if his.Track then Anim.hold(his.Model) end
	end
	if his.Neck and his.Knelt and not his.Own then his.Neck.CFrame = his.Bowed * CFrame.Angles(LIFT * now.Lifted * (1 - math.clamp((t - Rules.Wake.Stand[1]) / 1.5, 0, 1)), 0, 0) end
	if t < (if his.Own then Rules.Wake.Walk else Rules.Wake.Stand[1]) then
		local last = if his.Track then his.Track.Length - 0.05 else 0 -- a clip that has loaded; its very end would let him go
		if last > 0 then his.Track.TimePosition = if his.Own then math.clamp(t - Rules.Wake.Clip, 0, last) else last * (1 - now.Straight) end
		return
	end
	if his.Own and self.Come == nil then
		self.Come = Anim.present(his.Model, COME, 0, "Action4", 0.6) or false
		if self.Come then Anim.hold(his.Model) end
	end
	if self.Come and t < Rules.Wake.Stop then -- by the way he has gone, not by the clock: his feet stay where they are set down, also while he gathers pace
		if self.Come.Length > 0 then self.Come.TimePosition = now.Walked / Rules.Wake.Pace % self.Come.Length end
		return
	end
	if not self.Stood then
		self.Stood = true
		local fade = if his.Own then 0.6 else 1.8 -- his own clip ends as his walk begins
		Anim.play(his.Model, "Idle", nil, nil, nil, fade, fade)
	end
	Anim.sync(his.Model, "Idle") -- his steps follow his own speed (BossAnimations' gait); nobody else drives a waiting foe
end

-- Each frame of the shot. False: his body never came, or somebody has begun the fight.
function Wake.update(self: any): boolean
	local t, rules = self:time(), Rules.Wake
	move(self)
	if self.Lost or (not self.Body and t > rules.Rise[1]) then
		if not self.Said then Players.LocalPlayer:SetAttribute(Rules.Woke, nil) end -- he never came up here: the storm is theirs after all
		return false
	end
	local now = Rules.woken(t)
	self.Glow.Transparency = soft(0.3 * now.Glow)
	self.Lamp.Brightness = 1.2 * now.Glow
	self.Heave.Rate, self.Drops.Rate = 12 * now.Torn, 55 * now.Torn
	if self.Solid and t >= rules.Rise[2] then ground(self, false) end
	if Lake and not self.Clear and t >= rules.Clears then self.Clear = true; Lake.behind(nil) end
	local clicks = math.clamp(math.floor((t - rules.Clicks[1]) / rules.Clicks[2]) + 1, 0, rules.Clicks[3])
	if clicks > self.Clicked then
		self.Clicked = clicks
		Audio.play("ShenBeadClick", self.Body.Root, 0.6, false, 1 - clicks * 0.02, "ClipLength")
	end
	if not self.Said and t >= rules.Word then self.Said = true; Voices.said(Rules.Boss, "Intro"); Audio.play("Voice_Anselm_Intro", self.Body.Root, 1, false, 1, "ClipLength") end
	if not self.Rustled and t >= rules.Stand[1] then self.Rustled = true; Audio.play("ShenClothRustle", self.Body.Root, 0.7, false, 0.85, "ClipLength") end
	return true
end

-- The lens is the player's again and looks at the lake. Seen to the end, he walks on into his place; cut short, he stands in it.
function Wake.finish(self: any, cut: boolean)
	self.Bed:Destroy()
	if Lake then Lake.behind(nil) end
	local own = self.State:Own()
	if self.Face and own and own.Root then self.Face(self.Home.Position - own.Root.Position) end
	if cut or self.Lost then release(self); return end
	task.spawn(function()
		while not self.Lost and self:time() < Rules.Wake.Stop + 1 do -- a second more, for his last step to fade
			move(self)
			task.wait()
		end
		release(self)
	end)
end

return Scene
