--!strict
-- 2D layers of the Blazing Sun blast (the fire itself is FireStorm, in 3D): the caster's warm-ember
-- silhouette with eyes burning through it, the golden-to-amber wash and the soft dark amber frame
-- with the sun's disc. Every layer starts clear, eases in and out over at least MinRamp / MoodMinRamp,
-- stays below the saturated-red ceiling, and scales under ReducedFlashes. Caster only.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Effects = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Screen = require(script.Parent.ImpactFrame)
local Canvas = {}

local rgb = Color3.fromRGB
local SMOOTH, BOTH_ENDS = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut

type FadeItem = { Object: GuiObject, Property: string, Peak: number }

local function gui(trove: Kit.Trove, order: number): (ScreenGui?, Vector2)
	local player, camera = Players.LocalPlayer, Workspace.CurrentCamera
	if trove.Dead or not player or not camera then return nil, Vector2.zero end
	local g = Instance.new("ScreenGui")
	g.Name, g.IgnoreGuiInset, g.DisplayOrder, g.ResetOnSpawn = "AsuraFireCanvas", true, order, false
	g.Parent = player:FindFirstChildOfClass("PlayerGui")
	return g, camera.ViewportSize
end

local function shape(parent: Instance, z: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.AnchorPoint, f.ZIndex, f.BackgroundTransparency = 0, Vector2.new(0.5, 0.5), z, 1
	local c = Instance.new("UICorner")
	c.Parent = f
	f.Parent = parent
	return f
end

local function driveFade(trove: Kit.Trove, g: ScreenGui, items: { FadeItem }, rise: number, hold: number, fall: number)
	local closed = false
	local function close(fade: number)
		if closed then return end
		closed = true
		local info = TweenInfo.new(fade, SMOOTH, BOTH_ENDS)
		for _, item in items do
			TweenService:Create(item.Object, info, { [item.Property] = 1 }):Play()
		end
		task.delay(fade, function() g:Destroy() end)
	end
	Kit.add(trove, function() close(math.min(rise, fall)) end)
	for _, item in items do
		(item.Object :: any)[item.Property] = 1
		Kit.tween(trove, item.Object, rise, { [item.Property] = 1 - item.Peak }, SMOOTH, BOTH_ENDS)
	end
	Kit.after(trove, rise + math.max(0, hold), function() close(fall) end)
end

-- The caster as a warm umber-ember silhouette with bright eyes burning through the blast, eased
-- smoothly in and out over at least MinRamp (no 0 s snap, no saturated red).
function Canvas.emerge(trove: Kit.Trove, model: Model, seconds: number)
	local g = gui(trove, 59)
	local camera = Workspace.CurrentCamera
	local head = model:FindFirstChild("Head")
	if not g or not camera or not head or not head:IsA("BasePart") then
		if g then g:Destroy() end
		return
	end
	local layer = Instance.new("Frame")
	layer.Size, layer.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	layer.Parent = g
	local scale = Effects.flash(1)
	local items: { FadeItem } = {}
	-- Warm umber-ember rgb(100, 60, 25): linearised red ratio 0.698 < 0.75 (replaces 120, 14, 6).
	local view = Screen.silhouette(layer, model, camera.CFrame, camera.FieldOfView, rgb(100, 60, 25), 1, 7, true)
	if view then
		view.ImageTransparency = 1
		table.insert(items, { Object = view, Property = "ImageTransparency", Peak = scale })
	end
	local s = head.Size
	for _, side in { -1, 1 } do
		local at = camera:WorldToViewportPoint((head.CFrame * CFrame.new(side * s.X * 0.22, s.Y * 0.08, -s.Z * 0.5)).Position)
		for n, spec in { { rgb(255, 210, 80), 0.05, 0.35 }, { Color3.new(1, 1, 1), 0.022, 0 } } do
			local eye = shape(layer, 8 + n)
			eye.Position, eye.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(camera.ViewportSize.Y * spec[2], camera.ViewportSize.Y * spec[2] * 0.8)
			eye.BackgroundColor3 = spec[1]
			local corner = eye:FindFirstChildOfClass("UICorner")
			if corner then corner.CornerRadius = UDim.new(0.5, 0) end
			table.insert(items, { Object = eye, Property = "BackgroundTransparency", Peak = (1 - spec[3]) * scale })
		end
	end
	local rise = math.max(Effects.MinRamp, seconds * 0.45)
	local fall = math.max(Effects.MinRamp, seconds * 0.45)
	local hold = math.max(0, seconds - rise - fall)
	driveFade(trove, g, items, rise, hold, fall)
end

-- Golden-to-amber gradient wash eased smoothly in and out (no 0 s snap or saturated crimson stop).
function Canvas.wash(trove: Kit.Trove, seconds: number)
	local g = gui(trove, 58)
	if not g then return end
	local f = shape(g, 1)
	f.Position, f.Size, f.BackgroundColor3 = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.4, 1), Color3.new(1, 1, 1)
	local grad = Instance.new("UIGradient")
	-- Warm amber-orange rgb(200, 120, 40) (red ratio 0.730 < 0.75) replaces crimson rgb(200, 45, 12).
	grad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 236, 70)), ColorSequenceKeypoint.new(0.45, rgb(255, 162, 42)), ColorSequenceKeypoint.new(1, rgb(200, 120, 40)) })
	grad.Parent = f
	local rise = Effects.MoodMinRamp
	local fall = math.max(Effects.MoodMinRamp, seconds)
	-- Peak opacity 0.55 default (Transparency = 0.45), ~0.19 under ReducedFlashes (Transparency = 0.8075).
	local peak = 0.55 * Effects.flash(1)
	Kit.tween(trove, f, rise + fall, { Position = UDim2.fromScale(0.35, 0.5) }, SMOOTH, BOTH_ENDS)
	driveFade(trove, g, { { Object = f, Property = "BackgroundTransparency", Peak = peak } }, rise, 0, fall)
end

-- Soft dark-amber frame with a yellow sun disc and darker silhouette lobes, eased in and out.
function Canvas.sunFrame(trove: Kit.Trove, seconds: number)
	local g, size = gui(trove, 58)
	if not g then return end
	local scale = Effects.flash(1)
	local maxOpacity = 0.55 * scale
	local items: { FadeItem } = {}
	local back = shape(g, 1)
	-- Warm amber-brown rgb(165, 98, 32) (red ratio 0.734 < 0.75) replaces saturated rgb(165, 70, 12).
	back.Position, back.Size, back.BackgroundColor3 = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), rgb(165, 98, 32)
	local corner = back:FindFirstChildOfClass("UICorner")
	if corner then corner:Destroy() end
	table.insert(items, { Object = back, Property = "BackgroundTransparency", Peak = maxOpacity })
	-- Every shape is stacked in widening, fading copies: a cheap blur, as the reference frame is soft.
	local function soft(color: Color3, x: number, y: number, w: number, h: number, rotation: number, z: number)
		for k, fade in { 0, 0.5, 0.72, 0.86 } do
			local f = shape(back, z)
			local grow = 1 + (k - 1) * 0.09
			f.Position, f.Size, f.Rotation = UDim2.fromScale(x, y), UDim2.fromOffset(w * grow, h * grow), rotation
			f.BackgroundColor3 = color
			local c = f:FindFirstChildOfClass("UICorner")
			if c then c.CornerRadius = UDim.new(0.5, 0) end
			table.insert(items, { Object = f, Property = "BackgroundTransparency", Peak = (1 - fade) * maxOpacity })
		end
	end
	soft(rgb(255, 196, 60), 0.16, 0.2, size.Y * 0.5, size.Y * 0.3, -35, 2)
	for n, lobe in { { 0.55, 0.62, 0.62 }, { 0.2, 0.95, 0.5 }, { 0.88, 0.9, 0.45 } } do
		soft(rgb(130 - n * 10, 74 - n * 4, 24), lobe[1], lobe[2], size.Y * lobe[3], size.Y * lobe[3] * 1.1, 0, 3)
	end
	local rise = Effects.MoodMinRamp
	local fall = math.max(Effects.MoodMinRamp, seconds)
	local hold = math.max(0, seconds - rise)
	driveFade(trove, g, items, rise, hold, fall)
end

return table.freeze(Canvas)
