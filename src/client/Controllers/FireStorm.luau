--!strict
-- The Blazing Sun blast as the reference shows it: the camera is inside the explosion. Glowing flame
-- puffs and spark streaks boil up a few studs in front of the lens, flame particles roar through,
-- and a blur pass plus a mood-tier grade soften it into a warm solarized look. The grade routes
-- through ImpactFrame's mood tier (eased in and out over >= MoodMinRamp, capped at MoodLuminanceCap),
-- blur/puffs/sparks fade cleanly at both ends, and sparks drift continuously instead of jumping.
-- Caster only; reduced flashes keeps the fire and scales the mood grade.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Assets = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.PresentationAssets)
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Screen = require(script.Parent.ImpactFrame)
local Storm = {}

local rgb = Color3.fromRGB
local HOT = { rgb(255, 252, 225), rgb(255, 240, 120), rgb(255, 214, 60) }
local BODY = { rgb(255, 160, 40), rgb(250, 115, 25), rgb(225, 95, 28), rgb(160, 72, 22), rgb(60, 26, 10) }
local PEAK_GRADE = table.freeze({ Brightness = 0.45, Contrast = 0.55, Saturation = 0.35, TintColor = Color3.new(1, 0.98, 0.92) })
local COOL_GRADE = table.freeze({ Brightness = 0.08, Contrast = 0.30, Saturation = -0.10, TintColor = Color3.new(1, 0.91, 0.76) })
local NEUTRAL_GRADE = table.freeze({ Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

type Puff = { Part: BasePart, X: number, Y: number, Depth: number, Speed: number, Size: number }

local function pick(list: { Color3 }): Color3 return list[math.random(1, #list)] end

local function smoothstep(u: number): number
	local c = math.clamp(u, 0, 1)
	return 0.5 - 0.5 * math.cos(c * math.pi)
end

local function respawn(p: Puff, heat: number, bottom: boolean)
	p.X, p.Y = (math.random() - 0.5) * 2.2, if bottom then -1.3 - math.random() * 0.4 else (math.random() - 0.5) * 2.4
	p.Depth, p.Speed, p.Size = 4 + math.random() * 4, 1.2 + math.random() * 2.2, 1.8 + math.random() * 3.8
	p.Part.Color = if math.random() < 0.15 + heat * 0.7 then pick(HOT) else pick(BODY)
end

-- `seconds` of storm around `camera`. Returns nothing; everything leaves with `trove`.
function Storm.engulf(trove: Kit.Trove, seconds: number)
	local camera = Workspace.CurrentCamera
	if trove.Dead or not camera then return end
	local ramp = Effects.MoodMinRamp
	local duration = math.max(seconds, ramp * 2)
	local folder = Kit.folder(trove, "BlazingSunStorm")
	local puffs: { Puff } = {}
	for n = 1, 34 do
		local part = Kit.part(folder, "FlamePuff", HOT[1], Vector3.one, CFrame.identity, Enum.PartType.Ball)
		part.Transparency = 1
		local p: Puff = { Part = part, X = 0, Y = 0, Depth = 5, Speed = 1, Size = 1 }
		respawn(p, 1, false)
		puffs[n] = p
	end
	local sparks: { BasePart } = {}
	for n = 1, 18 do
		local s = Kit.part(folder, "SparkStreak", if n % 3 == 0 then HOT[1] else HOT[2], Vector3.new(0.05, 0.05, 2), CFrame.identity)
		s.Transparency = 1
		sparks[n] = s
	end
	-- Most of the storm is soft flame-texture particles pouring up through a sheet just past the lens,
	-- over dark smoke that gives the fire its holes and depth (the neon puffs only add heat).
	local roar = Kit.part(folder, "StormSheet", HOT[2], Vector3.new(18, 12, 3), CFrame.identity)
	roar.Transparency = 1
	local flames = Kit.emitter(roar, { Texture = Assets.Textures.GithubFlame, Color = ColorSequence.new(HOT[1], HOT[3]), Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(0.4, 7), NumberSequenceKeypoint.new(1, 4) }), Rate = 260,
		Lifetime = NumberRange.new(0.35, 0.7), Speed = NumberRange.new(5, 11), Spread = 25, Accel = Vector3.new(0, 14, 0), Light = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.05), NumberSequenceKeypoint.new(1, 1) }) })
	flames.Shape, flames.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.NormalId.Top
	local smoke = Kit.emitter(roar, { Texture = Assets.Textures.GithubSmoke, Color = ColorSequence.new(rgb(150, 74, 24), rgb(40, 18, 8)), Size = NumberSequence.new(4, 9), Rate = 30,
		Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(3, 6), Spread = 30, Accel = Vector3.new(0, 6, 0), Light = 0,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.25), NumberSequenceKeypoint.new(1, 1) }) })
	smoke.Shape, smoke.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.NormalId.Top
	local tint = 0
	local blur = Instance.new("BlurEffect")
	blur.Name, blur.Size, blur.Parent = "AsuraSkillStormBlur", 0, Lighting
	local blurClosed = false
	local function closeBlur()
		if blurClosed then return end
		blurClosed = true
		if not blur.Parent then return end
		if blur.Size <= 1e-3 then
			blur:Destroy()
			return
		end
		TweenService:Create(blur, TweenInfo.new(ramp, SMOOTH, BOTH_ENDS), { Size = 0 }):Play()
		task.delay(ramp, function()
			if blur.Parent then blur:Destroy() end
		end)
	end
	Kit.add(trove, closeBlur)

	-- Route the storm's colour grade through ImpactFrame's mood tier so it eases in/out over >= 0.40 s
	-- and stays inside MoodLuminanceCap (0.55) instead of snapping to Brightness = +0.45.
	local grade = Screen.grade(trove)
	Screen.settle(trove, grade, PEAK_GRADE, ramp)
	local coolAt = math.max(Effects.MoodMinHold, duration * 0.45)
	if coolAt < duration - ramp then
		Kit.after(trove, coolAt, function()
			Screen.settle(trove, grade, COOL_GRADE, math.max(ramp, (duration - ramp) - coolAt))
		end)
	end
	Kit.after(trove, math.max(Effects.MoodMinHold, duration - ramp), function()
		Screen.settle(trove, grade, NEUTRAL_GRADE, ramp)
	end)

	local start = os.clock()
	local name = "AsuraSkillStorm" .. math.random(1, 1e6)
	local unbound = false
	local function unbind()
		if unbound then return end
		unbound = true
		RunService:UnbindFromRenderStep(name)
	end
	Kit.add(trove, unbind)
	-- After the cinema director (Camera + 5) so the storm sits on this frame's camera, never a frame late.
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 6, function(dt: number)
		local t = os.clock() - start
		local heat = math.clamp(1 - t / (duration * 0.55), 0, 1)
		local fadeIn = smoothstep(t / ramp)
		local fadeOut = smoothstep((duration - t) / ramp)
		local env = math.min(fadeIn, fadeOut)
		local fade = 1 - env
		local view = camera.CFrame
		local parts: { BasePart } = {}
		local frames: { CFrame } = {}
		for _, p in puffs do
			p.Y += p.Speed * dt
			if p.Y > 1.4 then respawn(p, heat, true) end
			local wobble = math.sin(t * 6 + p.Depth * 3) * 0.08
			local scale = p.Depth * math.tan(math.rad(camera.FieldOfView / 2))
			local size = p.Size * (0.75 + 0.25 * math.sin(t * 9 + p.X * 5))
			p.Part.Size = Vector3.new(size, size * 1.35, size * 0.6)
			p.Part.Transparency = 1 - 0.8 * env
			table.insert(parts, p.Part)
			table.insert(frames, view * CFrame.new((p.X + wobble) * scale * 1.7, p.Y * scale, -p.Depth))
		end
		for n, s in sparks do
			-- Smooth continuous drift (replaces 12 Hz stepped math.floor jumps).
			local seed = n * 13.7 + (t * 2 + n) * 0.37
			local x, y = (math.noise(seed, 1) * 2) * 3, (math.noise(seed, 2) * 2) * 2
			table.insert(parts, s)
			table.insert(frames, view * CFrame.new(x, y, -3 - (n % 4)) * CFrame.Angles(math.rad(90 + math.noise(seed, 3) * 50), 0, math.rad(math.noise(seed, 4) * 40)))
			s.Transparency = fade
		end
		table.insert(parts, roar)
		table.insert(frames, view * CFrame.new(0, -3, -6))
		tint += dt
		if tint > 0.1 then -- the particles cool with the heat and thin as the storm burns out
			tint = 0
			flames.Color = if heat > 0.5 then ColorSequence.new(HOT[1], HOT[3]) else ColorSequence.new(HOT[3], BODY[3])
			flames.Rate, smoke.Rate = 260 * env, 30 * env + 10 * (1 - heat) * env
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		blur.Size = 9 * env
	end)
	Kit.after(trove, duration, function()
		unbind()
		folder:Destroy()
		closeBlur()
	end)
end

return table.freeze(Storm)
