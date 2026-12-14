--!strict
-- The healing flask (styl-vfx coverage B5, 12 Dec 2026). While a fighter drinks (the server's HealDrink cue, the Recovery
-- state it entered), a thin jade mist rises off the chest; when the heal lands at the drink's end, a slow column of pale
-- motes lifts off the body and thins out. Lit, low emission and slow to rise, so it reads as warmth, not a flash
-- (EffectsPreference: nothing brightens faster than MinRamp). Every drinker in view, the player and the party alike.
local Workspace = game:GetService("Workspace")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Assets = require(Shared.Shared.PresentationAssets) :: any
local Comfort = require(Shared.Shared.EffectsPreference) :: any

local FlaskFx = {}

local CULL = 110
local JADE = ColorSequence.new(Color3.fromRGB(96, 168, 118), Color3.fromRGB(188, 206, 142)) -- deep enough to read on snow (agy, 12 Dec)
local mistSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 2.8) })
local mistFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
local moteSize = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26), NumberSequenceKeypoint.new(1, 0.08) })
local moteFade = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.3), NumberSequenceKeypoint.new(1, 1) })

local function emitter(at: Attachment, name: string, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color, e.LightInfluence, e.LightEmission = name, texture, JADE, 1, 0.2
	e.EmissionDirection, e.Rotation, e.RotSpeed = Enum.NormalId.Top, NumberRange.new(0, 360), NumberRange.new(-40, 40)
	e.Parent = at
	return e
end

-- One drink: `root` the drinker's root part, `duration` the drink, `landsIn` seconds until the heal lands.
function FlaskFx.drink(root: BasePart, duration: number, landsIn: number)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - root.Position).Magnitude > CULL then return end
	local at = Instance.new("Attachment")
	at.Name, at.Position = "AsuraFlask", Vector3.new(0, 0.6, 0)
	at.Parent = root
	local mist = emitter(at, "FlaskMist", Assets.Textures.Smoke)
	mist.Size, mist.Transparency, mist.Lifetime = mistSize, mistFade, NumberRange.new(0.8, 1.2)
	-- film E (agy 15 Dec): the mist sat in a dot over the pool; thrown wider so it fills the pool round the body
	mist.Speed, mist.SpreadAngle, mist.Drag, mist.Acceleration = NumberRange.new(1.2, 2.6), Vector2.new(80, 80), 1.2, Vector3.new(0, 1.2, 0)
	mist.Rate = if Comfort.reduced() then 6 else 14
	-- a soft jade light pool on the drinker, ramped in and out slower than MinRamp so it warms, never flashes
	local glow = Instance.new("PointLight")
	glow.Name, glow.Color, glow.Range, glow.Brightness, glow.Shadows = "FlaskGlow", Color3.fromRGB(140, 210, 150), 9, 0, false
	glow.Parent = at
	TweenService:Create(glow, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { Brightness = if Comfort.reduced() then 0.4 else 0.9 }):Play()
	task.delay(math.max(0.6, landsIn + 0.8), function()
		if glow.Parent then TweenService:Create(glow, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Brightness = 0 }):Play() end
	end)
	task.delay(math.max(0, landsIn), function()
		if not at.Parent then return end
		mist.Enabled = false
		local motes = emitter(at, "FlaskMotes", Assets.Textures.GithubSpark)
		motes.Size, motes.Transparency, motes.Lifetime = moteSize, moteFade, NumberRange.new(1, 1.6)
		motes.Speed, motes.SpreadAngle, motes.Drag, motes.Acceleration = NumberRange.new(1.5, 3), Vector2.new(35, 35), 1.5, Vector3.new(0, 2, 0)
		motes.Rate, motes.Enabled = 0, false
		motes:Emit(if Comfort.reduced() then 10 else 24)
	end)
	-- shortcut: an interrupted drink keeps its mist until the drink's end, the server sends no cancel cue; add one if it reads wrong.
	Debris:AddItem(at, math.max(duration, landsIn) + 1.8)
end

function FlaskFx.start(state: any): () -> ()
	return state:OnCue(function(cue: any)
		if cue.Kind ~= "HealDrink" then return end
		local entity = state:Get(cue.Source)
		local data = cue.Data
		if not entity or not entity.Root or type(data.duration) ~= "number" or type(data.completeAt) ~= "number" then return end
		FlaskFx.drink(entity.Root, data.duration, data.completeAt - Workspace:GetServerTimeNow())
	end)
end

return FlaskFx
