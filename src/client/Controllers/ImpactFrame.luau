--!strict
-- Screen-space layer for the showcase sorceries: a colour grade per cast and 2D anime impact frames
-- (sunburst discs, radial speed lines, the caster's silhouette with a coloured rim). Local caster only.
-- Nothing here may flash or strobe. Effects split into two tiers:
-- 1. Flash tier (Screen.pulse, Screen.frame, Screen.reserve): shares EffectsPreference.LuminanceCap
--    (0.05) with eased ramps >= EffectsPreference.MinRamp (0.35 s).
-- 2. Mood tier (Screen.settle): shares EffectsPreference.MoodLuminanceCap (0.55) with eased ramps
--    >= EffectsPreference.MoodMinRamp (0.40 s), MoodMinHold (1.0 s) before reversing luminance
--    direction, and neutral/daylight red ratio <= EffectsPreference.MoodRedCeiling (0.75).
-- Every grade move is also measured from the effect's current values so a single move cannot swing
-- past its tier cap.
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
type State = { Want: Grade, Move: number, Dir: number, DirAt: number }
local NEUTRAL: Grade = { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE }
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

-- Flash-tier luminance held by live pulses, impact frames and flash reservations (<= LuminanceCap).
local held: { [any]: number } = {}
-- Mood-tier luminance held by live slow settles (<= MoodLuminanceCap).
local moodHeld: { [any]: number } = {}
-- Grades made by Screen.grade that are still live; settle and pulse drive only these.
local grades: { [ColorCorrectionEffect]: State } = {}

-- What the flash cap leaves once every live flash effect except `owner` is counted.
local function room(owner: any?): number
	local used = 0
	for other, amount in held do
		if other ~= owner then used += amount end
	end
	return math.max(0, Effects.LuminanceCap - used)
end

-- What the mood cap leaves once every live mood grade except `owner` is counted.
local function moodRoom(owner: any?): number
	local used = 0
	for other, amount in moodHeld do
		if other ~= owner then used += amount end
	end
	return math.max(0, Effects.MoodLuminanceCap - used)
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

local function currentOf(cc: ColorCorrectionEffect): Grade
	return {
		Brightness = cc.Brightness,
		Contrast = cc.Contrast,
		Saturation = cc.Saturation,
		TintColor = cc.TintColor,
	}
end

-- The tween goal that takes every channel `share` of the way from neutral toward `want`.
local function toward(want: Grade, share: number): Grade
	return {
		Brightness = want.Brightness * share,
		Contrast = want.Contrast * share,
		Saturation = want.Saturation * share,
		TintColor = WHITE:Lerp(want.TintColor, share),
	}
end

local function lerpGrade(a: Grade, b: Grade, u: number): Grade
	return {
		Brightness = a.Brightness + (b.Brightness - a.Brightness) * u,
		Contrast = a.Contrast + (b.Contrast - a.Contrast) * u,
		Saturation = a.Saturation + (b.Saturation - a.Saturation) * u,
		TintColor = a.TintColor:Lerp(b.TintColor, u),
	}
end

local function diffGrade(a: Grade, b: Grade): { [string]: any }
	return {
		Brightness = b.Brightness - a.Brightness,
		Contrast = b.Contrast - a.Contrast,
		Saturation = b.Saturation - a.Saturation,
		TintColor = Color3.new(
			1 - math.abs(b.TintColor.R - a.TintColor.R),
			1 - math.abs(b.TintColor.G - a.TintColor.G),
			1 - math.abs(b.TintColor.B - a.TintColor.B)
		),
	}
end

-- Flash-tier move (Screen.pulse): scales `want` to fit the remaining flash room, then clamps the
-- single-move step from `cc`'s current values so switching from brightening to darkening cannot
-- exceed LuminanceCap in one tween.
local function moveFlash(trove: Kit.Trove, cc: ColorCorrectionEffect, want: Grade, seconds: number): number?
	local state = grades[cc]
	if trove.Dead or not state then return nil end
	local current = currentOf(cc)
	local amplitude = Effects.gradeAmplitude(want)
	local share = (if amplitude > 0 then math.min(1, room(cc) / amplitude) else 1) * Effects.flash(1)
	local target = toward(want, share)
	local stepLimit = Effects.LuminanceCap * Effects.flash(1)
	local stepAmp = Effects.gradeAmplitude(diffGrade(current, target))
	if stepAmp > stepLimit and stepAmp > 0 then
		target = lerpGrade(current, target, stepLimit / stepAmp)
	end
	local cost = Effects.gradeAmplitude(target)
	state.Want = want
	state.Move += 1
	local number = state.Move
	moodHeld[cc] = nil
	held[cc] = math.max(held[cc] or 0, cost)
	local tween = Kit.tween(trove, cc, math.max(Effects.MinRamp, seconds), target :: any, SMOOTH, BOTH_ENDS)
	tween.Completed:Connect(function(playback: Enum.PlaybackState)
		if playback == Enum.PlaybackState.Completed and grades[cc] == state and state.Move == number then
			held[cc] = cost
		end
	end)
	return number
end

-- Each moodDelta call checks 3,375 probes (about 0.65 ms on a desktop CPU, several times that on a
-- phone), so the mood search below keeps its calls few.
local SEARCH_STEPS = 10 -- bisection steps: a share is found to within 1/1024 of its grade's full look
local PATH_POINTS = table.freeze({ 0.125, 0.25, 0.375, 0.5, 0.625, 0.75, 0.875 })
-- moodShare by its exact inputs. A cast repeats the same grades from the same states, so only the
-- first cast searches. The memo is emptied if it ever holds MEMO_LIMIT entries.
local MEMO_LIMIT = 64
local shareMemo: { [string]: number } = {}
local memoCount = 0

local function gradeKey(g: Grade): string
	local tint = g.TintColor
	return string.format("%.17g/%.17g/%.17g/%.17g/%.17g/%.17g", g.Brightness, g.Contrast, g.Saturation, tint.R, tint.G, tint.B)
end

-- The largest share in [0, top] for which `test` holds, to within top / 2^SEARCH_STEPS.
local function largest(test: (number) -> boolean, top: number): number
	if test(top) then return top end
	local lo, hi = 0, top
	for _ = 1, SEARCH_STEPS do
		local mid = (lo + hi) * 0.5
		if test(mid) then lo = mid else hi = mid end
	end
	return lo
end

-- Finds the largest share in [0, 1] of `want` whose modelled worst-pixel delta fits within `avail`,
-- whose neutral/daylight red ratio stays within MoodRedCeiling, whose single-move step from
-- `current` stays within MoodLuminanceCap, and whose tween midpoint stays within `midCap`.
-- The search uses the first two checks, one model pass each. The step and path checks take two
-- passes and seven, so they run once on the answer. Only an answer that fails them is searched
-- again with every check.
local function moodShare(want: Grade, current: Grade, avail: number): number
	if avail <= 0 then return 0 end
	local key = gradeKey(want) .. "|" .. gradeKey(current) .. "|" .. string.format("%.17g", avail)
	local known = shareMemo[key]
	if known then return known end
	local currentDelta = Effects.moodDelta(current)
	local midCap = math.max(avail, currentDelta)
	local function inRoom(share: number): boolean
		local delta, redRatio = Effects.moodDelta(toward(want, share))
		return delta <= avail + 1e-7 and redRatio <= Effects.MoodRedCeiling + 1e-7
	end
	local function onPath(share: number): boolean
		local candidate = toward(want, share)
		if Effects.moodDelta(candidate, current) > Effects.MoodLuminanceCap + 1e-7 then
			return false
		end
		if share > 0 and currentDelta > 1e-6 then
			for _, u in PATH_POINTS do
				if Effects.moodDelta(lerpGrade(current, candidate, u)) > midCap + 1e-7 then
					return false
				end
			end
		end
		return true
	end
	local share = largest(inRoom, 1)
	if not onPath(share) then
		share = largest(function(s: number): boolean
			return inRoom(s) and onPath(s)
		end, share)
	end
	if memoCount >= MEMO_LIMIT then
		table.clear(shareMemo)
		memoCount = 0
	end
	shareMemo[key] = share
	memoCount += 1
	return share
end

-- Mood-tier move (Screen.settle): uses the display-space model and enforces MoodLuminanceCap,
-- MoodMinRamp, MoodRedCeiling, MoodMinHold reversal cooldown, and single-move step cap from current.
local function moveMood(trove: Kit.Trove, cc: ColorCorrectionEffect, want: Grade, seconds: number): number?
	local state = grades[cc]
	if trove.Dead or not state then return nil end
	local current = currentOf(cc)
	local _, _, signedMove = Effects.moodDelta(want, current)
	local newDir = if signedMove > 1e-4 then 1 elseif signedMove < -1e-4 then -1 else 0
	if newDir ~= 0 and state.Dir ~= 0 and newDir ~= state.Dir then
		local elapsed = os.clock() - state.DirAt
		if elapsed < Effects.MoodMinHold - 1e-6 then
			state.Move += 1
			local number = state.Move
			local waitFor = Effects.MoodMinHold - elapsed
			Kit.after(trove, waitFor, function()
				if grades[cc] == state and state.Move == number then
					moveMood(trove, cc, want, seconds)
				end
			end)
			return number
		end
	end
	local avail = moodRoom(cc)
	local baseShare = moodShare(want, current, avail)
	local share = baseShare * Effects.flash(1)
	local target = toward(want, share)
	-- Also clamp the post-ReducedFlashes step from `current` against MoodLuminanceCap.
	local stepDelta = Effects.moodDelta(target, current)
	if stepDelta > Effects.MoodLuminanceCap + 1e-7 then
		local lo, hi = 0, 1
		for _ = 1, SEARCH_STEPS do
			local mid = (lo + hi) * 0.5
			if Effects.moodDelta(lerpGrade(current, target, mid), current) <= Effects.MoodLuminanceCap then
				lo = mid
			else
				hi = mid
			end
		end
		target = lerpGrade(current, target, lo)
	end
	local cost = Effects.moodDelta(target)
	state.Want = want
	state.Move += 1
	local number = state.Move
	if newDir ~= 0 then
		state.Dir = newDir
		state.DirAt = os.clock()
	end
	held[cc] = nil
	moodHeld[cc] = math.max(moodHeld[cc] or 0, cost)
	local tween = Kit.tween(trove, cc, math.max(Effects.MoodMinRamp, seconds), target :: any, SMOOTH, BOTH_ENDS)
	tween.Completed:Connect(function(playback: Enum.PlaybackState)
		if playback == Enum.PlaybackState.Completed and grades[cc] == state and state.Move == number then
			moodHeld[cc] = cost
		end
	end)
	return number
end

-- Reserves up to `want` from the flash-tier luminance budget for `trove` (released after `seconds`
-- when given, or when `trove` is cleaned). Returns the granted share and an idempotent release fn.
function Screen.reserve(trove: Kit.Trove, want: number, seconds: number?): (number, () -> ())
	if trove.Dead or want <= 0 then
		return 0, function() end
	end
	local granted = math.min(want, room(nil))
	if granted <= 0 then
		return 0, function() end
	end
	local token = {}
	held[token] = granted
	local released = false
	local function release()
		if released then return end
		released = true
		held[token] = nil
	end
	Kit.add(trove, release)
	if seconds and seconds > 0 then
		Kit.after(trove, seconds, release)
	end
	return granted, release
end

-- A neutral colour grade for one cast. Ending the cast eases it back to neutral before removing it,
-- so a grade never cuts out.
function Screen.grade(trove: Kit.Trove): ColorCorrectionEffect
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AsuraSkillGrade"
	grades[cc], held[cc], moodHeld[cc] = { Want = NEUTRAL, Move = 0, Dir = 0, DirAt = -math.huge }, 0, 0
	cc.Parent = Lighting
	Kit.add(trove, function()
		local wasMood = (moodHeld[cc] or 0) > 0
		grades[cc] = nil
		local fade = if wasMood then Effects.MoodMinRamp else Effects.MinRamp
		TweenService:Create(cc, TweenInfo.new(fade, SMOOTH, BOTH_ENDS), toward(NEUTRAL, 1) :: any):Play()
		task.delay(fade, function()
			held[cc] = nil
			moodHeld[cc] = nil
			cc:Destroy()
		end)
	end)
	return cc
end

-- Eases to `goal`, holds it for `hold` seconds, then eases back to neutral over `fade` seconds.
-- No leg is quicker than the shared minimum ramp.
function Screen.pulse(trove: Kit.Trove, cc: ColorCorrectionEffect, goal: { [string]: any }, hold: number, fade: number)
	local number = moveFlash(trove, cc, merged(NEUTRAL, goal), Effects.MinRamp)
	if not number then return end
	Kit.after(trove, Effects.MinRamp + math.max(0, hold), function()
		local state = grades[cc]
		if state and state.Move == number then moveFlash(trove, cc, NEUTRAL, fade) end
	end)
end

-- Eases the grade toward `goal` and leaves it there (void dimming, stance tension).
function Screen.settle(trove: Kit.Trove, cc: ColorCorrectionEffect, goal: { [string]: any }, seconds: number)
	local state = grades[cc]
	if state then moveMood(trove, cc, merged(state.Want, goal), seconds) end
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
