--!nonstrict
-- Photosensitivity guards for the skill screen effects, offline. ImpactFrame's grades and impact frame
-- and SkillFx's flash cue and lightning run for real on the Roblox shim, with a virtual clock and a
-- TweenService that records and interpolates. Luminance comes from a display-space model, not a render:
-- paired Studio captures (brightest and darkest arenas, Celestial Negative, a skill that calls
-- SkillFx.flash) are separate.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local PATHS = {
	Effects = "src/shared/EffectsPreference.luau",
	Kit = "src/client/Controllers/SkillKit.luau",
	Screen = "src/client/Controllers/ImpactFrame.luau",
	Fx = "src/client/Controllers/SkillFx.luau",
	Stage = "src/client/Controllers/VoidStage.luau",
	Manga = "src/client/Controllers/MangaFx.luau",
	Ink = "src/client/Controllers/InkFrames.luau",
	Nova = "src/client/Controllers/NovaInk.luau",
	Canvas = "src/client/Controllers/FireCanvas.luau",
	Storm = "src/client/Controllers/FireStorm.luau",
	BlazingSun = "src/client/Controllers/BlazingSunShow.luau",
	Supernova = "src/client/Controllers/SupernovaShow.luau",
}
local CAP = 0.05 -- flash-tier limit on effect-attributable luminance change at one pixel
local MOOD_CAP = 0.55 -- mood-tier limit on slow, non-reversing scene colour grades
local MOOD_RAMP = 0.40 -- shortest ramp in seconds for any mood-tier transition
local MOOD_HOLD = 1.0 -- shortest hold in seconds before a mood grade may reverse direction
local MOOD_RED = 0.75 -- ceiling on neutral/daylight linearised red ratio
local RATE = 1 / 3 -- shortest transition: nothing on screen changes more than three times a second
local STEEP = 2.4 / 1.055 -- steepest sRGB rise of relative luminance per unit of display value
local OVERLAY = CAP / STEEP -- most stacked opacity a dark screen layer may reach, even over white
local VIEW = roblox.Vector2.new(1920, 1080)
local WHITE = roblox.Color3.new(1, 1, 1)
local rgb = roblox.Color3.fromRGB
local EPS = 1e-6

local passed, failed = 0, 0
local function check(name: string, ok: any, detail: any?)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL  " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function section(name: string, body: () -> ())
	local ok, err = pcall(body)
	if not ok then
		failed += 1
		print("FAIL  " .. name .. " raised: " .. tostring(err))
	end
end

-------------------------------------------------------------------------------------------------
-- Harness: virtual clock, recording TweenService, property hooks, services
-------------------------------------------------------------------------------------------------

local now = 0
local queue = {}
local errors: { string } = {}
local function schedule(co: thread, at: number, ...)
	table.insert(queue, { At = at, Co = co, Args = table.pack(...) })
end
local fakeTask = {}
function fakeTask.spawn(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	local ok, err = coroutine.resume(co, ...)
	if not ok then table.insert(errors, tostring(err)) end
	return co
end
function fakeTask.defer(f, ...)
	local co = if type(f) == "thread" then f else coroutine.create(f)
	schedule(co, now, ...)
	return co
end
function fakeTask.delay(t, f, ...)
	local co = coroutine.create(f)
	schedule(co, now + (t or 0), ...)
	return co
end
function fakeTask.wait(t)
	schedule(coroutine.running(), now + (t or 0))
	coroutine.yield()
	return t or 0
end
function fakeTask.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].Co == co then table.remove(queue, i) end
	end
end

-- Writes made by module code to hooked properties (a tween's own steps are not recorded).
local store = setmetatable({}, { __mode = "k" })
local writes = {}
local quiet = false
local DEFAULTS = {
	Brightness = 0, Contrast = 0, Saturation = 0, TintColor = WHITE,
	BackgroundTransparency = 0, ImageTransparency = 0, TextTransparency = 0,
	BackgroundColor3 = rgb(163, 162, 165), ImageColor3 = WHITE,
	Size = roblox.UDim2.new(0, 0, 0, 0), Position = roblox.UDim2.new(0, 0, 0, 0), Rotation = 0,
	Intensity = 0,
}
local function hook(class: string, prop: string, defaultOverride: any?)
	roblox.implementProperty(class, prop, function(o)
		local s = store[o]
		local v = s and s[prop]
		if v == nil then
			return if defaultOverride ~= nil then defaultOverride else DEFAULTS[prop]
		end
		return v
	end, function(o, v)
		store[o] = store[o] or {}
		store[o][prop] = v
		if not quiet then table.insert(writes, { Instance = o, Property = prop, Value = v, At = now }) end
	end)
end
for _, p in { "Brightness", "Contrast", "Saturation", "TintColor" } do hook("ColorCorrectionEffect", p) end
for _, class in { "GuiObject", "ViewportFrame", "TextLabel" } do
	for _, p in { "BackgroundTransparency", "BackgroundColor3", "Size", "Position", "Rotation" } do hook(class, p) end
end
for _, p in { "ImageTransparency", "ImageColor3" } do hook("ViewportFrame", p) end
hook("TextLabel", "TextTransparency", 0)
hook("BloomEffect", "Intensity", 0)
hook("BlurEffect", "Size", 0)

local tweens = {}
local active = {}
local function lerp(a, b, u)
	if type(a) == "number" and type(b) == "number" then return a + (b - a) * u end
	local kind = typeof(a)
	if (kind == "Color3" or kind == "Vector3") and typeof(b) == kind then return a:Lerp(b, u) end
	return if u >= 1 then b else a
end
local function endTween(t, state: string)
	local i = table.find(active, t)
	if i then table.remove(active, i) end
	t.State, t.Ended = state, now
	for _, fn in table.clone(t.Listeners) do
		local ok, err = pcall(fn, roblox.Enum.PlaybackState[state])
		if not ok then table.insert(errors, tostring(err)) end
	end
end
local function stepTweens()
	for _, t in table.clone(active) do
		if t.State == "Playing" then
			local u = if t.Time > 0 then math.clamp((now - t.Started) / t.Time, 0, 1) else 1
			quiet = true
			for prop, goal in t.Goal do t.Instance[prop] = lerp(t.From[prop], goal, u) end
			quiet = false
			if u >= 1 then endTween(t, "Completed") end
		end
	end
end
local function newTween(instance, info, goal)
	local t = { Instance = instance, Goal = goal, Time = info.Time or 1, Style = info.EasingStyle, Created = now, State = "Idle", Listeners = {} }
	t.Completed = { Connect = function(_, fn)
		table.insert(t.Listeners, fn)
		return { Connected = true, Disconnect = function() end }
	end }
	function t.Play(self)
		-- A newer tween on the same property cancels the older one, as in Roblox.
		for _, other in table.clone(active) do
			if other.Instance == self.Instance then
				for prop in self.Goal do
					if other.Goal[prop] ~= nil then
						endTween(other, "Cancelled")
						break
					end
				end
			end
		end
		self.State, self.Started, self.From = "Playing", now, {}
		for prop in self.Goal do self.From[prop] = self.Instance[prop] end
		table.insert(active, self)
	end
	function t.Cancel(self)
		if self.State == "Playing" then endTween(self, "Cancelled") end
	end
	function t.Destroy(self) self:Cancel() end
	table.insert(tweens, t)
	return t
end

-- Runs every callback due by `limit` in time order; `sample` also sees the screen at each callback,
-- so a peak reached exactly when an envelope turns is measured, not skipped between frames.
local function runDue(limit: number, sample: ((number) -> ())?)
	while true do
		local best, index = nil, nil
		for i, item in queue do
			if item.At <= limit + 1e-12 and (best == nil or item.At < best.At) then best, index = item, i end
		end
		if not best then return end
		table.remove(queue, index)
		if best.At > now then now = best.At end
		stepTweens()
		if sample then sample(now) end
		if coroutine.status(best.Co) == "suspended" then
			local ok, err = coroutine.resume(best.Co, table.unpack(best.Args, 1, best.Args.n))
			if not ok then table.insert(errors, tostring(err)) end
		end
	end
end
local renderSteps: { [string]: (number) -> () } = {}
local function fireRender(dt: number)
	for _, fn in table.clone(renderSteps) do
		local ok, err = pcall(fn, dt)
		if not ok then table.insert(errors, tostring(err)) end
	end
end
local function advance(seconds: number, sample: ((number) -> ())?, dt: number?)
	local stop = now + seconds
	local step = dt or 1 / 60
	while now < stop - 1e-9 do
		local prev = now
		local target = math.min(stop, now + step)
		runDue(target, sample)
		now = target
		stepTweens()
		fireRender(now - prev)
		if sample then sample(now) end
	end
end

local Connection = { __type = "RBXScriptConnection" }
Connection.__index = Connection
function Connection.Disconnect(self) self.Connected = false end
local heartbeat = { Links = {} }
function heartbeat.Connect(self, fn)
	local link = setmetatable({ Fn = fn, Connected = true }, Connection)
	table.insert(self.Links, link)
	return link
end
function heartbeat.Fire(self, dt)
	for _, link in table.clone(self.Links) do
		if link.Connected then
			local ok, err = pcall(link.Fn, dt)
			if not ok then table.insert(errors, tostring(err)) end
		end
	end
end

local created = {}
local function newInstance(class: string)
	local o = roblox.Instance.new(class)
	table.insert(created, { Instance = o, At = now })
	return o
end

local lighting = roblox.Instance.new("Lighting")
local player = roblox.Instance.new("Player")
local playerGui = roblox.Instance.new("PlayerGui")
playerGui.Parent = player
local camera = {
	ViewportSize = VIEW, CFrame = roblox.CFrame.new(0, 5, 12), FieldOfView = 70,
	WorldToViewportPoint = function(_, _pos) return roblox.Vector3.new(VIEW.X * 0.5, VIEW.Y * 0.4, 10), true end,
}
local workspace = roblox.Instance.new("Workspace")
local terrain = { WaterTransparency = 0.5, WaterReflectance = 0.5, WaterWaveSize = 0.15 }
roblox.implementProperty("Workspace", "CurrentCamera", function() return camera end, function(_, v) camera = v end)
roblox.implementProperty("Workspace", "Terrain", function() return terrain end, function() end)
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	for i, p in parts do p.CFrame = frames[i] end
end)
local Assets = { Textures = {
	Ember = "rbxassetid://1", Flame = "rbxassetid://2", Ribbon = "rbxassetid://3", Smoke = "rbxassetid://4",
	GithubFlame = "rbxassetid://5", GithubSmoke = "rbxassetid://6",
} }
local services: { [string]: any } = {
	Lighting = lighting,
	Players = { LocalPlayer = player },
	Workspace = workspace,
	TweenService = { Create = function(_, instance, info, goal) return newTween(instance, info, goal) end },
	RunService = {
		Heartbeat = heartbeat,
		BindToRenderStep = function(_, name: string, _priority: number, fn: (number) -> ()) renderSteps[name] = fn end,
		UnbindFromRenderStep = function(_, name: string) renderSteps[name] = nil end,
	},
}
local function env(parent: any?)
	return {
		game = { GetService = function(_, name) return assert(services[name], name) end },
		script = { Parent = parent or {} },
		require = function(m) return m end,
		task = fakeTask,
		os = { clock = function() return now end, time = os.time },
		Instance = { new = newInstance },
		Color3 = roblox.Color3, Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, CFrame = roblox.CFrame,
		UDim2 = roblox.UDim2, UDim = roblox.UDim, Enum = roblox.Enum, NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		TweenInfo = { new = function(t, style, direction) return { Time = t, EasingStyle = style, EasingDirection = direction } end },
	}
end
local function load(path: string, parent: any?): any
	return luau.load(fs.readFile(path), { debugName = path, environment = env(parent) })()
end
local Effects = load(PATHS.Effects)
services.ReplicatedStorage = { AsurasPath = { Shared = { EffectsPreference = Effects, PresentationAssets = Assets } } }
local Kit = load(PATHS.Kit)
local Screen = load(PATHS.Screen, { SkillKit = Kit })
local Fx = load(PATHS.Fx, { SkillKit = Kit, ImpactFrame = Screen })
local Stage = load(PATHS.Stage, { SkillKit = Kit, SkillCinema = { clipping = function() end } })
local Manga = load(PATHS.Manga, { SkillKit = Kit, ImpactFrame = Screen })
local Ink = load(PATHS.Ink, { SkillKit = Kit, MangaFx = Manga, ImpactFrame = Screen })
local Nova = load(PATHS.Nova, { SkillKit = Kit, MangaFx = Manga, InkFrames = Ink, ImpactFrame = Screen })
local Canvas = load(PATHS.Canvas, { SkillKit = Kit, ImpactFrame = Screen })
local Storm = load(PATHS.Storm, { SkillKit = Kit, ImpactFrame = Screen })
local FLOOR = Effects.FlashFloor

local function character(): any
	local model = roblox.Instance.new("Model")
	model.Name = "Caster"
	for _, name in { "Head", "HumanoidRootPart", "LeftHand", "RightHand" } do
		local p = roblox.Instance.new("Part")
		p.Name, p.Parent = name, model
	end
	return model
end
local function flush(trove)
	Kit.clean(trove)
	advance(1.5)
end

-------------------------------------------------------------------------------------------------
-- Luminance model: ColorCorrectionEffect in display space (brightness, contrast about mid-grey,
-- saturation about Rec. 601 luma, then tint), relative luminance per WCAG
-------------------------------------------------------------------------------------------------

local function lin(v: number): number
	v = math.clamp(v, 0, 1)
	return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
end
local function luminance(c): number
	return 0.2126 * lin(c.R) + 0.7152 * lin(c.G) + 0.0722 * lin(c.B)
end
local function redRatioOfColor(c): number
	local rl, gl, bl = lin(c.R), lin(c.G), lin(c.B)
	local total = rl + gl + bl
	return if total > 0 then rl / total else 0
end
local function correct(c: { number }, cc): { number }
	local tint = cc.TintColor or WHITE
	local t = { tint.R, tint.G, tint.B }
	local out = {}
	for i = 1, 3 do out[i] = ((c[i] + (cc.Brightness or 0)) - 0.5) * (1 + (cc.Contrast or 0)) + 0.5 end
	local luma = 0.299 * out[1] + 0.587 * out[2] + 0.114 * out[3]
	for i = 1, 3 do out[i] = math.clamp((luma + (out[i] - luma) * (1 + (cc.Saturation or 0))) * t[i], 0, 1) end
	return out
end
local function gradeRedRatio(list: { any }): number
	local probes = { { 128 / 255, 128 / 255, 128 / 255 }, { 230 / 255, 230 / 255, 225 / 255 } }
	local worst = 0
	for _, p in probes do
		local c = { p[1], p[2], p[3] }
		for _, cc in list do c = correct(c, cc) end
		local rl, gl, bl = lin(c[1]), lin(c[2]), lin(c[3])
		local total = rl + gl + bl
		local r = if total > 0 then rl / total else 0
		if r > worst then worst = r end
	end
	return worst
end
-- Probe values crowd near white, where a small display change moves luminance most.
local PROBES = { 0, 0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.85, 0.9, 0.95, 0.97, 0.98, 0.99, 0.995, 1 }
local function worstGrade(list: { any }): number
	if #list == 0 then return 0 end
	local worst = 0
	for _, r in PROBES do
		for _, g in PROBES do
			for _, b in PROBES do
				local c = { r, g, b }
				for _, cc in list do c = correct(c, cc) end
				local before = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
				local d = math.abs(0.2126 * lin(c[1]) + 0.7152 * lin(c[2]) + 0.0722 * lin(c[3]) - before)
				if d > worst then worst = d end
			end
		end
	end
	return worst
end
local function worstStep(beforeList: { any }, afterList: { any }): number
	local worst = 0
	for _, r in PROBES do
		for _, g in PROBES do
			for _, b in PROBES do
				local a, x = { r, g, b }, { r, g, b }
				for _, cc in beforeList do a = correct(a, cc) end
				for _, cc in afterList do x = correct(x, cc) end
				local la = 0.2126 * lin(a[1]) + 0.7152 * lin(a[2]) + 0.0722 * lin(a[3])
				local lx = 0.2126 * lin(x[1]) + 0.7152 * lin(x[2]) + 0.0722 * lin(x[3])
				local d = math.abs(lx - la)
				if d > worst then worst = d end
			end
		end
	end
	return worst
end
local function liveGrades(): { any }
	local list = {}
	for _, c in lighting:GetChildren() do
		if c.ClassName == "ColorCorrectionEffect" then
			table.insert(list, { Brightness = c.Brightness, Contrast = c.Contrast, Saturation = c.Saturation, TintColor = c.TintColor })
		end
	end
	return list
end
local function screenDelta(): number
	return worstGrade(liveGrades())
end
local SMOOTH = { Linear = true, Sine = true, Quad = true, Cubic = true, Quart = true, Quint = true, Exponential = true, Circular = true }
local CHANNELS = { "Brightness", "Contrast", "Saturation", "TintColor" }
local function channelWrites(cc, from: number): number
	local n = 0
	for i = from + 1, #writes do
		local w = writes[i]
		if w.Instance == cc and table.find(CHANNELS, w.Property) then n += 1 end
	end
	return n
end
local function tweensOn(instance, from: number, prop: string?): { any }
	local list = {}
	for i = from + 1, #tweens do
		local t = tweens[i]
		if t.Instance == instance and (prop == nil or t.Goal[prop] ~= nil) then table.insert(list, t) end
	end
	return list
end
local function allAtLeast(list: { any }, seconds: number): boolean
	for _, t in list do
		if t.Time < seconds - 1e-9 then return false end
	end
	return true
end
local function allSmooth(list: { any }): boolean
	for _, t in list do
		if t.Style == nil or not SMOOTH[t.Style.Name] then return false end
	end
	return true
end
local function isNeutral(cc): boolean
	local t = cc.TintColor
	return math.abs(cc.Brightness) < EPS and math.abs(cc.Contrast) < EPS and math.abs(cc.Saturation) < EPS
		and math.abs(t.R - 1) < EPS and math.abs(t.G - 1) < EPS and math.abs(t.B - 1) < EPS
end

-------------------------------------------------------------------------------------------------
-- P. The shared budget in EffectsPreference
-------------------------------------------------------------------------------------------------

section("P budget", function()
	check("P-01 the shared luminance cap is 0.05", Effects.LuminanceCap == CAP, Effects.LuminanceCap)
	check("P-02 no transition is shorter than a third of a second", type(Effects.MinRamp) == "number" and Effects.MinRamp >= RATE, Effects.MinRamp)
	local seed, worstRatio = 17, 0
	local function rand(): number
		seed = (seed * 48271) % 2147483647
		return seed / 2147483647
	end
	for _ = 1, 40 do
		local g = { Brightness = rand() * 0.06 - 0.03, Contrast = rand() * 0.1 - 0.05, Saturation = rand() * 0.2 - 0.1,
			TintColor = roblox.Color3.new(1 - rand() * 0.03, 1 - rand() * 0.03, 1 - rand() * 0.03) }
		worstRatio = math.max(worstRatio, worstGrade({ g }) / Effects.gradeAmplitude(g))
	end
	for name, g in Stage.Grades do
		local amplitude = Effects.gradeAmplitude(g)
		if amplitude > 0 then worstRatio = math.max(worstRatio, worstGrade({ g }) / amplitude) end
		if name == "Neutral" then check("P-03 a neutral grade costs nothing", amplitude == 0) end
	end
	check("P-04 a grade's amplitude never understates its modelled luminance change", worstRatio <= 1 + EPS, string.format("%.3f", worstRatio))
	check("P-05 reduced flashes keeps a share, not none", Effects.flash(1) == 1 and FLOOR > 0 and FLOOR < 1)
	check("P-06 mood tier constants are configured safely", Effects.MoodLuminanceCap == MOOD_CAP
		and type(Effects.MoodMinRamp) == "number" and Effects.MoodMinRamp >= MOOD_RAMP
		and type(Effects.MoodMinHold) == "number" and Effects.MoodMinHold >= MOOD_HOLD
		and type(Effects.MoodRedCeiling) == "number" and Effects.MoodRedCeiling <= MOOD_RED
		and type(Effects.MinRecut) == "number" and Effects.MinRecut >= RATE)
	local moodOk = type(Effects.moodDelta) == "function"
	if moodOk then
		local td, tr = Effects.moodDelta(Stage.Grades.TealVoid)
		local dd, dr = Effects.moodDelta(Stage.Grades.Duotone)
		moodOk = math.abs(td - worstGrade({ Stage.Grades.TealVoid })) < 1e-4 and tr < MOOD_RED and dd > MOOD_CAP and dr > MOOD_RED
	end
	check("P-07 moodDelta matches the display-space model and flags saturated red", moodOk)
end)

-------------------------------------------------------------------------------------------------
-- A. Global grades: Screen.grade, settle and pulse
-------------------------------------------------------------------------------------------------

section("A grades", function()
	local trove = Kit.trove()
	local mark = #writes
	local cc = Screen.grade(trove)
	check("A-01 grade() adds a neutral colour grade under Lighting without touching a channel", cc.Parent == lighting
		and cc.ClassName == "ColorCorrectionEffect" and isNeutral(cc) and channelWrites(cc, mark) == 0)
	flush(trove)

	-- Every settle the callers make (VoidStage grades and durations), plus the strongest grade there is.
	for _, case in { { "Duotone", 0.04 }, { "Ember", 0.05 }, { "TealVoid", 0.3 }, { "Neutral", 0.5 }, { "Neutral", 0.2 }, { "White", 0 } } do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		local w, tw = #writes, #tweens
		Screen.settle(t, grade, Stage.Grades[case[1]], case[2])
		local peak, peakRed = 0, 0
		advance(1, function()
			local live = liveGrades()
			peak = math.max(peak, worstGrade(live))
			peakRed = math.max(peakRed, gradeRedRatio(live))
		end, 1 / 30)
		local moves = tweensOn(grade, tw)
		local label = case[1] .. " over " .. case[2] .. " s"
		check("A-02 settle " .. label .. " moves only through tweens", channelWrites(grade, w) == 0 and #moves >= 1)
		check("A-03 settle " .. label .. " eases for at least a third of a second", allAtLeast(moves, RATE) and allSmooth(moves))
		check("A-04 settle " .. label .. " stays within the mood cap and red ceiling", peak <= MOOD_CAP + EPS and peakRed <= MOOD_RED + EPS,
			string.format("delta %.4f red %.3f", peak, peakRed))
		flush(t)
	end

	-- Reduced flashes scales every channel, tint included, by the same share.
	local goals = {}
	for _, reduced in { false, true } do
		Effects.set({ ReducedFlashes = reduced })
		local t = Kit.trove()
		local grade = Screen.grade(t)
		local tw = #tweens
		Screen.settle(t, grade, Stage.Grades.TealVoid, 0.3)
		local moves = tweensOn(grade, tw)
		goals[reduced] = if #moves > 0 then moves[#moves].Goal else {}
		flush(t)
	end
	Effects.set({ ReducedFlashes = false })
	local function ratio(key: string): number
		local a, b = goals[false][key], goals[true][key]
		if key == "TintColor" then
			if not a or not b then return 1 end
			return (1 - b.G) / (1 - a.G)
		end
		if a == nil or b == nil or a == 0 then return 1 end
		return b / a
	end
	local scaledAll = true
	for _, key in CHANNELS do
		if math.abs(ratio(key) - FLOOR) > 1e-4 then scaledAll = false end
	end
	check("A-05 reduced flashes scales brightness, contrast, saturation and tint alike", scaledAll,
		string.format("B %.2f C %.2f S %.2f T %.2f", ratio("Brightness"), ratio("Contrast"), ratio("Saturation"), ratio("TintColor")))

	-- A pulse eases in, holds and eases out: no channel is ever set directly.
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		local w, tw = #writes, #tweens
		local peak = 0
		Screen.pulse(t, grade, Stage.Grades.White, 0.2, 0.1)
		advance(2, function() peak = math.max(peak, screenDelta()) end, 1 / 30)
		local moves = tweensOn(grade, tw)
		check("A-06 pulse never snaps a channel", channelWrites(grade, w) == 0)
		check("A-07 pulse eases in and out over at least a third of a second each", #moves >= 2 and allAtLeast(moves, RATE) and allSmooth(moves), #moves)
		check("A-08 pulse returns to neutral within the cap", isNeutral(grade) and peak <= CAP + EPS and peak > 0, string.format("%.4f", peak))
		flush(t)
	end

	-- Overlap: two casts' pulses at once, then a third while the first fades, never stack past the cap.
	do
		local ta, tb = Kit.trove(), Kit.trove()
		local a, b = Screen.grade(ta), Screen.grade(tb)
		local peak = 0
		local function sample() peak = math.max(peak, screenDelta()) end
		Screen.pulse(ta, a, Stage.Grades.White, 0.3, 0.4)
		advance(0.1, sample, 1 / 30)
		Screen.pulse(tb, b, Stage.Grades.White, 0.3, 0.4)
		advance(0.8, sample, 1 / 30)
		Screen.pulse(tb, b, Stage.Grades.Duotone, 0.2, 0.2)
		advance(2, sample, 1 / 30)
		check("A-09 two overlapping pulses never exceed the cap", peak <= CAP + EPS, string.format("%.4f", peak))
		flush(ta)
		flush(tb)
	end

	-- Overlapping settles across two grades, one interrupted mid-move.
	do
		local ta, tb = Kit.trove(), Kit.trove()
		local a, b = Screen.grade(ta), Screen.grade(tb)
		local peak = 0
		local function sample() peak = math.max(peak, screenDelta()) end
		Screen.settle(ta, a, Stage.Grades.Duotone, 0.04)
		advance(0.2, sample, 1 / 30)
		Screen.settle(tb, b, Stage.Grades.Ember, 0.05)
		advance(0.2, sample, 1 / 30)
		Screen.settle(ta, a, Stage.Grades.Neutral, 0.5)
		advance(0.1, sample, 1 / 30)
		Screen.settle(tb, b, Stage.Grades.White, 0)
		advance(1.5, sample, 1 / 30)
		Screen.settle(ta, a, Stage.Grades.TealVoid, 0.3)
		advance(1.5, sample, 1 / 30)
		check("A-10 overlapping settles on two grades never exceed the mood cap", peak <= MOOD_CAP + EPS, string.format("%.4f", peak))
		flush(ta)
		flush(tb)
	end

	-- Ending a cast mid-grade eases back to neutral, then removes the effect.
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.settle(t, grade, Stage.Grades.Ember, 0.05)
		advance(0.5)
		local w, tw = #writes, #tweens
		Kit.clean(t)
		local fade = tweensOn(grade, tw, "Brightness")
		local held = grade.Parent == lighting
		advance(1)
		check("A-11 ending a cast eases its grade out instead of cutting it", held and #fade >= 1 and allAtLeast(fade, RATE)
			and channelWrites(grade, w) == 0 and grade.Parent == nil and isNeutral(grade))
	end

	-- The callers' own sequences: Blazing Sun and Celestial Supernova.
	do
		local errs = #errors
		local peak = 0
		local function sample() peak = math.max(peak, screenDelta()) end
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.settle(t, grade, Stage.Grades.Duotone, 0.04)
		advance(1.2, sample, 1 / 30)
		Screen.settle(t, grade or Screen.grade(t), Stage.Grades.Ember, 0.05)
		advance(2, sample, 1 / 30)
		Screen.settle(t, grade or Screen.grade(t), Stage.Grades.Neutral, 0.5)
		advance(1.6, sample, 1 / 30)
		local settled = isNeutral(grade)
		Kit.clean(t)
		advance(1, sample, 1 / 30)
		check("A-12 Blazing Sun's grade sequence stays in the mood tier and keeps its look", peak <= MOOD_CAP + EPS and peak >= 0.45 and settled and grade.Parent == nil
			and #errors == errs, string.format("%.4f", peak))
		peak = 0
		local s = Kit.trove()
		local nova = Screen.grade(s)
		Screen.settle(s, nova, Stage.Grades.TealVoid, 0.3)
		advance(2, sample, 1 / 30)
		Screen.settle(s, nova, Stage.Grades.Neutral, 0.2)
		advance(1, sample, 1 / 30)
		Kit.clean(s)
		advance(1, sample, 1 / 30)
		check("A-13 Celestial Supernova's grade sequence stays in the mood tier and keeps its look", peak <= MOOD_CAP + EPS and peak >= 0.15 and nova.Parent == nil
			and #errors == errs, string.format("%.4f", peak))
	end

	-- A-14: rapid reversal cooldown on mood settles (defers reversal until MoodMinHold = 1.0 s).
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		local t0 = now
		Screen.settle(t, grade, Stage.Grades.Duotone, 0.4)
		advance(0.2)
		local tw = #tweens
		Screen.settle(t, grade, Stage.Grades.White, 0.4)
		local earlyMoves = tweensOn(grade, tw)
		advance(1.5)
		local allMoves = tweensOn(grade, tw)
		local waited = #earlyMoves == 0 and #allMoves >= 1 and (allMoves[1].Created - t0) >= MOOD_HOLD - 1e-4
		check("A-14 mood settle defers a direction reversal until MoodMinHold", waited,
			string.format("early=%d firstAt=%.3f", #earlyMoves, if #allMoves > 0 then allMoves[1].Created - t0 else -1))
		flush(t)
	end

	-- A-15: Finding 13 (flash tier) switching directly from brightening pulse to darkening pulse cannot swing > LuminanceCap.
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.pulse(t, grade, Stage.Grades.White, 1.0, 0.4)
		advance(0.4)
		local before = liveGrades()
		local peakStep = 0
		Screen.pulse(t, grade, { Brightness = -0.5, Contrast = 0, Saturation = 0, TintColor = WHITE }, 0.5, 0.4)
		advance(0.4, function() peakStep = math.max(peakStep, worstStep(before, liveGrades())) end, 1 / 30)
		check("A-15 flash pulse measures step from current values and never swings past LuminanceCap", peakStep <= CAP + EPS, string.format("%.4f", peakStep))
		flush(t)
	end

	-- A-16: Finding 13 (mood tier) switching directly from brightening settle to darkening settle cannot swing > MoodLuminanceCap.
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.settle(t, grade, Stage.Grades.White, 0.4)
		advance(1.2)
		local before = liveGrades()
		local beforeDelta = worstGrade(before)
		local peakStep = 0
		Screen.settle(t, grade, Stage.Grades.Ember, 0.4)
		advance(0.6, function() peakStep = math.max(peakStep, worstStep(before, liveGrades())) end, 1 / 30)
		check("A-16 mood settle measures step from current values and never swings past MoodLuminanceCap", beforeDelta >= 0.45 and peakStep <= MOOD_CAP + EPS,
			string.format("before=%.4f step=%.4f", beforeDelta, peakStep))
		flush(t)
	end
end)

-------------------------------------------------------------------------------------------------
-- B. The impact frame: Screen.frame
-------------------------------------------------------------------------------------------------

local function absSize(o): (number, number)
	if o.ClassName == "ScreenGui" or o.Parent == nil then return VIEW.X, VIEW.Y end
	local pw, ph = absSize(o.Parent)
	local s = o.Size
	local w, h = s.X.Scale * pw + s.X.Offset, s.Y.Scale * ph + s.Y.Offset
	local aspect = o:FindFirstChildOfClass("UIAspectRatioConstraint")
	if aspect then
		local ratio = aspect.AspectRatio or 1
		if aspect.DominantAxis == roblox.Enum.DominantAxis.Height then w = h * ratio else h = w / ratio end
	end
	return w, h
end
local function transparencyOf(o): number
	if o.ClassName == "ViewportFrame" then return math.min(o.BackgroundTransparency, o.ImageTransparency) end
	return o.BackgroundTransparency
end
local TRANSPARENCY = { BackgroundTransparency = true, ImageTransparency = true }
local GEOMETRY = { Size = true, Position = true, Rotation = true }

-- Runs one frame and records every layer's opacity, colour, writes and tweens until it is gone.
local function runFrame(palette: string, reduced: boolean, seconds: number, interrupt: number?)
	Effects.set({ ReducedFlashes = reduced })
	local trove = Kit.trove()
	local c0, tw0 = #created, #tweens
	Screen.frame(trove, character(), seconds, Screen.Palettes[palette])
	local built = #writes
	local gui = nil
	for i = c0 + 1, #created do
		if created[i].Instance.ClassName == "ScreenGui" then gui = created[i].Instance end
	end
	local layers = {}
	if gui then
		for _, d in gui:GetDescendants() do
			if d:IsA("GuiObject") or d.ClassName == "ViewportFrame" then
				local w, h = absSize(d)
				table.insert(layers, { Instance = d, Area = math.min(1, (w * h) / (VIEW.X * VIEW.Y)), Covers = w >= VIEW.X * 0.95 and h >= VIEW.Y * 0.95,
					Initial = transparencyOf(d), MinBack = d.BackgroundTransparency,
					MinImage = if d.ClassName == "ViewportFrame" then d.ImageTransparency else 1 })
			end
		end
	end
	local function sample()
		for _, l in layers do
			l.MinBack = math.min(l.MinBack, l.Instance.BackgroundTransparency)
			if l.Instance.ClassName == "ViewportFrame" then l.MinImage = math.min(l.MinImage, l.Instance.ImageTransparency) end
		end
	end
	local cleanedAt, wClean, twClean, presentAfterClean = nil, nil, nil, nil
	if interrupt then
		advance(interrupt, sample)
		cleanedAt, wClean, twClean = now, #writes, #tweens
		Kit.clean(trove)
		presentAfterClean = gui ~= nil and gui.Parent ~= nil
	end
	advance(seconds + 2, sample)
	for _, l in layers do
		l.BackPeak, l.ImagePeak = 1 - l.MinBack, 1 - l.MinImage
		l.Peak = math.max(l.BackPeak, l.ImagePeak)
		l.Final = transparencyOf(l.Instance)
	end
	Effects.set({ ReducedFlashes = false })
	local result = { Gui = gui, Layers = layers, Built = built, Tweens = tw0, Trove = trove, CleanedAt = cleanedAt,
		WritesAtClean = wClean, TweensAtClean = twClean, PresentAfterClean = presentAfterClean, Gone = gui == nil or gui.Parent == nil }
	flush(trove)
	return result
end

section("B frame", function()
	local runs = {}
	for _, palette in { "Fire", "FireNegative", "Celestial", "CelestialNegative" } do
		for _, reduced in { false, true } do
			local run = runFrame(palette, reduced, 0.5)
			runs[palette .. (if reduced then "/reduced" else "")] = run
			local label = palette .. (if reduced then " (reduced flashes)" else "")
			check("B-00 " .. label .. " frame builds its discs, lines and silhouettes", run.Gui ~= nil and #run.Layers >= 50, #run.Layers)

			local coverOk, opaqueOk, whiteOk, inkOk = true, true, true, true
			local largeSum, smallMax = 0, 0
			for _, l in run.Layers do
				local o = l.Instance
				if l.Covers and l.BackPeak > OVERLAY + EPS then coverOk = false end
				if l.Peak >= 0.5 then opaqueOk = false end
				if l.BackPeak > 1e-4 then
					local c = o.BackgroundColor3
					if math.min(c.R, c.G, c.B) >= 0.9 then whiteOk = false end
					if luminance(c) > 0.06 then inkOk = false end
				end
				if l.ImagePeak > 1e-4 and luminance(o.ImageColor3) > 0.06 then inkOk = false end
				if l.Area > 0.01 then largeSum += l.Peak else smallMax = math.max(smallMax, l.Peak) end
			end
			check("B-01 " .. label .. ": no full-viewport layer is drawn above a faint ink wash", coverOk)
			check("B-02 " .. label .. ": no layer is opaque", opaqueOk)
			check("B-03 " .. label .. ": no visible background is white", whiteOk)
			check("B-04 " .. label .. ": every drawn colour is ink-dark", inkOk)
			-- Large layers can all stack on one pixel; thin lines cross each other only where they fade out.
			local stack = largeSum + smallMax
			check("B-05 " .. label .. ": the stacked layers stay within the cap even over white", STEEP * stack <= CAP + EPS, string.format("%.4f", STEEP * stack))

			local geometry, times = 0, {}
			for i = run.Built + 1, #writes do
				local w = writes[i]
				for _, l in run.Layers do
					if l.Instance == w.Instance and GEOMETRY[w.Property] then
						geometry += 1
						if times[#times] ~= w.At then table.insert(times, w.At) end
						break
					end
				end
			end
			local burst = 0
			for i = 1, #times do
				local n = 0
				for j = i, #times do
					if times[j] - times[i] < 1 then n += 1 end
				end
				burst = math.max(burst, n)
			end
			check("B-06 " .. label .. ": no loop rebuilds the pattern once it is built", geometry == 0, geometry)
			check("B-07 " .. label .. ": the pattern changes at most three times in any second", burst <= 3, burst)

			local startsClear, endsClear, tweenOnly, slow, timing, oneEnvelope = true, true, true, true, nil, true
			for _, l in run.Layers do
				if l.Peak > 1e-4 then
					if math.abs(l.Initial - 1) > EPS then startsClear = false end
					if math.abs(l.Final - 1) > EPS then endsClear = false end
					local mine = {}
					for i = run.Tweens + 1, #tweens do
						local t = tweens[i]
						if t.Instance == l.Instance then
							for prop in t.Goal do
								if TRANSPARENCY[prop] then table.insert(mine, string.format("%.3f/%.3f", t.Created, t.Time)); break end
							end
							if t.Time < RATE - 1e-9 or not (t.Style and SMOOTH[t.Style.Name]) then slow = false end
						end
					end
					local signature = table.concat(mine, ",")
					if timing == nil then timing = signature elseif timing ~= signature then oneEnvelope = false end
					for i = run.Built + 1, #writes do
						local w = writes[i]
						if w.Instance == l.Instance and TRANSPARENCY[w.Property] then tweenOnly = false end
					end
				end
			end
			check("B-08 " .. label .. ": every layer starts and ends fully clear", startsClear and endsClear)
			check("B-09 " .. label .. ": layers fade only through eased tweens of at least a third of a second", tweenOnly and slow)
			check("B-10 " .. label .. ": all layers ride one envelope", oneEnvelope and timing ~= nil and timing ~= "")
			check("B-11 " .. label .. ": the frame is removed when its envelope ends", run.Gone)
		end
	end
	for _, palette in { "Fire", "FireNegative", "Celestial", "CelestialNegative" } do
		local full, calm = runs[palette], runs[palette .. "/reduced"]
		local same = #full.Layers == #calm.Layers and #full.Layers > 0
		for i, l in full.Layers do
			local r = calm.Layers[i]
			if same and l.Peak > 1e-6 and (not r or math.abs(r.Peak / l.Peak - FLOOR) > 1e-3) then same = false end
		end
		check("B-12 " .. palette .. ": reduced flashes scales every layer by the same share", same)
	end

	-- Interrupted mid-envelope: the layers ease out, then the frame goes.
	do
		local run = runFrame("CelestialNegative", false, 1.2, 0.3)
		local eased, direct = true, false
		for _, l in run.Layers do
			if l.Peak > 1e-4 then
				local outs = 0
				for i = run.TweensAtClean + 1, #tweens do
					local t = tweens[i]
					if t.Instance == l.Instance and (t.Goal.BackgroundTransparency == 1 or t.Goal.ImageTransparency == 1) and t.Time >= RATE - 1e-9 then outs += 1 end
				end
				if outs == 0 then eased = false end
				for i = run.WritesAtClean + 1, #writes do
					local w = writes[i]
					if w.Instance == l.Instance and TRANSPARENCY[w.Property] then direct = true end
				end
			end
		end
		check("B-13 an interrupted frame eases out before it is removed", run.PresentAfterClean and eased and not direct and run.Gone)
	end

	-- B-14 split: flash pulse and frame still share LuminanceCap (0.05), while a mood settle and
	-- frame keep separate tier budgets (mood <= 0.55, frame <= 0.05).
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.pulse(t, grade, Stage.Grades.White, 1, 0.4)
		advance(0.4)
		local base = screenDelta()
		local run = runFrame("Celestial", false, 0.5)
		local stack = 0
		for _, l in run.Layers do stack += l.Peak end
		check("B-14a a frame on top of a full flash pulse stays within the shared flash cap", base + STEEP * stack <= CAP + EPS,
			string.format("%.4f + %.4f", base, STEEP * stack))
		flush(t)
	end
	do
		local t = Kit.trove()
		local grade = Screen.grade(t)
		Screen.settle(t, grade, Stage.Grades.White, 0)
		advance(1)
		local base = screenDelta()
		local run = runFrame("Celestial", false, 0.5)
		local largeSum, smallMax = 0, 0
		for _, l in run.Layers do
			if l.Area > 0.01 then largeSum += l.Peak else smallMax = math.max(smallMax, l.Peak) end
		end
		local frameStack = largeSum + smallMax
		check("B-14b a frame on top of a mood settle keeps mood <= 0.55 and frame <= 0.05",
			base <= MOOD_CAP + EPS and base >= 0.45 and STEEP * frameStack <= CAP + EPS and frameStack > 0,
			string.format("mood=%.4f frame=%.4f", base, STEEP * frameStack))
		flush(t)
	end
end)

-------------------------------------------------------------------------------------------------
-- C. SkillFx.flash with each caller's arguments
-------------------------------------------------------------------------------------------------

section("C flash", function()
	local callers = {
		{ "Blazing Sun", rgb(255, 150, 40), 26, 0.6 },
		{ "Celestial Supernova", WHITE, 18 * 1.4, 0.45 },
		{ "Sutra", rgb(90, 220, 160), 7, 0.5 },
	}
	for _, case in callers do
		for _, reduced in { false, true } do
			Effects.set({ ReducedFlashes = reduced })
			local label = case[1] .. (if reduced then " (reduced flashes)" else "")
			local trove = Kit.trove()
			local folder = roblox.Instance.new("Folder")
			local c0, tw0 = #created, #tweens
			Fx.flash(trove, folder, roblox.Vector3.new(0, 5, 0), case[2], case[3], case[4])
			local lights, parts = 0, {}
			for i = c0 + 1, #created do
				local o = created[i].Instance
				if o:IsA("Light") then lights += 1 end
				if o:IsA("BasePart") then
					table.insert(parts, { Instance = o, Initial = o.Transparency, Min = o.Transparency, Neon = o.Material == roblox.Enum.Material.Neon })
				end
			end
			advance(case[4] + 2, function()
				for _, p in parts do
					p.Min = math.min(p.Min, p.Instance.Transparency)
					if p.Instance.Material == roblox.Enum.Material.Neon and p.Instance.Transparency < 1 then p.Neon = true end
				end
			end)
			local limit = if reduced then CAP * FLOOR else CAP
			local glow, bright, peak, clear, gone, grows, slow = false, false, 0, true, true, false, true
			for _, p in parts do
				if p.Neon then glow = true end
				if luminance(p.Instance.Color) > 0.06 and p.Min < 1 then bright = true end
				peak = math.max(peak, 1 - p.Min)
				if math.abs(p.Initial - 1) > EPS or math.abs(p.Instance.Transparency - 1) > EPS then clear = false end
				if p.Instance.Parent ~= nil then gone = false end
				for _, t in tweensOn(p.Instance, tw0) do
					if t.Goal.Size and math.abs(t.Goal.Size.X - case[3]) < 1e-6 then grows = true end
					if t.Goal.Transparency ~= nil and (t.Time < RATE - 1e-9 or not (t.Style and SMOOTH[t.Style.Name])) then slow = false end
				end
			end
			check("C-01 " .. label .. ": the flash cue makes no light", lights == 0, lights)
			check("C-02 " .. label .. ": it never glows or draws a bright colour", #parts > 0 and not glow and not bright)
			check("C-03 " .. label .. ": its peak opacity stays within the cap", peak <= limit + EPS, string.format("%.3f", peak))
			check("C-04 " .. label .. ": it starts and ends clear on eased fades and then leaves", clear and slow and gone)
			check("C-05 " .. label .. ": it still swells to the caller's size", grows)
			flush(trove)
		end
	end
	Effects.set({ ReducedFlashes = false })
	-- C-06: Finding 14 — Fx.flash reserves from ImpactFrame's flash budget so it cannot stack past LuminanceCap.
	do
		local ta, tb = Kit.trove(), Kit.trove()
		local grade = Screen.grade(ta)
		Screen.pulse(ta, grade, Stage.Grades.White, 1.0, 0.4)
		advance(0.1)
		local folder = roblox.Instance.new("Folder")
		local c0 = #created
		Fx.flash(tb, folder, roblox.Vector3.new(0, 5, 0), rgb(255, 150, 40), 26, 0.6)
		local parts = {}
		for i = c0 + 1, #created do
			local o = created[i].Instance
			if o:IsA("BasePart") then table.insert(parts, { Instance = o, Min = o.Transparency }) end
		end
		advance(1.5, function()
			for _, p in parts do p.Min = math.min(p.Min, p.Instance.Transparency) end
		end)
		local peak = 0
		for _, p in parts do peak = math.max(peak, 1 - p.Min) end
		check("C-06 Fx.flash honours remaining flash room when a pulse already holds LuminanceCap", peak <= EPS, string.format("peak=%.4f", peak))
		flush(ta)
		flush(tb)
	end
end)

-------------------------------------------------------------------------------------------------
-- D. SkillFx.lightning (no caller today): a bolt may re-cut, never strobe
-------------------------------------------------------------------------------------------------

section("D lightning", function()
	local trove = Kit.trove()
	local folder = roblox.Instance.new("Folder")
	local c0 = #created
	local a, b = roblox.Vector3.new(0, 10, 0), roblox.Vector3.new(20, 2, 0)
	local start = now
	Fx.lightning(trove, folder, function() return a end, function() return b end, rgb(120, 200, 255), 2)
	local parts = {}
	for i = c0 + 1, #created do
		local o = created[i].Instance
		if o:IsA("BasePart") then table.insert(parts, o) end
	end
	local placed = #parts > 0
	for _, p in parts do
		if p.CFrame.P.Magnitude < 1e-6 then placed = false end
	end
	local function snapshot()
		local s = {}
		for i, p in parts do s[i] = { p.CFrame.P, p.Transparency } end
		return s
	end
	local cuts, flicker = {}, 0
	local last = snapshot()
	for _ = 1, 150 do
		now += 1 / 60
		heartbeat:Fire(1 / 60)
		local cur = snapshot()
		local moved, dimmed = false, false
		for i, s in cur do
			if (s[1] - last[i][1]).Magnitude > 1e-6 then moved = true end
			if math.abs(s[2] - last[i][2]) > 1e-6 then dimmed = true end
		end
		if moved then table.insert(cuts, now) end
		if dimmed and now < start + 2 then flicker += 1 end
		last = cur
	end
	local burst = 0
	for i = 1, #cuts do
		local n = 0
		for j = i, #cuts do
			if cuts[j] - cuts[i] < 1 then n += 1 end
		end
		burst = math.max(burst, n)
	end
	local hidden = true
	for _, p in parts do
		if p.Transparency < 1 then hidden = false end
	end
	check("D-01 the bolt is drawn where it belongs from its first frame", placed)
	check("D-02 the bolt re-cuts at most three times in any second", burst <= 3, burst)
	check("D-03 the bolt holds one brightness while it lives", flicker == 0, flicker)
	check("D-04 the bolt is hidden when it ends", hidden)
	flush(trove)
end)

-------------------------------------------------------------------------------------------------
-- E. Callers: names, parameter lists and every call site in src
-------------------------------------------------------------------------------------------------

local function paramsAt(text: string, open: number): { { Name: string, Optional: boolean } }
	local depth, start, pieces = 0, open + 1, {}
	for i = open, #text do
		local ch = string.sub(text, i, i)
		if ch == "(" or ch == "{" then
			depth += 1
		elseif ch == ")" or ch == "}" then
			depth -= 1
			if depth == 0 then
				local piece = string.sub(text, start, i - 1)
				if string.match(piece, "%S") then table.insert(pieces, piece) end
				break
			end
		elseif ch == "," and depth == 1 then
			table.insert(pieces, string.sub(text, start, i - 1))
			start = i + 1
		end
	end
	local out = {}
	for _, piece in pieces do
		local name, kind = string.match(piece, "^%s*([%w_]+)%s*:?%s*(.-)%s*$")
		table.insert(out, { Name = name or "?", Optional = kind ~= nil and string.sub(kind, -1) == "?" })
	end
	return out
end
local function argsAt(text: string, open: number): number
	local depth, commas, content, quote = 0, 0, false, nil
	local i = open
	while i <= #text do
		local ch = string.sub(text, i, i)
		if quote then
			if ch == "\\" then i += 1 elseif ch == quote then quote = nil end
		elseif ch == '"' or ch == "'" then
			quote, content = ch, true
		elseif ch == "(" or ch == "{" or ch == "[" then
			depth += 1
			if depth > 1 then content = true end
		elseif ch == ")" or ch == "}" or ch == "]" then
			depth -= 1
			if depth == 0 then return if content then commas + 1 else 0 end
			content = true
		elseif ch == "," and depth == 1 then
			commas += 1
		elseif not string.match(ch, "%s") then
			content = true
		end
		i += 1
	end
	return -1
end

section("E callers", function()
	local frameSource, fxSource = fs.readFile(PATHS.Screen), fs.readFile(PATHS.Fx)
	local signatures = {
		{ frameSource, "Screen", "grade", "function Screen.grade(", { "trove" } },
		{ frameSource, "Screen", "pulse", "function Screen.pulse(", { "trove", "cc", "goal", "hold", "fade" } },
		{ frameSource, "Screen", "settle", "function Screen.settle(", { "trove", "cc", "goal", "seconds" } },
		{ frameSource, "Screen", "frame", "function Screen.frame(", { "trove", "model", "seconds", "palette" } },
		{ frameSource, "Screen", "silhouette", "local function silhouette(", { "parent", "model", "view", "fov", "tint", "scale", "z", "flat" } },
		{ fxSource, "Fx", "sigil", "function Fx.sigil(", { "trove", "parent", "at", "radius", "outer", "inner", "grow" } },
		{ fxSource, "Fx", "fade", "function Fx.fade(", { "trove", "model", "seconds" } },
		{ fxSource, "Fx", "beam", "function Fx.beam(", { "trove", "a0", "a1", "color", "width", "parent" } },
		{ fxSource, "Fx", "lightning", "function Fx.lightning(", { "trove", "parent", "from", "to", "color", "seconds" } },
		{ fxSource, "Fx", "cracks", "function Fx.cracks(", { "trove", "parent", "center", "count", "length", "glow", "seconds" } },
		{ fxSource, "Fx", "rays", "function Fx.rays(", { "trove", "parent", "at", "color", "count", "length", "seconds" } },
		{ fxSource, "Fx", "flash", "function Fx.flash(", { "trove", "parent", "at", "color", "size", "seconds" } },
		{ fxSource, "Fx", "converge", "function Fx.converge(", { "holder", "color", "radius", "rate" } },
		{ fxSource, "Fx", "burst", "function Fx.burst(", { "holder", "colors", "count", "speed", "texture" } },
	}
	local arity = { Screen = {}, Fx = {} }
	for _, sig in signatures do
		local at = string.find(sig[1], sig[4], 1, true)
		local found = if at then paramsAt(sig[1], at + #sig[4] - 1) else {}
		local names = {}
		local required = 0
		for _, p in found do
			table.insert(names, p.Name)
			if not p.Optional then required += 1 end
		end
		check("E-01 " .. sig[2] .. "." .. sig[3] .. " keeps its parameters", table.concat(names, ",") == table.concat(sig[5], ","), table.concat(names, ","))
		arity[sig[2]][sig[3]] = { required, #found }
	end
	check("E-02 the public names are still exported", type(Screen.grade) == "function" and type(Screen.pulse) == "function"
		and type(Screen.settle) == "function" and type(Screen.frame) == "function" and type(Screen.silhouette) == "function"
		and type(Fx.flash) == "function" and type(Fx.flat) == "function" and typeof(Screen.Ink) == "Color3"
		and typeof(Screen.Yellow) == "Color3" and typeof(Screen.Pale) == "Color3")
	local palettesOk = true
	for _, name in { "Fire", "FireNegative", "Celestial", "CelestialNegative" } do
		local p = Screen.Palettes[name]
		if not p or typeof(p.Back) ~= "Color3" or #p.Rings ~= 3 or typeof(p.Lines) ~= "Color3" or typeof(p.Body) ~= "Color3" or typeof(p.Rim) ~= "Color3" then
			palettesOk = false
		end
	end
	check("E-03 the four palettes keep their fields", palettesOk)

	-- Every call site in src, through whatever name it requires the module by.
	local files = {}
	local function walk(dir: string)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then walk(path) elseif string.sub(name, -5) == ".luau" then table.insert(files, path) end
		end
	end
	walk("src")
	local calls, bad = 0, {}
	for _, path in files do
		local text = fs.readFile(path)
		for module, key in { ImpactFrame = "Screen", SkillFx = "Fx" } do
			for alias in string.gmatch(text, "local ([%w_]+) = require%(script%.Parent%." .. module .. "%)") do
				for at, name in string.gmatch(text, "()" .. alias .. "%.([%w_]+)%(") do
					local bounds = arity[key][name]
					if bounds then
						local open = at + #alias + 1 + #name
						local n = argsAt(text, open)
						calls += 1
						if n < bounds[1] or n > bounds[2] then table.insert(bad, path .. ": " .. alias .. "." .. name .. " with " .. n) end
					end
				end
			end
		end
	end
	check("E-04 every call site in src passes arguments the functions still take (" .. calls .. " calls)", calls >= 12 and #bad == 0, table.concat(bad, "; "))

	-- FireCanvas draws its own crimson silhouette through Screen.silhouette.
	local layer = roblox.Instance.new("Frame")
	Screen.silhouette(layer, character(), roblox.CFrame.new(0, 5, 12), 70, rgb(120, 14, 6), 1, 7, true)
	local view = layer:FindFirstChildOfClass("ViewportFrame")
	check("E-05 FireCanvas's silhouette call still draws its tinted caster", view ~= nil and view.ImageColor3 == rgb(120, 14, 6)
		and view.ZIndex == 7 and view.BackgroundTransparency == 1 and view.Size.X.Scale == 1)
end)

-------------------------------------------------------------------------------------------------
-- F. Showcase screen controllers (Defects 1-15 in section 4.4 and BlazingSunShow chest light)
-------------------------------------------------------------------------------------------------

-- Runs a 2D ScreenGui overlay builder, returning its layers, peak opacities, colours, recut burst,
-- and tween timing until teardown.
local function runOverlay(duration: number, reduced: boolean, build: (any) -> ())
	Effects.set({ ReducedFlashes = reduced })
	local trove = Kit.trove()
	local c0, tw0 = #created, #tweens
	build(trove)
	local built = #writes
	local gui = nil
	for i = c0 + 1, #created do
		if created[i].Instance.ClassName == "ScreenGui" then gui = created[i].Instance end
	end
	local layers = {}
	if gui then
		for _, d in gui:GetDescendants() do
			if d:IsA("GuiObject") or d.ClassName == "ViewportFrame" or d.ClassName == "TextLabel" then
				local w, h = absSize(d)
				local grad = d:FindFirstChildOfClass("UIGradient")
				local keypoints = if grad and grad.Color and grad.Color.Keypoints then grad.Color.Keypoints else nil
				table.insert(layers, {
					Instance = d,
					Covers = w >= VIEW.X * 0.95 and h >= VIEW.Y * 0.95,
					Keypoints = keypoints,
					InitialBack = d.BackgroundTransparency,
					InitialImage = if d.ClassName == "ViewportFrame" then d.ImageTransparency else 1,
					InitialText = if d.ClassName == "TextLabel" then d.TextTransparency else 1,
					MinBack = d.BackgroundTransparency,
					MinImage = if d.ClassName == "ViewportFrame" then d.ImageTransparency else 1,
					MinText = if d.ClassName == "TextLabel" then d.TextTransparency else 1,
				})
			end
		end
	end
	local function sample()
		for _, l in layers do
			l.MinBack = math.min(l.MinBack, l.Instance.BackgroundTransparency)
			if l.Instance.ClassName == "ViewportFrame" then l.MinImage = math.min(l.MinImage, l.Instance.ImageTransparency) end
			if l.Instance.ClassName == "TextLabel" then l.MinText = math.min(l.MinText, l.Instance.TextTransparency) end
		end
	end
	advance(duration, sample, 1 / 60)
	local geometry, times = 0, {}
	for i = built + 1, #writes do
		local w = writes[i]
		for _, l in layers do
			if l.Instance == w.Instance and GEOMETRY[w.Property] then
				geometry += 1
				if times[#times] ~= w.At then table.insert(times, w.At) end
				break
			end
		end
	end
	local burst = 0
	for i = 1, #times do
		local n = 0
		for j = i, #times do
			if times[j] - times[i] < 1 then n += 1 end
		end
		burst = math.max(burst, n)
	end
	for _, l in layers do
		l.BackPeak = 1 - l.MinBack
		l.ImagePeak = 1 - l.MinImage
		l.TextPeak = 1 - l.MinText
		l.Peak = math.max(l.BackPeak, l.ImagePeak, l.TextPeak)
		l.FinalBack = l.Instance.BackgroundTransparency
		l.FinalImage = if l.Instance.ClassName == "ViewportFrame" then l.Instance.ImageTransparency else 1
		l.FinalText = if l.Instance.ClassName == "TextLabel" then l.Instance.TextTransparency else 1
	end
	local gone = gui == nil or gui.Parent == nil
	Effects.set({ ReducedFlashes = false })
	flush(trove)
	return { Gui = gui, Layers = layers, Built = built, Tweens = tw0, Geometry = geometry, Burst = burst, Gone = gone }
end

local function overlayTweensOk(run, minSeconds: number): boolean
	local anyVisible = false
	for _, l in run.Layers do
		if l.Peak > 1e-4 then
			anyVisible = true
			local fadeCount = 0
			for i = run.Tweens + 1, #tweens do
				local t = tweens[i]
				if t.Instance == l.Instance and (t.Goal.BackgroundTransparency ~= nil or t.Goal.ImageTransparency ~= nil or t.Goal.TextTransparency ~= nil) then
					fadeCount += 1
					if t.Time < minSeconds - 1e-9 or not (t.Style and SMOOTH[t.Style.Name]) then return false end
				end
			end
			if fadeCount < 2 then return false end
		end
	end
	return anyVisible
end

section("F showcase defects", function()
	-- F-01 (Defect 1): Manga.animate never re-cuts > 3 Hz, never halves duration under ReducedFlashes, and eases in/out.
	do
		local calls, peakFull, peakRed, aliveUnderReduced = 0, 0, 0, false
		for _, reduced in { false, true } do
			Effects.set({ ReducedFlashes = reduced })
			local trove = Kit.trove()
			local gui = Manga.screen(trove, 62)
			local box = Manga.box(gui, rgb(60, 60, 60), 0.5)
			box.Size = roblox.UDim2.fromScale(0.2, 0.2)
			local t0 = now
			local cutTimes = {}
			local minT = 1
			Manga.animate(trove, gui, 0.6, function()
				if not reduced then
					calls += 1
					table.insert(cutTimes, now - t0)
				end
			end)
			advance(0.45, function() minT = math.min(minT, box.BackgroundTransparency) end, 1 / 60)
			if reduced then
				aliveUnderReduced = gui.Parent ~= nil
				peakRed = 1 - minT
			else
				peakFull = 1 - minT
			end
			advance(1.0, function() minT = math.min(minT, box.BackgroundTransparency) end, 1 / 60)
			if not reduced then peakFull = math.max(peakFull, 1 - minT) else peakRed = math.max(peakRed, 1 - minT) end
			flush(trove)
		end
		Effects.set({ ReducedFlashes = false })
		check("F-01 Manga.animate stays <= 3 Hz, keeps duration under ReducedFlashes, and scales opacity",
			calls <= 3 and aliveUnderReduced and peakFull > 0.1 and math.abs(peakRed / peakFull - FLOOR) < 1e-2,
			string.format("calls=%d alive=%s ratio=%.2f", calls, tostring(aliveUnderReduced), if peakFull > 0 then peakRed / peakFull else 0))
	end

	-- F-02 (Defect 2): Ink.splatter has no opaque backdrop, no saturated red, no 30 Hz recut, eases >= MinRamp, and BlazingSunShow removes the 3-frame chain.
	do
		local run = runOverlay(1.5, false, function(t) Ink.splatter(t, 0.05) end)
		local coverOk, redOk, clearOk, capOk = true, true, true, true
		for _, l in run.Layers do
			if l.Covers and l.BackPeak > OVERLAY + EPS then coverOk = false end
			if l.BackPeak > 1e-4 then
				if redRatioOfColor(l.Instance.BackgroundColor3) >= MOOD_RED then redOk = false end
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then clearOk = false end
				if l.BackPeak > OVERLAY + EPS then capOk = false end
			end
		end
		local sunSrc = fs.readFile(PATHS.BlazingSun)
		local noChain = string.find(sunSrc, "Ink.shards(", 1, true) == nil and string.find(sunSrc, "Manga.groundFlash(", 1, true) == nil
		check("F-02 Ink.splatter eases a faint non-red wash with no opaque backdrop or 3-frame burst chain",
			coverOk and redOk and clearOk and capOk and run.Geometry == 0 and overlayTweensOk(run, RATE) and run.Gone and noChain,
			string.format("cover=%s red=%s clear=%s cap=%s geo=%d chain=%s", tostring(coverOk), tostring(redOk), tostring(clearOk), tostring(capOk), run.Geometry, tostring(noChain)))
	end

	-- F-03 (Defect 3): Ink.shards drops the bright backdrop/glows, replaces saturated red with amber, eases >= MinRamp.
	do
		local run = runOverlay(1.5, false, function(t) Ink.shards(t, 0.06) end)
		local coverOk, redOk, clearOk, capOk = true, true, true, true
		for _, l in run.Layers do
			if l.Covers and l.BackPeak > OVERLAY + EPS then coverOk = false end
			if l.BackPeak > 1e-4 then
				if redRatioOfColor(l.Instance.BackgroundColor3) >= MOOD_RED then redOk = false end
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then clearOk = false end
				if l.BackPeak > OVERLAY + EPS then capOk = false end
			end
		end
		check("F-03 Ink.shards drops bright backdrop and red sticks, easing within flash cap",
			coverOk and redOk and clearOk and capOk and run.Geometry == 0 and overlayTweensOk(run, RATE) and run.Gone,
			string.format("cover=%s red=%s clear=%s cap=%s geo=%d", tostring(coverOk), tostring(redOk), tostring(clearOk), tostring(capOk), run.Geometry))
	end

	-- F-04 (Defect 4): Manga.groundFlash has no opaque black/white full-screen split snap or 30 Hz recut.
	do
		local run = runOverlay(1.5, false, function(t) Manga.groundFlash(t, 0.1) end)
		local capOk, whiteOk, clearOk = true, true, true
		for _, l in run.Layers do
			if l.BackPeak > OVERLAY + EPS then capOk = false end
			if l.BackPeak > 1e-4 then
				local c = l.Instance.BackgroundColor3
				if math.min(c.R, c.G, c.B) >= 0.9 then whiteOk = false end
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then clearOk = false end
			end
		end
		check("F-04 Manga.groundFlash eases a faint ink band with no white snap or recut",
			capOk and whiteOk and clearOk and run.Geometry == 0 and overlayTweensOk(run, RATE) and run.Gone,
			string.format("cap=%s white=%s clear=%s geo=%d", tostring(capOk), tostring(whiteOk), tostring(clearOk), run.Geometry))
	end

	-- F-05 (Defect 5): FireStorm routes its grade through mood tier, starts blur/puffs/sparks clear, no 12 Hz stepped sparks.
	do
		local trove = Kit.trove()
		local c0, w0 = #created, #writes
		local peakGrade = 0
		Storm.engulf(trove, 2.45)
		local blur, puffs, sparks, gradeInst = nil, {}, {}, nil
		for i = c0 + 1, #created do
			local o = created[i].Instance
			if o.ClassName == "BlurEffect" then blur = o
			elseif o.ClassName == "ColorCorrectionEffect" then gradeInst = o
			elseif o.Name == "FlamePuff" then table.insert(puffs, o)
			elseif o.Name == "SparkStreak" then table.insert(sparks, o) end
		end
		local blurStartsClear = blur ~= nil and blur.Size <= EPS
		local partsStartClear = #puffs > 0 and #sparks > 0
		for _, p in puffs do if p.Transparency < 1 - EPS then partsStartClear = false end end
		for _, s in sparks do if s.Transparency < 1 - EPS then partsStartClear = false end end
		advance(3.2, function() peakGrade = math.max(peakGrade, screenDelta()) end, 1 / 30)
		local directWrites = if gradeInst then channelWrites(gradeInst, w0) else 1
		local stormSrc = fs.readFile(PATHS.Storm)
		local smoothSparks = string.find(stormSrc, "math.floor(t * 12", 1, true) == nil
		check("F-05 FireStorm routes grade through mood tier, fades blur/puffs/sparks, and moves sparks smoothly",
			blurStartsClear and partsStartClear and directWrites == 0 and peakGrade <= MOOD_CAP + EPS and smoothSparks,
			string.format("blur=%s parts=%s writes=%d peak=%.4f sparks=%s", tostring(blurStartsClear), tostring(partsStartClear), directWrites, peakGrade, tostring(smoothSparks)))
		flush(trove)
	end

	-- F-06 (Defect 6): Canvas.emerge captures ViewportFrame, eases silhouette and eyes in/out >= MinRamp, non-red tint.
	do
		local run = runOverlay(1.8, false, function(t) Canvas.emerge(t, character(), 0.7) end)
		local viewFound, viewOk, redOk, eyesOk = false, true, true, true
		for _, l in run.Layers do
			if l.Instance.ClassName == "ViewportFrame" then
				viewFound = true
				if math.abs(l.InitialImage - 1) > EPS or math.abs(l.FinalImage - 1) > EPS or l.ImagePeak < 0.5 then viewOk = false end
				if redRatioOfColor(l.Instance.ImageColor3) >= MOOD_RED then redOk = false end
			elseif l.BackPeak > 1e-4 then
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then eyesOk = false end
			end
		end
		check("F-06 Canvas.emerge eases its ViewportFrame silhouette and eyes with a non-red tint",
			viewFound and viewOk and redOk and eyesOk and overlayTweensOk(run, RATE) and run.Gone,
			string.format("view=%s/%s red=%s eyes=%s", tostring(viewFound), tostring(viewOk), tostring(redOk), tostring(eyesOk)))
	end

	-- F-07 (Defect 7): Canvas.wash starts clear, eases in/out >= MoodMinRamp to <= 0.55 opacity, no saturated crimson stop.
	do
		local full = runOverlay(1.8, false, function(t) Canvas.wash(t, 0.45) end)
		local red = runOverlay(1.8, true, function(t) Canvas.wash(t, 0.45) end)
		local washOk, redStopOk, gradFound = true, true, false
		for _, l in full.Layers do
			if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS or l.BackPeak > 0.55 + EPS then washOk = false end
			if l.Keypoints then
				gradFound = true
				for _, kp in l.Keypoints do
					if redRatioOfColor(kp.Value) >= MOOD_RED then redStopOk = false end
				end
			end
		end
		local redPeak = 0
		for _, l in red.Layers do redPeak = math.max(redPeak, l.BackPeak) end
		check("F-07 Canvas.wash eases in/out over MoodMinRamp with non-red gradient and ReducedFlashes scaling",
			#full.Layers >= 1 and washOk and gradFound and redStopOk and overlayTweensOk(full, MOOD_RAMP) and redPeak <= 0.55 * FLOOR + 1e-3 and full.Gone,
			string.format("wash=%s grad=%s/%s redPeak=%.3f", tostring(washOk), tostring(gradFound), tostring(redStopOk), redPeak))
	end

	-- F-08 (Defect 8): Canvas.sunFrame starts clear, eases in/out >= MoodMinRamp, <= 0.55 opacity, non-red colours.
	do
		local full = runOverlay(1.8, false, function(t) Canvas.sunFrame(t, 0.42) end)
		local ok, redOk = true, true
		for _, l in full.Layers do
			if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS or l.BackPeak > 0.55 + EPS then ok = false end
			if l.BackPeak > 1e-4 and redRatioOfColor(l.Instance.BackgroundColor3) >= MOOD_RED then redOk = false end
		end
		check("F-08 Canvas.sunFrame eases in/out over MoodMinRamp with non-red amber colours",
			#full.Layers >= 5 and ok and redOk and overlayTweensOk(full, MOOD_RAMP) and full.Gone,
			string.format("layers=%d ok=%s red=%s", #full.Layers, tostring(ok), tostring(redOk)))
	end

	-- F-09 (Defect 9): Stage.tint clamps duration to >= MoodMinRamp with smooth easing; BlazingSunShow uses non-red tint.
	do
		local trove = Kit.trove()
		local void = Stage.void(trove, roblox.Vector3.zero, 20, 2, 20, rgb(4, 2, 2), {})
		local tw = #tweens
		Stage.tint(trove, void, rgb(96, 52, 18), 0.05)
		local tintTweens = {}
		for _, w in void.Walls do
			for _, t in tweensOn(w, tw, "Color") do table.insert(tintTweens, t) end
		end
		local sunSrc = fs.readFile(PATHS.BlazingSun)
		local noRedSnap = string.find(sunSrc, "rgb(96, 26, 10)", 1, true) == nil
		check("F-09 Stage.tint clamps to MoodMinRamp with smooth easing and BlazingSunShow uses warm ember",
			#tintTweens == 6 and allAtLeast(tintTweens, MOOD_RAMP) and allSmooth(tintTweens) and noRedSnap,
			string.format("tweens=%d noRed=%s", #tintTweens, tostring(noRedSnap)))
		flush(trove)
	end

	-- F-10 (Defect 10): Stage.void fades walls in over MoodMinRamp before hiding world, and fades walls out on remove.
	do
		local trove = Kit.trove()
		local prop = roblox.Instance.new("Part")
		prop.Name, prop.Transparency, prop.Parent = "WorldProp", 0, workspace
		local tw0 = #tweens
		local void = Stage.void(trove, roblox.Vector3.zero, 20, 2, 20, rgb(4, 2, 2), {})
		local wallsStartClear = #void.Walls == 6
		local riseTweens = {}
		for _, w in void.Walls do
			if math.abs(w.Transparency - 1) > EPS then wallsStartClear = false end
			for _, t in tweensOn(w, tw0, "Transparency") do table.insert(riseTweens, t) end
		end
		local worldVisibleAtStart = prop.Transparency == 0
		advance(0.5)
		local worldHiddenAfterFade = prop.Transparency == 1
		local twRemove = #tweens
		Stage.remove(void)
		local worldBackImmediately = prop.Transparency == 0
		local wallsStillFading = void.Walls[1].Parent ~= nil
		local fallTweens = {}
		for _, w in void.Walls do
			for _, t in tweensOn(w, twRemove, "Transparency") do table.insert(fallTweens, t) end
		end
		advance(0.6)
		local wallsGoneAfterFade = void.Walls[1].Parent == nil
		prop:Destroy()
		check("F-10 Stage.void fades walls in/out over MoodMinRamp instead of snapping the world",
			wallsStartClear and #riseTweens == 6 and allAtLeast(riseTweens, MOOD_RAMP) and allSmooth(riseTweens)
			and worldVisibleAtStart and worldHiddenAfterFade and worldBackImmediately and wallsStillFading
			and #fallTweens == 6 and allAtLeast(fallTweens, MOOD_RAMP) and allSmooth(fallTweens) and wallsGoneAfterFade,
			string.format("clear=%s vis0=%s hid=%s back=%s fade=%s gone=%s", tostring(wallsStartClear), tostring(worldVisibleAtStart),
				tostring(worldHiddenAfterFade), tostring(worldBackImmediately), tostring(wallsStillFading), tostring(wallsGoneAfterFade)))
		flush(trove)
	end

	-- F-11 (Defect 11): Stage.bloom clamps rise >= MinRamp, eases to 0 on trove clean, and SupernovaShow scales 0.45 with Comfort.flash.
	do
		local trove = Kit.trove()
		local tw0 = #tweens
		local bloom = Stage.bloom(trove, 1, 26, 0.88, 0.05)
		local rise = tweensOn(bloom, tw0, "Intensity")
		advance(0.5)
		local twClean = #tweens
		Kit.clean(trove)
		local stillParented = bloom.Parent == lighting
		local fall = tweensOn(bloom, twClean, "Intensity")
		advance(0.6)
		local novaSrc = fs.readFile(PATHS.Supernova)
		local scaledNova = string.find(novaSrc, "Comfort.flash(0.45)", 1, true) ~= nil
		check("F-11 Stage.bloom eases in and out over MinRamp and SupernovaShow scales bloom with Comfort.flash",
			#rise >= 1 and allAtLeast(rise, RATE) and stillParented and #fall >= 1 and allAtLeast(fall, RATE)
			and bloom.Parent == nil and scaledNova,
			string.format("rise=%d still=%s fall=%d gone=%s nova=%s", #rise, tostring(stillParented), #fall, tostring(bloom.Parent == nil), tostring(scaledNova)))
	end

	-- F-12 (Defect 12): Manga.boom eases scale & opacity >= MinRamp with Sine (not Back) and honours ReducedFlashes.
	do
		local full = runOverlay(1.8, false, function(t) Manga.boom(t, roblox.Vector2.new(0.28, 0.48), 0.51) end)
		local red = runOverlay(1.8, true, function(t) Manga.boom(t, roblox.Vector2.new(0.28, 0.48), 0.51) end)
		local scaleOk = false
		for i = full.Tweens + 1, #tweens do
			local t = tweens[i]
			if t.Goal.Size ~= nil then
				scaleOk = t.Time >= RATE - 1e-9 and t.Style ~= nil and SMOOTH[t.Style.Name] == true
			end
		end
		local fullPeak, redPeak, clearOk = 0, 0, true
		for _, l in full.Layers do
			if l.BackPeak > 1e-4 then
				fullPeak = math.max(fullPeak, l.BackPeak)
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then clearOk = false end
			end
		end
		for _, l in red.Layers do redPeak = math.max(redPeak, l.BackPeak) end
		check("F-12 Manga.boom eases smoothly over >= MinRamp and scales opacity under ReducedFlashes",
			scaleOk and clearOk and overlayTweensOk(full, RATE) and fullPeak > 0.5 and math.abs(redPeak / fullPeak - FLOOR) < 1e-2 and full.Gone,
			string.format("scale=%s clear=%s ratio=%.2f", tostring(scaleOk), tostring(clearOk), if fullPeak > 0 then redPeak / fullPeak else 0))
	end

	-- F-13 (Defect 13): Manga.streaks has no 30 Hz pattern recuts and eases in/out with ReducedFlashes opacity scaling.
	do
		local full = runOverlay(1.8, false, function(t) Manga.streaks(t, rgb(20, 80, 95), 0.56) end)
		local red = runOverlay(1.8, true, function(t) Manga.streaks(t, rgb(20, 80, 95), 0.56) end)
		local fullPeak, redPeak, clearOk = 0, 0, true
		for _, l in full.Layers do
			if l.BackPeak > 1e-4 then
				fullPeak = math.max(fullPeak, l.BackPeak)
				if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then clearOk = false end
			end
		end
		for _, l in red.Layers do redPeak = math.max(redPeak, l.BackPeak) end
		check("F-13 Manga.streaks glides without 30 Hz recuts and eases in/out",
			full.Burst <= 3 and clearOk and overlayTweensOk(full, RATE) and fullPeak > 0.2 and math.abs(redPeak / fullPeak - FLOOR) < 1e-2 and full.Gone,
			string.format("burst=%d clear=%s ratio=%.2f", full.Burst, tostring(clearOk), if fullPeak > 0 then redPeak / fullPeak else 0))
	end

	-- F-14 (Defect 14): NovaInk.dome/burst/streaks drop opaque B/W fills, dense hatching, and > 5 vertical stripes; SupernovaShow drops 3-frame chain.
	do
		local dome = runOverlay(1.5, false, function(t) Nova.dome(t, 0.06) end)
		local burst = runOverlay(1.5, false, function(t) Nova.burst(t, 0.05) end)
		local streaks = runOverlay(1.5, false, function(t) Nova.streaks(t, 0.12) end)
		local allSafe = true
		for _, run in { dome, burst, streaks } do
			if run.Geometry > 0 or not overlayTweensOk(run, RATE) or not run.Gone then allSafe = false end
			for _, l in run.Layers do
				if l.Covers and l.BackPeak > OVERLAY + EPS then allSafe = false end
				if l.BackPeak > OVERLAY + EPS then allSafe = false end
				if l.BackPeak > 1e-4 then
					local c = l.Instance.BackgroundColor3
					if math.min(c.R, c.G, c.B) >= 0.9 then allSafe = false end
					if math.abs(l.InitialBack - 1) > EPS or math.abs(l.FinalBack - 1) > EPS then allSafe = false end
				end
			end
		end
		local stripesOk = #streaks.Layers <= 4 and #streaks.Layers >= 1
		local hatchOk = #dome.Layers < 40 and #burst.Layers < 40
		local novaSrc = fs.readFile(PATHS.Supernova)
		local noChain = string.find(novaSrc, "Ink.burst(", 1, true) == nil and string.find(novaSrc, "Ink.streaks(", 1, true) == nil
		check("F-14 NovaInk removes B/W strobe, dense hatching, > 4 vertical stripes, and SupernovaShow 3-frame chain",
			allSafe and stripesOk and hatchOk and noChain,
			string.format("safe=%s stripes=%d dome=%d burst=%d noChain=%s", tostring(allSafe), #streaks.Layers, #dome.Layers, #burst.Layers, tostring(noChain)))
	end

	-- F-15 (Defect 15): Manga.fill caps peak opacity at 0.73 (mood tier) and clamps both legs >= MoodMinRamp.
	do
		local full = runOverlay(2.6, false, function(t) Manga.fill(t, WHITE, 1.1, 0.45, 0.35) end)
		local red = runOverlay(2.6, true, function(t) Manga.fill(t, WHITE, 1.1, 0.45, 0.35) end)
		local fullPeak, redPeak = 0, 0
		for _, l in full.Layers do fullPeak = math.max(fullPeak, l.BackPeak) end
		for _, l in red.Layers do redPeak = math.max(redPeak, l.BackPeak) end
		check("F-15 Manga.fill caps whiteout peak at 0.73 (scaled by ReducedFlashes) with >= MoodMinRamp legs",
			fullPeak <= 0.73 + 1e-3 and fullPeak >= 0.70 and math.abs(redPeak / fullPeak - FLOOR) < 1e-2
			and overlayTweensOk(full, MOOD_RAMP) and full.Gone,
			string.format("full=%.3f red=%.3f", fullPeak, redPeak))
	end

	-- F-16 (Review Finding 9): BlazingSunShow chest burst light scales with Comfort.flash and ramps up/down instead of snapping to 6.
	do
		local sunSrc = fs.readFile(PATHS.BlazingSun)
		local noSnap = string.find(sunSrc, "Kit.light(chest, Sun.Burst[3], 30, 6)", 1, true) == nil
		local scaled = string.find(sunSrc, "Comfort.flash(6)", 1, true) ~= nil and string.find(sunSrc, "Brightness = 0", 1, true) ~= nil
		check("F-16 BlazingSunShow chest burst light ramps from/to 0 and scales with Comfort.flash", noSnap and scaled)
	end
end)

section("Threat marks", function()
	local code = require("../src/shared/ThreatCode")
	local oldViewport = camera.ViewportSize
	camera.ViewportSize = roblox.Vector2.new(640, 360)
	local smallArea = code.markAreaFraction(3, 640, 360)
	local normalArea = code.markAreaFraction(3, 1280, 720)
	Effects.set({ ReducedFlashes = false })
	local flashCap = Effects.flash(Effects.LuminanceCap)
	local smallPeak = code.opacityCap(smallArea, flashCap, Effects.Steepest)
	local normalPeak = code.opacityCap(normalArea, flashCap, Effects.Steepest)
	check("three threat marks at 640x360 stay within the area-weighted luminance cap",
		smallPeak < 1 and Effects.Steepest * smallArea * smallPeak <= Effects.LuminanceCap + EPS)
	check("three threat marks at 1280x720 can reach full opacity", normalPeak == 1)
	local rampsOk = Effects.MinRamp >= 0.35
	for _, mark in code.Marks do
		rampsOk = rampsOk and mark.FadeIn >= 0.35 and mark.FadeOut >= 0.35
	end
	check("all threat mark fade ramps last at least 0.35 seconds", rampsOk)
	local singleArea = code.markAreaFraction(1, camera.ViewportSize.X, camera.ViewportSize.Y)
	services.ReplicatedStorage.AsurasPath.Shared.ThreatCode = code
	services.ReplicatedStorage.AsurasPath.Shared.SfxCues = require("../src/shared/SfxCues") -- the marks' sound spacing
	local played, stopped = {}, {}
	local marks = load("src/client/Controllers/ThreatMarks.luau", {
		WorldStateController = {},
		SpatialAudio = {
			play = function(key)
				table.insert(played, key)
				return {}
			end,
			stop = function(sound)
				if sound then table.insert(stopped, sound) end
			end,
		},
	})
	local function foe(id, kind)
		local model = roblox.Instance.new("Model")
		local root = roblox.Instance.new("Part")
		root.Position, root.Parent = roblox.Vector3.zero, model
		model.Parent = workspace
		return { Id = id, Kind = kind, Model = model, Root = root }
	end
	local target, own = foe(-1, "Enemy"), foe(1, "Player")
	local state = {
		Entities = { [-1] = target },
		Own = function() return own end,
		IsAlive = function() return true end,
		IsHostile = function() return true end,
	}
	local view = marks.new(state)
	local function opacity(mark)
		return 1 - mark.Group.GroupTransparency
	end
	for answer, strokes in { Deflect = 24, Dodge = 18, Clear = 25 } do
		for _, reduced in { false, true } do
			Effects.set({ ReducedFlashes = reduced })
			target.Model:SetAttribute(code.ATTRIBUTE_NAME, answer)
			marks.update(view, 0)
			local mark = view.Marks[target][answer]
			local size = mark.Gui.Size
			check("ThreatMarks " .. answer .. " starts clear with its own geometry (" .. tostring(reduced) .. ")",
				opacity(mark) == 0 and #mark.Group:GetChildren() == strokes
				and size.X.Scale == 0 and size.Y.Scale == 0 and size.X.Offset == 56 and size.Y.Offset == 56
				and mark.Gui:GetAttribute(code.MARK_ANSWER_ATTRIBUTE) == answer
				and mark.Gui:GetAttribute(code.MARK_SHAPE_ATTRIBUTE) == code.Marks[answer].Shape)
			local budget = Effects.flash(CAP)
			local settle = code.rampSeconds(code.opacityCap(singleArea, budget, STEEP))
			marks.update(view, 0.16)
			local rising = opacity(mark)
			marks.update(view, settle - 0.16)
			local peak = opacity(mark)
			check("ThreatMarks " .. answer .. " ramps within the configured cap (" .. tostring(reduced) .. ")",
				rising > 0 and rising < peak and peak * STEEP * singleArea <= budget + EPS
				and math.abs(peak - code.opacityCap(singleArea, budget, STEEP)) <= EPS)
			target.Model:SetAttribute(code.ATTRIBUTE_NAME, nil)
			marks.update(view, 0)
			marks.update(view, settle - 0.05)
			local falling = opacity(mark)
			marks.update(view, 0.06)
			check("ThreatMarks " .. answer .. " fades out and releases its GUI and tone (" .. tostring(reduced) .. ")",
				falling > 0 and falling < rising and mark.Gui.Parent == nil and view.Marks[target] == nil
				and played[#played] == code.Marks[answer].SoundKey and #stopped == #played)
		end
	end

	Effects.set({ ReducedFlashes = false })
	target.Model:SetAttribute(code.ATTRIBUTE_NAME, "Deflect")
	marks.update(view, 0)
	marks.update(view, code.rampSeconds(1) / 2)
	local interrupted = view.Marks[target].Deflect
	local half = opacity(interrupted)
	target.Model:SetAttribute(code.ATTRIBUTE_NAME, nil)
	marks.update(view, 0)
	local atClear = opacity(interrupted)
	marks.update(view, 0.349)
	local beforeMinimum = opacity(interrupted)
	marks.update(view, 0.002)
	check("ThreatMarks keeps a half-strength mark fading for at least 0.35 seconds after the attribute clears",
		math.abs(half - 0.5) <= EPS and atClear == half and beforeMinimum > 0 and beforeMinimum < half
		and interrupted.Gui.Parent == nil and view.Marks[target] == nil)

	local other = foe(-2, "Enemy")
	state.Entities[other.Id] = other
	target.Model:SetAttribute(code.ATTRIBUTE_NAME, "Deflect")
	other.Model:SetAttribute(code.ATTRIBUTE_NAME, "Clear")
	marks.update(view, 0)
	marks.update(view, 0.35)
	local first, second = view.Marks[target].Deflect, view.Marks[other].Clear
	local capBefore = view.Cap
	target.Model:SetAttribute(code.ATTRIBUTE_NAME, "Dodge")
	marks.update(view, 0)
	local capAtChange = view.Cap
	marks.update(view, 0.175)
	local midway = view.Marks[target].Dodge
	local midSum = (opacity(first) + opacity(second) + opacity(midway)) * STEEP * singleArea
	marks.update(view, 0.175)
	local crossing = view.Marks[target].Dodge
	check("ThreatMarks share the cap across simultaneous foes and changing answers",
		midSum <= CAP + EPS and (opacity(first) + opacity(second) + opacity(crossing)) * STEEP * singleArea <= CAP + EPS
		and capAtChange == capBefore and opacity(second) <= smallPeak + EPS and view.Cap <= smallPeak + EPS)
	state.Entities[other.Id] = nil
	other.Model.Parent = nil
	marks.update(view, 0)
	local anchorParent = second.Gui.Parent
	local retiringAnchored = view.Marks[other] ~= nil and anchorParent ~= nil and anchorParent ~= other.Root
		and anchorParent:IsA("Part") and second.Anchored == true
	marks.update(view, 0.35)
	check("ThreatMarks release streamed-out foes even during a windup",
		retiringAnchored and view.Marks[other] == nil and second.Gui.Parent == nil)
	marks.destroy(view)
	check("ThreatMarks shutdown releases remaining marks and tones", next(view.Marks) == nil
		and first.Gui.Parent == nil and crossing.Gui.Parent == nil and #stopped == #played)
	target.Model:Destroy()
	other.Model:Destroy()

	local dt = 1 / 60
	local maxStep = dt / Effects.MinRamp + EPS
	local viewportArea = camera.ViewportSize.X * camera.ViewportSize.Y
	local markFrac = code.MARK_PIXELS / viewportArea
	local function sampleFrame(v: any, prev: { [any]: number }, budget: number): (boolean, boolean)
		local stepOk, sumOk = true, true
		local seen: { [any]: boolean } = {}
		local lumSum = 0
		for _, entityMarks in v.Marks do
			for _, m in entityMarks do
				seen[m] = true
				local op = opacity(m)
				local last = prev[m] or 0
				if math.abs(op - last) > maxStep then
					stepOk = false
				end
				prev[m] = op
				lumSum += op * STEEP * markFrac
			end
		end
		for m, last in prev do
			if not seen[m] then
				if math.abs(last) > maxStep then
					stepOk = false
				end
				prev[m] = nil
			end
		end
		if lumSum > budget + EPS then
			sumOk = false
		end
		return stepOk, sumOk
	end

	for _, reduced in { false, true } do
		Effects.set({ ReducedFlashes = reduced })
		local budget = Effects.flash(Effects.LuminanceCap)

		local foeA, foeB = foe(-10, "Enemy"), foe(-11, "Enemy")
		local simState = {
			Entities = { [foeA.Id] = foeA, [foeB.Id] = foeB },
			Own = function() return own end,
			IsAlive = function() return true end,
			IsHostile = function() return true end,
		}
		local simView = marks.new(simState)
		local prev: { [any]: number } = {}
		local stepOk, sumOk = true, true
		foeA.Model:SetAttribute(code.ATTRIBUTE_NAME, "Deflect")
		for _ = 1, 30 do
			marks.update(simView, dt)
			local sOk, lOk = sampleFrame(simView, prev, budget)
			stepOk = stepOk and sOk
			sumOk = sumOk and lOk
		end
		foeB.Model:SetAttribute(code.ATTRIBUTE_NAME, "Clear")
		local secondPeak = 0
		for _ = 1, 72 do
			marks.update(simView, dt)
			local sOk, lOk = sampleFrame(simView, prev, budget)
			stepOk = stepOk and sOk
			sumOk = sumOk and lOk
			local bMarks = simView.Marks[foeB]
			if bMarks and bMarks.Clear then
				secondPeak = math.max(secondPeak, opacity(bMarks.Clear))
			end
		end
		check("ThreatMarks second mark at 640x360 ramps without a step (" .. tostring(reduced) .. ")",
			stepOk and sumOk and secondPeak > 0,
			string.format("stepOk=%s sumOk=%s secondPeak=%.4f", tostring(stepOk), tostring(sumOk), secondPeak))
		marks.destroy(simView)
		foeA.Model:Destroy()
		foeB.Model:Destroy()

		local dFoeA, dFoeB = foe(-12, "Enemy"), foe(-13, "Enemy")
		local dState = {
			Entities = { [dFoeA.Id] = dFoeA, [dFoeB.Id] = dFoeB },
			Own = function() return own end,
			IsAlive = function() return true end,
			IsHostile = function() return true end,
		}
		local dView = marks.new(dState)
		local dPrev: { [any]: number } = {}
		local dStepOk, dSumOk = true, true
		dFoeA.Model:SetAttribute(code.ATTRIBUTE_NAME, "Deflect")
		dFoeB.Model:SetAttribute(code.ATTRIBUTE_NAME, "Clear")
		for _ = 1, 36 do
			marks.update(dView, dt)
			local sOk, lOk = sampleFrame(dView, dPrev, budget)
			dStepOk = dStepOk and sOk
			dSumOk = dSumOk and lOk
		end
		local removedMark = dView.Marks[dFoeB].Clear
		local startOp = opacity(removedMark)
		dFoeB.Model.Parent = nil
		local anchorOk = false
		local monoOk = true
		local lastOp = startOp
		local stillPositiveBeforeMin = false
		local earlyRelease = false
		local releasedAt: number? = nil
		local elapsed = 0
		for frame = 1, 48 do
			marks.update(dView, dt)
			elapsed += dt
			local sOk, lOk = sampleFrame(dView, dPrev, budget)
			dStepOk = dStepOk and sOk
			dSumOk = dSumOk and lOk
			if frame == 1 then
				local p = removedMark.Gui.Parent
				local folder = p and p.Parent
				anchorOk = p ~= nil and p ~= dFoeB.Root and p:IsA("Part")
					and p.Anchored == true and p.CanCollide == false
					and p.Transparency == 1
					and folder ~= nil and folder:IsA("Folder")
					and folder.Name == "ThreatMarkFades" and folder.Parent == workspace
			end
			if dView.Marks[dFoeB] ~= nil then
				local curOp = opacity(removedMark)
				if curOp > lastOp + EPS then
					monoOk = false
				end
				lastOp = curOp
				if elapsed >= Effects.MinRamp - dt - 1e-6 and elapsed < Effects.MinRamp - 1e-6 then
					stillPositiveBeforeMin = curOp > 0 and curOp < startOp
				end
			else
				if releasedAt == nil then
					releasedAt = elapsed
					if elapsed < Effects.MinRamp - 1e-6 then
						earlyRelease = true
					end
				end
			end
		end
		local releasedCleanly = releasedAt ~= nil and releasedAt >= Effects.MinRamp - 1e-6
			and dView.Marks[dFoeB] == nil and removedMark.Gui.Parent == nil
		check("ThreatMarks despawn fades out over at least 0.35 s (" .. tostring(reduced) .. ")",
			dStepOk and dSumOk and startOp > 0 and anchorOk and monoOk and stillPositiveBeforeMin
			and not earlyRelease and releasedCleanly,
			string.format("step=%s sum=%s anchor=%s mono=%s pos=%s early=%s rel=%s",
				tostring(dStepOk), tostring(dSumOk), tostring(anchorOk), tostring(monoOk),
				tostring(stillPositiveBeforeMin), tostring(earlyRelease), tostring(releasedAt)))
		marks.destroy(dView)
		dFoeA.Model:Destroy()
		dFoeB.Model:Destroy()
	end

	Effects.set({ ReducedFlashes = false })
	own.Model:Destroy()
	camera.ViewportSize = oldViewport
	services.ReplicatedStorage.AsurasPath.Shared.ThreatCode = nil
	services.ReplicatedStorage.AsurasPath.Shared.SfxCues = nil
end)

section("Bell call fades", function()
	local function signal()
		return setmetatable({ Links = {} }, { __index = heartbeat })
	end
	local incoming, destroyed = signal(), signal()
	local remote = { IsA = function(_, class) return class == "RemoteEvent" end, OnClientEvent = incoming }
	local shared = {
		Net = { WaitForChild = function() return remote end },
		Shared = {
			EffectsPreference = Effects,
			InputMap = load("src/shared/InputMap.luau"),
			BellCallRules = load("src/shared/BellCallRules.luau"),
		},
	}
	local adapted = table.clone(services)
	adapted.ContextActionService = {}
	adapted.ReplicatedStorage = { AsurasPath = shared }
	adapted.SoundService = {}
	adapted.UserInputService = { InputBegan = signal() }
	local environment = env({ FindFirstChild = function() return nil end })
	environment.game = { GetService = function(_, name) return assert(adapted[name], name) end }
	environment.workspace = workspace
	local path = "src/client/Controllers/BellCalls.luau"
	local bellCalls = luau.load(fs.readFile(path), { debugName = path, environment = environment })()
	bellCalls.Start({ Parent = true, Destroying = destroyed })
	local at = #tweens
	incoming:Fire({ call = "LookHere", from = 1, position = roblox.Vector3.new(1, 2, 3) })
	local gui = playerGui:FindFirstChild("BellCall")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	local anchor = gui and gui.Adornee
	local fadeIn = tweens[at + 1]
	check("Bell call starts clear", label and label.TextTransparency == 1 and fadeIn and fadeIn.Instance == label)
	advance(3.99)
	local fadeOut = tweens[at + 2]
	check("Bell call eases both fades for at least 0.35 s", fadeIn and fadeOut
		and fadeIn.Time >= 0.35 - EPS and fadeOut.Time >= 0.35 - EPS
		and fadeIn.Style ~= nil and fadeIn.Style ~= roblox.Enum.EasingStyle.Linear
		and fadeOut.Style ~= nil and fadeOut.Style ~= roblox.Enum.EasingStyle.Linear)
	check("Bell call peak opacity is at most 0.85", fadeIn and fadeIn.Goal.TextTransparency >= 0.15 - EPS
		and fadeOut and fadeOut.Goal.TextTransparency == 1)
	check("Bell call remains until four seconds", gui and gui.Parent == playerGui)
	advance(0.01)
	check("Bell call and marker anchor expire at four seconds", gui and gui.Parent == nil and anchor and anchor.Parent == nil)
	incoming:Fire({ call = "LookHere", from = 1, position = roblox.Vector3.new(1, 2, 3) })
	local pending = playerGui:FindFirstChild("BellCall")
	destroyed:Fire()
	check("Bell call owner teardown clears active markers", pending and pending.Parent == nil
		and playerGui:FindFirstChild("BellWheel") == nil and not incoming.Links[1].Connected)
end)

check("Z-01 no scheduled callback raised", #errors == 0, table.concat(errors, " | "))

-------------------------------------------------------------------------------------------------
-- Boss wave and warning bars fade near the camera (orchestrator, 11 Dec): Cairn's wave top line crossed the play camera
-- and filled the lower third with solid colour for two frames, +0.16 screen luminance within 1/3 s (cap 0.05).
-------------------------------------------------------------------------------------------------
section("Boss wave bars fade near the camera", function()
	local EffectsScene = require("./boss_effects_scene")
	local h = EffectsScene.new()
	local V3 = roblox.Vector3
	local origin = V3.new(10, 0, 20)
	h.cue("BossHazard", { kind = "Shockwave", move = "WorldTremor", radius = 60, speed = 30, start = 0, repeats = 1,
		x = origin.X, y = origin.Y, z = origin.Z, element = "Earth" }, 0)
	local top, floor = {}, {}
	for _, part in h.Camera:GetChildren() do
		if part:IsA("BasePart") then table.insert(if part.Position.Y > origin.Y + 1 then top else floor, part) end
	end
	check("the wave draws a floor line and a hit-band top line", #top == 32 and #floor == 32, string.format("%d/%d", #top, #floor))
	local Effects = h.Effects
	-- a camera inside the ring at the start: every bar leaves from the boss, so all of them sit on that camera
	local inside = origin + V3.new(0, top[1].Position.Y - origin.Y, 0)
	local hidden = 0
	for _, bar in top do if Effects.nearFade(bar, inside) >= 1 - EPS then hidden += 1 end end
	check("a camera inside the ring at the start sees none of the top line's bars", hidden == 32, hidden)
	-- mid-flight: the band crossing a player's camera (any client's: the fade reads only the eye it is given)
	local bar = top[1]
	bar.CFrame = roblox.CFrame.new(origin + V3.new(30, bar.Position.Y - origin.Y, 0))
	bar.Size = V3.new(1, 0.4, 30 * math.pi / 16)
	check("a bar the camera stands in is gone", Effects.nearFade(bar, bar.Position) >= 1 - EPS)
	check("a bar 2 studs off is still gone", Effects.nearFade(bar, bar.Position + V3.new(2.4, 0, 0)) >= 1 - EPS)
	local half = Effects.nearFade(bar, bar.Position + V3.new(8.5, 0, 0))
	check("a bar 8.5 studs off is half faded", half > 0.3 and half < 0.7, half)
	check("a bar 20 studs off is drawn in full", Effects.nearFade(bar, bar.Position + V3.new(20, 0, 0)) <= EPS)
	-- eased: no two eye positions 0.5 studs apart differ by more than an eased step (no cut at the edges)
	local worst = 0
	for x = 0, 20, 0.5 do
		worst = math.max(worst, math.abs(Effects.nearFade(bar, bar.Position + V3.new(x + 0.5, 0, 0)) - Effects.nearFade(bar, bar.Position + V3.new(x, 0, 0))))
	end
	check("the fade has no step", worst < 0.08, worst)
	local source = fs.readFile("src/client/Controllers/BossEffects.luau")
	local _, uses = string.gsub(source, "\n%s*nearFade%(p%)", "")
	check("both the travelling wave and the held warning register their bars", uses == 2, uses)
end)

print(string.format("photosensitivity: %d passed, %d failed (static model; rendered luminance unmeasured in Studio)", passed, failed))
if failed > 0 then
	error("photosensitivity regression failed")
end

local beforePartyScaleChecks = passed
section("Party scale tag fades", function()
	local path = "src/client/Controllers/PartyScaleTag.luau"
	local tag = luau.load(fs.readFile(path), { debugName = path })()
	check("Party scale tag fades take at least 0.35 s", tag.FadeSeconds >= 0.35 - EPS)
	check("Party scale tag opacity starts clear", tag.fadeOpacity(0) == 0)
	local peak = tag.fadeOpacity(1)
	check("Party scale tag peak opacity is at most 0.85", peak > 0 and peak <= 0.85 + EPS)
	check("Party scale tag eases at both ends", tag.fadeOpacity(0.25) < peak / 4
		and tag.fadeOpacity(0.75) > 3 * peak / 4)
	local rising, falling, monotonic = 0, 1, true
	for _ = 1, 20 do
		local nextRising = tag.fadeProgress(rising, true, tag.FadeSeconds / 20)
		local nextFalling = tag.fadeProgress(falling, false, tag.FadeSeconds / 20)
		monotonic = monotonic and tag.fadeOpacity(nextRising) > tag.fadeOpacity(rising)
			and tag.fadeOpacity(nextFalling) < tag.fadeOpacity(falling)
		rising, falling = nextRising, nextFalling
	end
	check("Party scale tag fades monotonically in and out", monotonic
		and math.abs(tag.fadeOpacity(rising) - peak) <= EPS and tag.fadeOpacity(falling) <= EPS)
	check("Party scale tag clamps progress after a long frame",
		tag.fadeProgress(0.5, true, tag.FadeSeconds * 2) == 1
		and tag.fadeProgress(0.5, false, tag.FadeSeconds * 2) == 0)
end)

section("Party scale tag lifecycle", function()
	local scene = roblox.Instance.new("Folder")
	local world = roblox.Instance.new("Folder", scene)
	local entities = roblox.Instance.new("Folder", world)
	world.Name, entities.Name = "AsurasPath", "Entities"
	local function rig(parent, x, size)
		local model = roblox.Instance.new("Model", parent)
		local root = roblox.Instance.new("Part", model)
		root.Name, root.Position = "HumanoidRootPart", roblox.Vector3.new(x, 0, 0)
		model:SetAttribute("AsuraSizedFor", size)
		return model, root
	end

	local character = rig(scene, 0, nil)
	local near, anchor = rig(entities, 70, 2)
	local far = rig(entities, 71, 3)
	local tagged = rig(scene, 10, 3)
	local tick = setmetatable({ Links = {} }, { __index = heartbeat })
	local onDestroy
	local adapted = {
		Workspace = scene, Players = { LocalPlayer = { Character = character } }, RunService = { Heartbeat = tick },
		CollectionService = { GetTagged = function() return { tagged } end },
	}
	local environment = env()
	environment.game = { GetService = function(_, name) return assert(adapted[name]) end }
	local tag = luau.load(fs.readFile("src/client/Controllers/PartyScaleTag.luau"), { environment = environment })()
	tag.Start({ Destroying = { Once = function(_, listener) onDestroy = listener end } })
	local errorsBefore = #errors
	tick:Fire(0.01)
	local gui = near:FindFirstChild("PartyScaleTag")
	local label = gui and gui:FindFirstChildOfClass("TextLabel")
	local taggedGui = tagged:FindFirstChild("PartyScaleTag")
	check("Party scale tag uses the 70-stud cutoff and shows the two-player label",
		gui and gui.Adornee == anchor and label and label.Text == "Sized for 2"
			and label.TextTransparency > 0.99 and far:FindFirstChild("PartyScaleTag") == nil)
	check("Party scale tag discovers hand-placed tagged enemies",
		taggedGui and taggedGui:FindFirstChildOfClass("TextLabel").Text == "Sized for 3")
	near:SetAttribute("AsuraSizedFor", 3)
	tick:Fire(0.4)
	check("Party scale tag updates its text in place at bounded opacity", label and label.Text == "Sized for 3"
		and label.TextTransparency >= 0.15 - EPS and near:FindFirstChild("PartyScaleTag") == gui)
	near:SetAttribute("AsuraSizedFor", nil)
	tick:Fire(0.2)
	check("Party scale tag retains a partially faded label when sizing clears", gui and gui.Parent == near
		and label.TextTransparency > 0.15 and label.TextTransparency < 1)
	tick:Fire(0.21)
	check("Party scale tag removes the label after fading", gui and gui.Parent == nil)
	tagged:Destroy()
	tick:Fire(0.01)
	check("Party scale tag cleans up a destroyed enemy", taggedGui and taggedGui.Parent == nil)
	far:FindFirstChild("HumanoidRootPart").Position = roblox.Vector3.new(10, 0, 0)
	tick:Fire(0.2)
	local active = far:FindFirstChild("PartyScaleTag")
	onDestroy()
	check("Party scale tag owner teardown clears live labels and disconnects", active and active.Parent == nil
		and not tick.Links[1].Connected and #errors == errorsBefore)
	scene:Destroy()
end)
print(string.format("photosensitivity: %d passed, %d failed (%d party scale checks passed)", passed, failed, passed - beforePartyScaleChecks))
if failed > 0 then
	error("party scale tag photosensitivity regression failed")
end
