-- Studio command (Edit data model of the sandbox only): builds the ground-slam dressing in STYL VFX Creator's format.
-- Workspace.StylVfxAuthoring.GroundSlam holds three invisible host parts (Windup, Impact, Recovery) at a slam point,
-- so STYL's VFX Creator can select and preview them (R emits the selection). The same layers are copied to
-- ReplicatedStorage.StylVfxProto.Templates.GroundSlam, where RobloxDraw reads them. Native emitters only: every
-- timing lives in STYL's Emit attributes. RimCount/RimShare are this prototype's own attributes (STYL ignores them).
-- Textures are client built-ins (rbxasset://textures/particles), so nothing is uploaded.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local CHIP = "rbxasset://textures/particles/SquareParticle.png"
local CENTRE = CFrame.new(0, 0.05, -18)

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

local function host(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CENTRE
	p.Parent = parent
	return p
end

local function point(name: string, parent: Instance, offset: CFrame, attrs: { [string]: any }?): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = offset
	for k, v in attrs or {} do
		a:SetAttribute(k, v)
	end
	a.Parent = parent
	return a
end

local function emitter(parent: Instance, name: string, props: { [string]: any }, emit: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Enabled = false
	for k, v in emit do
		e:SetAttribute(k, v)
	end
	e.Parent = parent
	return e
end

local authoring = workspace:FindFirstChild("StylVfxAuthoring") or Instance.new("Folder")
authoring.Name = "StylVfxAuthoring"
authoring.Parent = workspace
local old = authoring:FindFirstChild("GroundSlam")
if old then
	old:Destroy()
end
local model = Instance.new("Model")
model.Name = "GroundSlam"
model:SetAttribute("AuthoredRadius", 18)

-- Windup: the ground trembles along the edge; nothing rises inside the ring, so the fill stays clear.
local windup = host("Windup", model)
local rimDust = point("RimDust", windup, CFrame.new(0, 0.2, 0), { RimCount = 10, RimShare = 1 })
emitter(rimDust, "Tremble", {
	Texture = SMOKE,
	Color = ColorSequence.new(Color3.fromRGB(128, 108, 88)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = seq({ { 0, 0.6 }, { 1, 1.4 } }),
	Transparency = seq({ { 0, 0.55 }, { 1, 1 } }),
	Lifetime = NumberRange.new(0.5, 0.8),
	Speed = NumberRange.new(1, 2.5),
	SpreadAngle = Vector2.new(25, 25),
	Rate = 2,
	Drag = 2,
}, { EmitCount = 0, EmitDelay = 0.2, EmitDuration = 0.85 })
local pebbles = point("RimPebbles", windup, CFrame.new(0, 0.2, 0), { RimCount = 8, RimShare = 0.96 })
emitter(pebbles, "Hop", {
	Texture = CHIP,
	Color = ColorSequence.new(Color3.fromRGB(62, 54, 48)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = NumberSequence.new(0.22),
	Lifetime = NumberRange.new(0.35, 0.5),
	Speed = NumberRange.new(5, 8),
	SpreadAngle = Vector2.new(15, 15),
	Acceleration = Vector3.new(0, -60, 0),
	RotSpeed = NumberRange.new(-180, 180),
	Rotation = NumberRange.new(0, 360),
	Rate = 5,
}, { EmitCount = 1, EmitDelay = 0.3, EmitRepeat = 2, EmitRepeatDelay = 0.28 })

-- Impact: dust thrown up all round the rim, and chips out of the centre.
local impact = host("Impact", model)
local rimBurst = point("RimBurst", impact, CFrame.new(0, 0.3, 0), { RimCount = 12, RimShare = 1 })
emitter(rimBurst, "Throw", {
	Texture = SMOKE,
	Color = ColorSequence.new(Color3.fromRGB(150, 128, 104)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = seq({ { 0, 2 }, { 1, 4.5 } }),
	Transparency = seq({ { 0, 0.35 }, { 1, 1 } }),
	Lifetime = NumberRange.new(0.7, 1.1),
	Speed = NumberRange.new(10, 16),
	SpreadAngle = Vector2.new(30, 30),
	Drag = 4,
	Rate = 15,
}, { EmitCount = 3 })
local chips = point("Chips", impact, CFrame.new(0, 0.4, 0))
emitter(chips, "Debris", {
	Texture = CHIP,
	Color = ColorSequence.new(Color3.fromRGB(70, 60, 52)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = NumberSequence.new(0.45),
	Lifetime = NumberRange.new(0.6, 0.9),
	Speed = NumberRange.new(18, 28),
	SpreadAngle = Vector2.new(60, 60),
	Acceleration = Vector3.new(0, -60, 0),
	RotSpeed = NumberRange.new(-360, 360),
	Rotation = NumberRange.new(0, 360),
	Rate = 70,
}, { EmitCount = 14 })

-- Recovery: dust settles over the struck ground through the punish window.
local recovery = host("Recovery", model)
local settle = point("Settle", recovery, CFrame.new(0, 0.6, 0))
emitter(settle, "Settle", {
	Texture = SMOKE,
	Color = ColorSequence.new(Color3.fromRGB(140, 122, 100)),
	LightEmission = 0,
	LightInfluence = 1,
	Size = seq({ { 0, 4 }, { 1, 7 } }),
	Transparency = seq({ { 0, 0.6 }, { 1, 1 } }),
	Lifetime = NumberRange.new(1, 1.4),
	Speed = NumberRange.new(1, 2),
	SpreadAngle = Vector2.new(180, 180),
	Rate = 30,
}, { EmitCount = 6, EmitDelay = 0.05 })

model.Parent = authoring

local templates = ReplicatedStorage:WaitForChild("StylVfxProto"):WaitForChild("Templates")
local previous = templates:FindFirstChild("GroundSlam")
if previous then
	previous:Destroy()
end
local copy = model:Clone()
copy.Parent = templates

local emitters, attachments = 0, 0
for _, d in copy:GetDescendants() do
	if d:IsA("ParticleEmitter") then
		emitters += 1
	elseif d:IsA("Attachment") then
		attachments += 1
	end
end
return string.format("GroundSlam template: %d emitters on %d attachments; authoring copy at %s", emitters, attachments, model:GetFullName())
