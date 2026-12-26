--!strict
-- The server phases drive the Bellwood crack and storm even before the lake streams in.
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared")
local Rules = require(Shared:WaitForChild("ShenLakeRules") :: ModuleScript) :: any
local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript) :: any
local Assets = require(Shared:WaitForChild("PresentationAssets") :: ModuleScript) :: any
local Effects = require(Shared.EffectsPreference)
local AnimationRules = require(Shared.BossAnimationRules)
local Scenes = require(Shared:WaitForChild("AnselmScenes") :: ModuleScript) :: any
local Layout = require(Shared:WaitForChild("LandmarkLayout") :: ModuleScript) :: any
local Voices = require(Shared:WaitForChild("BossVoiceCues") :: ModuleScript) :: any
local BossAnimations = require(script.Parent.BossAnimations)
local CameraController = require(script.Parent.CameraController)
local OverworldAmbience = require(script.Parent.OverworldAmbience)
local Audio = require(script.Parent.SpatialAudio)

local me: any = Players.LocalPlayer
local Controller = {}
Controller.__index = Controller

-- Heard and felt this far from the vortex (the basin is 1400 x 1120; the temple's upper hall is ~450 away).
Controller.Reach = 1500
Controller.GatherRadius = 78
local SMOKE = Assets.Textures.Smoke
local LEAF = OverworldAmbience.Leaf
local NS, NK, CS = NumberSequence.new, NumberSequenceKeypoint.new, ColorSequence.new
local rgb = Color3.fromRGB
local CRACK_MOVE = "HesitantMoon"
local CRACK_WINDUP = AnimationRules.Contacts.GrandmasterShen[CRACK_MOVE][1]

local function sound(id: string, parent: Instance, volume: number, speed: number, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.PlaybackSpeed, s.Looped = id, volume, speed, looped
	s.Parent = parent
	return s
end

function Controller.Fade(self: any, s: Sound?, volume: number, seconds: number)
	if not s then return end
	local old = self.SoundFades[s]
	if old then old:Cancel(); old:Destroy() end
	local fade = TweenService:Create(s, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = volume })
	self.SoundFades[s] = fade
	fade:Play()
end

function Controller.DestroySound(self: any, s: Sound?)
	if not s then return end
	local fade = self.SoundFades[s]
	if fade then
		fade:Cancel()
		fade:Destroy()
		self.SoundFades[s] = nil
	end
	s:Destroy()
end

-- The stilled lake is pressed flat (ShenLakeRules): no waves while it holds the fighters, so it reads as a surface to stand on
-- (12 Dec take: the 0.06 chop and glare read as wading), and turns to dark glass that mirrors them. Water looks are one setting for
-- the whole map, so a player away from the lake keeps the map's own; Surface looks again every second as he comes and goes.
local STILL: { [string]: any } = { WaterWaveSize = 0, WaterWaveSpeed = 0, WaterReflectance = 1, WaterTransparency = 0.12, WaterColor = rgb(9, 17, 19) }
local MAP: { [string]: any } = {} -- the map's own water, read once before the lake first touches it
local function same(a: any, b: any): boolean -- the engine keeps single precision, so compare loosely
	if type(b) == "number" then return math.abs(a - b) < 1e-3 end
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
end

function Controller.new(camera: CameraController.CameraController): any
	local self = setmetatable({ Camera = camera, State = "Dormant", Since = 0, Storm = nil :: Model?,
		Gust = nil :: Sound?, Howl = nil :: Sound?, SoundFades = {} :: { [Sound]: Tween },
		CrackSounds = nil :: Folder?,
		ReleasePreview = nil :: (() -> ())?, Connection = nil :: RBXScriptConnection?,
		Pending = {} :: { [thread]: boolean } }, Controller)
	if Layout.WideLake then Audio.preload({ "Cairn_RipHeave", "Cairn_RockGrow", "BasinWaterfall" }) end -- or the first stone is late
	local function sync()
		if not self.Connection then return end
		local phase = Workspace:GetAttribute(Rules.PhaseAttribute)
		if type(phase) ~= "string" then self:Apply("Dormant", 0); return end
		local state, stamp = string.match(phase, "^(%a+):(.+)$")
		local since = tonumber(stamp)
		if state and since then self:Apply(state, since) end
	end
	for key in STILL do if MAP[key] == nil then MAP[key] = (Workspace.Terrain :: any)[key] end end
	self.Watch = task.spawn(function()
		while true do task.wait(1); self:Surface() end
	end)
	self.Woke = me:GetAttributeChangedSignal(Scenes.Woke):Connect(function()
		local risen = me:GetAttribute(Scenes.Woke) ~= nil
		if risen == self.Risen then return end
		self.Risen = risen
		if self.State ~= "Dormant" then self:Apply(self.State, self.Since, true) end
	end)
	self.Connection = Workspace:GetAttributeChangedSignal(Rules.PhaseAttribute):Connect(sync)
	sync()
	return self
end

local function vortex(): Vector3
	local v = Overworld.shenLake().Vortex
	return Vector3.new(v.X, v.Y, v.Z)
end

function Controller.Near(_self: any): boolean
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - vortex()).Magnitude <= Controller.Reach
end

function Controller.Later(self: any, delaySeconds: number, fn: () -> ())
	if delaySeconds <= 0 then fn(); return end
	local pending: thread
	pending = task.delay(delaySeconds, function()
		self.Pending[pending] = nil
		fn()
	end)
	self.Pending[pending] = true
end

function Controller.Cancel(self: any)
	for pending in self.Pending do task.cancel(pending) end
	table.clear(self.Pending)
end

function Controller.Surface(self: any)
	local terrain: any = Workspace.Terrain
	local still = self.Still and self:Near()
	for key, value in STILL do
		local now, want = terrain[key], if still then value else MAP[key]
		-- A value that is neither the lake's nor the map's is VoidStage's: it writes back what it found, which the next look settles.
		if not same(now, want) and (same(now, value) or same(now, MAP[key])) then terrain[key] = want end
	end
end
function Controller.StillSurface(self: any, on: boolean)
	self.Still = on
	self:Surface()
end

function Controller.Apply(self: any, state: string, since: number, again: boolean?)
	if state == self.State and since == self.Since and not again then return end
	local previous = self.State
	self.State, self.Since = state, since
	if state == "Dormant" and previous ~= "Dormant" then
		me:SetAttribute(Scenes.Woke, nil)
		Voices.said(Scenes.Boss, nil)
	end
	local scene = self.Risen -- this player sees him come up out of a smooth, empty lake (AnselmScene): no blow, no storm. Everybody else keeps both
	self:StillSurface(Rules.walkable(state) or (scene and state == "Summoning"))
	self:Cancel()
	self:ClearCrack()
	-- the server begins to sink the ruins in the same moment (WorldService.setLake, BossArenas.still); whoever comes later hears nothing of it
	if state == (if Scenes.on("Wake") then "Summoning" else "Stilled") and previous ~= state and previous ~= "Fight" and Workspace:GetServerTimeNow() - since < 1 then self:Sinking() end
	if scene and (state == "Summoning" or state == "Stilled") then
		self:ClearStorm()
	elseif state == "Summoning" then
		self:ClearStorm()
		local now = Workspace:GetServerTimeNow()
		local crackAt = since + Rules.CrackAt
		if now < crackAt then
			self:Later(crackAt - CRACK_WINDUP - now, function() self:PreviewCrack(crackAt) end)
		end
		if now < crackAt + 0.5 then
			self:Later(crackAt - now, function() self:Crack() end)
		end
		self:Later(since + Rules.WindAt - now, function() self:Gather(since + Rules.SummonSeconds) end)
	elseif state == "Stilled" then
		if previous == "Fight" then self:ClearStorm() end
		self:Gather(nil)
		if self.Gust then
			self:Fade(self.Gust, 0, 5)
			self:Later(5, function()
				self:DestroySound(self.Gust)
				self.Gust = nil
			end)
		end
	elseif state == "Fight" then
		self:Collapse()
	else
		self:ClearStorm()
	end
end

function Controller.PreviewCrack(self: any, crackAt: number)
	local remaining = crackAt - Workspace:GetServerTimeNow()
	if remaining <= 0 then return end
	if self:Near() then
		for _, entity in self.Camera.State.Entities do
			local model: Model = entity.Model
			if model:GetAttribute("AsuraBossAwaiting") ~= true or model:GetAttribute("AsuraEncounter") ~= "GrandmasterShen" then continue end
			local release = BossAnimations.preview(model, CRACK_MOVE, crackAt)
			if release then
				self.ReleasePreview = release
				self:Later(remaining + 1.25, function()
					release()
					self.ReleasePreview = nil
				end)
				return
			end
			break
		end
	end
	-- The server may still be loading the rig, or this client may be waiting on streaming.
	self:Later(math.min(remaining, 0.12), function() self:PreviewCrack(crackAt) end)
end

function Controller.ClearCrack(self: any)
	if self.ReleasePreview then self.ReleasePreview(); self.ReleasePreview = nil end
	if self.CrackSounds then
		for _, s in self.CrackSounds:GetChildren() do self:DestroySound(s) end
		self.CrackSounds:Destroy(); self.CrackSounds = nil
	end
end

-- What stands in the wide ring goes down for four seconds (BossArenas.SinkSeconds): the stone tears loose, grinds under, and the water closes
-- over it, low and slow. The water's file is a very quiet one, so 4 is a murmur; the grind's first 0.12 s are silence. Mixed and measured: -20 LUFS.
function Controller.Sinking(self: any)
	if not Layout.WideLake or not self:Near() then return end
	local sounds = Instance.new("Folder")
	sounds.Name, sounds.Parent = "ShenLakeSinking", SoundService
	self.CrackSounds = sounds
	local tear, grind = sound(Assets.Audio.Cairn_RipHeave, sounds, 1.35, 0.5, false), sound(Assets.Audio.Cairn_RockGrow, sounds, 1.55, 0.35, false)
	local water = sound(Assets.Audio.BasinWaterfall, sounds, 0, 0.6, true)
	grind.TimePosition = 0.12
	for _, s in { tear, grind, water } do s:Play() end
	self:Fade(water, 4, 1)
	self:Later(2.8, function()
		for _, s in { tear, grind, water } do self:Fade(s, 0, 1.6) end
	end)
	self:Later(4.5, function() self:ClearCrack() end)
end

function Controller.Crack(self: any)
	if not self:Near() then return end
	local sounds = Instance.new("Folder")
	sounds.Name, sounds.Parent = "ShenLakeCrack", SoundService
	self.CrackSounds = sounds
	for _, layer in { { Assets.Audio.FrostmereIceCrack, 3, 0.62 }, { Assets.Audio.SunBoom, 2.6, 0.55 }, { Assets.Audio.ShenLandImpact, 2.2, 0.7 } } do
		if layer[1] then
			local s = sound(layer[1], sounds, layer[2], layer[3], false)
			s.Ended:Once(function() s:Destroy() end)
			s:Play()
		end
	end
	local camera: CameraController.CameraController = self.Camera
	if camera.Enabled and camera.Camera == Workspace.CurrentCamera then
		camera:Impulse(Vector3.new(0, -1, 0), 7, 6)
		local character = Players.LocalPlayer.Character
		self:Later(0.18, function()
			if camera.Enabled and camera.Camera == Workspace.CurrentCamera and Players.LocalPlayer.Character == character and self:Near() then
				camera:Impulse(Vector3.new(1, 0, 0), 3.5)
			end
		end)
	end
	-- No screen flash: the crack used to snap the whole screen bright (+0.38 brightness in one frame), which
	-- EffectsPreference forbids; under its 0.05 cap it would not show at all. The camera kick and sounds carry it.
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	return e
end

-- The storm at the lake's base. `full` (server time) = when the howl reaches full strength; nil = already there.
function Controller.Gather(self: any, full: number?)
	if self.Storm then return end
	local reduced = Effects.reduced()
	local centre = vortex()
	local storm = Instance.new("Model")
	storm.Name = "ShenLakeStorm"
	local disc = Instance.new("Part")
	disc.Name, disc.Anchored, disc.CanCollide, disc.CanQuery, disc.CanTouch, disc.Transparency = "Gather", true, false, false, false, 1
	disc.CastShadow = false
	disc.Size = Vector3.new(Controller.GatherRadius * 2, 1, Controller.GatherRadius * 2)
	disc.CFrame = CFrame.new(centre + Vector3.new(0, 1.5, 0))
	disc.Parent = storm
	local scale = if reduced then 0.4 else 1
	-- Mist torn off the water from a wide ring, rushing inward along the surface.
	emitter(disc, { Name = "Mist", Texture = SMOKE, Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 26 * scale, Lifetime = NumberRange.new(2.2, 2.8), Speed = NumberRange.new(28, 36),
		Size = NS({ NK(0, 9), NK(0.6, 14), NK(1, 5) }), Transparency = NS({ NK(0, 1), NK(0.2, 0.62), NK(0.8, 0.7), NK(1, 1) }),
		Color = CS(rgb(196, 208, 214), rgb(150, 164, 172)), LightInfluence = 0.75, LightEmission = 0.05, RotSpeed = NumberRange.new(-90, 90),
		Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, 5, 0), LockedToPart = false })
	-- Red leaves of the Bellwood whipped in with it, spinning.
	emitter(disc, { Name = "Leaves", Texture = LEAF, Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, Rate = 16 * scale, Lifetime = NumberRange.new(2.0, 2.6), Speed = NumberRange.new(30, 40),
		Size = NS(0.9), Transparency = NS({ NK(0, 1), NK(0.1, 0), NK(0.85, 0), NK(1, 1) }), Color = CS(rgb(178, 44, 30), rgb(214, 112, 40)),
		LightInfluence = 1, RotSpeed = NumberRange.new(-400, 400), Rotation = NumberRange.new(0, 360), Acceleration = Vector3.new(0, 9, 0),
		LockedToPart = false })
	-- The turning column it feeds.
	local column = Instance.new("Attachment")
	column.Name, column.Position, column.Parent = "Column", Vector3.new(0, 1, 0), disc
	emitter(column, { Name = "Column", Texture = SMOKE, Rate = 14 * scale, Lifetime = NumberRange.new(3.5, 4.5), Speed = NumberRange.new(16, 24),
		SpreadAngle = Vector2.new(10, 10), Size = NS({ NK(0, 8), NK(0.5, 22), NK(1, 34) }),
		Transparency = NS({ NK(0, 0.8), NK(0.25, 0.55), NK(1, 1) }), Color = CS(rgb(170, 182, 190), rgb(120, 130, 140)), LightInfluence = 0.7,
		RotSpeed = NumberRange.new(60, 140), Rotation = NumberRange.new(0, 360), Drag = 0.6, LockedToPart = false })
	-- Howl: one heard from the water (3D) and, while summoning, one carried through the whole basin (2D) that eases off once stilled.
	local howl = sound(Assets.Audio.AshenStairWind or Assets.Audio.Wind, disc, 0, 0.78, true)
	-- Both play on the Ambience bus, so speech and a boss score duck them, and both stay under unity gain: at the old
	-- 2.4 and 1.6 the files' -3 dBFS peaks went past full scale and clipped.
	howl.RollOffMode, howl.RollOffMinDistance, howl.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 60, 1300
	Audio.group(howl, "Ambience")
	howl:Play()
	self.Howl = howl
	local rise = if full then math.max(0.5, full - Workspace:GetServerTimeNow()) else 0.5
	self:Fade(howl, 0.65, rise)
	if full and self:Near() then
		local gust = sound(Assets.Audio.Wind, SoundService, 0, 0.7, true)
		Audio.group(gust, "Ambience")
		gust:Play()
		self.Gust = gust
		self:Fade(gust, 0.5, rise)
	end
	storm.Parent = Workspace
	self.Storm = storm
end

-- He steps out: the column falls and the wind dies over a few seconds.
function Controller.Collapse(self: any)
	local storm = self.Storm
	if not storm then return end
	for _, d in storm:GetDescendants() do
		if d:IsA("ParticleEmitter") then d.Rate = 0 end
	end
	self:Fade(self.Howl, 0, 3)
	self:Fade(self.Gust, 0, 2)
	self:Later(5, function() self:ClearStorm() end)
end

function Controller.ClearStorm(self: any)
	self:DestroySound(self.Howl)
	self:DestroySound(self.Gust)
	if self.Storm then self.Storm:Destroy() end
	self.Storm, self.Howl, self.Gust = nil, nil, nil
end

function Controller.Destroy(self: any)
	if not self.Connection then return end
	self.Connection:Disconnect()
	self.Woke:Disconnect()
	self.Connection = nil
	task.cancel(self.Watch)
	self:Cancel()
	self:ClearCrack()
	self:ClearStorm()
	self:StillSurface(false)
end

return Controller
