--!nonstrict
-- Hung Bronze frames (FrameArt) and the Ash Stroke death screen (DeathStroke). The real modules run on a small stand-in
-- engine: without ids nothing changes; with ids the frames fit beside their neighbours from phone-size windows to 1440p,
-- give way on touch and come back; the death screen stands before the player wakes, hides the move to the altar, never
-- flashes, honours reduced motion and cleans up after itself. No rendered pixels: Studio films are the visual acceptance.
-- Run from the project root: python3 tools/lune_compat.py tools/test_interface_art.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Settings = require("../src/shared/CombatSettings")
local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end
local C = "src/client/Controllers/"
local function src(name: string): string return (fs.readFile(C .. name .. ".luau"):gsub("\r\n", "\n")) end

-- The stand-in engine --------------------------------------------------------------------------
local clock, tweens, delayed, steppers, played = 0, {}, {}, {}, {}
local function signal()
	local list = {}
	return { Connect = function(_, fn) list[fn] = true; return { Disconnect = function() list[fn] = nil end } end,
		Once = function(_, fn) list[fn] = true end, Fire = function(...) for fn in table.clone(list) do fn(...) end end, Count = function() local n = 0; for _ in list do n += 1 end; return n end }
end
local methods = {}
local function new(class: string): any
	local data = { ClassName = class, Children = {}, Events = {}, Attributes = {}, AbsoluteSize = roblox.Vector2.new(1600, 900), Visible = true, Enabled = true }
	return setmetatable({}, {
		__index = function(self, key)
			if methods[key] then return methods[key] end
			if key == "_" then return data end
			if data[key] ~= nil then return data[key] end
			if table.find({ "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "Activated", "Destroying" }, key) then
				data.Events[key] = data.Events[key] or signal(); return data.Events[key]
			end
			for _, child in data.Children do if child.Name == key then return child end end
			return nil
		end,
		__newindex = function(self, key, value)
			if key == "Parent" then
				local old = data.Parent
				if old then table.remove(old._.Children, table.find(old._.Children, self)) end
				if value then table.insert(value._.Children, self) end
			end
			data[key] = value
		end })
end
function methods.GetChildren(self) return table.clone(self._.Children) end
function methods.GetDescendants(self) local out = {}; for _, c in self._.Children do table.insert(out, c); for _, d in c:GetDescendants() do table.insert(out, d) end end; return out end
function methods.FindFirstChild(self, name) for _, c in self._.Children do if c.Name == name then return c end end; return nil end
function methods.FindFirstChildOfClass(self, class) for _, c in self._.Children do if c.ClassName == class then return c end end; return nil end
function methods.IsA(self, class) return self.ClassName == class or class == "Instance" or (class == "GuiObject" and self.ClassName ~= "UIStroke" and self.ClassName ~= "UIGradient")
	or (class == "GuiButton" and self.ClassName == "TextButton") end
function methods.SetAttribute(self, k, v) self._.Attributes[k] = v end
function methods.GetAttribute(self, k) return self._.Attributes[k] end
function methods.ClearAllChildren(self) for _, c in self:GetChildren() do c:Destroy() end end
function methods.Destroy(self) for _, c in self:GetChildren() do c:Destroy() end; self.Parent = nil; self._.Gone = true end
local lighting, soundService = new("Lighting"), new("SoundService")
local loaded = {}
local services = { ContentProvider = { PreloadAsync = function(_, list) for _, p in list do table.insert(loaded, p.Image) end end }, Lighting = lighting, SoundService = soundService, RunService = { RenderStepped = nil, Studio = true, IsStudio = function(self) return self.Studio end }, Workspace = new("Workspace"),
	TweenService = { Create = function(_, target, info, goal)
		local t = { Target = target, Info = info, Goal = goal, Completed = signal() }
		function t.Play(self) self.At = clock + (info.Delay or 0); table.insert(tweens, self) end
		function t.Cancel(self) local i = table.find(tweens, self); if i then table.remove(tweens, i) end end
		return t
	end } }
services.RunService.RenderStepped = signal()
local shared = setmetatable({}, { __index = function(t) return function(_, name) return if name == "EffectsPreference" then "EffectsPreference" else t end end })
services.ReplicatedStorage = shared
local prefs = { ReducedMotion = false, ReducedEffects = false }
local enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
local U = {} -- UDim2 with sums, which the stand-in's lacks
local function udim2(xs, xo, ys, yo) return setmetatable({ X = { Scale = xs or 0, Offset = xo or 0 }, Y = { Scale = ys or 0, Offset = yo or 0 } }, U) end
function U.__add(a, b) return udim2(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
function U.__eq(a, b) return a.X.Scale == b.X.Scale and a.X.Offset == b.X.Offset and a.Y.Scale == b.Y.Scale and a.Y.Offset == b.Y.Offset end
local UDim2 = { new = udim2, fromOffset = function(x, y) return udim2(0, x, 0, y) end, fromScale = function(x, y) return udim2(x, 0, y, 0) end }
local env = { workspace = services.Workspace }
for k, v in { Color3 = roblox.Color3, Vector2 = roblox.Vector2, Vector3 = roblox.Vector3, UDim2 = UDim2, UDim = roblox.UDim, NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence, NumberRange = { new = function(a, b) return { Min = a, Max = b } end }, Enum = enum, Instance = { new = new },
	Random = { new = function() local n = 0; return { NextNumber = function() n = (n * 0.61803 + 0.317) % 1; return n end } end },
	TweenInfo = { new = function(t, style, dir, count, reverses, delay) return { Time = t, Style = style, RepeatCount = count or 0, Reverses = reverses, Delay = delay or 0 } end },
	game = { GetService = function(_, name) return services[name] end }, os = { clock = function() return clock end },
	task = { spawn = function(fn) fn() end, delay = function(s, fn) table.insert(delayed, { At = clock + s, Run = fn }) end } } do env[k] = v end
local modules: { [string]: any } = { EffectsPreference = { get = function() return prefs end },
	SpatialAudio = { play = function(key, parent, volume, looped, pitch, lifetime, region) table.insert(played, { Key = key, Volume = volume, Pitch = pitch, For = lifetime, Region = region }) end } }
local function load(name: string, extra: { [string]: any }?): any
	local e = table.clone(env)
	for k, v in extra or {} do e[k] = v end
	e.script = { Parent = setmetatable({ WaitForChild = function(_, n) return n end }, { __index = function(_, n) return n end }) }
	e.require = function(what) return if type(what) == "string" then assert(modules[what], what) else what end
	return luau.load(src(name), { debugName = name, environment = setmetatable(e, { __index = _G }) })()
end
-- Moves the clock on in frames; a tween is applied whole when it ends.
local function run(seconds: number)
	local finish = clock + seconds
	while clock < finish - 1e-9 do
		clock = math.min(finish, clock + 1 / 30)
		for i = #tweens, 1, -1 do
			local t = tweens[i]
			if t.Info.RepeatCount == 0 and clock >= t.At + t.Info.Time then
				table.remove(tweens, i)
				if not t.Target._.Gone then for k, v in t.Goal do t.Target[k] = v end end
				t.Completed.Fire(enum.PlaybackState.Completed)
			end
		end
		for i = #delayed, 1, -1 do if clock >= delayed[i].At then table.remove(delayed, i).Run() end end
		services.RunService.RenderStepped.Fire(1 / 30)
	end
end
enum.PlaybackState = { Completed = "done" }

-- 1. Off until approved -------------------------------------------------------------------------
local Frames, Death = load("FrameArt"), load("DeathStroke")
local all = true
for _, ids in { Frames.Ids, Death.Ids } do for _, id in ids do all = all and id ~= "" end end
check("a set is all there or not used at all", Frames.ready() == all or not Frames.ready())
do
	local a, b = load("FrameArt"), load("DeathStroke")
	for k in a.Ids do a.Ids[k] = "" end; for k in b.Ids do b.Ids[k] = "" end
	check("no ids: both stay off", not a.ready() and not b.ready())
	a.Ids.Tracker, b.Ids.Stroke = "x", "x"
	check("one id of several: still off", not a.ready() and not b.ready())
end
local ic = src("InterfaceController")
check("the interface builds the new death screen only when it is ready", string.find(ic, "DeathArt = if DeathStroke.ready() then DeathStroke.new(death, deathDetail) else nil", 1, true) ~= nil)
for k in Frames.Ids do Frames.Ids[k] = "art:" .. k end
for k in Death.Ids do Death.Ids[k] = "art:" .. k end
local space = services.Workspace
local function switch(frames: any, death: any) space:SetAttribute(Frames.Attribute, frames); space:SetAttribute(Death.Attribute, death) end
check("both switches are off in the file", Frames.Enabled == false and Death.Enabled == false)
check("ids alone show nothing", Frames.ready() and Death.ready() and not Frames.on() and not Death.on())
switch(true, nil); check("the frames switch turns on the frames only", Frames.on() and not Death.on())
switch(nil, true); check("the death switch turns on the death screen only", Death.on() and not Frames.on())
switch(true, true); services.RunService.Studio = false
check("outside Studio the attributes do nothing", Frames.ready() and Death.ready() and not Frames.on() and not Death.on())
services.RunService.Studio = true
check("the interface asks the switch each time you fall", string.find(ic, "if self.DeathArt and DeathStroke.on() then self.DeathArt:Play(); return end", 1, true) ~= nil)
switch(true, true)

-- 2. The frames beside their neighbours ----------------------------------------------------------
local Layout = load("HudLayout")
local function around(region: string, w: number, h: number, art: any, top: number?): any
	local r, s = Layout.rect(region, w, h), Layout.Regions[region].Base * Layout.factor(h)
	local y = if top then top else r.Y
	return { X = r.X + art.X * s, Y = y + art.Y * s, W = art.W * s, H = art.H * s }
end
for _, v in { { 667, 375 }, { 740, 360 }, { 844, 390 }, { 1024, 576 }, { 1096, 604 }, { 1221, 503 }, { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1080 }, { 2560, 1440 }, { 3440, 1440 } } do
	local w, h = v[1], v[2]
	local tag, small = w .. "x" .. h, w < 1000
	local tracker = around("Objective", w, h, Frames.Tracker, Frames.PanelTop)
	local ring = around("Minimap", w, h, Frames.Ring)
	local s = Frames.Arsenal
	local seal = around("Spells", w, h, { X = 253 - s.W / 2, Y = s.Bottom - s.H, W = s.W, H = s.H })
	for name, rect in { tracker = tracker, ring = ring, seal = seal } do
		check(tag .. " " .. name .. " on screen", rect.X >= 0 and rect.Y >= 0 and rect.X + rect.W <= w and rect.Y + rect.H <= h, rect.X .. "," .. rect.Y)
	end
	check(tag .. " tracker and ring apart", not Layout.overlaps(tracker, ring))
	for _, other in { "ActionBar", "Vitals", "Codex", "ControlsPill" } do
		local rect = Layout.rect(other, w, h)
		if not small then check(tag .. " ring clear of " .. other, not Layout.overlaps(ring, rect)) end
		check(tag .. " tracker clear of " .. other, not Layout.overlaps(tracker, rect))
	end
	if not small then
		for _, name in { "Compass", "Training", "Spells" } do check(tag .. " tracker clear of " .. name, not Layout.overlaps(tracker, Layout.rect(name, w, h))) end
		check(tag .. " ring clear of the compass", not Layout.overlaps(ring, Layout.rect("Compass", w, h)))
		check(tag .. " seal clear of the training card", not Layout.overlaps(seal, Layout.rect("Training", w, h)))
		check(tag .. " boss strip clear of the tracker", not Layout.overlaps(Layout.rect("Boss", w, h), tracker) or w < 1300)
		check(tag .. " seal clear of the action bar", not Layout.overlaps(seal, Layout.rect("ActionBar", w, h)))
	end
end
local seats, holeX, holeY = Frames.Seats, 95, 95
for i, seat in seats do
	check("seat " .. i .. " is on the ring", math.abs(math.sqrt((seat[1] - holeX) ^ 2 + (seat[2] - holeY) ^ 2) - 91) < 4)
	if i > 1 then check("seats " .. i - 1 .. " and " .. i .. " do not share clicks", math.sqrt((seat[1] - seats[i - 1][1]) ^ 2 + (seat[2] - seats[i - 1][2]) ^ 2) >= 30) end
end

-- 3. The map and the Arsenal button, dressed and undressed ------------------------------------------
modules.FrameArt = Frames
modules.CombatHudStyle = setmetatable({}, { __index = function() return roblox.Color3.new() end })
local palette = setmetatable({}, { __index = function() return roblox.Color3.new() end })
local function make(class, parent, properties) local i = new(class); for k, v in properties do i[k] = v end; i.Parent = parent; return i end
modules.HudKit = { make = make, Palette = palette, BodyFont = "", TitleFont = "", bindScale = function() return function() end end,
	label = function(parent, text, size, font, color, p) local l = make("TextLabel", parent, { Text = text }); for k, v in p or {} do l[k] = v end; return l end }
modules.SakuraKit = { Colors = palette,
	medallion = function(parent, size, position) return make("Frame", parent, { Name = "Medallion", Size = size, Position = position }) end,
	roundButton = function(parent, size, position, glyph)
		local holder = make("Frame", parent, { Name = "Holder", Position = position }); make("Frame", holder, { Name = "Disc" })
		return make("TextButton", holder, { Name = "Button", Text = glyph })
	end }
modules.MinimapRoute = { new = function() return {} end, step = function() end }
modules.MoveIcons = { draw = function(parent, kind) return make("CanvasGroup", parent, { Name = "Icon" .. kind }) end }
modules.HudLayout, modules.SpellSchema = Layout, {}
services.Players = { LocalPlayer = new("Player") }
services.ReplicatedStorage = setmetatable({}, { __index = function(t) return function(_, name) return if name == "WorldDefinitions" then { Altars = {}, Regions = {} } elseif name == "SpellSchema" then {} else t end end })
local function mapWith(): any
	local Map = load("SakuraMinimap")
	local pressed = {}
	local view = Map.new(new("ScreenGui"), { Own = function() return nil end, Entities = {} }, {
		{ Glyph = "≡", Angle = 305, Slot = 1, Press = function() table.insert(pressed, "menu") end },
		{ Glyph = "?", Angle = 55, Slot = 2, Press = function() table.insert(pressed, "help") end },
		{ Glyph = "M", Angle = 180, Slot = 3, MapOnly = true, Press = function() table.insert(pressed, "map") end } })
	return Map, view, pressed
end
do
	local Map, view, pressed = mapWith()
	check("lobby: the ring shows with all three buttons", view.Ring.Visible and view.Blossoms[1].Holder.Visible and view.Blossoms[2].Holder.Visible and view.Blossoms[3].Holder.Visible)
	for i = 1, 3 do
		local p = view.Blossoms[i].Holder.Position
		check("lobby: button " .. i .. " sits in its seat", p.X.Offset == math.round(seats[4 - i][1]) or math.abs(p.X.Offset - seats[4 - i][1]) <= 1)
		check("button " .. i .. ": the bronze seat stands in for the drawn disc", view.Blossoms[i].Seat.Visible and not view.Blossoms[i].Holder:FindFirstChild("Disc").Visible)
	end
	Map.step(view, nil, false, false)
	check("open world: no ring, the row keeps its seats", not view.Ring.Visible and not view.Disc.Visible and view.Blossoms[3].Seat.Visible)
	check("open world: seats do not touch", view.Blossoms[2].Holder.Position.X.Offset - view.Blossoms[1].Holder.Position.X.Offset >= Frames.Button)
	Map.step(view, nil, true, true)
	check("touch: today's look", not view.Ring.Visible and not view.Blossoms[1].Seat.Visible and view.Blossoms[1].Holder:FindFirstChild("Disc").Visible and not view.Blossoms[3].Holder.Visible)
	check("touch: today's places", view.Blossoms[1].Holder.Position == view.Blossoms[1].Rim)
	Map.step(view, nil, true, false)
	check("back from touch: the frame returns", view.Ring.Visible and view.Blossoms[3].Holder.Visible)
	for _, b in view.Blossoms do b.Button.Activated.Fire() end
	check("every button still does its own job", table.concat(pressed, " ") == "menu help map", table.concat(pressed, " "))
	switch(nil, true); Map.step(view, nil, true, false)
	check("switched off live: today's map", not view.Ring.Visible and not view.Blossoms[1].Seat.Visible and view.Blossoms[1].Holder:FindFirstChild("Disc").Visible
		and view.Blossoms[1].Holder.Position == view.Blossoms[1].Rim and not view.Blossoms[3].Holder.Visible)
	local _, quiet = mapWith()
	check("ids in, switch off: today's map from the start", not quiet.Ring.Visible and quiet.Blossoms[2].Holder.Position == quiet.Blossoms[2].Rim and not quiet.Blossoms[3].Holder.Visible)
	switch(true, true); Map.step(view, nil, true, false)
	check("switched on live: the frame returns", view.Ring.Visible and view.Blossoms[3].Holder.Visible)
	local seat = view.Blossoms[1].Seat
	local rest = seat.ImageColor3; view.Blossoms[1].Button.MouseEnter.Fire()
	check("a hovered button brightens", seat.ImageColor3.R > rest.R); view.Blossoms[1].Button.MouseLeave.Fire()
	check("and settles again", seat.ImageColor3 == rest)
end
do
	local Hud = load("SpellHud")
	local opened = 0
	local view = Hud.new(new("ScreenGui"), function() end, function() opened += 1 end)
	view.Root.Parent.IsA = nil
	Hud.update(view, {}, {}, 0, 0, false, { "1", "E", "B" })
	local holder = view.Menu.Parent
	local frame, plate = holder:FindFirstChild("Frame"), view.MenuKey.Parent
	local image
	for _, c in holder:GetChildren() do if c.ClassName == "ImageLabel" then image = c end end
	check("Arsenal: the bronze seal shows, the drawn one and its icon do not", image.Visible and not holder:FindFirstChild("IconArsenal").Visible)
	check("Arsenal: the whole seal is the button", view.Menu.Size.X.Offset == Frames.Arsenal.W)
	check("Arsenal: the key stands in the plate, below the swords", plate.Position.Y.Offset > 58 / 2 + 20 and view.MenuKey.Text == "B", plate.Position.Y.Offset)
	view.Menu.Activated.Fire(); check("Arsenal still opens", opened == 1)
	switch(nil, true); Hud.update(view, {}, {}, 0, 0, false, { "1", "E", "B" })
	check("switched off live: today's Arsenal", not image.Visible and holder:FindFirstChild("IconArsenal").Visible and view.Menu.Size.X.Scale == 1 and plate.BackgroundTransparency == 0)
	for k in Frames.Ids do Frames.Ids[k] = "" end
	local plain = load("SpellHud").new(new("ScreenGui"), function() end, function() end)
	check("no ids: no bronze anywhere", plain.DressMenu == nil and plain.MenuKey ~= nil)
	local _, bare = mapWith()
	check("no ids: today's map, the Map button hidden in the lobby", bare.Ring == nil and bare.Blossoms[1].Seat == nil and not bare.Blossoms[3].Holder.Visible)
	for k in Frames.Ids do Frames.Ids[k] = "art:" .. k end
end
local tracker = src("ObjectiveController")
check("the tracker gives way on touch, every frame", string.find(tracker, "self:Dress(FrameArt.on() and self.Ui.TouchHud ~= true)", 1, true) ~= nil)
do -- the real Dress, cut from the controller
	local first = assert(string.find(tracker, "function Controller.Dress(", 1, true))
	local e = table.clone(env); e.Controller, e.FrameArt = {}, Frames
	local Dress = luau.load(string.sub(tracker, first, assert(string.find(tracker, "\nend\n", first, true)) + 4) .. "return Controller.Dress", { environment = setmetatable(e, { __index = _G }) })()
	local panel = new("Frame"); panel.Position, panel.BackgroundTransparency = UDim2.new(1, -20, 0, 64), 0.15
	local line = new("UIStroke"); line.Parent = panel
	local me = { Frame = new("ImageLabel"), Framed = false, Panel = panel, Ui = { TouchHud = false } }; me.Frame.Visible = false
	Dress(me, false); check("tracker, switch off: exactly as before", panel.Position.Y.Offset == 64 and panel.BackgroundTransparency == 0.15 and line.Enabled and not me.Frame.Visible)
	Dress(me, true); check("tracker, switched on: the frame, hung higher", panel.Position.Y.Offset == Frames.PanelTop and me.Frame.Visible and not line.Enabled)
	panel.Position = UDim2.new(1, -20, 0, 64); Dress(me, true); check("a window resize cannot leave it hanging wrong", panel.Position.Y.Offset == Frames.PanelTop)
	me.Ui.TouchHud, panel.Position = true, UDim2.fromOffset(200, 72); Dress(me, false)
	check("touch: its own place is left alone", panel.Position.Y.Offset == 72 and not me.Frame.Visible)
	me.Ui.TouchHud = false; Dress(me, true); Dress(me, false); check("switched off live: all put back", panel.Position.Y.Offset == 64 and panel.BackgroundTransparency == 0.15 and line.Enabled)
end
check("the tracker keeps its size and its plain place", string.find(tracker, "Position = UDim2.new(1, -20, 0, 64), Size = UDim2.fromOffset(360, 98)", 1, true) ~= nil)

-- 4. The death screen -----------------------------------------------------------------------------
local Effects = require("../src/shared/EffectsPreference")
local time, wake = Death.Time, Settings.Respawn and Settings.Respawn.PlayerDelay or 3.5
local last = 0
for i, tear in time.Tear do last = math.max(last, tear.At + tear.For); check("tear " .. i .. " is slower than a flash", tear.For >= Effects.MinRamp) end
check("the stroke has crossed well before the player wakes", last <= wake - 1.5, last)
check("the words stand for at least 1.5 s", wake - (time.Words.At + time.Words.For) >= 1.5)
check("the loss line stands for at least 1.5 s", wake - (time.Note.At + time.Note.For) >= 1.5)
check("the dark has closed before the player is moved", time.Curtain.At + time.Curtain.For <= wake)
check("the place of death stays in sight", Death.Dark <= 0.55 and time.Curtain.At >= last)
for _, ramp in { time.Grey, time.Words.For, time.Note.For, time.Curtain.For, time.Out } do check("no ramp is a flash (" .. ramp .. ")", ramp >= Effects.MinRamp) end
check("one low sound, slowed down", Death.Sound.Pitch <= 0.7)
check("its sound is one we already have", string.find(fs.readFile("src/shared/PresentationAssets.luau"), Death.Sound.Key .. " = \"rbxassetid://", 1, true) ~= nil)
for _, v in { { 667, 375 }, { 844, 390 }, { 390, 844 }, { 1024, 768 }, { 1920, 1080 }, { 3440, 1440 } } do
	local at, tag = Death.layout(v[1], v[2]), v[1] .. "x" .. v[2]
	check(tag .. " words on screen and large", at.Words.W <= v[1] * 0.9 and at.Words.W >= math.min(v[1], v[2]) * 0.5, at.Words.W)
	check(tag .. " the loss line is below the words and on screen", at.Note.Y > at.Words.Y + at.Words.H / 2 and at.Note.Y + at.Note.H <= v[2] * 0.98, at.Note.Y + at.Note.H)
	check(tag .. " the loss line is readable", at.Note.Size >= 15)
end
local function dead(w: number, h: number): (any, any, any)
	local frame, note = new("Frame"), new("TextLabel")
	frame.AbsoluteSize = roblox.Vector2.new(w, h); note.Parent = frame
	note.Position, note.Size, note.TextSize, note.TextColor3, note.RichText, note.ZIndex = "home", "size", 18, "muted", false, 1
	return Death.new(frame, note), frame, note
end
local function count(root: any, name: string): number local n = 0; for _, d in root:GetDescendants() do if d.Name == name then n += 1 end end; return n end
do
	local screen, frame, note = dead(1920, 1080)
	local steps = services.RunService.RenderStepped
	check("the three pictures load before the first fall", #loaded == 3)
	table.clear(loaded); switch(true, nil); dead(100, 100); check("switched off, nothing is loaded", #loaded == 0); switch(true, true)
	table.clear(played); screen:Play()
	check("three layers, one set of words, loose ash", count(frame, "Layer1") + count(frame, "Layer2") + count(frame, "Layer3") == 3 and count(frame, "Words") == 1 and count(frame, "Ash") == Death.Ash)
	check("the sound plays once", #played == 1 and played[1].Key == Death.Sound.Key
		and played[1].For >= (played[1].Region.Max - played[1].Region.Min) / played[1].Pitch)
	check("the world drains", lighting:FindFirstChild("AsuraDeathGrey") ~= nil)
	run(2)
	check("after 2 s: the words and the loss line are up", frame:FindFirstChild("AshStroke"):FindFirstChild("Words").ImageTransparency == 0 and note.TextTransparency == 0)
	check("after 2 s: the place is still in sight", math.abs(frame.BackgroundTransparency - (1 - Death.Dark)) < 1e-6, frame.BackgroundTransparency)
	local moving = 0
	for _, d in frame:GetDescendants() do if d.Name == "Ash" and d.ImageTransparency < 1 then moving += 1; check("ash stays small", d.Size.X.Offset <= 1920 * 0.05) end end
	check("ash is in the air", moving >= 3, moving)
	run(wake - 2)
	check("when the player is moved it is dark behind the words", frame.BackgroundTransparency <= 0.06, frame.BackgroundTransparency)
	screen:Stop(); run(1.5)
	check("awake: the note is as the plain screen left it", note.Position == "home" and note.Size == "size" and note.TextSize == 18 and note.RichText == false and note.ZIndex == 1)
	check("awake: everything is taken away", frame:FindFirstChild("AshStroke") == nil and lighting:FindFirstChild("AsuraDeathGrey") == nil and steps.Count() == 0)
	-- woken early, then killed again at once: the first screen's endings must not touch the second
	screen:Play(); run(0.4); screen:Stop(); run(0.3); screen:Play(); run(2)
	check("dying again at once: one full screen", count(frame, "Words") == 1 and frame:FindFirstChild("AshStroke"):FindFirstChild("Words").ImageTransparency == 0 and #lighting:GetChildren() == 1 and steps.Count() == 1)
	screen:Stop(); run(1.5)
	screen:Play(); run(0.2); screen:Stop(); run(4)
	check("woken early: the dark does not close on a living player", frame:FindFirstChild("AshStroke") == nil and steps.Count() == 0 and frame.BackgroundTransparency > 0.5, frame.BackgroundTransparency)
	screen:Play(); run(2.3); screen:Stop(); run(3)
	check("woken just before the dark closes: it lifts instead", frame.BackgroundTransparency >= 1 - Death.Dark - 1e-6, frame.BackgroundTransparency)
	screen:Stop(); check("stopping twice is harmless", true)
end
do
	prefs.ReducedMotion = true
	local screen, frame = dead(844, 390); screen:Play(); run(2)
	check("reduced motion: nothing flies or tears, the stroke fades in", count(frame, "Ash") == 0 and frame:FindFirstChild("AshStroke"):FindFirstChild("Stroke"):FindFirstChild("Layer1").ImageTransparency == 0)
	screen:Stop(); run(1.5); prefs.ReducedMotion, prefs.ReducedEffects = false, true
	screen:Play(); check("reduced effects: a little ash only", count(frame, "Ash") == 4); screen:Stop(); run(1.5); prefs.ReducedEffects = false
end
-- The gift card (GiftCard): what a chest, the beads or Gao's forge gave, one card for each thing ------------------
do
	local Catalog, Spells, Weapons = require("../src/shared/ArsenalCatalog"), require("../src/simulation/SpellSchema"), require("../src/simulation/WeaponSchema")
	local Hud = load("HudForge")
	local cues, fits = 0, 0
	local gave = { ArsenalCatalog = Catalog, NarrativeCatalog = require("../src/shared/NarrativeCatalog"), EffectsPreference = { reducedMotion = function() return prefs.ReducedMotion end },
		SpellSchema = Spells, WeaponSchema = Weapons, FrameArt = Frames, HotbarArt = load("HotbarArt"), HudForge = Hud, HudLayout = Layout,
		HudKit = { Sounds = { Objective = "s" }, cue = function() cues += 1 end },
		InspectionStage = { build = function(world, source) local m = new("Model"); m.Parent = world; new("Part").Parent = world; return m end },
		ArsenalTabs = { Discipline = {} }, HudVisibility = { of = function(ui) return { Guidance = ui.Guidance } end },
		ViewportModel = { new = function() return { SetModel = function() fits += 1 end, GetMinimumFitCFrame = function() return "fit" end } end } }
	-- the schools' names and colours are the Arsenal's own table, read from its file
	local tabs = src("ArsenalTabs")
	for _, school in Spells.Disciplines do
		check("the Arsenal names the school " .. school, string.find(tabs, school .. " = { Name = ", 1, true) ~= nil)
		gave.ArsenalTabs.Discipline[school] = { Name = school, Color = roblox.Color3.new(1, 1, 1) }
	end
	check("the Arsenal hands its schools on", string.find(tabs, "Tabs.Discipline = DISCIPLINE", 1, true) ~= nil)
	local place = {}
	function place.WaitForChild(_, name) return if gave[name] then name else place end
	function place.FindFirstChild(_, name) if Weapons.Weapons[name] then return { IsA = function() return true end } end return place end
	place.Parent = place
	local e = table.clone(env)
	e.script, e.require, e.workspace = { Parent = place }, function(name) return assert(gave[name], name) end, space
	local guiService = { MenuIsOpen = false }
	e.game = { GetService = function(_, name) return if name == "ReplicatedStorage" then place elseif name == "GuiService" then guiService else services[name] end }
	e.Rect, e.CFrame = { new = function(...) return { ... } end }, { fromOrientation = function() return setmetatable({}, { __mul = function(a) return a end }) end, Angles = function() return {} end }
	local Gift = luau.load(src("GiftCard"), { debugName = "GiftCard", environment = setmetatable(e, { __index = _G }) })()

	check("the card is off in the file", Gift.Enabled == false and not Gift.on() and Gift.give({ cache = "SealedMausoleum" }) == false)
	space:SetAttribute(Gift.Attribute, true); services.RunService.Studio = false
	check("outside Studio its attribute does nothing", not Gift.on()); services.RunService.Studio = true
	-- everything each chest and each forging gives has its own card, with words that fit
	local function all(data) local list = {}; for _, g in Gift.gifts(data) do list[g.Kind .. g.Id] = g end; return list end
	local function fitting(tag, g)
		local w = Gift.words(g, "K")
		check(tag .. " " .. g.Id .. " says what it is and what it does", #w.Kind > 0 and #w.Name > 0 and #w.Use > 0 and #w.How > 0)
		check(tag .. " " .. g.Id .. " fits three rows", #w.Use <= 138, #w.Use)
	end
	for id, c in Catalog.Caches do
		local list, n = all({ cache = id }), 0
		for _, g in list do n += 1; fitting(id, g) end
		local want = (if c.Weapon then 1 else 0) + #(c.Extras or {}) + #c.Spells
		for m, count in c.Materials or {} do want += 1; check(id .. " tells how much " .. m, list["Material" .. m] and list["Material" .. m].Count == count) end
		check(id .. " has a card for each thing", n == want and #Gift.gifts({ cache = id }) == want, n)
	end
	for id, r in Catalog.Recipes do local g = Gift.gifts({ recipe = id }); check(id .. " forged has one card", #g == 1 and g[1].Id == r.Reward); fitting(id, g[1]) end
	for id in Spells.ById or {} do fitting("scroll", { Kind = "Spell", Id = id }) end
	check("ore from a foe, or nothing known, keeps the line", not Gift.give({ material = "SpiritIronOre", count = 1 }) and not Gift.give({ cache = "nowhere" }) and not Gift.give({}))
	check("the key shows on keys and pads, not on touch", string.find(Gift.words({ Kind = "Spell", Id = "WindSlash" }, "K").How, "press K", 1, true) and not string.find(Gift.words({ Kind = "Spell", Id = "WindSlash" }, "").How, "press", 1, true))

	local again = Gift.gifts({ cache = "PagodaRafters", had = { "DragonsMaw" } })
	check("what the player already had is not called new", again[3].Id == "DragonsMaw" and Gift.words(again[3], "K").How == "You already had this one" and Gift.words(again[1], "K").How ~= "You already had this one")

	-- a real chest of two scrolls and two weapons, read one card at a time
	local gui = new("ScreenGui"); gui.AbsoluteSize = roblox.Vector2.new(1600, 900)
	gui._.Events = {}; gui.GetPropertyChangedSignal = function() return signal() end
	local ui = { Gui = gui, Guidance = true, Input = { MenuOpen = false, Label = function() return "K" end } }
	local function pass(seconds) local n = math.floor(seconds * 30 + 0.5); for _ = 1, n do Gift.update(ui, 1 / 30); run(1 / 30) end end
	Gift.update(ui, 1); check("nothing given: nothing built", gui:FindFirstChild("GiftCard") == nil)
	table.clear(loaded)
	check("a chest is taken over by the card", Gift.give({ cache = "SealedMausoleum" }))
	check("its scrolls' pictures are fetched at once", #loaded == 2 and table.find(loaded, gave.HotbarArt.icon("GraveTendrils")) ~= nil and table.find(loaded, gave.HotbarArt.icon("BlackflameSurge")) ~= nil, #loaded)
	pass(1)
	local root = gui:FindFirstChild("GiftCard")
	local function up(name) return root.Visible and root:FindFirstChild("Title").Text == name end
	check("first the weapon, with its model", up(Weapons.Weapons.Odachi.Name) and root:FindFirstChild("Page").Text == "1 of 4" and fits == 1 and root:FindFirstChild("Seat"):FindFirstChild("Model").CurrentCamera ~= nil)
	check("the menu's stand is left out", #root:FindFirstChild("Seat"):FindFirstChild("Model"):FindFirstChildOfClass("WorldModel"):GetChildren() == 1)
	pass(Gift.Seconds); check("then the next", up(Weapons.Weapons.Guandao.Name) and root:FindFirstChild("Page").Text == "2 of 4")
	pass(Gift.Seconds); check("then a scroll with its painted icon", up(Spells.get("GraveTendrils").Name) and root:FindFirstChild("Seat"):FindFirstChild("Icon") ~= nil and #root:FindFirstChild("Seat"):GetChildren() == 1)
	-- it steps aside, and the reading time waits with it
	Gift.give({ material = "SpiritIronOre", count = 2 }); check("ore gained meanwhile does not touch the count", root:FindFirstChild("Page").Text == "3 of 4")
	for _, block in { function(on) guiService.MenuIsOpen = on end, function(on) ui.Input.MenuOpen = on end, function(on) ui.BossEntity = if on then "boss" else nil end, function(on) ui.Guidance = not on end } do
		block(true); pass(20); check("a menu, a boss or a talk hides the card", not root.Visible)
		block(false); pass(0.2); check("afterwards the same card is back", up(Spells.get("GraveTendrils").Name))
	end
	pass(Gift.Seconds); check("the last scroll", up(Spells.get("BlackflameSurge").Name) and root:FindFirstChild("Page").Text == "4 of 4")
	pass(Gift.Seconds + 0.5); check("then it is gone, and its picture with it", not root.Visible and #root:FindFirstChild("Seat"):GetChildren() == 0 and cues == 4, cues)
	Gift.give({ spell = "SutraOfMending" }); pass(1); Gift.give({ cache = "FrostWatchpost" }); pass(0.1)
	check("a second gift waits its turn", up("Sutra of Mending") and root:FindFirstChild("Page").Text == "1 of 2")
	pass(Gift.Seconds); check("and follows", up(Spells.get("WindSlash").Name) and root:FindFirstChild("Page").Text == "2 of 2")
	Gift.clear(); check("cleared with the interface", gui:FindFirstChild("GiftCard") == nil)

	-- where it hangs
	local o, f = Layout.Gift.Outer, Layout.Gift.Field
	for _, v in { { 844, 390 }, { 1024, 576 }, { 1096, 604 }, { 1221, 503 }, { 1280, 720 }, { 1366, 768 }, { 1920, 1080 }, { 2560, 1080 }, { 2560, 1440 }, { 3440, 1440 } } do
		local w, h = v[1], v[2]
		local tag = w .. "x" .. h .. " gift card"
		local function rect(touch) local x, y, s = Layout.gift(w, h, touch); return { X = x - o[1] * s, Y = y - o[2] * s, W = (f[1] + o[1] + o[3]) * s, H = (f[2] + o[2] + o[4]) * s }, s end
		local r, s = rect(false)
		check(tag .. " on screen", r.X >= 0 and r.Y >= 0 and r.X + r.W <= w and r.Y + r.H <= h)
		check(tag .. " readable", 14 * s >= 11, s)
		for _, other in { "ActionBar", "Vitals", "Spells", "Objective", "Compass", "Minimap" } do check(tag .. " clear of " .. other, not Layout.overlaps(r, Layout.rect(other, w, h))) end
		if w >= 1000 then check(tag .. " leaves the fighter free", r.X > w * 0.55, r.X / w) end
	end
	-- the HUD is about 58 pixels lower than the window: Roblox's own top bar
	for _, v in { { 1096, 546 }, { 1221, 445 }, { 1280, 662 }, { 1366, 710 }, { 1920, 1022 }, { 3440, 1382 } } do
		local x, y, s = Layout.gift(v[1], v[2]); local tag = v[1] .. "x" .. v[2] .. " gift card"
		local r = { X = x - o[1] * s, Y = y - o[2] * s, W = (f[1] + o[1] + o[3]) * s, H = (f[2] + o[2] + o[4]) * s }
		for _, other in { "Objective", "Compass", "Spells", "Vitals" } do check(tag .. " clear of " .. other, not Layout.overlaps(r, Layout.rect(other, v[1], v[2]))) end
		-- a pane 445 high has 78 pixels between the objective and the toast: there the card covers the empty end of a long line
		if v[2] > 500 then check(tag .. " clear of the toast", not Layout.overlaps(r, Layout.toastRect(v[1], v[2]))) end
	end
	for _, v in { { 667, 317 }, { 750, 332 }, { 844, 390 }, { 932, 430 }, { 1024, 768 }, { 1180, 762 } } do
		local x, y, s = Layout.gift(v[1], v[2], true); local tag, t = v[1] .. "x" .. v[2] .. " gift card on touch", Layout.touch(v[1], v[2])
		local r = { X = x - o[1] * s, Y = y - o[2] * s, W = (f[1] + o[1] + o[3]) * s, H = (f[2] + o[2] + o[4]) * s }
		check(tag .. " on screen", r.X >= 0 and r.Y >= 0 and r.X + r.W <= v[1] and r.Y + r.H <= v[2])
		for _, other in { "Minimap", "Compass", "Objective", "Cluster", "Spells" } do check(tag .. " clear of " .. other, not Layout.overlaps(r, t[other])) end
	end
	space:SetAttribute(Gift.Attribute, nil)
end
print(string.format("interface art: %d passed, %d failed", passed, failed))
if failed > 0 then error("interface art failed") end
