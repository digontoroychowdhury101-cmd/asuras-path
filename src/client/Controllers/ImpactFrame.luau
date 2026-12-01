--!strict
-- Screen-space layer for the showcase sorceries: a colour grade per cast and 2D anime impact frames
-- (sunburst discs, radial speed lines, the caster's silhouette with a coloured rim). Local caster only.
-- Nothing here may flash or strobe. Grades and impact frames share one luminance budget
-- (EffectsPreference.LuminanceCap). Every grade change is one eased tween, scaled to what the budget
-- has left, so overlapping casts never stack past it, and reduced flashes scales every channel.
-- Impact frames are faint ink overlays, built once and faded in and out on one envelope.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Screen = {}

local rgb = Color3.fromRGB
Screen.Yellow = rgb(251, 252, 29)
Screen.Pale = rgb(255, 245, 157)
Screen.Ink = rgb(15, 2, 2)
local WHITE = Color3.new(1, 1, 1)

-- Each spell's frame and its negative. Frames press these colours into ink and never fill the
-- screen, so they leave `Back` unused.
export type Palette = { Back: Color3, Rings: { Color3 }, Lines: Color3, Body: Color3, Rim: Color3, Flat: boolean? }
Screen.Palettes = table.freeze({
	Fire = { Back = rgb(255, 140, 0), Rings = { Screen.Yellow, Screen.Pale, WHITE }, Lines = Screen.Ink, Body = Screen.Ink, Rim = rgb(150, 12, 10) },
	FireNegative = { Back = Screen.Ink, Rings = { rgb(120, 8, 6), rgb(255, 69, 0), Screen.Yellow }, Lines = Screen.Pale, Body = WHITE, Rim = rgb(255, 69, 0), Flat = true },
	Celestial = { Back = rgb(6, 12, 30), Rings = { rgb(0, 120, 140), rgb(0, 255, 255), WHITE }, Lines = WHITE, Body = Screen.Ink, Rim = rgb(255, 170, 0) },
	CelestialNegative = { Back = WHITE, Rings = { rgb(190, 250, 255), rgb(120, 230, 240), WHITE }, Lines = rgb(4, 20, 40), Body = rgb(4, 8, 18), Rim = rgb(0, 200, 210) },
})

type Grade = { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 }
type State = { Want: Grade, Move: number }
local NEUTRAL: Grade = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE }
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

-- Luminance that each live grade and frame holds from the shared cap.
local held: { [Instance]: number } = {}
-- Grades made by Screen.grade that are still live; settle and pulse drive only these.
local grades: { [ColorCorrectionEffect]: State } = {}

-- What the cap leaves once every live effect except `owner` is counted.
local function room(owner: Instance?): number
	local used = 0
	for other, amount in held do
		if other ~= owner then used += amount end
	end
	return math.max(0, Effects.LuminanceCap - used)
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) ~= math.huge
end

-- `base` with every channel that `goal` names replaced (a goal may name only some of them).
local function merged(base: Grade, goal: { [string]: any }): Grade
	return {
		Brightness = if finite(goal.Brightness) then goal.Brightness else base.Brightness,
		Contrast = if finite(goal.Contrast) then goal.Contrast else base.Contrast,
		Saturation = if finite(goal.Saturation) then goal.Saturation else base.Saturation,
		TintColor = if typeof(goal.TintColor) == "Color3" then goal.TintColor else base.TintColor,
	}
end

-- The tween goal that takes every channel `share` of the way from neutral toward `want`.
local function toward(want: Grade, share: number): { [string]: any }
	return {
		Brightness = want.Brightness * share,
		Contrast = want.Contrast * share,
		Saturation = want.Saturation * share,
		TintColor = WHITE:Lerp(want.TintColor, share),
	}
end

-- Moves a live grade toward `want` on one eased tween, scaled down until the budget holds; reduced
-- flashes keeps its share of every channel. While it moves, the grade holds the larger of its old
-- and new cost, and it settles to the new cost when the tween completes. Returns the move's number,
-- or nil when the grade or its cast has ended.
local function move(trove: Kit.Trove, cc: ColorCorrectionEffect, want: Grade, seconds: number): number?
	local state = grades[cc]
	if trove.Dead or not state then return nil end
	local amplitude = Effects.gradeAmplitude(want)
	local share = (if amplitude > 0 then math.min(1, room(cc) / amplitude) else 1) * Effects.flash(1)
	local cost = amplitude * share
	state.Want = want
	state.Move += 1
	local number = state.Move
	held[cc] = math.max(held[cc] or 0, cost)
	local tween = Kit.tween(trove, cc, math.max(Effects.MinRamp, seconds), toward(want, share), SMOOTH, BOTH_ENDS)
	tween.Completed:Connect(function(playback: Enum.PlaybackState)
		if playback == Enum.PlaybackState.Completed and grades[cc] == state and state.Move == number then
			held[cc] = cost
		end
	end)
	return number
end

-- A neutral colour grade for one cast. Ending the cast eases it back to neutral before removing it,
-- so a grade never cuts out.
function Screen.grade(trove: Kit.Trove): ColorCorrectionEffect
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AsuraSkillGrade"
	grades[cc], held[cc] = { Want = NEUTRAL, Move = 0 }, 0
	cc.Parent = Lighting
	Kit.add(trove, function()
		grades[cc] = nil
		TweenService:Create(cc, TweenInfo.new(Effects.MinRamp, SMOOTH, BOTH_ENDS), toward(NEUTRAL, 1)):Play()
		task.delay(Effects.MinRamp, function()
			held[cc] = nil
			cc:Destroy()
		end)
	end)
	return cc
end

-- Eases to `goal`, holds it for `hold` seconds, then eases back to neutral over `fade` seconds.
-- No leg is quicker than the shared minimum ramp.
function Screen.pulse(trove: Kit.Trove, cc: ColorCorrectionEffect, goal: { [string]: any }, hold: number, fade: number)
	local number = move(trove, cc, merged(NEUTRAL, goal), Effects.MinRamp)
	if not number then return end
	Kit.after(trove, Effects.MinRamp + math.max(0, hold), function()
		local state = grades[cc]
		if state and state.Move == number then move(trove, cc, NEUTRAL, fade) end
	end)
end

-- Eases the grade toward `goal` and leaves it there (void dimming, stance tension).
function Screen.settle(trove: Kit.Trove, cc: ColorCorrectionEffect, goal: { [string]: any }, seconds: number)
	local state = grades[cc]
	if state then move(trove, cc, merged(state.Want, goal), seconds) end
end

-- The caster drawn in a ViewportFrame exactly where they stand on screen, tinted `tint`. Returns
-- the frame, or nil when the model cannot be cloned.
local function silhouette(parent: Instance, model: Model, view: CFrame, fov: number, tint: Color3, scale: number, z: number, flat: boolean?): ViewportFrame?
	local viewport = Instance.new("ViewportFrame")
	viewport.Size, viewport.AnchorPoint = UDim2.fromScale(scale, scale), Vector2.new(0.5, 0.5)
	viewport.Position, viewport.BackgroundTransparency, viewport.ZIndex = UDim2.fromScale(0.5, 0.5), 1, z
	viewport.Ambient, viewport.LightColor, viewport.ImageColor3 = WHITE, WHITE, tint
	local camera = Instance.new("Camera")
	camera.CFrame, camera.FieldOfView, camera.Parent = view, fov, viewport
	viewport.CurrentCamera = camera
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local was = model.Archivable
	model.Archivable = true
	local clone = model:Clone()
	model.Archivable = was
	if not clone then return nil end
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("GuiBase") or d:IsA("Constraint") or d:IsA("Beam") then
			d:Destroy()
		elseif flat and (d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("Clothing")) then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			if flat then d.Color, d.Material = WHITE, Enum.Material.Neon end
		end
	end
	clone.Parent = world
	viewport.Parent = parent
	return viewport
end

local LAYERS = 6 -- most frame layers that can overlap one pixel: three discs, a speed line, two silhouettes

-- A palette colour pressed into ink, so no frame layer is ever bright.
local function ink(color: Color3): Color3
	return Screen.Ink:Lerp(color, 0.2)
end

type Layer = { Object: GuiObject, Property: string }

-- Impact frame over `seconds` in `palette`: sunburst discs, radial speed lines and the caster's
-- silhouette with a coloured rim, as a faint ink overlay. No backdrop: a full-screen fill would change
-- every pixel at once. The layers are built once, never re-cut, and fade in and out together on one
-- envelope; stacked, they stay within the budget the grades leave, even over white. Reduced flashes
-- keeps a share of the opacity.
function Screen.frame(trove: Kit.Trove, model: Model, seconds: number, palette: Palette)
	local player = Players.LocalPlayer
	local camera = Workspace.CurrentCamera
	local budget = room(nil) * Effects.flash(1)
	if trove.Dead or not player or not camera or budget <= 0 then return end
	local opacity = budget / Effects.Steepest / LAYERS
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "AsuraImpactFrame", true, 60, false
	held[gui] = budget
	local layers: { Layer } = {}
	for n, ring in { 1.9, 1.15, 0.55 } do
		local disc = Instance.new("Frame")
		disc.AnchorPoint, disc.Position, disc.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(ring, ring)
		disc.BackgroundColor3, disc.BackgroundTransparency, disc.BorderSizePixel, disc.ZIndex = ink(palette.Rings[n]), 1, 0, 1 + n
		local aspect, corner = Instance.new("UIAspectRatioConstraint"), Instance.new("UICorner")
		aspect.DominantAxis, aspect.Parent, corner.CornerRadius, corner.Parent = Enum.DominantAxis.Height, disc, UDim.new(0.5, 0), disc
		disc.Parent = gui
		table.insert(layers, { Object = disc, Property = "BackgroundTransparency" })
	end
	local size = camera.ViewportSize
	local reach = size.Magnitude * 0.5
	for n = 1, 48 do
		local angle = (n / 48) * math.pi * 2 + (math.random() - 0.5) * 0.12
		local length = reach * (0.5 + math.random() * 0.5)
		local mid = size / 2 + Vector2.new(math.cos(angle), math.sin(angle)) * (reach - length / 2)
		local line = Instance.new("Frame")
		line.AnchorPoint, line.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(length, 2 + math.random() * 8)
		line.Position, line.Rotation = UDim2.fromOffset(mid.X, mid.Y), math.deg(angle)
		line.BackgroundColor3, line.BackgroundTransparency, line.BorderSizePixel, line.ZIndex = ink(palette.Lines), 1, 0, 6
		local fade = Instance.new("UIGradient") -- clear at the inner end, so lines add nothing where they converge
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.6), NumberSequenceKeypoint.new(1, 0) })
		fade.Parent = line
		line.Parent = gui
		table.insert(layers, { Object = line, Property = "BackgroundTransparency" })
	end
	for _, spec in { { Tint = palette.Rim, Scale = 1.03, Z = 7 }, { Tint = palette.Body, Scale = 1, Z = 8 } } do
		local view = silhouette(gui, model, camera.CFrame, camera.FieldOfView, ink(spec.Tint), spec.Scale, spec.Z, palette.Flat)
		if view then
			view.ImageTransparency = 1
			table.insert(layers, { Object = view, Property = "ImageTransparency" })
		end
	end
	local rise = math.max(Effects.MinRamp, seconds * 0.3)
	local fall = math.max(Effects.MinRamp, seconds * 0.4)
	local closed = false
	-- Fades every layer out together, then removes the frame and returns its share of the budget.
	local function close(fade: number)
		if closed then return end
		closed = true
		local info = TweenInfo.new(fade, SMOOTH, BOTH_ENDS)
		for _, layer in layers do TweenService:Create(layer.Object, info, { [layer.Property] = 1 }):Play() end
		task.delay(fade, function()
			held[gui] = nil
			gui:Destroy()
		end)
	end
	Kit.add(trove, function() close(Effects.MinRamp) end) -- ending the cast fades the frame out, never cuts it
	for _, layer in layers do
		Kit.tween(trove, layer.Object, rise, { [layer.Property] = 1 - opacity }, SMOOTH, BOTH_ENDS)
	end
	Kit.after(trove, math.max(rise, seconds - fall), function() close(fall) end)
	gui.Parent = player:FindFirstChildOfClass("PlayerGui")
end

Screen.silhouette = silhouette -- the caster drawn exactly where they stand, for other 2D layers

return table.freeze(Screen)
