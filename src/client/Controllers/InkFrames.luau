--!strict
-- Faint ink-wash impact overlays that open the Blazing Sun blast: a warm ember splatter and an
-- amber shard starburst. Built once (zero 30 Hz re-cuts), no opaque full-screen backdrop, and
-- capped inside the flash-tier luminance budget on one eased rise/fall envelope. Caster only.
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Manga = require(script.Parent.MangaFx)
local Screen = require(script.Parent.ImpactFrame)
local Ink = {}

local rgb = Color3.fromRGB
local EMBER_INK = rgb(72, 42, 16) -- warm dark ember: L = 0.031 <= 0.06, linearised red ratio 0.695 < 0.75
local RAY_INK = rgb(96, 66, 26) -- muted gold-ember ink: L = 0.055 <= 0.06, red ratio 0.608 < 0.75
local AMBER_SHARD = rgb(230, 145, 50) -- warm amber (replaces saturated red): red ratio 0.715 < 0.75

local function full(gui: ScreenGui, color: Color3): Frame
	local back = Manga.box(gui, color, 1)
	back.Position, back.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	return back
end

-- A thin stroke from `from` at `angle` (radians), `length` px long.
local function stroke(f: Frame, from: Vector2, angle: number, length: number, width: number)
	local mid = from + Vector2.new(math.cos(angle), math.sin(angle)) * length / 2
	f.Position, f.Size, f.Rotation = UDim2.fromOffset(mid.X, mid.Y), UDim2.fromOffset(length, width), math.deg(angle)
end

Ink.full, Ink.stroke = full, stroke -- shared with NovaInk

-- Faint warm-ember ink splatter and radial rays around a muted starburst, built once on one eased envelope.
function Ink.splatter(trove: Kit.Trove, seconds: number)
	local gui, size = Manga.screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	-- At most 4 layers stack on any pixel (one drop + one ray + star + possible edge touch).
	local opacity = budget / Effects.Steepest / 4
	local layers: { Manga.Layer } = {}
	local c = Vector2.new(size.X * 0.5, size.Y * 0.47)
	for n = 1, 24 do
		local f = Manga.blob(gui, EMBER_INK, 1)
		local a = (n / 24) * math.pi * 2 + (math.random() - 0.5) * 0.2
		local r = size.Y * (0.16 + 0.44 * ((n % 4) / 3))
		local d = size.Y * (0.04 + 0.05 * (1 - r / (size.Y * 0.7)))
		f.Position, f.Size = UDim2.fromOffset(c.X + math.cos(a) * r * 1.35, c.Y + math.sin(a) * r), UDim2.fromOffset(d * 1.3, d)
		f.Rotation = math.deg(a)
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	for n = 1, 16 do
		local f = Manga.box(gui, RAY_INK, 1)
		f.ZIndex = 4
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.5), NumberSequenceKeypoint.new(1, 0) })
		fade.Parent = f
		stroke(f, c, (n / 16) * math.pi * 2, size.Y * (0.18 + (n % 3) * 0.08), 4 + (n % 4) * 2)
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	local star = Manga.blob(gui, RAY_INK, 1)
	star.ZIndex = 5
	star.Position, star.Size = UDim2.fromOffset(c.X, c.Y), UDim2.fromOffset(size.Y * 0.18, size.Y * 0.18)
	table.insert(layers, { Object = star, Property = "BackgroundTransparency", Peak = opacity })
	Manga.envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

-- Faint amber shard burst radiating from the centre (no opaque white backdrop or red sticks).
function Ink.shards(trove: Kit.Trove, seconds: number)
	local gui, size = Manga.screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	local opacity = budget / Effects.Steepest / 2 -- at most one stick + flare overlap on a pixel
	local layers: { Manga.Layer } = {}
	local colors = { AMBER_SHARD, RAY_INK, EMBER_INK }
	local c = size / 2
	for n = 1, 24 do
		local f = Manga.box(gui, colors[(n % #colors) + 1], 1)
		f.ZIndex = 5
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.4), NumberSequenceKeypoint.new(1, 0) })
		fade.Parent = f
		local a = (n / 24) * math.pi * 2
		local from = c + Vector2.new(math.cos(a), math.sin(a)) * size.Y * 0.08
		stroke(f, from, a, size.Y * (0.12 + (n % 4) * 0.07), 4 + (n % 3) * 2)
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	local flare = Manga.box(gui, AMBER_SHARD, 1)
	flare.Position, flare.Size, flare.ZIndex = UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(size.X * 0.008, size.Y), 4
	table.insert(layers, { Object = flare, Property = "BackgroundTransparency", Peak = opacity })
	Manga.envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

return table.freeze(Ink)
