--!strict
-- Adapted from SanguineVFX_Overhaul's ring, pulse and branching energy shapes.
local Geometry = {}
local rng = Random.new()
-- A thread of light: soft across its width, even along its length (the swing ribbon's picture). It was a hard neon bar, which showed
-- beside the soft stroke as soon as that landed (Studio, version 829). `last`: its width at `b`, if not the same.
local GLOW = "rbxassetid://86438915917473"
local BAND, SOFT = "rbxassetid://139546609674187", 2.4 -- the picture fades toward its sides, so it is laid this much wider
function Geometry.line(ctx: any, group: Folder, a: Vector3, b: Vector3, width: number, color: Color3, duration: number, last: number?)
	if (b - a).Magnitude < 0.03 then return end
	local p = ctx:Part(group, "SanguineEnergyLine", Vector3.one * 0.1, CFrame.new(a), color)
	if not p then return end
	local from, to, thread = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	to.Position, from.Parent, to.Parent = b - a, p, p
	thread.Attachment0, thread.Attachment1, thread.FaceCamera, thread.Segments = from, to, true, 1
	thread.Texture, thread.TextureMode, thread.TextureSpeed = BAND, Enum.TextureMode.Stretch, 0
	thread.Color, thread.LightEmission, thread.LightInfluence = ColorSequence.new(color), 0.6, 0
	thread.Transparency, p.Transparency = NumberSequence.new(p.Transparency), 1 -- the player's reduced-flashes setting is already in it
	thread.Width0, thread.Width1, thread.Parent = width * SOFT, (last or width) * SOFT, p
	ctx:Tween(thread, duration, { Width0 = 0, Width1 = 0 })
end
function Geometry.pulse(ctx: any, group: Folder, position: Vector3, radius: number, color: Color3, duration: number)
	-- a soft swell of light, a little lopsided. It was a clean white ball, a disc in front of whoever was struck (the Monk's film, 24 Dec).
	local p = ctx:Part(group, "SanguinePulse", Vector3.one * 0.25, CFrame.new(position), color, 0.55)
	if not p then return end
	local e, size = Instance.new("ParticleEmitter"), math.clamp(radius * 2.6, 0.5, 14)
	e.Texture, e.Rate, e.Speed, e.Lifetime = GLOW, 0, NumberRange.new(0), NumberRange.new(duration)
	e.Color, e.LightEmission, e.LightInfluence, e.Rotation = ColorSequence.new(color), 0.8, 0, NumberRange.new(0, 360)
	e.Size, e.Squash = NumberSequence.new(size * 0.3, size), NumberSequence.new(rng:NextNumber(-0.5, 0.5))
	e.Transparency, p.Transparency, e.Parent = NumberSequence.new(p.Transparency, 1), 1, p -- the player's reduced-flashes setting is already in it
	e:Emit(1)
end
function Geometry.ring(ctx: any, group: Folder, cf: CFrame, radius: number, color: Color3, duration: number)
	-- Segmented rings preserve the demo's broken-energy silhouette without large opaque floors.
	local segments = 10
	for i = 1, segments do
		local angle = i * math.pi * 2 / segments
		local localPoint = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local from = cf * CFrame.new(localPoint * 0.4) * CFrame.Angles(0, -angle, 0)
		local p = ctx:Part(group, "SanguineRing", Vector3.new(0.12, 0.05, 0.15), from, color, 0.55)
		ctx:Tween(p, duration, { CFrame = cf * CFrame.new(localPoint * radius) * CFrame.Angles(0, -angle, 0),
			Size = Vector3.new(0.02, 0.02, math.max(0.15, radius * 0.4)), Transparency = 1 })
	end
end
function Geometry.lightning(ctx: any, group: Folder, a: Vector3, b: Vector3, color: Color3, duration: number)
	local previous = a
	for i = 1, 4 do
		local point = a:Lerp(b, i / 4)
		if i < 4 then point += Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3)) end
		Geometry.line(ctx, group, previous, point, 0.06, color, duration)
		previous = point
	end
end
function Geometry.forks(ctx: any, group: Folder, position: Vector3, radius: number, first: Color3, second: Color3)
	for i = 1, 3 do
		local angle = i * math.pi * 2 / 3
		local target = position + Vector3.new(math.cos(angle), 0.3, math.sin(angle)) * radius
		Geometry.lightning(ctx, group, position, target, if i % 2 == 0 then first else second, 0.22)
	end
end
return table.freeze(Geometry)
