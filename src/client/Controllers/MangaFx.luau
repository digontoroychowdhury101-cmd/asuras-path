--!strict
-- Hand-drawn 2D screen beats from the reference cut (NovaInk and InkFrames draw the ink frames):
-- faint ink ground silhouette band, comic "BOOM." bubble, smooth diagonal swoop streaks and
-- full-screen colour dissolves (the slow whiteout). Every overlay eases in and out over at least
-- EffectsPreference.MinRamp (or MoodMinRamp for slow dissolves), never re-cuts faster than
-- EffectsPreference.MinRecut, and scales opacity under ReducedFlashes instead of halving duration.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Screen = require(script.Parent.ImpactFrame)
local Manga = {}

local WHITE, INK = Color3.new(1, 1, 1), Color3.fromRGB(6, 6, 8)
local SOFT_INK = Color3.fromRGB(42, 38, 44)
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

export type Layer = { Object: GuiObject, Property: string, Peak: number }

local function screen(trove: Kit.Trove, order: number): (ScreenGui?, Vector2)
	local player, camera = Players.LocalPlayer, Workspace.CurrentCamera
	if trove.Dead or not player or not camera then return nil, Vector2.zero end
	local gui = Kit.add(trove, Instance.new("ScreenGui"))
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "AsuraMangaFrame", true, order, false
	gui.Parent = player:FindFirstChildOfClass("PlayerGui")
	return gui, camera.ViewportSize
end

local function box(parent: Instance, color: Color3, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.AnchorPoint = color, transparency or 0, 0, Vector2.new(0.5, 0.5)
	f.Parent = parent
	return f
end

local function blob(parent: Instance, color: Color3, transparency: number?): Frame
	local f = box(parent, color, transparency)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0.5, 0), f
	return f
end

-- Drives `layers` on one eased rise/hold/fall envelope (every leg >= `minRamp`). Cleaning `trove`
-- early eases every layer out over `minRamp` before removing `gui` and releasing any flash reserve.
local function envelope(trove: Kit.Trove, gui: ScreenGui, layers: { Layer }, seconds: number, minRamp: number?, onDone: (() -> ())?)
	local floor = minRamp or Effects.MinRamp
	local rise = math.max(floor, seconds * 0.35)
	local fall = math.max(floor, seconds * 0.35)
	local hold = math.max(0, seconds - rise - fall)
	Kit.release(trove, gui)
	local closed = false
	local function close(fade: number)
		if closed then return end
		closed = true
		local info = TweenInfo.new(fade, SMOOTH, BOTH_ENDS)
		for _, layer in layers do
			TweenService:Create(layer.Object, info, { [layer.Property] = 1 }):Play()
		end
		task.delay(fade, function()
			if onDone then onDone() end
			gui:Destroy()
		end)
	end
	Kit.add(trove, function() close(floor) end)
	for _, layer in layers do
		(layer.Object :: any)[layer.Property] = 1
		Kit.tween(trove, layer.Object, rise, { [layer.Property] = 1 - layer.Peak }, SMOOTH, BOTH_ENDS)
	end
	Kit.after(trove, rise + hold, function() close(fall) end)
end

-- Runs `draw(0)` once, wraps every descendant GuiObject in an eased fade-in and fade-out of at
-- least Effects.MinRamp (scaling opacity with Effects.flash instead of halving duration), and only
-- re-cuts at intervals >= Effects.MinRecut (so short overlays draw once and never re-cut).
local function animate(trove: Kit.Trove, gui: ScreenGui, seconds: number, draw: (number) -> ())
	draw(0)
	local scale = Effects.flash(1)
	local layers: { Layer } = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			local attr = d:GetAttribute("TargetOpacity")
			local peak = if type(attr) == "number" then attr * scale else (1 - d.BackgroundTransparency) * scale
			if peak > 0 then
				d.BackgroundTransparency = 1
				table.insert(layers, { Object = d, Property = "BackgroundTransparency", Peak = peak })
			end
			if d:IsA("TextLabel") then
				local textPeak = (1 - d.TextTransparency) * scale
				if textPeak > 0 then
					d.TextTransparency = 1
					table.insert(layers, { Object = d, Property = "TextTransparency", Peak = textPeak })
				end
			end
		end
	end
	local recut = Effects.MinRecut
	local rise = math.max(Effects.MinRamp, seconds * 0.35)
	local fall = math.max(Effects.MinRamp, seconds * 0.35)
	local hold = math.max(0, seconds - rise - fall)
	local stopAt = rise + hold
	if seconds >= recut then
		Kit.add(trove, task.spawn(function()
			local start = os.clock()
			while gui.Parent do
				task.wait(recut)
				local elapsed = os.clock() - start
				if elapsed >= stopAt or not gui.Parent or trove.Dead then break end
				draw(elapsed)
			end
		end))
	end
	envelope(trove, gui, layers, seconds, Effects.MinRamp)
end

-- A soft, needle-thin 4-point sparkle (capped transparency so it never snaps bright white).
local function sparkle(parent: Instance, at: Vector2, size: number, color: Color3?, transparency: number?): { Frame }
	local bars: { Frame } = {}
	for _, bar in { { size, size * 0.022 }, { size * 0.022, size * 0.8 } } do
		local f = box(parent, color or SOFT_INK, transparency or 1)
		f.Position, f.Size, f.ZIndex = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(bar[1], bar[2]), 5
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Rotation, g.Parent = if bar[1] < bar[2] then 90 else 0, f
		table.insert(bars, f)
	end
	return bars
end

Manga.screen, Manga.box, Manga.blob, Manga.animate, Manga.sparkle, Manga.envelope = screen, box, blob, animate, sparkle, envelope

-- Faint ink silhouette ground band and scattered ink puffs, capped inside the flash-tier luminance
-- budget with one eased rise and fall (no opaque full-screen black/white split snap).
function Manga.groundFlash(trove: Kit.Trove, seconds: number)
	local gui, size = screen(trove, 62)
	if not gui then return end
	local budget, release = Screen.reserve(trove, Effects.flash(Effects.LuminanceCap))
	if budget <= 0 then
		gui:Destroy()
		return
	end
	local opacity = budget / Effects.Steepest / 2 -- band + at most one overlapping puff
	local layers: { Layer } = {}
	local band = box(gui, INK, 1)
	band.AnchorPoint, band.Position, band.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.66), UDim2.fromScale(1, 0.34)
	table.insert(layers, { Object = band, Property = "BackgroundTransparency", Peak = opacity })
	for n = 1, 10 do
		local f = blob(gui, SOFT_INK, 1)
		local bump = n <= 6
		local d = if bump then size.Y * (0.03 + math.random() * 0.05) else size.Y * (0.015 + math.random() * 0.025)
		f.Position = UDim2.fromOffset((n - 0.5) / 10 * size.X, if bump then size.Y * 0.66 else size.Y * (0.18 + (n % 4) * 0.08))
		f.Size = UDim2.fromOffset(d * (if bump then 3 else 1.3), d)
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = opacity })
	end
	envelope(trove, gui, layers, seconds, Effects.MinRamp, release)
end

-- Comic speech bubble with vertical "BOOM." lettering, eased smoothly in and out at `anchor`.
function Manga.boom(trove: Kit.Trove, anchor: Vector2, seconds: number)
	local gui, size = screen(trove, 61)
	if not gui then return end
	local rise = math.max(Effects.MinRamp, 0.35)
	local fall = math.max(Effects.MinRamp, 0.35)
	local peak = Effects.flash(1)
	local holder = box(gui, WHITE, 1)
	holder.Position, holder.Size = UDim2.fromScale(anchor.X, anchor.Y), UDim2.fromOffset(0, 0)
	local h = size.Y * 0.62
	local layers: { Layer } = {}
	local body = blob(holder, WHITE, 1)
	body.Position, body.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.82, 0.9)
	table.insert(layers, { Object = body, Property = "BackgroundTransparency", Peak = peak })
	for n = 1, 16 do -- ragged rim and two drips
		local a = n / 16 * math.pi * 2
		local puff = blob(holder, WHITE, 1)
		puff.Position, puff.Size = UDim2.fromScale(0.5 + math.cos(a) * 0.38, 0.5 + math.sin(a) * 0.43), UDim2.fromScale(0.16 + math.random() * 0.1, 0.1 + math.random() * 0.06)
		table.insert(layers, { Object = puff, Property = "BackgroundTransparency", Peak = peak })
	end
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency, text.TextTransparency, text.Text, text.Font, text.TextColor3 = 1, 1, "B\nO\nO\nM.", Enum.Font.Bangers, INK
	text.TextScaled, text.Size, text.Position, text.AnchorPoint, text.ZIndex = true, UDim2.fromScale(0.5, 0.82), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5), 3
	text.Parent = holder
	table.insert(layers, { Object = text, Property = "TextTransparency", Peak = peak })
	Kit.tween(trove, holder, rise, { Size = UDim2.fromOffset(h * 0.5, h) }, SMOOTH, BOTH_ENDS)
	envelope(trove, gui, layers, math.max(seconds, rise + fall), Effects.MinRamp)
end

-- Diagonal motion streaks gliding smoothly across the screen (no 30 Hz random jumps).
function Manga.streaks(trove: Kit.Trove, color: Color3, seconds: number)
	local gui, size = screen(trove, 40)
	if not gui then return end
	local rise = math.max(Effects.MinRamp, seconds * 0.35)
	local fall = math.max(Effects.MinRamp, seconds * 0.35)
	local total = math.max(seconds, rise + fall)
	local peak = 0.65 * Effects.flash(1)
	local layers: { Layer } = {}
	for n = 1, 14 do
		local f = box(gui, color, 1)
		local g = Instance.new("UIGradient")
		g.Transparency, g.Parent = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }), f
		local x0 = math.random() * size.X
		local y0 = (n - 0.5) / 14 * size.Y + (math.random() - 0.5) * size.Y * 0.06
		local angle = -18 + (math.random() - 0.5) * 6
		f.Position, f.Rotation = UDim2.fromOffset(x0, y0), angle
		f.Size = UDim2.fromOffset(size.X * (0.3 + math.random() * 0.6), 2 + math.random() * 14)
		local rad = math.rad(angle)
		local drift = size.X * 0.25
		Kit.tween(trove, f, total, { Position = UDim2.fromOffset(x0 + math.cos(rad) * drift, y0 + math.sin(rad) * drift) }, SMOOTH, BOTH_ENDS)
		table.insert(layers, { Object = f, Property = "BackgroundTransparency", Peak = peak })
	end
	envelope(trove, gui, layers, total, Effects.MinRamp)
end

-- A slow full-screen mood dissolve that fades in, holds and fades out within MoodLuminanceCap.
function Manga.fill(trove: Kit.Trove, color: Color3, fadeIn: number, hold: number, fadeOut: number)
	local gui = screen(trove, 63)
	if not gui then return end
	local rise = math.max(Effects.MoodMinRamp, fadeIn)
	local fall = math.max(Effects.MoodMinRamp, fadeOut)
	local stay = math.max(0, hold)
	local f = box(gui, color, 1)
	f.Position, f.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	local peak = 1 - 0.73 * Effects.flash(1)
	Kit.release(trove, gui)
	local closed = false
	local function close(fade: number)
		if closed then return end
		closed = true
		TweenService:Create(f, TweenInfo.new(fade, SMOOTH, BOTH_ENDS), { BackgroundTransparency = 1 }):Play()
		task.delay(fade, function() gui:Destroy() end)
	end
	Kit.add(trove, function() close(Effects.MoodMinRamp) end)
	Kit.tween(trove, f, rise, { BackgroundTransparency = peak }, SMOOTH, BOTH_ENDS)
	Kit.after(trove, rise + stay, function() close(fall) end)
end

return table.freeze(Manga)
