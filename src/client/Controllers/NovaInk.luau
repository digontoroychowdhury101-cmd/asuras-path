--!strict
-- Soft ink-wash release accents for Celestial Supernova. Built once (zero 30 Hz re-cuts), no
-- opaque black/white backdrop fills, no dense hatching or > 5 parallel stripe patterns, and capped
-- inside the flash-tier luminance budget on one eased rise/fall envelope. Caster only.
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Manga = require(script.Parent.MangaFx)
local Ink = require(script.Parent.InkFrames)
local Screen = require(script.Parent.ImpactFrame)
local Nova = {}

local rgb = Color3.fromRGB
local INK = rgb(6, 6, 8)
local TEAL_INK = rgb(16, 46, 54) -- dark cyan-slate: L = 0.024 <= 0.06
local RIBBON_INK = rgb(24, 58, 66) -- soft teal ribbon: L = 0.036 <= 0.06

-- Faint ink dome silhouette with a two-lobed core and soft sparkles (no opaque B/W backdrop or hatching).
function Nova.dome(trove: Kit.Trove, seconds: number)
	local gui, size = Manga.screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	-- At most 4 layers overlap one pixel (arch + two lobes + sparkle).
	local opacity = budget / Effects.Steepest / 4
	local layers: { Manga.Layer } = {}
	local c = Vector2.new(size.X * 0.5, size.Y * 0.6)
	local rx, ry = size.X * 0.23, size.Y * 0.4
	local arch = Manga.blob(gui, TEAL_INK, 1)
	arch.ZIndex = 1
	arch.Position, arch.Size = UDim2.fromOffset(c.X, c.Y), UDim2.fromOffset(rx * 2.15, ry * 1.75)
	table.insert(layers, { Object = arch, Property = "BackgroundTransparency", Peak = opacity })
	for i = 1, 2 do
		local lobe = Manga.blob(gui, INK, 1)
		lobe.ZIndex = 3
		lobe.Position = UDim2.fromOffset(c.X + (if i == 1 then -1 else 1) * rx * 0.36, c.Y + ry * 0.08)
		lobe.Size = UDim2.fromOffset(rx * 0.95, ry * 1.05)
		table.insert(layers, { Object = lobe, Property = "BackgroundTransparency", Peak = opacity })
	end
	for n, at in { Vector2.new(0.24, 0.24), Vector2.new(0.66, 0.16), Vector2.new(0.86, 0.42), Vector2.new(0.12, 0.6) } do
		for _, bar in Manga.sparkle(gui, at * size, size.Y * (0.22 + 0.06 * n), RIBBON_INK, 1) do
			table.insert(layers, { Object = bar, Property = "BackgroundTransparency", Peak = opacity })
		end
	end
	Manga.envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

-- Four soft vertical translucent ribbons (strictly below ITU-R/Harding's 5 stripe-pair limit).
function Nova.streaks(trove: Kit.Trove, seconds: number)
	local gui, size = Manga.screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	local opacity = budget / Effects.Steepest / 2
	local layers: { Manga.Layer } = {}
	for n, xScale in { 0.22, 0.41, 0.59, 0.78 } do
		local f = Manga.box(gui, RIBBON_INK, 1)
		f.Position = UDim2.fromOffset(size.X * xScale, size.Y * 0.5)
		f.Size = UDim2.fromOffset(size.X * 0.04, size.Y * (0.55 + (n % 2) * 0.18))
		f.Rotation = (n - 2.5) * 3
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
		fade.Parent = f
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	Manga.envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

-- Faint ink core silhouette with soft radial rays (no opaque white backdrop or dense hatching).
function Nova.burst(trove: Kit.Trove, seconds: number)
	local gui, size = Manga.screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	-- Core + at most one ray + sparkle = 3 overlapping layers max.
	local opacity = budget / Effects.Steepest / 3
	local layers: { Manga.Layer } = {}
	local c = Vector2.new(size.X * 0.5, size.Y * 0.5)
	local rx, ry = size.Y * 0.44, size.Y * 0.4
	local core = Manga.blob(gui, INK, 1)
	core.ZIndex = 2
	core.Position, core.Size = UDim2.fromOffset(c.X, c.Y), UDim2.fromOffset(rx * 2, ry * 2)
	table.insert(layers, { Object = core, Property = "BackgroundTransparency", Peak = opacity })
	local hub = c + Vector2.new(size.X * 0.03, size.Y * 0.16)
	for n = 1, 16 do
		local f = Manga.box(gui, TEAL_INK, 1)
		f.ZIndex = 4
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.5), NumberSequenceKeypoint.new(1, 0) })
		fade.Parent = f
		Ink.stroke(f, hub, (n / 16) * math.pi * 2, size.Y * (0.16 + (n % 3) * 0.08), 2 + (n % 3))
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	for n = 1, 3 do
		for _, bar in Manga.sparkle(gui, Vector2.new(size.X * (0.1 + 0.3 * n), size.Y * (0.1 + 0.12 * (n % 2))), size.Y * 0.35, RIBBON_INK, 1) do
			table.insert(layers, { Object = bar, Property = "BackgroundTransparency", Peak = opacity })
		end
	end
	Manga.envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

return table.freeze(Nova)
