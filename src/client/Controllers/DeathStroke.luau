--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/DeathStroke
-- The Ash Stroke: the death screen. The world drains to grey but stays in sight; one stroke of blood and ash tears across
-- it on the wind; YOU FELL stands in it; loose ash blows off; one low sound. InterfaceController owns when it shows and
-- hides, and the words under it (DeathDetail). Pictures: outputs/concepts/interface/tools/death_layers.py.
-- Two conditions: all three ids are set (after the creator's yes for the exact files), and the switch below is on. Else the plain
-- death screen stays as it is. In Studio the workspace attribute AsuraNewDeath = true turns it on for one Play.
-- Nothing flashes: every ramp is at least EffectsPreference's 0.35 s, and nothing on it is brighter than the words.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Effects = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("EffectsPreference") :: ModuleScript)
local Audio = require(script.Parent:WaitForChild("SpatialAudio") :: ModuleScript) :: any

local Stroke = {}
Stroke.__index = Stroke

Stroke.Enabled = false -- OFF until the creator has seen both looks filmed in the game
Stroke.Attribute = "AsuraNewDeath"
Stroke.Ids = { Stroke = "rbxassetid://122140978702411", Words = "rbxassetid://90263092451692", Ash = "rbxassetid://86246184564589" }
Stroke.Sheet = { W = 1024, Row = 340, Layers = 3 } -- three layers, one under the other; drawn together they are the whole stroke
Stroke.WordsAspect, Stroke.AshCell = 5, 128
Stroke.Angle = -8 -- the stroke climbs to the right

-- Seconds from the fall. The player wakes 3.5 s after it (CombatSettings.Respawn.PlayerDelay), so all of it stands by 2.
Stroke.Time = table.freeze({
	Grey = 1.2, -- the world drains
	Tear = { { At = 0.10, For = 0.85 }, { At = 0.22, For = 1.05 }, { At = 0.05, For = 1.30 } }, -- each layer at its own pace: the torn front
	Words = { At = 0.65, For = 0.65 },
	Note = { At = 1.20, For = 0.60 },
	Curtain = { At = 2.80, For = 0.60 }, -- the dark closes behind the words before the player is moved to the altar
	Out = 1.0,
})
Stroke.Grade = table.freeze({ Saturation = -0.85, Brightness = -0.05, Contrast = 0.04 })
Stroke.Dark = 0.45 -- how black the veil over the world is (the plain screen: 0.95)
Stroke.Sound = table.freeze({ Key = "Skarn_StormFall", Volume = 0.9, Pitch = 0.65, From = 0.9, To = 4.9 }) -- a storm wind slowed down: it swells as the words come and drops to nothing
Stroke.Ash = 14
-- With Workspace.AsuraNoBlood (CombatSurfaces.bloodless) the stroke is darkened to black ink: it is painted blood in all three layers.
-- shortcut: a tint cannot change the splash itself; paint an ash stroke and swap the picture if the creator chooses to go without blood.
local SOOT = Color3.fromRGB(44, 60, 62)
local SOFT = 0.34 -- the width of the torn edge, as a share of the stroke

function Stroke.ready(): boolean
	return Stroke.Ids.Stroke ~= "" and Stroke.Ids.Words ~= "" and Stroke.Ids.Ash ~= ""
end

function Stroke.on(): boolean
	return Stroke.ready() and (Stroke.Enabled or (RunService:IsStudio() and Workspace:GetAttribute(Stroke.Attribute) == true))
end

-- Where everything stands on a screen of w x h pixels.
function Stroke.layout(w: number, h: number)
	local width = math.min(w * 0.9, h * 2)
	local words = width * 0.6
	local text = math.clamp(math.floor(h * 0.032), 15, 30)
	return { Stroke = { X = w / 2, Y = h * 0.41, W = width, H = width * Stroke.Sheet.Row / Stroke.Sheet.W },
		Words = { X = w / 2, Y = h * 0.41, W = words, H = words / Stroke.WordsAspect },
		Note = { Y = h * 0.41 + math.max(width * 0.155, h * 0.17), Size = text, H = text * 2.6 } }
end

local function make(class: string, parent: Instance, properties: { [string]: any }): any
	local made = Instance.new(class :: any) :: any
	for key, value in properties do made[key] = value end
	made.Parent = parent
	return made
end
local function ramp(target: Instance, seconds: number, goal: { [string]: any }, delay: number?, style: Enum.EasingStyle?): Tween
	local tween = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, delay or 0), goal)
	tween:Play()
	return tween
end

-- Loaded before the first fall, or the stroke would arrive late on it.
function Stroke.preload()
	local pictures = {}
	for _, id in Stroke.Ids do
		local picture = Instance.new("ImageLabel")
		picture.Image = id
		table.insert(pictures, picture)
	end
	pcall(function() ContentProvider:PreloadAsync(pictures) end)
	for _, picture in pictures do picture:Destroy() end
end

-- What Play changes on the note, put back by Clear so the plain screen finds it as it was.
local NOTE = { "Position", "Size", "TextSize", "TextColor3", "RichText", "ZIndex" }
function Stroke.new(frame: Frame, note: TextLabel): any
	local plain = {}
	for _, key in NOTE do plain[key] = (note :: any)[key] end
	if Stroke.on() then task.spawn(Stroke.preload) end
	return setmetatable({ Frame = frame, Note = note, Plain = plain, Parts = nil, Flecks = {}, Step = nil, Tint = nil, Leaving = false, Run = 0 }, Stroke)
end

local rng = Random.new()
local function launch(fleck: any, now: number, first: boolean)
	-- Ash leaves the stroke where it is breaking up, more of it toward the right, and rides the wind up and away.
	fleck.Born = now + (if first then 0.35 + rng:NextNumber() * 0.9 else rng:NextNumber() * 0.5)
	fleck.Life = 1.5 + rng:NextNumber() * 1.3
	fleck.X, fleck.Y = 0.35 + rng:NextNumber() * 0.6, rng:NextNumber() * 0.5 - 0.25
	fleck.Speed, fleck.Rise = 0.05 + rng:NextNumber() * 0.10, 0.02 + rng:NextNumber() * 0.05
	fleck.Sway, fleck.Turn, fleck.Spin = rng:NextNumber() * 6, rng:NextNumber() * 360, rng:NextNumber() * 80 - 40
	fleck.Size = 0.010 + rng:NextNumber() ^ 2 * 0.028
end

function Stroke.Play(self: any)
	self:Clear()
	self.Run += 1
	self.Leaving = false
	local prefs = Effects.get()
	local frame: Frame = self.Frame
	local size = frame.AbsoluteSize
	if size.X < 2 or size.Y < 2 then
		local camera = Workspace.CurrentCamera
		size = if camera then camera.ViewportSize else Vector2.new(1600, 900)
	end
	local at, time = Stroke.layout(size.X, size.Y), Stroke.Time
	frame.BackgroundTransparency = 1
	ramp(frame, time.Grey, { BackgroundTransparency = 1 - Stroke.Dark })
	local run: number = self.Run
	task.delay(time.Curtain.At, function()
		if run == self.Run and self.Parts and not self.Leaving then ramp(frame, time.Curtain.For, { BackgroundTransparency = 0.05 }) end
	end)
	local grade = make("ColorCorrectionEffect", Lighting, { Name = "AsuraDeathGrey" })
	self.Tint = grade
	ramp(grade, time.Grey, Stroke.Grade)

	local holder = make("Frame", frame, { Name = "AshStroke", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 21 })
	self.Parts = holder
	-- Darkness gathers above and below, and softly behind the words, so they read over any place.
	local shades = {}
	for _, s in { { Y = 0, H = 0.36, From = 0, To = 1 }, { Y = 0.62, H = 0.38, From = 1, To = 0 } } do
		local shade = make("Frame", holder, { Position = UDim2.fromScale(0, s.Y), Size = UDim2.fromScale(1, s.H), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 21 })
		make("UIGradient", shade, { Rotation = 90, Transparency = NumberSequence.new(s.From, s.To) })
		table.insert(shades, shade)
	end
	local band = make("Frame", holder, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(0, at.Words.Y), Size = UDim2.new(1, 0, 0, at.Stroke.H * 1.2),
		BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 21 })
	make("UIGradient", band, { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }) })
	table.insert(shades, band)
	for _, shade in shades do ramp(shade, time.Grey, { BackgroundTransparency = 0 }) end

	local turned = make("Frame", holder, { Name = "Stroke", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.Stroke.X, at.Stroke.Y),
		Size = UDim2.fromOffset(at.Stroke.W, at.Stroke.H), Rotation = Stroke.Angle, BackgroundTransparency = 1, ZIndex = 22 })
	for index, tear in time.Tear do
		local layer = make("ImageLabel", turned, { Name = "Layer" .. index, Image = Stroke.Ids.Stroke, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 22,
			ImageRectOffset = Vector2.new(0, (index - 1) * Stroke.Sheet.Row), ImageRectSize = Vector2.new(Stroke.Sheet.W, Stroke.Sheet.Row), ImageTransparency = 0,
			ImageColor3 = if Workspace:GetAttribute("AsuraNoBlood") == true then SOOT else Color3.new(1, 1, 1) })
		if prefs.ReducedMotion then
			layer.ImageTransparency = 1
			ramp(layer, 0.9, { ImageTransparency = 0 }, 0.1)
		else
			-- Clear to the right of the edge, painted to the left of it; the edge runs across and then breathes a little.
			local edge = make("UIGradient", layer, { Rotation = (index - 2) * 9, Offset = Vector2.new(-0.5 - SOFT, 0),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5 - SOFT / 2, 0), NumberSequenceKeypoint.new(0.5 + SOFT / 2, 1), NumberSequenceKeypoint.new(1, 1) }) })
			local across = ramp(edge, tear.For, { Offset = Vector2.new(0.5 + SOFT, 0) }, tear.At, Enum.EasingStyle.Quad)
			across.Completed:Once(function(state)
				if state ~= Enum.PlaybackState.Completed or run ~= self.Run or not edge.Parent then return end
				TweenService:Create(edge, TweenInfo.new(2.2 + index * 0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.36 + index * 0.03, 0) }):Play()
			end)
		end
	end
	if not prefs.ReducedMotion then ramp(turned, 6, { Position = UDim2.fromOffset(at.Stroke.X + at.Stroke.W * 0.012, at.Stroke.Y - at.Stroke.W * 0.003) }) end

	local words = make("ImageLabel", holder, { Name = "Words", Image = Stroke.Ids.Words, BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 24,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(at.Words.X, at.Words.Y), Size = UDim2.fromOffset(at.Words.W, at.Words.H) })
	ramp(words, time.Words.For, { ImageTransparency = 0 }, time.Words.At)

	local note: TextLabel = self.Note
	note.Position, note.Size = UDim2.new(0.5, 0, 0, at.Note.Y), UDim2.new(0.85, 0, 0, at.Note.H)
	note.TextSize, note.TextColor3, note.RichText, note.ZIndex = at.Note.Size, Color3.fromRGB(245, 237, 222), true, 24
	note.TextTransparency, note.TextStrokeTransparency = 1, 1
	ramp(note, time.Note.For, { TextTransparency = 0, TextStrokeTransparency = 0.5 }, time.Note.At)

	local count = if prefs.ReducedMotion then 0 elseif prefs.ReducedEffects then 4 else Stroke.Ash
	local start = os.clock()
	for index = 1, count do
		local cell = (index - 1) % 16
		local fleck: any = { Image = make("ImageLabel", holder, { Name = "Ash", Image = Stroke.Ids.Ash, BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 23, AnchorPoint = Vector2.new(0.5, 0.5),
			ImageRectOffset = Vector2.new(cell % 4, cell // 4) * Stroke.AshCell, ImageRectSize = Vector2.new(Stroke.AshCell, Stroke.AshCell) }) }
		launch(fleck, 0, true)
		table.insert(self.Flecks, fleck)
	end
	if count > 0 then
		local slope = math.tan(math.rad(Stroke.Angle))
		self.Step = RunService.RenderStepped:Connect(function()
			local now = os.clock() - start
			for _, fleck in self.Flecks do
				local age = now - fleck.Born
				if age > fleck.Life then launch(fleck, now, false); age = now - fleck.Born end
				local image: ImageLabel = fleck.Image
				if age < 0 then
					image.ImageTransparency = 1
					continue
				end
				local x = fleck.X + fleck.Speed * age * (1 + age * 0.35)
				local y = fleck.Y * at.Stroke.H / at.Stroke.W + (x - 0.5) * slope - fleck.Rise * age + math.sin(age * 1.7 + fleck.Sway) * 0.006
				image.Position = UDim2.fromOffset(at.Stroke.X + (x - 0.5) * at.Stroke.W, at.Stroke.Y + y * at.Stroke.W)
				image.Size = UDim2.fromOffset(fleck.Size * at.Stroke.W, fleck.Size * at.Stroke.W)
				image.Rotation = fleck.Turn + fleck.Spin * age
				image.ImageTransparency = 1 - math.min(1, age / 0.4, (fleck.Life - age) / 0.6) * 0.85
			end
		end)
	end
	Audio.play(Stroke.Sound.Key, SoundService, Stroke.Sound.Volume, false, Stroke.Sound.Pitch, 8, NumberRange.new(Stroke.Sound.From, Stroke.Sound.To))
end

-- The player wakes: everything lifts together and is taken away.
function Stroke.Stop(self: any)
	local parts, grade, run = self.Parts, self.Tint, self.Run
	if not parts then return end
	self.Leaving = true
	for _, d in parts:GetDescendants() do
		if d:IsA("ImageLabel") then
			if d.Name ~= "Ash" then ramp(d, Stroke.Time.Out, { ImageTransparency = 1 }) end
		elseif d:IsA("Frame") then
			ramp(d, Stroke.Time.Out, { BackgroundTransparency = 1 })
		end
	end
	for _, fleck in self.Flecks do fleck.Life = math.min(fleck.Life, os.clock()) end
	if grade then ramp(grade, Stroke.Time.Out, { Saturation = 0, Brightness = 0, Contrast = 0 }) end
	task.delay(Stroke.Time.Out + 0.1, function()
		if run == self.Run then self:Clear() end
	end)
end

function Stroke.Clear(self: any)
	if self.Step then self.Step:Disconnect(); self.Step = nil end
	if self.Parts then self.Parts:Destroy(); self.Parts = nil end
	if self.Tint then self.Tint:Destroy(); self.Tint = nil end
	table.clear(self.Flecks)
	for key, value in self.Plain do self.Note[key] = value end
end

return Stroke
