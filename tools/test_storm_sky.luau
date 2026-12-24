--!nonstrict
-- Lune check for StormSky (lightning over the open land): python tools/lune_compat.py tools/test_storm_sky.luau
-- The real EffectsPreference, EnvironmentProfiles and Overworld under engine fakes; how it looks is for Studio.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local made = {}
local function newInstance(class)
	local i = { ClassName = class, Destroy = function(self) self.Dead = true end }
	table.insert(made, i)
	return i
end
local function alive(class) local n, last = 0, nil; for _, i in made do if i.ClassName == class and not i.Dead then n += 1; last = i end end; return n, last end
local function load(path, env)
	local e = table.clone(env or {})
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum", "NumberRange", "NumberSequence", "ColorSequence" } do e[k] = roblox[k] end
	e.Instance = { new = newInstance }
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local Profiles, Overworld = load("src/shared/EnvironmentProfiles.luau"), load("src/shared/Overworld.luau")
local Effects = load("src/shared/EffectsPreference.luau", { task = require("@lune/task") })
local heard = {}
local clock = 0
local Audio = { at = function(key, at, volume) local s = { Key = key, At = at, Volume = volume, Time = clock }; table.insert(heard, s); return s end, group = function() end }
local Sky = load("src/client/Controllers/StormSky.luau", {
	game = { GetService = function(_, name) return if name == "Lighting" then { Name = "Lighting" }
		else { WaitForChild = function() return { Shared = { Overworld = Overworld, EnvironmentProfiles = Profiles, EffectsPreference = Effects } } end } end },
	require = function(m) return m end, script = { Parent = { SpatialAudio = Audio } }, workspace = {},
})
Profiles.Living.Enabled = true

-- A strike in a storm of the Bellwood, and a stand `off` studs from it.
local strike
for from = 0, 400000, 300 do
	strike = Profiles.strikes("Forest", from, from + 300)[1]
	if strike then break end
end
check("test setup: a storm with a strike", strike ~= nil)
local bounds = Overworld.Regions.Forest.Bounds
local spot = roblox.Vector3.new(bounds.Center.X + (strike.U - 0.5) * bounds.Size.X, 60, bounds.Center.Z + (strike.V - 0.5) * bounds.Size.Z)

-- Plays 7 s round the strike; returns each frame's grade, the most beams and the thunder.
local function play(off, storm, day, roofed)
	made, heard = {}, {}
	local sky, at, grades, bolts, foot = Sky.new(), spot + roblox.Vector3.new(off, 0, 0), {}, 0, nil
	for f = 0, 7 * 60 do
		clock = f / 60 - 1
		sky:Update(1 / 60, strike.Time + clock, "Forest", storm, at, day, roofed)
		local n, grade = alive("ColorCorrectionEffect")
		table.insert(grades, if n > 0 then { Brightness = grade.Brightness, Contrast = grade.Contrast, TintColor = grade.TintColor } else {})
		local b, part = alive("Part")
		bolts = math.max(bolts, b)
		if part then foot = part.CFrame.Position end
	end
	return grades, bolts, heard[1], if foot then ((foot - at) * roblox.Vector3.new(1, 0, 1)).Magnitude else nil, sky
end
-- Longest unbroken rise, stay near the top and fall of the picture's brightness, in seconds; and how often it turns.
local function shape(grades)
	local up, top, turns, way, last, most = 0, 0, 0, 0, 0, 0
	for _, g in grades do most = math.max(most, g.Brightness or 0) end
	for _, g in grades do
		local b = g.Brightness or 0
		local now = if b > last + 1e-9 then 1 elseif b < last - 1e-9 then -1 else 0
		if now == 1 then up += 1 / 60 end
		if b > 0.999 * most then top += 1 / 60 end
		if now ~= 0 and now ~= way then turns += 1; way = now end
		last = b
	end
	return up, top, turns, most
end

for _, day in { 0, 1 } do
	local grades, bolts, thunder, away = play(600, 1, day, false)
	local up, top, turns, most = shape(grades)
	local delta = 0
	for _, g in grades do
		delta = math.max(delta, (Effects.moodDelta(g)))
	end
	check(string.format("day %d: one swell, up once and down once", day), turns == 2 and bolts == 1)
	check(string.format("day %d: the slow tier's times (up %.2f s, held %.2f s)", day, up, top), up >= Effects.MoodMinRamp - 1 / 30 and top >= Effects.MoodMinHold)
	check(string.format("day %d: the picture brightens by %.3f, far under the slow tier's cap", day, delta), delta > 0.02 and delta <= Effects.MoodLuminanceCap)
	check("the bolt stands where it struck", math.abs(away - 600) < 1)
	check(string.format("the thunder comes %.2f s later", thunder.Time), thunder.Key == "Skarn_ThunderRoll" and math.abs(thunder.Time - 600 / Sky.Sound) < 0.05)
	check("nothing is left behind", alive("Part") == 0 and alive("ColorCorrectionEffect") == 0)
end
-- The clouds pale at the same moment, under the same grade: both together, at the peak, stay under the slow tier's cap.
local function linear(v) v = math.clamp(v, 0, 1); return if v <= 0.04045 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4 end
for _, day in { 0, 1 } do
	local grades = play(20, 1, day, false)
	local peak = {}
	for _, g in grades do if (g.Brightness or 0) > (peak.Brightness or 0) then peak = g end end
	local function shown(c, g)
		local out = 0
		for k, w in { R = 0.2126, G = 0.7152, B = 0.0722 } do
			out += w * linear((((c[k] + (g.Brightness or 0)) - 0.5) * (1 + (g.Contrast or 0)) + 0.5) * (if g.TintColor then g.TintColor[k] else 1))
		end
		return out
	end
	local cloud = Profiles.clouds({ Weights = { Forest = 1 }, Mix = { Storm = 1 }, Time = 0 }).Color
	local change = shown(cloud:Lerp(Sky.Pale, Sky.Deck), peak) - shown(cloud, {})
	check(string.format("day %d: the clouds brighten by %.2f with the grade, under the cap of %.2f", day, change, Effects.MoodLuminanceCap), change > 0.05 and change < 0.75 * Effects.MoodLuminanceCap)
end
local _, _, near, close = play(20, 1, 1, false)
local _, _, far, distant = play(4000, 1, 1, false)
check("nobody is struck: never drawn nearer than Near, nor farther than Far", math.abs(close - Sky.Near) < 1 and math.abs(distant - Sky.Far) < 1)
check("the farther, the later and the quieter", near.Time < far.Time and near.Volume > far.Volume and far.Time <= Sky.Latest + 0.05 and near.Time >= Sky.Soonest)

local grades, bolts, thunder = play(600, 1, 1, true)
local _, _, _, most = shape(grades)
check("under a roof: only thunder, softer", most == 0 and bolts == 0 and thunder ~= nil and thunder.Volume < 0.25)
_, bolts, thunder = play(600, 0, 1, false)
check("no storm here, nothing", bolts == 0 and thunder == nil)
for _, calm in { "ReducedFlashes", "ReducedEffects" } do
	Effects.set({ [calm] = true })
	grades, bolts, thunder = play(600, 1, 0, false)
	_, _, _, most = shape(grades)
	check(calm .. ": the land is not lit; the bolt and the thunder stay", most == 0 and bolts == 1 and thunder ~= nil)
	Effects.set({ [calm] = false })
end
-- The bolt covers little of the picture, so it is no flash either: at any distance, at a 70-degree view on a 16:9 screen.
local tall = 2 * math.tan(math.rad(35))
local share = 0.07 * 1.45 * math.min(460 / Sky.Near, tall) / (tall * tall * 16 / 9)
check(string.format("the bolt's strips cover %.1f%% of the screen at most", share * 100), share <= Effects.LuminanceCap)

made = {}
local sky = Sky.new()
sky:Update(1 / 60, strike.Time - 0.01, "Forest", 1, spot, 1, false)
sky:Update(1 / 60, strike.Time + 0.01, "Forest", 1, spot, 1, false)
sky:Destroy()
check("Destroy clears bolt and light", alive("Part") == 0 and alive("ColorCorrectionEffect") == 0 and sky.Flash == 0)
made = {}
sky:Update(1 / 60, strike.Time - 200, "Forest", 1, spot, 1, false)
sky:Update(1 / 60, strike.Time + 1, "Forest", 1, spot, 1, false)
check("after a long gap no old strikes are made up", alive("Part") == 0)

print(string.format("storm sky: %d passed, %d failed", passed, failed))
if failed > 0 then error("storm sky regression failed") end
