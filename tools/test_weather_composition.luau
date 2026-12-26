--!nonstrict
-- Lune regression for ticket 11: overworld weather, time of day, light composition and the one wind source.
-- Run from the project root: python3 tools/lune_compat.py tools/test_weather_composition.luau
-- Loads the real Wind, EnvironmentProfiles, Overworld, WeatherController and server EnvironmentService under engine
-- fakes. Rules, lifecycle and source checks only; Studio captures remain the visual acceptance.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

-- Engine fakes -------------------------------------------------------------------------------------------
local tagged = {}
local function newInstance(class)
	local kids, props = {}, { ClassName = class, Attr = {} }
	local self
	self = setmetatable({}, {
		__index = function(_, k)
			if k == "IsA" then return function(_, c) return props.ClassName == c end end
			if k == "GetChildren" then return function() local out = {}; for _, kid in kids do if not kid.Dead then table.insert(out, kid) end end; return out end end
			if k == "FindFirstChild" then return function(_, n) for _, kid in kids do if kid.Name == n and not kid.Dead then return kid end end end end
			if k == "FindFirstChildOfClass" then return function(_, c) for _, kid in kids do if kid.ClassName == c and not kid.Dead then return kid end end end end
			if k == "Destroy" then return function() props.Dead = true; for _, kid in kids do kid:Destroy() end end end
			if k == "Emit" and class == "ParticleEmitter" then return function() end end
			if k == "SetAttribute" then return function(_, n, v) props.Attr[n] = v end end
			if k == "GetAttribute" then return function(_, n) return props.Attr[n] end end
			return props[k]
		end,
		__newindex = function(_, k, v)
			props[k] = v
			if k == "Parent" and v then v:_adopt(self) end
		end,
	})
	props._adopt = function(_, kid) table.insert(kids, kid) end
	return self
end
local CollectionService = {
	GetTagged = function(_, tag) local out = {}; for inst, t in tagged do if t == tag and not inst.Dead then table.insert(out, inst) end end; return out end,
	AddTag = function(_, inst, tag) tagged[inst] = tag end,
}
local Instance = { new = newInstance }

local function load(path, env)
	local e = table.clone(env or {})
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum", "NumberRange", "NumberSequence", "ColorSequence", "RaycastParams" } do e[k] = e[k] or roblox[k] end
	e.Instance = e.Instance or Instance
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local function has(path, text) return string.find(fs.readFile(path), text, 1, true) ~= nil end

local Overworld = load("src/shared/Overworld.luau")
local Profiles = load("src/shared/EnvironmentProfiles.luau")
local Wind = load("src/shared/Wind.luau")
local Config = load("src/shared/Config.luau")
local lobbyWind = Config.Workspace.GlobalWind
local regions = Overworld.RegionIds
local L = Profiles.luminance

-- 1. One wind source ---------------------------------------------------------------------------------------
local P = Wind.Prevailing
check("overworld prevailing wind is ESE", P.Name == "ESE" and near(P.FromDegrees, 112.5))
local from = math.deg(math.atan2(-Wind.Toward.X, Wind.Toward.Z))
check("wind comes FROM bearing 112.5 (east-south-east)", near((from + 360) % 360, 112.5, 1e-6))
check("wind blows toward the west-north-west", Wind.Toward.X < 0 and Wind.Toward.Z < 0 and near(math.sqrt(Wind.Toward.X ^ 2 + Wind.Toward.Z ^ 2), 1))
check("rain shadow: windward Bellwood lies east of the lee Amberfall and Saltreach",
	Overworld.Regions.Forest.Bounds.Center.X > Overworld.Regions.GoldenRavine.Bounds.Center.X
	and Overworld.Regions.GoldenRavine.Bounds.Center.X > Overworld.Regions.AridBasin.Bounds.Center.X and Wind.Toward.X < 0)
local lobby = Wind.sample(false, lobbyWind, 3)
check("lobby keeps its own wind untouched", lobby.X == lobbyWind[1] and lobby.Y == lobbyWind[2] and lobby.Z == lobbyWind[3])
local calm, gusty = Wind.sample(true, lobbyWind, 1), Wind.sample(true, lobbyWind, 2)
check("overworld wind differs from the lobby and scales with weather gain", near(calm.Speed, P.Speed) and near(gusty.Speed, 2 * P.Speed) and calm.X ~= lobbyWind[1])
local ax, ay, az = Wind.drift(calm, 14, 0.6)
check("precipitation drift is a share of the same vector", near(ax / az, calm.X / calm.Z) and ay == -14)
check("ambience volume follows the same speed", Wind.ambience(gusty) > Wind.ambience(calm) and Wind.ambience(lobby) >= 0.1)
-- Grep checks: FoliageWind is the only GlobalWind writer, and no other module holds a wind bearing.
local writers, bearings = {}, {}
local function scan(dir)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then scan(path)
		elseif string.sub(name, -5) == ".luau" then
			local source = fs.readFile(path)
			if string.find(source, "[wW]orkspace%.GlobalWind%s*=[^=]") then table.insert(writers, path) end
			if string.find(source, "FromDegrees", 1, true) then table.insert(bearings, path) end
		end
	end
end
scan("src")
check("FoliageWind is the only GlobalWind writer", #writers == 1 and writers[1] == "src/client/Controllers/FoliageWind.luau")
check("the prevailing bearing is defined only in Shared/Wind", #bearings == 1 and bearings[1] == "src/shared/Wind.luau")
local weatherSource = fs.readFile("src/client/Controllers/WeatherController.luau")
check("weather controller takes wind from Shared/Wind and never writes Lighting or GlobalWind",
	string.find(weatherSource, "Wind.sample", 1, true) ~= nil and string.find(weatherSource, "TweenService") == nil
	and string.find(weatherSource, "Lighting[%.%[]") == nil) -- it may read the sun direction (Lighting:GetSunDirection), never a property

-- 2. Compose priority: biome < time < weather < shelter < boss; comfort scales effects --------------------
local function hourT(hour) return ((hour - Profiles.Clock.StartHour) % 24) / 24 * Profiles.Clock.DayLength end
local noon, midnight = hourT(12), hourT(0)
check("hourAt inverts hourT", near(Profiles.hourAt(noon), 12, 1e-6) and near(Profiles.hourAt(midnight), 0, 1e-6)
	and near(Profiles.hourAt(0), Profiles.Clock.StartHour) and near(Profiles.hourAt(Profiles.Clock.DayLength), Profiles.Clock.StartHour, 1e-6))
local function compose(extra)
	local input = { Weights = { Forest = 1 }, Time = noon, Mix = { Clear = 1 } }
	for k, v in extra do input[k] = v end
	return Profiles.compose(input)
end
local clear, clearInfo = compose({})
local rain, rainInfo = compose({ Mix = { Rain = 1 } })
check("compose priority: weather darkens and thickens the biome day", rain.CB_Atmosphere.Density > clear.CB_Atmosphere.Density
	and rain.CB_SunRays.Intensity < clear.CB_SunRays.Intensity and L(rain.Lighting.OutdoorAmbient) < L(clear.Lighting.OutdoorAmbient) and rainInfo.Precip.Rain == 1)
check("clear weather has no precipitation", next(clearInfo.Precip) == nil and near(clearInfo.WindGain, 1))
local covered, coveredInfo = compose({ Mix = { Rain = 1 }, Sheltered = true })
check("compose priority: shelter suppresses weather (grade and precipitation) but keeps the clock",
	next(coveredInfo.Precip) == nil and near(covered.CB_Atmosphere.Density, clear.CB_Atmosphere.Density) and covered.Lighting.ClockTime == clear.Lighting.ClockTime)
local night, nightInfo = compose({ Time = midnight })
check("compose priority: time sets the sun and dims a cool night", near(night.Lighting.ClockTime, 0, 1e-6) and nightInfo.Daylight < 0.01 and clearInfo.Daylight > 0.99
	and L(night.Lighting.OutdoorAmbient) < L(clear.Lighting.OutdoorAmbient) and night.Lighting.Brightness < clear.Lighting.Brightness)
local snow = Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Clear = 1 } })
check("compose priority: biome gives its own palette", snow.CB_Atmosphere.Color ~= clear.CB_Atmosphere.Color and snow.CB_ColorCorrection.TintColor ~= clear.CB_ColorCorrection.TintColor)
do
	local rgb = roblox.Color3.fromRGB
	local snowing = Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Snow = 1 } })
	local function compareColor(label, color, previous)
		local _, saturation = color:ToHSV()
		local _, oldSaturation = previous:ToHSV()
		check(label .. " is a paler grey-blue", saturation < 0.11 and saturation < oldSaturation and color.B > color.R)
		check(label .. " stays within 10% of its previous luminance", math.abs(L(color) - L(previous)) <= 0.1 * L(previous))
	end
	local oldMist, oldTint = rgb(206, 218, 234), rgb(226, 238, 255)
	local snowTint = rgb(226, 234, 248)
	compareColor("Snowfields clear atmosphere", snow.CB_Atmosphere.Color, oldMist)
	compareColor("Snowfields atmosphere in snow", snowing.CB_Atmosphere.Color, oldMist:Lerp(snowTint, 0.4))
	compareColor("Snowfields atmosphere decay", snow.CB_Atmosphere.Decay, rgb(120, 134, 158))
	compareColor("Snowfields top light", snow.Lighting.ColorShift_Top, oldTint)
	compareColor("Snowfields color correction tint", snow.CB_ColorCorrection.TintColor, oldTint)
	local combat = Profiles.get("Combat:Snowfields")
	compareColor("Snowfields combat atmosphere", combat.CB_Atmosphere.Color, rgb(212, 224, 242))
	compareColor("Snowfields combat top light", combat.Lighting.ColorShift_Top, rgb(220, 232, 250))
	check("Forest noon Clear palette matches its previous colors", clear.CB_Atmosphere.Color == rgb(176, 190, 204)
		and clear.CB_Atmosphere.Decay == rgb(92, 106, 122) and clear.Lighting.ColorShift_Top == rgb(255, 244, 214)
		and clear.CB_ColorCorrection.TintColor == rgb(255, 244, 214))
	local citadel = Profiles.compose({ Weights = { SkyCitadel = 1 }, Time = noon, Mix = { Clear = 1 } })
	check("SkyCitadel noon Clear palette matches its previous colors", citadel.CB_Atmosphere.Color == rgb(123, 139, 182)
		and citadel.CB_Atmosphere.Decay == rgb(31, 38, 57) and citadel.Lighting.ColorShift_Top == rgb(211, 219, 250)
		and citadel.CB_ColorCorrection.TintColor == rgb(211, 219, 250))
end
local fight, fightInfo = compose({ Boss = { Phase = 1, Arena = "Forest" }, Mix = { Rain = 1 }, Sheltered = true, Time = midnight })
check("compose priority: boss beats weather, shelter and time with the arena's own combat look", rawequal(fight, Profiles.get("Combat:Forest")) and next(fightInfo.Precip) == nil)
check("boss phase two takes the unbound treatment", rawequal(compose({ Boss = { Phase = 2, Arena = "Forest" } }), Profiles.get("Unbound:Forest")))
local comfortRain, comfortInfo = compose({ Mix = { Rain = 1 }, Comfort = true })
check("comfort cuts precipitation, sun rays and bloom", near(comfortInfo.Precip.Rain, 0.35) and comfortRain.CB_SunRays.Intensity <= rain.CB_SunRays.Intensity
	and comfortRain.CB_Bloom.Intensity <= rain.CB_Bloom.Intensity)
check("compose gives nothing outside the overworld (lobby and domain keep their own path)", Profiles.compose({ Time = noon }) == nil)
check("weather wind gain reaches the shared sample", near(rainInfo.WindGain, Profiles.Weather.Rain.Wind) and near(Wind.sample(true, lobbyWind, rainInfo.WindGain).Speed, P.Speed * 1.5))

-- 3. Glare cap and fill floors over every hour, biome and weather ----------------------------------------
local G, Night, Floor = Profiles.Glare, Profiles.Night, Profiles.Floor
local worst, cases = { bloom = 0, rays = 0, glare = 0, brightness = 0 }, 0
local lowestAmbient, lowestOutdoor = math.huge, math.huge
for _, region in regions do
	for _, state in Profiles.WeatherStates do
		for hour = 0, 23.75, 0.25 do
			for _, comfort in { false, true } do
				local p = Profiles.compose({ Weights = { [region] = 1 }, Time = hourT(hour), Mix = { [state] = 1 }, Comfort = comfort })
				cases += 1
				worst.bloom, worst.rays = math.max(worst.bloom, p.CB_Bloom.Intensity), math.max(worst.rays, p.CB_SunRays.Intensity)
				worst.glare, worst.brightness = math.max(worst.glare, p.CB_Atmosphere.Glare), math.max(worst.brightness, p.Lighting.Brightness)
				lowestAmbient, lowestOutdoor = math.min(lowestAmbient, L(p.Lighting.Ambient)), math.min(lowestOutdoor, L(p.Lighting.OutdoorAmbient))
				if p.CB_Bloom.Threshold < G.Threshold - 1e-9 then worst.bloom = math.huge end
			end
		end
	end
end
check("glare cap: bloom, sun rays, atmosphere glare and sun brightness stay under their ceilings (" .. cases .. " cases)",
	worst.bloom <= G.Bloom + 1e-9 and worst.rays <= G.Rays + 1e-9 and worst.glare <= G.Atmosphere + 1e-9 and worst.brightness <= G.Brightness + 1e-9)
check("exploration fill never falls under the night floor, even at midnight in rain", lowestAmbient >= Night.Ambient - 0.5 and lowestOutdoor >= Night.Outdoor - 0.5)
check("night floor sits under the combat floor, so fights are never darker", Night.Ambient <= Floor.Ambient and Night.Outdoor <= Floor.Outdoor)
for key, profile in Profiles.Biomes do
	for _, prefix in { "Combat:", "Unbound:" } do
		local p = Profiles.get(prefix .. key)
		check("combat fill kept " .. prefix .. key, L(p.Lighting.Ambient) >= Floor.Ambient - 1 and L(p.Lighting.OutdoorAmbient) >= Floor.Outdoor - 1
			and p.CB_Atmosphere.Density <= Floor.Density + 1e-9 and p.Lighting.ExposureCompensation >= Floor.Exposure - 0.15)
	end
end

-- 4. Weather per biome: deterministic, shadowed, blended in time ---------------------------------------
local seen = {}
for _, region in regions do
	seen[region] = {}
	for slot = 0, 600 do
		local mix = Profiles.weatherMix(region, slot * Profiles.Clock.SlotLength + 200)
		local sum = 0
		for state, w in mix do sum += w; if w > 0.99 then seen[region][state] = true end end
		if not near(sum, 1, 1e-9) then check("mix sums to one " .. region, false) end
		local again = Profiles.weatherMix(region, slot * Profiles.Clock.SlotLength + 200)
		for state, w in mix do if again[state] ~= w then check("deterministic " .. region, false) end end
	end
end
check("Bellwood sees rain and clear", seen.Forest.Rain and seen.Forest.Clear and not seen.Forest.Snow and not seen.Forest.Dust)
check("rain shadow: Amberfall and the Saltreach never rain, they raise dust", not seen.GoldenRavine.Rain and not seen.AridBasin.Rain and seen.AridBasin.Dust and seen.GoldenRavine.Dust)
check("Frostmere and the Ashen Stair snow", seen.Snowfields.Snow and seen.MountainAscent.Snow and not seen.Snowfields.Rain)
local slotLength, ramp = Profiles.Clock.SlotLength, Profiles.Clock.Ramp
local steady = 0
for slot = 1, 200 do
	local before = Profiles.weatherMix("Forest", slot * slotLength - 1e-6)
	local after = Profiles.weatherMix("Forest", slot * slotLength + 1e-6)
	for state, w in before do if math.abs(w - (after[state] or 0)) > 1e-3 then steady += 1 end end
end
check("weather changes blend across slot boundaries (no snap in time)", steady == 0)
local late = Profiles.weatherBlend({ Forest = 0.5, GoldenRavine = 0.5 }, 12345)
local lateSum = 0
for _, w in late do lateSum += w end
check("blended weather mix sums to one", near(lateSum, 1, 1e-9))

-- 5. Selection blends across region Blend margins with no snap at box edges ------------------------------
local function findTime(a, b)
	for slot = 0, 1000 do
		local t = slot * slotLength + slotLength * 0.5
		local ma, mb = Profiles.weatherMix(a, t), Profiles.weatherMix(b, t)
		local da, db = "Clear", "Clear"
		for s, w in ma do if w > 0.99 then da = s end end
		for s, w in mb do if w > 0.99 then db = s end end
		if da ~= db and (ma.Rain == 1 or ma.Snow == 1 or ma.Dust == 1 or mb.Rain == 1 or mb.Snow == 1 or mb.Dust == 1) then return t end
	end
	return slotLength * 0.5
end
local function sample(x, z, t)
	local weights = Overworld.blendAt(x, z)
	local p, info = Profiles.compose({ Weights = weights, Time = t, Mix = Profiles.weatherBlend(weights, t) })
	local rate = 0
	for _, r in info.Precip do rate += r end
	return { p.CB_Atmosphere.Density, p.CB_Atmosphere.Haze, L(p.Lighting.Ambient), L(p.Lighting.OutdoorAmbient), p.CB_SunRays.Intensity, rate, info.WindGain }
end
local borders = {
	{ "Forest|GoldenRavine", "Forest", "GoldenRavine", -5200, -2500, 1, 0 },
	{ "GoldenRavine|AridBasin", "GoldenRavine", "AridBasin", -7600, -2500, 1, 0 },
	{ "Forest|Snowfields", "Forest", "Snowfields", -3500, -4200, 0, 1 },
	{ "GoldenRavine|MountainAscent", "GoldenRavine", "MountainAscent", -6400, -4200, 0, 1 },
	{ "AridBasin|MountainAscent", "AridBasin", "MountainAscent", -8800, -4200, 0, 1 },
	{ "Snowfields|MountainAscent", "Snowfields", "MountainAscent", -5600, -6000, 1, 0 },
}
local step = 4
for _, b in borders do
	local name, a, c, cx, cz, dx, dz = b[1], b[2], b[3], b[4], b[5], b[6], b[7]
	local t = findTime(a, c)
	local reach = Overworld.Blend / 2 + 40
	local first = sample(cx - dx * reach, cz - dz * reach, t)
	local last = sample(cx + dx * reach, cz + dz * reach, t)
	local previous, worstRatio, total = first, 0, 0
	for k = 1, math.floor(2 * reach / step) do
		local now = sample(cx + dx * (-reach + k * step), cz + dz * (-reach + k * step), t)
		for i = 1, #now do
			local span = math.abs(last[i] - first[i])
			if span > 0.02 then worstRatio = math.max(worstRatio, math.abs(now[i] - previous[i]) / span) end
			total += 1
		end
		previous = now
	end
	-- A snap would move a property by its whole span in one step; the margin spreads it over Blend / step steps.
	check("no snap across the " .. name .. " margin (largest step " .. string.format("%.3f", worstRatio) .. " of the span)", worstRatio < 0.12)
	for _, side in { -1, 1 } do
		local x, z = cx + dx * side * (reach + 200), cz + dz * side * (reach + 200)
		local weights = Overworld.blendAt(x, z)
		local region, count = next(weights)
		local pure = Profiles.compose({ Weights = { [region] = 1 }, Time = t, Mix = Profiles.weatherMix(region, t) })
		check("deep inside " .. region .. " (" .. name .. ") the composition is the pure region", next(weights, region) == nil and near(weights[region], 1)
			and near(sample(x, z, t)[1], pure.CB_Atmosphere.Density, 1e-9))
	end
end

-- 6. Lifecycle: controller FX, shelter, region, fight, respawn, reset, join and leave ---------------------
local epoch, now = 5000, 5000
local own = nil
local roofHit = false
local player = newInstance("Player")
local workspaceFake = newInstance("Workspace")
workspaceFake.GetServerTimeNow = function() return now end
local rockAbove = nil -- studs of terrain ceiling over the player (halls cut into rock)
workspaceFake.Terrain = newInstance("Terrain")
workspaceFake.Raycast = function(_, _origin, direction, params)
	if roofHit then return { Instance = true } end
	if rockAbove and direction.Y >= rockAbove then
		for _, i in params.FilterDescendantsInstances do if i.ClassName == "Terrain" then return { Instance = workspaceFake.Terrain } end end
	end
	return nil
end
workspaceFake.CurrentCamera = nil
workspaceFake:SetAttribute("AsuraWorldEpoch", epoch)
local shared = { Shared = { CourtAftermath = "CourtAftermath", Overworld = "Overworld", EnvironmentProfiles = "EnvironmentProfiles", Wind = "Wind", EffectsPreference = "EffectsPreference", LandmarkLayout = "LandmarkLayout" },
	WaitForChild = function(_, name) return name end }
local reducedMotion, reducedEffects = false, false
local atmosCalls = {}
local atmosphereStub = { new = function() return { Flash = 0, Update = function(_, weight) table.insert(atmosCalls, weight) end, Destroy = function() table.insert(atmosCalls, "destroyed") end } end }
local ambienceCalls = {}
local ambienceStub = { new = function() return { Update = function(_, _dt, _at, rates) if rates then table.insert(ambienceCalls, rates) end end, Destroy = function() table.insert(ambienceCalls, "destroyed") end } end }
local modules = { CourtAftermath = load("src/shared/CourtAftermath.luau"), LandmarkLayout = load("src/shared/LandmarkLayout.luau"), VesperholdAtmosphere = atmosphereStub, OverworldAmbience = ambienceStub, Config = Config, Overworld = Overworld, EnvironmentProfiles = Profiles, Wind = Wind, EffectsPreference = { MoodMinHold = 1, reducedMotion = function() return reducedMotion end, reduced = function() return reducedEffects end } }
local services = { Players = { LocalPlayer = player }, CollectionService = CollectionService, ReplicatedStorage = { WaitForChild = function() return shared end } }
local controllers = newInstance("Folder")
controllers.VesperholdAtmosphere, controllers.OverworldAmbience, controllers.StormSky = "VesperholdAtmosphere", "OverworldAmbience", "StormSky"
local stormCalls, stormFlash = {}, 0
modules.StormSky = { Deck = 0.5, Pale = roblox.Color3.fromRGB(214, 224, 255), new = function() return { Flash = 0, Destroy = function() table.insert(stormCalls, "destroyed") end,
	Update = function(self, _dt, _t, region, storm, _at, _day, roofed) self.Flash = stormFlash; table.insert(stormCalls, { Region = region, Storm = storm, Roofed = roofed }) end } end }
local wyrmScript = newInstance("ModuleScript")
wyrmScript.Name, wyrmScript.Parent = "WyrmApexAtmosphere", controllers
local wyrmEffects = load("src/shared/EffectsPreference.luau", { task = require("@lune/task") })
modules[wyrmScript] = load("src/client/Controllers/WyrmApexAtmosphere.luau", {
	game = { GetService = function() return { WaitForChild = function()
		return { Shared = { EnvironmentProfiles = Profiles, PresentationAssets = load("src/shared/PresentationAssets.luau"), EffectsPreference = wyrmEffects } }
	end } end },
	require = function(module) return module end, workspace = workspaceFake,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	Random = { new = function() return { NextNumber = function(_, lo, hi) return (lo + hi) / 2 end } end },
})
local controllerEnv = { game = { GetService = function(_, name) return services[name] end }, workspace = workspaceFake,
	script = { Parent = controllers },
	require = function(name) return modules[name] end }
local Weather = load("src/client/Controllers/WeatherController.luau", controllerEnv)
local state = { Own = function() return own end }
local function place(x, y, z) own = { Root = { Position = roblox.Vector3.new(x, y, z) } } end
local function counts(controller) local c = controller:Counts(); return c.Parts, c.Emitters end
-- A moment when the Bellwood is in steady rain and the Saltreach is clear.
local rainAt
for slot = 1, 1000 do
	local t = slot * slotLength + slotLength * 0.5
	if Profiles.weatherMix("Forest", t).Rain == 1 and (Profiles.weatherMix("AridBasin", t).Clear or 0) == 1 then rainAt = t; break end
end
check("test setup: found a rainy Bellwood with a clear Saltreach", rainAt ~= nil)
now = epoch + rainAt
local weather = Weather.new(state)
place(-3000, 140, -2000)
weather:Sample()
local parts, emitters = counts(weather)
check("rain in the Bellwood creates one FX part with one rain emitter", parts == 1 and emitters == 1 and player:GetAttribute("AsuraWeather") == "Rain")
local emitter = weather.Fx:FindFirstChild("Rain")
check("rain slants with the one wind sample", emitter ~= nil and near(emitter.Acceleration.X / emitter.Acceleration.Z, Wind.Toward.X / Wind.Toward.Z, 1e-6))
-- Streak direction: the particle lies along its velocity (initial Bottom launch + Acceleration over its life), tall not wide.
local rk = Weather.Kinds.Rain
local a, vDown = emitter.Acceleration, rk.Fall * 0.5
local vx, vy, vz = a.X * rk.Life, vDown - a.Y * rk.Life, a.Z * rk.Life
local horiz = math.sqrt(vx * vx + vz * vz)
check("rain streaks along its velocity, tall (VelocityParallel, Squash < 0)", emitter.Orientation.Name == "VelocityParallel" and emitter.Squash.Keypoints[1] < 0)
check("rain velocity falls faster than it drifts and blows WNW (toward 292.5 deg)", vy >= horiz and horiz > 0
	and near(vx / horiz, Wind.Toward.X, 1e-6) and near(vz / horiz, Wind.Toward.Z, 1e-6) and Wind.Toward.X < 0 and Wind.Toward.Z < 0)
check("rain emits within the shared 600 budget; snow and dust stay soft, never velocity-parallel", emitter.Rate * rk.Life <= Weather.Budget + 1e-6
	and Weather.Kinds.Snow.Squash == nil and Weather.Kinds.Dust.Squash == nil)
check("rain emitter is a tall volume (drops spawn at head height) and streaks stay bright", weather.Fx.Size.Y >= 30 and rk.Glow >= 0.3 and rk.Rate * rk.Life >= 500)
check("weather wind and profile reach the lighting owner", weather.Wind ~= nil and near(weather.Wind.Speed, P.Speed * Profiles.Weather.Rain.Wind, 1e-6)
	and weather:Profile(nil) ~= nil and weather:Profile({ Phase = 1 }) == nil)
check("clock hour composed from the server epoch", near(weather.Info.Hour, Profiles.hourAt(rainAt), 1e-6))
roofHit = true
tagged[newInstance("Part")] = "AsuraShelter"
weather:Sample()
parts, emitters = counts(weather)
check("shelter removes the FX and shows no weather", parts == 0 and emitters == 0 and player:GetAttribute("AsuraSheltered") == true and next(weather.Info.Precip) == nil)
roofHit = false
weather:Sample()
parts, emitters = counts(weather)
check("leaving shelter brings the rain back", parts == 1 and emitters == 1 and player:GetAttribute("AsuraSheltered") == false)
-- Rock overhead: the Underhall is cut into terrain with no tagged roof, and the forest's leaves fell inside it (11 Dec).
rockAbove = 67
weather:Sample()
parts, emitters = counts(weather)
check("rock 67 studs overhead (the Underhall ceiling) is cover: no rain, no leaves", parts == 0 and emitters == 0
	and player:GetAttribute("AsuraSheltered") == true and weather.Rates.Leaves == 0)
rockAbove = Weather.RockCover + 1
weather:Sample()
parts, emitters = counts(weather)
check("rock beyond RockCover is open sky: the rain and the leaves come back", parts == 1 and emitters == 1 and weather.Rates.Leaves > 0)
rockAbove = nil
place(-9000, 150, -3000)
weather:Sample()
parts, emitters = counts(weather)
check("region change into the rain shadow cleans up the FX", parts == 0 and emitters == 0 and weather.Active)
place(-3000, 140, -2000)
weather:Sample()
player:SetAttribute("AsuraEncounter", "Boss")
weather:Sample()
parts, emitters = counts(weather)
check("a fight clears weather FX and leaves the arena profile to the encounter", parts == 0 and emitters == 0)
player:SetAttribute("AsuraEncounter", "")
weather:Sample()
check("fight over, rain returns", select(1, counts(weather)) == 1)
reducedMotion = true
weather:Sample()
check("comfort preference thins the rain", weather.Fx:FindFirstChild("Rain").Rate < Weather.Kinds.Rain.Rate * 0.4)
reducedMotion = false
reducedEffects = true
weather:Sample()
local thin = weather.Fx:FindFirstChild("Rain")
check("Reduced effects setting thins the rain too, but keeps a visible minimum", thin ~= nil and thin.Rate < Weather.Kinds.Rain.Rate * 0.4 and thin.Rate * Weather.Kinds.Rain.Life >= 100)
reducedEffects = false
weather:Sample()
check("rain returns to full when Reduced effects is off", weather.Fx:FindFirstChild("Rain").Rate > Weather.Kinds.Rain.Rate * 0.9)
own = nil
weather:Sample()
parts, emitters = counts(weather)
check("respawn (no character) resets FX, profile, wind and attributes", parts == 0 and emitters == 0 and not weather.Active and weather:Profile(nil) == nil
	and weather.Wind == nil and player:GetAttribute("AsuraWeather") == nil and player:GetAttribute("AsuraSheltered") == nil)
place(-3000, 140, -2000)
weather:Sample()
place(0, 600, 900)
weather:Sample()
parts, emitters = counts(weather)
check("lobby: no FX, no composed profile, lobby wind untouched", parts == 0 and emitters == 0 and weather:Profile(nil) == nil and weather.Wind == nil)
place(-3000, 140, -2000)
weather:Sample()
place(-7200, 1600, -8255)
weather:Sample()
parts, emitters = counts(weather)
check("Ash Colosseum domain keeps its own night: no weather", parts == 0 and emitters == 0 and weather:Profile(nil) == nil)
place(-3000, 140, -2000)
weather:Sample()
weather:Reset()
parts, emitters = counts(weather)
check("Reset leaves nothing behind", parts == 0 and emitters == 0 and not weather.Active)
do -- a far arena (AsuraFarArenas) keeps one clear midnight, whatever the hour and the weather at home
	local before, away = now, true
	modules.Overworld = setmetatable({ FarArenas = true, awayAt = function() return if away then {} else nil end }, { __index = Overworld })
	local farWeather = load("src/client/Controllers/WeatherController.luau", controllerEnv).new(state)
	modules.Overworld = Overworld
	local snowAt
	for slot = 1, 2000 do
		local t = slot * slotLength + slotLength * 0.5
		if Profiles.weatherMix("Snowfields", t).Snow == 1 and math.abs(Profiles.hourAt(t) - 12) < 3 then snowAt = t; break end
	end
	now = epoch + snowAt
	place(-2134, 376, -4720)
	away = false; farWeather:Sample()
	check("test setup: snow and daylight at home", select(2, counts(farWeather)) == 1 and farWeather.Info.Precip.Snow > 0 and farWeather.Rates.Wisps == 0)
	away = true; farWeather:Sample()
	check("far away: the snow from home eases out", farWeather.SnowRateTarget == 0 and player:GetAttribute("AsuraWeather") == "Clear")
	check("far away: no cloud deck, for it would lie under the floor", farWeather.Clouds.Enabled == false)
	away = false; farWeather:Sample()
	check("back at home the clouds are there again", farWeather.Clouds.Enabled == true)
	away = true; farWeather:Sample()
	check("far away: midnight, so no diamond dust in the sun", near(farWeather.Info.Hour % 24, 0, 1e-6) and farWeather.Rates.Glitter == 0 and farWeather.Rates.Wisps > 0)
	farWeather:Reset()
	now = before
end
-- Rain in a boss fight, conducted by the fight (Controller.Conduct): only in its own fight, leaning, hanging, on spots, gone afterwards.
do
	local V = roblox.Vector3
	local fight = Weather.new({ Own = state.Own, Entities = {} })
	local court = Overworld.Courts.AzureWyrm
	local C, floor = court.Arena.Center, court.Floor
	place(C.X, floor + 3, C.Z + 40) -- the player stands south of him
	player:SetAttribute("AsuraEncounter", "AzureWyrm")
	local is, asked = nil, nil
	local function sample(at, time) asked = { at, time }; return is end
	local function run(seconds) for _ = 1, math.floor(seconds * 60 + 0.5) do now += 1 / 60; fight:Update(1 / 60) end end
	local function dry() local a, b = counts(fight); return a == 0 and b == 0 end
	fight:Sample()
	run(0.5)
	check("a fight without a conductor stays dry", dry())
	is = { Wind = V.new(0, 0, 14), Rain = 1 }
	fight:Conduct("SovereignWu", sample)
	run(0.3)
	check("another fight's conductor is not even asked here", dry() and asked == nil)
	fight:Conduct("AzureWyrm", sample)
	run(0.1)
	local full = Weather.Kinds.Rain.Rate
	local function all() local n, rate, list = 0, 0, {}; for _, b in fight.Conducted or {} do n += 1; rate += b.Rain.Rate; table.insert(list, b) end; return n, rate, list end
	local _, rate, list = all()
	local open = list[1]
	check("asked for where he stands, in server time", asked[1] == own.Root.Position and near(asked[2], now, 1e-9))
	check("his fight: one rain at the full rate, inside the budget", #list == 1 and near(rate, full, 1e-6) and full * Weather.Kinds.Rain.Life <= Weather.Budget)
	check("it leans with his wind, away from him", open.Rain.Acceleration.Z > 1 and near(open.Rain.Acceleration.X, 0, 1e-6) and open.Rain.Acceleration.Y < 0)
	local mild = open.Rain.Acceleration.Z
	is = { Wind = V.new(0, 0, 45), Rain = 1 }
	run(0.1)
	check("a stronger wind leans it more; grass and cloth follow the same wind", open.Rain.Acceleration.Z > mild * 2 and near(fight.Wind.Speed, 45, 1e-6) and near(fight.Wind.Z, 45, 1e-6))
	fight:Sample()
	check("and the sky's own sample does not take the wind back", near(fight.Wind.Speed, 45, 1e-6))
	is = { Wind = V.new(0, 0, -30), Rain = 0.2 }
	run(0.1)
	check("breathing in: thinner, leaning to him, the same drops", open.Rain.Acceleration.Z < -1 and near(open.Rain.Rate, full * 0.2, 1e-6) and (all()) == 1)
	is = { Wind = V.zero, Rain = 1, Still = true }
	run(0.1)
	check("the hush: every drop slows down", open.Rain.TimeScale > 0.5 and open.Rain.TimeScale < 0.7)
	run(0.2)
	check("and hangs", open.Rain.TimeScale == 0)
	local spots = {}
	for k = 1, 7 do spots[k] = V.new(C.X + k * 12, floor, C.Z) end
	is = { Wind = V.zero, Rain = 1, Spots = spots, SpotRadius = 10 }
	run(0.1)
	local n
	n, rate = all()
	check("seven spots, together no more than one rain; the open rain falls on and only finishes", n == 8 and near(rate, full, 1e-6) and open.Rain.TimeScale > 0.9 and open.Rain.Rate == 0)
	run(1.5)
	local seventh = fight.Conducted[spots[7]]
	check("then nothing falls outside them", (all()) == 7 and open.Part.Dead)
	check("a spot stands on its place, as wide as it was told, and falls straight", near(seventh.Part.CFrame.X, spots[7].X) and near(seventh.Part.CFrame.Y, floor + 22)
		and seventh.Part.Size.X == 20 and near(seventh.Rain.Acceleration.Z, 0, 1e-9))
	local struck = fight.Conducted[spots[1]]
	table.remove(spots, 1)
	run(0.1)
	check("one struck: no new drops there, the others stay the same", struck.Rain.Rate == 0 and fight.Conducted[spots[6]] == seventh and near(seventh.Rain.Rate, full / 6, 1e-6))
	reducedEffects = true
	fight:Sample()
	run(1.5)
	check("reduced effects leave the warning whole", near(select(2, all()), full, 1e-6))
	is = { Wind = V.zero, Rain = 1 }
	run(1.5)
	check("and thin the open rain", (all()) == 1 and near(select(2, all()), full * 0.35, 1e-6))
	reducedEffects = false
	is = nil
	run(0.1)
	check("nothing from the conductor: no new drops, those in the air finish their way", (all()) == 1 and near(select(2, all()), 0))
	run(1.5)
	check("then nothing falls", dry() and fight.Conducted == nil)
	is = { Wind = V.zero, Rain = 1 }
	run(0.1)
	player:SetAttribute("AsuraEncounter", nil)
	run(1.5)
	check("the fight over, nothing of it is left", dry() and fight.Conducted == nil)
	fight:Sample()
	check("and the world's own wind is back", near(fight.Wind.Speed, P.Speed * fight.Info.WindGain, 1e-6))
	player:SetAttribute("AsuraEncounter", "AzureWyrm")
	run(0.1)
	fight:Destroy()
	check("nor after Destroy", dry())
	player:SetAttribute("AsuraEncounter", nil)
	now = epoch + rainAt
	place(-3000, 140, -2000)
end
-- The living weather (Profiles.Living, off by default; its rules are in test_living_weather) through this controller.
do
	Profiles.Living.Enabled = true
	local before, stormAt = now, nil
	for slot = 1, 1000 do
		local t = slot * slotLength + slotLength * 0.7
		if Profiles.weatherAt({ Forest = 1 }, t).Light.Storm == 1 and Profiles.weatherAt({ AridBasin = 1 }, t).Light.Clear == 1 then stormAt = t; break end
	end
	now = epoch + stormAt
	local live = Weather.new(state)
	live:Sample()
	local drops = live.Fx and live.Fx:FindFirstChild("Rain")
	check("a storm in the Bellwood: full rain within the budget, wet ground, its own name", drops ~= nil and near(drops.Rate, Weather.Kinds.Rain.Rate, 1e-6)
		and drops.Rate * Weather.Kinds.Rain.Life <= Weather.Budget and live.Live.Wet == 1 and player:GetAttribute("AsuraWeather") == "Storm")
	check("the storm's wind reaches the one wind sample", near(live.Wind.Speed, P.Speed * Profiles.Weather.Storm.Wind, 1e-6))
	check("the ground underfoot is told as wet", player:GetAttribute("AsuraWetness") == 1)
	live:Update(0.01)
	local seen = stormCalls[#stormCalls]
	check("lightning is told of the full storm, and the rain is loud", type(seen) == "table" and seen.Region == "Forest" and seen.Storm == 1 and not seen.Roofed and live.Falling == 1)
	roofHit = true
	live:Sample()
	check("dry underfoot beneath a roof", player:GetAttribute("AsuraWetness") == nil)
	check("and the rain is heard at half", live.Falling == 0.5)
	roofHit = false
	player:SetAttribute("AsuraEncounter", "SovereignWu")
	live:Sample()
	check("and in a boss fight", player:GetAttribute("AsuraWetness") == nil)
	for _ = 1, 8 do live:Sample() end
	live:Update(0.01)
	check("no open-land lightning and no rain to hear in a fight", stormCalls[#stormCalls].Storm == 0 and live.Falling == 0)
	player:SetAttribute("AsuraEncounter", nil)
	for _ = 1, 20 do live:Sample() end
	local late = Weather.new(state)
	late:Sample()
	check("a late joiner stands in the same storm", late.Live.Wet == 1 and late.Info.Precip.Rain == live.Info.Precip.Rain and late.Wind.Speed == live.Wind.Speed)
	late:Destroy()
	for _ = 1, 20 do live:Sample() end
	-- Every drop's birth in the world, counted a frame at a time: a fight beginning and ending eases the rain, and never doubles it.
	local function born() local n = 0; for inst, tag in tagged do if tag == "AsuraWeatherFx" and not inst.Dead then for _, e in inst:GetChildren() do if e.ClassName == "ParticleEmitter" then n += e.Rate end end end end; return n end
	local function frames(seconds)
		local worst, loud, most, last, was = 0, 0, 0, born(), live.Falling
		for _ = 1, math.floor(seconds * 60 + 0.5) do
			now += 1 / 60
			live:Update(1 / 60)
			local rate = born()
			worst, loud, most = math.max(worst, math.abs(rate - last)), math.max(loud, math.abs((live.Falling or 9) - (was or 9))), math.max(most, rate)
			last, was = rate, live.Falling
		end
		return worst, loud, most, last
	end
	local fullRain = Weather.Kinds.Rain.Rate
	player:SetAttribute("AsuraEncounter", "SovereignWu")
	local worst, loud, _, left = frames(3)
	check(string.format("a fight begins: rain and its sound fade (steps of %.0f drops, %.2f loud) and end", worst, loud), worst <= fullRain * 0.2 and loud <= 0.2 and left == 0 and live.Falling == 0)
	player:SetAttribute("AsuraEncounter", nil)
	worst, loud, _, left = frames(3)
	check(string.format("it ends: they come back the same way (%.0f, %.2f)", worst, loud), worst <= fullRain * 0.2 and loud <= 0.2 and near(left, fullRain, 1e-6))
	player:SetAttribute("AsuraEncounter", "AzureWyrm")
	live:Conduct("AzureWyrm", function() return { Wind = roblox.Vector3.zero, Rain = 1 } end)
	local most
	worst, loud, most = frames(3)
	check(string.format("a conducted fight begins in the rain: never more than one rain (%.0f a second), as loud as before", most), most <= fullRain + 1e-6 and loud == 0)
	player:SetAttribute("AsuraEncounter", nil)
	_, _, most, left = frames(4)
	check("and ends in it: its last drops finish, then the world's rain is whole again", most <= fullRain + 1e-6 and near(left, fullRain, 1e-6) and live.Falling == 1 and live.Conducted == nil)
	live:Conduct(nil)
	-- Lightning pales the clouds smoothly: held at full, no frame may differ from the next (a reader, 24 Dec: every fifth of a second fell back dark).
	local function deckSteps()
		local step, last = 0, nil
		for _ = 1, 60 do
			now += 1 / 60
			live:Update(1 / 60)
			local r = live.Clouds.Color.R
			if last then step = math.max(step, math.abs(r - last)) end
			last = r
		end
		return step * 255, last * 255
	end
	stormFlash = 0
	local _, dark = deckSteps()
	stormFlash = 1
	live:Update(1 / 60)
	local step, pale = deckSteps()
	check(string.format("a strike holds the clouds pale without a flicker (step %.1f, %.0f to %.0f)", step, dark, pale), step < 1 and pale > dark + 20)
	stormFlash = 0
	local here = own.Root.Position
	place(-4300, 535, -5800) -- a visit to the keep
	deckSteps()
	place(here.X, here.Y, here.Z)
	for _ = 1, 60 do live:Sample() end
	stormFlash = 1
	live:Update(1 / 60)
	step, pale = deckSteps()
	check(string.format("also after a visit to the keep (step %.1f, %.0f)", step, pale), step < 1 and pale > dark + 20)
	stormFlash = 0
	place(-9500, 60, -1400) -- the Saltreach, by teleport
	live:Sample()
	check("a teleport into the dry does not cut the storm off in one step", live.Live.Wet > 0.9 and live.Live.Fall.Rain > 0.9)
	for _ = 1, 45 do live:Sample() end
	parts, emitters = counts(live)
	check("eight seconds later it is dry there", live.Live.Wet == 0 and parts == 0 and emitters == 0 and player:GetAttribute("AsuraWeather") == "Clear")
	live:Destroy()
	check("nothing of it is left", live.Live == nil)
	Profiles.Living.Enabled, now = false, before
	place(-3000, 140, -2000)
	player:SetAttribute("AsuraWetness", 0.7)
	live = Weather.new(state)
	live:Sample()
	live:Destroy()
	check("switched off, a wetness set by hand for a test stays", player:GetAttribute("AsuraWetness") == 0.7)
	player:SetAttribute("AsuraWetness", nil)
	-- The switch off, the whole way through: today's rain, today's fight, and nothing of the new weather anywhere.
	now, stormCalls = epoch + rainAt, {}
	local today = Weather.new(state)
	local function today_(seconds) for _ = 1, seconds * 60 do now += 1 / 60; today:Update(1 / 60) end end
	today_(1)
	local fell = today.Emitters.Rain and today.Emitters.Rain.Rate
	check("off: the rain falls at today's rate", fell ~= nil and near(fell, Weather.Kinds.Rain.Rate * today.Info.Precip.Rain, 1e-6))
	check("off: no lightning, no wet ground, no rain sound of its own, nothing eased", today.StormSky == nil and #stormCalls == 0 and today.Live == nil
		and today.Falling == nil and player:GetAttribute("AsuraWetness") == nil)
	player:SetAttribute("AsuraEncounter", "AzureWyrm")
	today_(0.25)
	parts, emitters = counts(today)
	check("off: a boss fight is dry at once, as today, and nobody conducts", parts == 0 and emitters == 0 and today.Conducted == nil and today.Falling == nil)
	player:SetAttribute("AsuraEncounter", nil)
	today_(0.25)
	check("off: and the rain is back at once after it", today.Emitters.Rain ~= nil and near(today.Emitters.Rain.Rate, fell, 1e-6))
	today:Destroy()
	now = before
end
-- Join/leave: a second client on the same epoch composes the identical sky; leaving destroys everything.
local second = Weather.new(state)
weather:Sample()
second:Sample()
check("late joiner on the same epoch sees the same weather and clock", weather.Info.Hour == second.Info.Hour and weather.Wind.Speed == second.Wind.Speed
	and weather.Composed.CB_Atmosphere.Density == second.Composed.CB_Atmosphere.Density and weather.Info.Precip.Rain == second.Info.Precip.Rain)
weather:Destroy()
second:Destroy()
parts, emitters = counts(weather)
check("start/stop: Destroy reaches zero FX parts and emitters", parts == 0 and emitters == 0 and player:GetAttribute("AsuraWeather") == nil)
workspaceFake:SetAttribute("AsuraWorldEpoch", nil)
local early = Weather.new(state)
early:Sample()
parts, emitters = counts(early)
check("before the server clock replicates there is no weather", parts == 0 and emitters == 0 and not early.Active)
early:Destroy()
workspaceFake:SetAttribute("AsuraWorldEpoch", epoch)
-- Update cadence: samples at 5 Hz only.
local paced = Weather.new(state)
paced:Update(0.1)
check("first Update samples at once", paced.Active)
place(0, 600, 900)
paced:Update(0.1)
check("Update waits for the 0.2 s cadence", paced.Active)
paced:Update(0.11)
check("Update samples again on the cadence", not paced.Active)
paced:Destroy()
check("no FX leak after the whole run", select(1, counts(paced)) == 0)

-- 7. Server world clock, lobby baseline, no GlobalWind write ----------------------------------------------
local serverWrites = {}
local function guarded(name, base)
	local data = base
	return setmetatable({}, { __index = function(_, k) if k == "_data" then return data end return data[k] end,
		__newindex = function(_, k, v) if k == "GlobalWind" then table.insert(serverWrites, v) end data[k] = v end })
end
local lightingData = newInstance("Lighting")
lightingData.LightingStyle, lightingData.PrioritizeLightingQuality = roblox.Enum.LightingStyle.Realistic, Config.Lighting.PrioritizeLightingQuality
local terrain = newInstance("Terrain")
local serverNow = 10000
local wsData = newInstance("Workspace")
wsData.GetServerTimeNow = function() return serverNow end
wsData.Terrain, wsData.StreamingEnabled, wsData.FallenPartsDestroyHeight = terrain, Config.Workspace.StreamingEnabled, Config.Workspace.FallenPartsDestroyHeight
wsData.GlobalWind = roblox.Vector3.new(lobbyWind[1], lobbyWind[2], lobbyWind[3])
local serverWorkspace = setmetatable({}, { __index = function(_, k) return wsData[k] end,
	__newindex = function(_, k, v) if k == "GlobalWind" then table.insert(serverWrites, v) end wsData[k] = v end })
local serverEnv = { game = { GetService = function(_, name)
	if name == "Lighting" then return lightingData elseif name == "Workspace" then return serverWorkspace end
	local asuras = { WaitForChild = function(_, n) return n end, Shared = { EnvironmentProfiles = "EnvironmentProfiles" } }
	return { WaitForChild = function() return asuras end, AsurasPath = asuras }
end }, require = function(name) return modules[name] end, warn = function() end }
local ServerEnvironment = load("src/server/Services/EnvironmentService.luau", serverEnv)
local okApply, applyError = pcall(ServerEnvironment.Apply)
check("server Apply runs under fakes (" .. tostring(applyError) .. ")", okApply)
check("server Apply never writes GlobalWind (FoliageWind is the sole writer)", #serverWrites == 0)
check("server publishes the world epoch", wsData:GetAttribute("AsuraWorldEpoch") == serverNow)
serverNow += 90
local t, hour = ServerEnvironment.Clock()
check("server clock matches the client arithmetic", t == 90 and near(hour, Profiles.hourAt(90)))
check("lobby baseline lighting unchanged: static ClockTime and the shrine profile", lightingData.ClockTime == Profiles.Sanctuary.Lighting.ClockTime
	and lightingData:FindFirstChild("CB_Bloom").Intensity == Profiles.Sanctuary.CB_Bloom.Intensity)
ServerEnvironment.Stop()
check("server Stop clears the epoch", wsData:GetAttribute("AsuraWorldEpoch") == nil and select(1, ServerEnvironment.Clock()) == nil)

-- 8. Wiring (lane 3b): controllers take the one wind; arena lights follow the relocated floor; lobby values unchanged ----
local World = require("../src/shared/WorldDefinitions") :: any
local lake = require("../src/shared/Overworld").shenLake()
local Plan = load("src/shared/ArenaLightPlan.luau")
local lightsByKind = { AsuraArenaLight = {}, AsuraArenaFill = {} }
local firePits = 0
local fakeTagged = { AddTag = function(_, light, tag) table.insert(lightsByKind[tag], light) end }
local arenaModules = { WorldDefinitions = World, Overworld = { shenLake = function() return lake end },
	ArenaLightPlan = Plan, EnvironmentProfiles = Profiles, PbrAssets = { place = function() firePits += 1 end },
	LakeLook = { Attribute = "AsuraLakeLook", on = function() return false end } }
local arenaEnv = {
	game = { GetService = function(_, name)
		if name == "CollectionService" then return fakeTagged end
		return { AsurasPath = { Shared = {
			WorldDefinitions = "WorldDefinitions", Overworld = "Overworld", ArenaLightPlan = "ArenaLightPlan", EnvironmentProfiles = "EnvironmentProfiles", LakeLook = "LakeLook" } } }
	end },
	script = { Parent = { PbrAssets = "PbrAssets" } },
	workspace = newInstance("Workspace"),
	require = function(name) return arenaModules[name] end,
	Instance = { new = newInstance },
}
arenaEnv.workspace.GetAttributeChangedSignal = function() return { Connect = function() end } end
local ArenaLighting = load("src/server/Services/ArenaLighting.luau", arenaEnv)
local ok, built = pcall(ArenaLighting.Build)
check("ArenaLighting.Build runs under fakes (" .. tostring(built) .. ")", ok)
local shen = World.Bosses.GrandmasterShen
local legacy = { Center = { X = 0, Y = 20, Z = -1960 }, Size = { X = 120, Y = 60, Z = 130 } }
check("a legacy Y 20 arena gets no lift", ArenaLighting.lift(legacy).Y == 0)
check("the lake has no braziers or firepits", firePits == 0 and #lightsByKind.AsuraArenaLight == 0)
-- Only the lake's lanterns: a court (expansion M4-01, the Twin Sentinels) lights its own floor.
local fills = {}
for _, light in lightsByKind.AsuraArenaFill do
	local p = light.Parent.Position
	if math.abs(p.X - shen.Arena.Center.X) <= shen.Arena.Size.X / 2 and math.abs(p.Z - shen.Arena.Center.Z) <= shen.Arena.Size.Z / 2 then table.insert(fills, light) end
end
local expectedFills = Plan.fills(shen.Arena)
check("stillwater arena gets a full grid of fill lights", #fills == #expectedFills and #fills > 0)
for i, light in fills do
	local p, base = light.Parent.Position, expectedFills[i]
	check("lake fill sits above the walkable surface", near(p.X, base.X) and near(p.Z, base.Z)
		and near(p.Y, lake.StillTop + Plan.Fill.Height) and not light.Shadows)
end
-- Fill floor: every arena look keeps fighters readable (combat floor) and its glare stays capped.
local F = Profiles.Floor
for _, key in { "Combat:AshColosseum", "Unbound:AshColosseum", "Combat:Forest", "Unbound:Forest" } do
	local l = Profiles.get(key).Lighting
	check(key .. " keeps the combat fill floor", L(l.Ambient) >= F.Ambient - 1 and L(l.OutdoorAmbient) >= F.Outdoor - 1)
	check(key .. " glare capped", Profiles.get(key).CB_Bloom.Intensity <= Profiles.Glare.Bloom and Profiles.get(key).CB_SunRays.Intensity <= Profiles.Glare.Rays)
end
check("arena lanterns fill with the neutral light budget", Plan.Fill.Brightness <= 1 and Plan.Fill.Range <= 60)
-- Lobby unchanged: the lobby / domain path (no weather wind) keeps its baked wind and fixed ambience.
local foliage, sound, envSource = fs.readFile("src/client/Controllers/FoliageWind.luau"), fs.readFile("src/client/Controllers/SoundscapeController.luau"), fs.readFile("src/client/Controllers/EnvironmentController.luau")
check("FoliageWind falls back to the baked lobby wind", string.find(foliage, "else self.BaseWind", 1, true) ~= nil and string.find(foliage, "self.Weather.Wind", 1, true) ~= nil)
check("Soundscape keeps the lobby 0.12 and 0.155 elsewhere without weather wind", string.find(sound, "elseif region == \"Sanctuary\" then 0.12 else 0.155", 1, true) ~= nil
	and string.find(sound, "Wind.ambience(w)", 1, true) ~= nil)
-- music-ambience-levels.md 4.3: the periodic cues the voice duck used to miss now play on Ambience, and a boss score fades out.
check("ridge cues, the ice crack and the monastery bell play on the Ambience bus, so speech ducks them",
	string.find(sound, 'Audio%.at%("FrostmereIceCrack", nearIce, [%d%.]+%)%s+Audio%.group%(sound, "Ambience"%)') ~= nil
	and string.find(sound, 'Audio%.at%(cue%.Key, cue%.Position, cue%.Gain%)%s+if sound then%s+Audio%.group%(sound, "Ambience"%)') ~= nil
	and string.find(sound, 'Audio.group(Audio.at("Bell"', 1, true) ~= nil)
check("a boss score lowers the ambience while it plays and fades out over 0.7 s when the fight ends",
	has("src/client/Controllers/BossMusic.luau", "Audio.bossScore(true)") and has("src/client/Controllers/BossMusic.luau", "Audio.bossScore(false)")
	and has("src/client/Controllers/BossMusic.luau", "TweenInfo.new(0.7), { Volume = 0 }") and not has("src/client/Controllers/BossMusic.luau", "score.Track:Stop()"))
check("EnvironmentController keeps the keyed arena/boss path after the weather branch", string.find(envSource, "Profiles.get(key)", 1, true) ~= nil
	and string.find(envSource, "self.Weather:Profile(if boss ~= \"\" and alive then", 1, true) ~= nil)
local newLook, lakeLit = false, false
local lakeLook = { on = function() return newLook end, Faces = setmetatable({}, { __index = function(_, face) return "view:" .. face end }),
	key = function(fighting, phase) return if not fighting then "Lake:Walk" elseif phase >= 2 then "Lake:Unbound#1" else "Lake:Fight#1" end }
local lakeLight = { step = function(key) lakeLit = key ~= nil end, clear = function() lakeLit = false end, edge = function() end, room = function(_, _, values) return values end }
do
	local lighting, sky = newInstance("Lighting"), newInstance("Sky")
	lighting.GlobalShadows, sky.SkyboxBk, sky.Parent = true, "OriginalSky", lighting
	lighting.ClockTime = 12
	local player = newInstance("Player")
	local asura = { Shared = { EnvironmentProfiles = "profiles", PresentationAssets = "assets",
		WorldDefinitions = "world", LandmarkLayout = "layout", LakeLook = "look" } }
	local services = { Lighting = lighting, Players = { LocalPlayer = player }, CollectionService = CollectionService,
		ReplicatedStorage = { WaitForChild = function() return asura end },
		TweenService = { Create = function() return { Play = function() end, Cancel = function() end } end } }
	local modulesForEnvironment = { profiles = Profiles, assets = {}, world = World, layout = modules.LandmarkLayout,
		ash = { new = function() return { Update = function() end, Destroy = function() end } end }, look = lakeLook, light = lakeLight }
	local Environment = load("src/client/Controllers/EnvironmentController.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { ArenaAsh = "ash", LakeLight = "light" } }, require = function(name) return modulesForEnvironment[name] end,
		TweenInfo = { new = function() return {} end },
	})
	local actor = { Root = { Position = roblox.Vector3.new(shen.Spawn.X, shen.Spawn.Y, shen.Spawn.Z) } }
	local state = { Own = function() return actor end, OnCue = function() return function() end end, Entities = {} }
	local weather = { Cavern = 1, Profile = function(_, boss) return if boss then nil else Profiles.Forest end }
	local env = Environment.new(state, weather)
	env.HollowFetch = true
	env:Update(0.2)
	local caveSky = sky.SkyboxBk
	check("entering the Hollow applies its cave override", caveSky ~= "OriginalSky" and not lighting.GlobalShadows)
	player:SetAttribute("AsuraEncounter", shen.Id)
	env:Update(0.2)
	check("Shen combat keeps the Hollow sky and shadow settings", env.Key == "Combat:Forest" and sky.SkyboxBk == caveSky and not lighting.GlobalShadows)
	newLook = true
	env:Update(0.2)
	check("the lake's new look takes the light, the six views and the shadows, while the game runs", env.Key == "Lake:Fight#1"
		and sky.SkyboxBk == "view:Bk" and lighting.GlobalShadows and lakeLit)
	newLook = false
	env:Update(0.2)
	check("and gives them back", env.Key == "Combat:Forest" and sky.SkyboxBk == caveSky and not lighting.GlobalShadows and not lakeLit)
	newLook = true
	env:Update(0.2)
	weather.Cavern = 0
	env:Update(0.2)
	check("leaving the Hollow restores its sky and shadows even on the same combat profile", env.Key == "Combat:Forest" and sky.SkyboxBk == "OriginalSky" and lighting.GlobalShadows and not lakeLit)
	newLook = false
	env:Destroy()
end
-- Review 2b: a jump of the composed clock (a night fight lighting its arena at 14:24) walks round the dial over a ramp
-- instead of carrying the sun across the sky in one frame; ordinary drift still writes in whole steps at once.
do
	local lighting = newInstance("Lighting")
	lighting.ClockTime = 2
	local services = { Lighting = lighting, Players = { LocalPlayer = newInstance("Player") }, CollectionService = CollectionService,
		ReplicatedStorage = { WaitForChild = function() return { Shared = { EnvironmentProfiles = "profiles", PresentationAssets = "assets",
			WorldDefinitions = "world", LandmarkLayout = "layout", LakeLook = "look" } } end },
		TweenService = { Create = function() return { Play = function() end, Cancel = function() end } end } }
	local modulesForEnvironment = { profiles = Profiles, assets = {}, world = World, layout = modules.LandmarkLayout,
		ash = { new = function() return { Update = function() end, Destroy = function() end } end }, look = lakeLook, light = lakeLight }
	local Environment = load("src/client/Controllers/EnvironmentController.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { ArenaAsh = "ash", LakeLight = "light" } }, require = function(name) return modulesForEnvironment[name] end,
		TweenInfo = { new = function() return {} end },
	})
	local actor = { Root = { Position = roblox.Vector3.new(shen.Spawn.X, shen.Spawn.Y, shen.Spawn.Z) } }
	local target = 2
	local weather = { Cavern = 0, Profile = function() return { Lighting = { ClockTime = target } } end }
	local env = Environment.new({ Own = function() return actor end, OnCue = function() return function() end end, Entities = {} }, weather)
	env.HollowFetch = true
	env:Update(0.2)
	target = 14.4
	env:Update(0.2)
	check("a twelve-hour clock jump does not move the sun in one frame", lighting.ClockTime == 2)
	env:Update(0.2)
	local function arc(a, b) return math.abs((b - a + 12) % 24 - 12) end -- hours apart, the short way round the dial
	check(string.format("the sun walks toward the new hour over the ramp, the short way (at %.3f h)", lighting.ClockTime),
		arc(lighting.ClockTime, 2) > 1 and arc(lighting.ClockTime, 14.4) < arc(2, 14.4) and arc(lighting.ClockTime, 14.4) > 6)
	for _ = 1, 5 do env:Update(0.2) end
	check("and arrives once the ramp is done", math.abs(lighting.ClockTime - 14.4) < 1e-9)
	target = 14.41
	env:Update(0.2)
	check("ordinary drift still writes in one whole step", math.abs(lighting.ClockTime - 1729 / 120) < 1e-9)
	lighting.ClockTime, target = 23.5, 0.5
	env:Update(0.2)
	env:Update(0.4)
	check("a jump across midnight walks the short way round", lighting.ClockTime > 23.5 or lighting.ClockTime < 0.5)
	env:Destroy()
end
local lobbyKey = Profiles.resolve("Sanctuary", false, 1, nil)
check("lobby profile untouched", lobbyKey == "Sanctuary" and Profiles.get(lobbyKey).Lighting.ClockTime == 17.4 and Config.Workspace.GlobalWind[1] == lobbyWind[1])

-- 9. Precipitation readability and dawn/dusk look (Studio 10e defects) --------------------------------------
local Kinds, Budget = Weather.Kinds, Weather.Budget
check("rain is a streak at player height: >= 1 stud long, scaled with fall speed, light blue-grey, see-through",
	Kinds.Rain.Size >= 1 and near(Kinds.Rain.Size, Kinds.Rain.Fall * 0.02, 1e-6) and Kinds.Rain.Squash < 0 and Kinds.Rain.Alpha >= 0.2 and Kinds.Rain.Alpha <= 0.6
	and Kinds.Rain.Color[3] > Kinds.Rain.Color[1] and Kinds.Rain.Color[1] >= 150)
check("snow uses a soft sprite at low brightness", Kinds.Snow.Size >= 0.08 and Kinds.Snow.Size <= 0.3
	and Kinds.Snow.Texture == "rbxasset://textures/particles/smoke_main.dds" and Kinds.Snow.Alpha >= 0.3 and Kinds.Snow.Glow <= 0.2)
check("dust puffs stay broad and translucent", Kinds.Dust.Alpha <= 0.6 and Kinds.Dust.Size >= 2.6)
check("dust uses a soft smoke sprite, not the default star (Studio: glitter)", Kinds.Dust.Texture == "rbxasset://textures/particles/smoke_main.dds"
	and string.find(weatherSource, "emitter.Texture = spec.Texture", 1, true) ~= nil)
for kind, spec in Kinds do
	local full = spec.Rate * spec.Life
	local comfortLive = full * 0.35
	check(kind .. " live particles " .. full .. " (comfort " .. string.format("%.0f", comfortLive) .. ") inside budget " .. Budget .. " and never below 100",
		full <= Budget and comfortLive >= 100 and comfortLive <= 0.4 * full)
end
local function lighting(hour, region, comfort) return (Profiles.compose({ Weights = { [region or "Forest"] = 1 }, Time = hourT(hour), Mix = { Clear = 1 }, Comfort = comfort })) end
for _, region in regions do
	local day = lighting(12, region)
	for _, hour in { 6.3, 19.5 } do
		local p = lighting(hour, region)
		check(string.format("%s at %.1f: brightness %.2f <= 0.8 x noon %.2f", region, hour, p.Lighting.Brightness, day.Lighting.Brightness), p.Lighting.Brightness <= 0.8 * day.Lighting.Brightness)
		-- Dawn (sun up) keeps the dimmed fill; 19.5 is after sunset, where the fill is the moonlight (win-80) and only the sun is cut.
		local moonlit = hour > 18
		check(string.format("%s at %.1f: ambient %.0f/outdoor %.0f <= 0.85 x noon %.0f/%.0f (or the moonlight after sunset)", region, hour, L(p.Lighting.Ambient), L(p.Lighting.OutdoorAmbient),
			L(day.Lighting.Ambient), L(day.Lighting.OutdoorAmbient)), if moonlit then L(p.Lighting.OutdoorAmbient) <= L(Profiles.Moon.Outdoor) + 1
			else L(p.Lighting.Ambient) <= 0.85 * L(day.Lighting.Ambient) and L(p.Lighting.OutdoorAmbient) <= 0.85 * L(day.Lighting.OutdoorAmbient))
		check(region .. " at " .. hour .. ": exploration fill floor and glare cap hold", L(p.Lighting.Ambient) >= Night.Ambient - 0.5 and L(p.Lighting.OutdoorAmbient) >= Night.Outdoor - 0.5
			and p.Lighting.Brightness <= G.Brightness and p.CB_SunRays.Intensity <= G.Rays and p.CB_Bloom.Intensity <= G.Bloom)
	end
	local dawn = lighting(6.3, region)
	check(region .. " dawn fog is warm, thicker and hazier than noon", dawn.CB_Atmosphere.Color.R / dawn.CB_Atmosphere.Color.B > day.CB_Atmosphere.Color.R / day.CB_Atmosphere.Color.B
		and dawn.CB_Atmosphere.Density >= day.CB_Atmosphere.Density + 0.05 and dawn.CB_Atmosphere.Haze >= day.CB_Atmosphere.Haze + 0.5
		and dawn.Lighting.ShadowSoftness < day.Lighting.ShadowSoftness)
	-- Interpolated through the cycle: no step between neighbouring 0.25 h samples jumps more than a quarter of the day's swing.
	local worstStep, swing, prev = 0, 0, nil
	for hour = 0, 24, 0.25 do
		local b = lighting(hour % 24, region).Lighting.Brightness
		if prev then worstStep = math.max(worstStep, math.abs(b - prev)) end
		prev = b
		swing = math.max(swing, math.abs(b - day.Lighting.Brightness))
	end
	check(region .. " brightness changes smoothly through the cycle (" .. string.format("%.3f of %.3f", worstStep, swing) .. ")", worstStep <= 0.3 * swing)
end
-- 9b. Golden hour into the sun (NEXT-VISUAL-PASS 2B): looking west at 17.5 h the understory went muddy. A warm back-rim fill,
-- a little more outdoor fill and a wider sun-ray ramp while the sun is low and up; all of it gone at night and at noon.
for _, region in regions do
	local noon, gold, night = lighting(12, region), lighting(17.5, region), lighting(0, region)
	local function warmth(c) return c.R / math.max(c.B, 1e-3) end
	check(region .. string.format(" golden hour: outdoor fill warmer than noon (R/B %.2f vs %.2f)", warmth(gold.Lighting.OutdoorAmbient), warmth(noon.Lighting.OutdoorAmbient)),
		warmth(gold.Lighting.OutdoorAmbient) >= warmth(noon.Lighting.OutdoorAmbient) + 0.15)
	check(region .. string.format(" golden hour: outdoor fill %.0f >= 0.82 x noon %.0f (understory readable)", L(gold.Lighting.OutdoorAmbient), L(noon.Lighting.OutdoorAmbient)),
		L(gold.Lighting.OutdoorAmbient) >= 0.82 * L(noon.Lighting.OutdoorAmbient))
	check(region .. string.format(" golden hour: sun rays %.3f in 0.08..cap, spread %.2f ~0.6", gold.CB_SunRays.Intensity, gold.CB_SunRays.Spread),
		gold.CB_SunRays.Intensity >= 0.08 and gold.CB_SunRays.Intensity <= G.Rays and gold.CB_SunRays.Spread >= 0.5 and gold.CB_SunRays.Spread <= 0.65)
	check(region .. " golden hour: rays fade to 0 at night", night.CB_SunRays.Intensity == 0)
	check(region .. " golden hour: noon spread unchanged by the ramp", near(noon.CB_SunRays.Spread, (Profiles :: any)[region].CB_SunRays.Spread, 1e-6))
	local rain = Profiles.compose({ Weights = { [region] = 1 }, Time = hourT(17.5), Mix = { Rain = 1 } })
	check(region .. " golden hour: rain still kills the rays", rain.CB_SunRays.Intensity == 0)
end
-- Lobby untouched by the horizon look: the shrine profile table is not part of compose and keeps its values.
check("lobby profile identical after the dawn change", Profiles.Sanctuary.Lighting.Brightness == 2.2 and Profiles.Sanctuary.Lighting.ShadowSoftness == 0.24
	and Profiles.Sanctuary.Lighting.ClockTime == 17.4 and Profiles.Sanctuary.CB_Atmosphere.Density == 0.38)

-- 10. Far-view haze (C3 fault F): clear overworld air stays thin enough for ridges and the summit temple to read ---------
-- Roblox Atmosphere gives no closed form, so contrast uses a calibrated Beer-Lambert estimate: extinction per stud
-- sigma = Density * (1 + Haze / 2) / S. S = 379 is fitted to the Studio finding that the old Bellwood air (0.34 / 1.9) left
-- 35% contrast at 600 studs ("swallows everything past ~600"). Contrast of a dark silhouette against the sky = exp(-sigma * d).
-- Threshold: a temple with ~0.8 unfogged contrast against the sky needs >= 0.3 of it left (0.24 after fog, well above the
-- ~2% detection limit) to read as a silhouette instead of a smudge; 6,000 studs is the glade-to-temple scale, so the
-- longest altar sight line below (about 8,400) is held to a weaker 0.2.
local function farContrast(a, d) return math.exp(-d * a.Density * (1 + a.Haze / 2) / 379) end
local CLEAR_DENSITY, CLEAR_HAZE, MIN_FAR, MIN_FARTHEST, MIN_NEAR = 0.06, 0.6, 0.3, 0.2, 0.8
local temple = Overworld.Landmarks.SummitTemple.Position
local glade = Overworld.Altars.Altar_MonasteryGate.Placement
local longest = math.sqrt((temple.X - glade.X) ^ 2 + (temple.Z - glade.Z) ^ 2)
check("test setup: glade to summit temple sits between 5,000 and 9,000 studs (" .. string.format("%.0f", longest) .. ")", longest > 5000 and longest < 9000)
local oldDay = { Forest = { 0.34, 1.9 } }
check("calibration: the old Bellwood air left 35% at 600 studs and nothing at the temple", near(farContrast({ Density = oldDay.Forest[1], Haze = oldDay.Forest[2] }, 600), 0.35, 0.01)
	and farContrast({ Density = 0.34, Haze = 1.9 }, 6000) < 0.001)
for _, hour in { 12, Profiles.Clock.StartHour } do
	for _, region in regions do
		local a = lighting(hour, region).CB_Atmosphere
		local tag = string.format("%s clear at %.1f h", region, hour)
		check(tag .. string.format(": Atmosphere.Density %.3f <= %.2f and Haze %.2f <= %.1f", a.Density, CLEAR_DENSITY, a.Haze, CLEAR_HAZE),
			a.Density <= CLEAR_DENSITY + 1e-9 and a.Haze <= CLEAR_HAZE + 1e-9)
		check(tag .. string.format(": contrast at 6,000 studs %.2f >= %.1f, at the longest sight line %.2f >= %.1f", farContrast(a, 6000), MIN_FAR, farContrast(a, longest), MIN_FARTHEST),
			farContrast(a, 6000) >= MIN_FAR and farContrast(a, longest) >= MIN_FARTHEST)
		check(tag .. string.format(": near-field depth cue stays (contrast at 600 studs %.2f in 0.8..0.95)", farContrast(a, 600)),
			farContrast(a, 600) <= 0.95 and farContrast(a, 600) >= MIN_NEAR)
		check(tag .. ": Offset raised for silhouettes, glare under the cap", a.Offset >= 0.3 and a.Glare <= G.Atmosphere)
	end
end
-- Neutral blue-grey aerial perspective: blue >= green >= red, a small blue lead, never a saturated teal (green ~ blue, red low).
for _, region in regions do
	local a = lighting(12, region).CB_Atmosphere
	for name, c in { Color = a.Color, Decay = a.Decay } do
		local r, g, b = c.R * 255, c.G * 255, c.B * 255
		check(string.format("%s %s (%.0f,%.0f,%.0f) is blue-grey, not teal", region, name, r, g, b), b >= g and g >= r - 1 and b - g >= 3 and b - r <= 40)
	end
end
-- Fog: the composed look carries no fog fields (Atmosphere owns distance), and no client controller writes Lighting fog.
local fogWriters = {}
local function scanFog(dir)
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then scanFog(path)
		elseif string.sub(name, -5) == ".luau" and string.find(fs.readFile(path), "Lighting.Fog", 1, true) then table.insert(fogWriters, path) end
	end
end
scanFog("src/client")
for _, region in regions do
	local p = lighting(12, region)
	check(region .. " composed profile has no Lighting fog fields", p.Lighting.FogEnd == nil and p.Lighting.FogStart == nil and p.Lighting.FogColor == nil)
end
check("no client controller writes Lighting.Fog (the Atmosphere replaces fog in the overworld)", #fogWriters == 0)
-- Weather may still thicken the air, in extinction and in lost contrast at 6,000 studs.
for _, region in regions do
	local base = Profiles.compose({ Weights = { [region] = 1 }, Time = noon, Mix = { Clear = 1 } }).CB_Atmosphere
	for _, state in { "Overcast", "Rain", "Snow", "Dust" } do
		local a = Profiles.compose({ Weights = { [region] = 1 }, Time = noon, Mix = { [state] = 1 } }).CB_Atmosphere
		check(region .. " " .. state .. " is thicker than Clear (density " .. string.format("%.3f > %.3f", a.Density, base.Density) .. ")",
			a.Density > base.Density and a.Haze > base.Haze and farContrast(a, 6000) < farContrast(base, 6000))
	end
end
-- Lobby: the shrine profile and its combat twin keep every atmosphere value.
local sa = Profiles.Sanctuary.CB_Atmosphere
check("lobby atmosphere values unchanged", sa.Density == 0.38 and sa.Haze == 2.2 and sa.Offset == 0.2 and sa.Glare == 0.35
	and sa.Color == roblox.Color3.fromRGB(250, 215, 185) and sa.Decay == roblox.Color3.fromRGB(120, 130, 165))
-- Fights keep their own combat atmosphere (the overworld haze change does not reach them).
check("combat atmospheres untouched by the overworld haze change", Profiles.get("Combat:Forest").CB_Atmosphere.Density == 0.28 and Profiles.get("Combat:MountainAscent").CB_Atmosphere.Haze == 1.6)

-- 11. Vesperhold atmosphere is gated by Overworld.vesperholdWeight only ------------------------------------------
local function same(x, y)
	if type(x) ~= "table" or type(y) ~= "table" then return x == y end
	for k, v in x do if not same(v, y[k]) then return false end end
	for k in y do if x[k] == nil then return false end end
	return true
end
local base = Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Clear = 1 } })
check("Vesperhold weight 0 (or absent) composes the exact regional profile", same(base, Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Clear = 1 }, Vesperhold = 0 })))
local storm = Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Clear = 1 }, Vesperhold = 1 })
check("full Vesperhold weight: darker, hazier, desaturated, red-cast", storm.Lighting.Brightness < base.Lighting.Brightness and storm.CB_Atmosphere.Haze > base.CB_Atmosphere.Haze
	and storm.CB_ColorCorrection.Saturation < base.CB_ColorCorrection.Saturation and (storm.CB_ColorCorrection.TintColor.R - storm.CB_ColorCorrection.TintColor.B) > (base.CB_ColorCorrection.TintColor.R - base.CB_ColorCorrection.TintColor.B))
local half = Profiles.compose({ Weights = { Snowfields = 1 }, Time = noon, Mix = { Clear = 1 }, Vesperhold = 0.5 })
check("the grade blends in with the weight", half.CB_Atmosphere.Haze > base.CB_Atmosphere.Haze and half.CB_Atmosphere.Haze < storm.CB_Atmosphere.Haze)
check("the lobby never composes, even with a Vesperhold weight", Profiles.compose({ Time = noon, Vesperhold = 1 }) == nil)
check("other regions ignore a zero weight and the Sanctuary profile is untouched", same(Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Clear = 1 }, Vesperhold = 0 }), clear))
check("Vesperhold grade code is inside the ridge branch", string.find(fs.readFile("src/shared/EnvironmentProfiles.luau"), "if ridge > 0 then", 1, true) ~= nil)
table.clear(atmosCalls)
local gate = Overworld.Vesperhold
local ridgeWeather = Weather.new(state)
place(gate.X - 100, Overworld.heightAt(gate.X - 100, gate.Z) + 6, gate.Z)
check("test setup: the gate approach is Snowfields with full ridge weight", Overworld.regionAt(gate.X - 100, Overworld.heightAt(gate.X - 100, gate.Z) + 6, gate.Z) == "Snowfields" and Overworld.vesperholdWeight(gate.X - 100, gate.Z) == 1)
ridgeWeather:Sample()
ridgeWeather:Update(0.016)
check("on the ridge the atmosphere is created and fed the weight", atmosCalls[1] == 1 and ridgeWeather.Atmos ~= nil)
place(-3000, 140, -2000)
ridgeWeather:Sample()
ridgeWeather:Update(0.016)
check("leaving the ridge feeds the atmosphere weight 0 (it clears itself) and the deck drops to the regional sky", atmosCalls[#atmosCalls] == 0 and ridgeWeather.Clouds ~= nil and ridgeWeather.Clouds.Cover < 0.86 and ridgeWeather.Ridge == 0)
local calls = #atmosCalls
local lobbyWeather = Weather.new(state)
own = nil
lobbyWeather:Sample()
lobbyWeather:Update(0.016)
check("lobby (no own root / no region): the atmosphere is never created", #atmosCalls == calls and lobbyWeather.Atmos == nil)
ridgeWeather:Destroy()
do
	local mix = { Snow = 1 }
	local snowProfiles = table.clone(Profiles)
	snowProfiles.weatherBlend = function() return mix end
	modules.EnvironmentProfiles = snowProfiles
	local controlledWeather = load("src/client/Controllers/WeatherController.luau", controllerEnv)
	modules.EnvironmentProfiles = Profiles
	local drift = controlledWeather.new(state)
	local flat = Overworld.Regions.Snowfields.Bounds.Center
	place(flat.X, flat.Y, flat.Z)
	drift:Sample()
	local emitter = drift.Emitters.Snow
	local anchor = emitter.Parent
	local height = anchor.CFrame.Position.Y - own.Root.Position.Y
	local halfHeight = anchor.Size.Y / 2
	local parts, emitters = counts(drift)
	check("snow fills one low box around the player", parts == 1 and emitters == 1 and height >= 0 and height <= 14
		and height + halfHeight <= 12 and height - halfHeight >= -3
		and emitter.Shape.Name == "Box" and emitter.ShapeStyle.Name == "Volume")
	local size = emitter.Size.Keypoints
	check("snow tapers from fine specks with a 0.3 stud cap", size[1] >= 0.08 and size[1] <= 0.3 and size[2] > 0 and size[2] < size[1])
	local transparency = emitter.Transparency
	check("snow fades over its lifetime with low emission", emitter.Texture == Kinds.Snow.Texture and emitter.LightEmission <= 0.2
		and transparency.Keypoints[1] >= 0.3 and transparency.Keypoints[2] == 1 and emitter.Lifetime.Min >= 2)
	local sx, sy, sz = Wind.drift(drift.Wind, Kinds.Snow.Fall * 0.2, Kinds.Snow.Share)
	local acceleration = emitter.Acceleration
	check("snow drifts sideways with the shared wind and varies its launch speed", near(acceleration.X, sx) and near(acceleration.Y, sy)
		and near(acceleration.Z, sz) and math.sqrt(sx ^ 2 + sz ^ 2) > math.abs(sy) and emitter.Drag > 0
		and emitter.Speed.Max > emitter.Speed.Min)
	local frame = 1 / 60
	local function step(count) for _ = 1, count do drift:Update(frame) end end
	check("snow starts at zero rate", emitter.Rate == 0)
	step(1)
	check("snow rate moves a small step in the first frame", emitter.Rate > 0 and emitter.Rate < Kinds.Snow.Rate * 0.03)
	step(119)
	check("snow rate is still easing at two seconds", emitter.Rate > Kinds.Snow.Rate * 0.65 and emitter.Rate < Kinds.Snow.Rate * 0.93)
	place(gate.X - 100, Overworld.heightAt(gate.X - 100, gate.Z) + 6, gate.Z)
	drift:Sample()
	check("ridge sampling keeps the current snow size", drift.Ridge == 1 and emitter.Size.Keypoints[1] == size[1])
	step(1)
	check("ridge size moves a small step in the first frame", emitter.Size.Keypoints[1] < size[1] and emitter.Size.Keypoints[1] > size[1] - 0.004)
	step(119)
	local ridgeSize = size[1] * (1 - 0.62)
	check("ridge snow size is still easing at two seconds", emitter.Size.Keypoints[1] > ridgeSize + 0.005
		and emitter.Size.Keypoints[1] < ridgeSize + 0.06 and emitter.Transparency == transparency)
	step(220)
	check("ridge snow reaches the smaller taper", near(emitter.Size.Keypoints[1], ridgeSize, 0.001)
		and near(emitter.Size.Keypoints[2], ridgeSize * 0.4, 0.001))
	own.Root.Position += roblox.Vector3.new(0, 3, 0)
	step(1)
	check("the low volume follows the root between weather samples", near(anchor.CFrame.Position.Y - own.Root.Position.Y, height))
	mix = { Rain = 1 }
	local snowRate = emitter.Rate
	drift:Sample()
	local rainEmitter = drift.Emitters.Rain
	check("the tall rain box coexists with easing snow within the shared budget", rainEmitter.Parent ~= anchor
		and rainEmitter.Parent.Size.Y >= 30 and emitter.Rate == snowRate
		and snowRate * Kinds.Snow.Life + rainEmitter.Rate * Kinds.Rain.Life <= Budget + 1e-6)
	step(120)
	check("snow rate eases down when snow stops", not anchor.Dead and emitter.Rate > 0 and emitter.Rate < snowRate * 0.4)
	step(420)
	check("finished snow destroys its box and rain keeps emitting", anchor.Dead and emitter.Dead and drift.SnowFx == nil
		and not rainEmitter.Dead and near(rainEmitter.Rate, Kinds.Rain.Rate))
	mix = { Snow = 1 }
	drift:Sample()
	local fightAnchor = drift.SnowFx
	player:SetAttribute("AsuraEncounter", "Boss")
	drift:Sample()
	check("a fight immediately clears the snow box", fightAnchor.Dead and select(1, counts(drift)) == 0)
	player:SetAttribute("AsuraEncounter", "")
	drift:Sample()
	local respawnAnchor = drift.SnowFx
	own = nil
	drift:Sample()
	check("losing the root resets the snow box and its emitter", respawnAnchor.Dead and next(drift.Emitters) == nil and select(1, counts(drift)) == 0)
	drift:Destroy()
end

-- 12. Living sky and ambient life: one volumetric cloud deck over the overworld, regional ambience (win-80) ---------------------
check("no cloud deck or ambience outside the overworld", Profiles.clouds({ Time = noon }) == nil and Profiles.ambience({ Time = noon }) == nil)
local function deck(region, mix, t, ridge) return Profiles.clouds({ Weights = { [region] = 1 }, Mix = mix or { Clear = 1 }, Time = t or noon, Vesperhold = ridge }) end
local function life(region, mix, t, extra)
	local input = { Weights = { [region] = 1 }, Mix = mix or { Clear = 1 }, Time = t or noon }
	for k, v in extra or {} do input[k] = v end
	return Profiles.ambience(input)
end
for _, region in regions do
	local c = deck(region)
	-- Studio win-80: the engine shows almost no deck below ~0.55 cover and an overcast lid near 0.9; 0.68 reads as broken cumulus.
	check(string.format("%s clear sky keeps broken cumulus (cover %.2f in 0.55..0.74, density %.2f in 0.3..0.6)", region, c.Cover, c.Density),
		c.Cover >= 0.55 and c.Cover <= 0.74 and c.Density >= 0.3 and c.Density <= 0.6)
	for _, state in { "Overcast", "Rain", "Snow" } do
		local w = deck(region, { [state] = 1 })
		check(region .. " " .. state .. " closes the sky (more cover, denser, greyer than clear)", w.Cover > c.Cover and w.Density > c.Density
			and Profiles.luminance(w.Color) < Profiles.luminance(c.Color))
	end
	check(region .. " dust thins the deck and warms it", deck(region, { Dust = 1 }).Cover < c.Cover and deck(region, { Dust = 1 }).Color.B < deck(region, { Dust = 1 }).Color.R)
	check(region .. " cover never seals the sky shut (<= 0.92)", deck(region, { Rain = 1 }).Cover <= 0.92)
end
check("dry Saltreach is the clearest sky, the Ashen Stair the heaviest", deck("AridBasin").Cover < deck("Forest").Cover and deck("MountainAscent").Cover >= deck("Forest").Cover)
local ridgeDeck = deck("Snowfields", { Clear = 1 }, noon, 1)
check("the Vesperhold ridge keeps its storm deck (cover >= 0.86, dark slate)", ridgeDeck.Cover >= 0.86 and ridgeDeck.Color == roblox.Color3.fromRGB(88, 90, 99))
check("the ridge deck blends in with the weight", deck("Snowfields", { Clear = 1 }, noon, 0.5).Cover > deck("Snowfields").Cover and deck("Snowfields", { Clear = 1 }, noon, 0.5).Cover < ridgeDeck.Cover)
check("test setup: midnight is hour 0", near(Profiles.hourAt(midnight), 0, 1e-6))
local day, night = life("Forest"), life("Forest", nil, midnight)
check("Bellwood day: sunlit motes and falling leaves, no fireflies", day.Motes > 0.6 and day.Leaves > 0.6 and day.Fireflies == 0)
check("Bellwood night: fireflies, motes gone", night.Fireflies > 0.6 and night.Motes < 0.1)
check("Amberfall sheds the most leaves", life("GoldenRavine").Leaves >= day.Leaves)
check("rain grounds the motes and fireflies", life("Forest", { Rain = 1 }).Motes == 0 and life("Forest", { Rain = 1 }, midnight).Fireflies == 0)
local frost = life("Snowfields")
check("Frostmere clear day: diamond-dust glitter, no leaves or fireflies", frost.Glitter > 0.6 and frost.Leaves == 0 and frost.Fireflies == 0)
check("Frostmere snowfall: no glitter sparks over the fine snow", life("Snowfields", { Snow = 1 }).Glitter == 0)
check("Saltreach: no leaves, no fireflies", life("AridBasin").Leaves == 0 and life("AridBasin", nil, midnight).Fireflies == 0)
-- win-90: every overworld region has night glow life; Saltreach had motes only, so its nights went dark.
for _, region in { "Forest", "GoldenRavine", "AridBasin", "Snowfields", "MountainAscent" } do
	local n = life(region, nil, midnight)
	check(region .. " midnight has glow life (fireflies, wisps or spores)", n.Fireflies + n.Wisps + n.Spores >= 0.4)
end
local calm = life("Forest", nil, nil, { Comfort = true })
check("comfort keeps at most 40% of the ambience", calm.Motes <= day.Motes * 0.4 + 1e-9 and calm.Leaves <= day.Leaves * 0.4 + 1e-9)
local roofed = life("Forest", nil, nil, { Sheltered = true })
check("under a roof: no falling leaves or glitter", roofed.Leaves == 0 and roofed.Glitter == 0)
for _, region in regions do
	for _, t in { noon, midnight } do
		for kind, v in life(region, nil, t) do check(region .. " " .. kind .. " stays in 0..1", v >= 0 and v <= 1) end
	end
end
-- Moonlit night (Studio win-80: at 23 h under the Bellwood canopy fill of ~48/255 rendered pitch black; ~80 / ~110 with +0.4 exposure
-- reads as moonlight: path, trunks and silhouettes visible, still clearly night).
for _, region in regions do
	local mid = Profiles.compose({ Weights = { [region] = 1 }, Time = midnight, Mix = { Clear = 1 } }).Lighting
	local day = Profiles.compose({ Weights = { [region] = 1 }, Time = noon, Mix = { Clear = 1 } }).Lighting
	-- win-86: the creator still found night "just too dark"; the moon fill rises to ~100 / ~140 and exposure to +0.5.
	check(string.format("%s midnight is moonlit: fill %.0f >= 92, outdoor %.0f >= 120, exposure %.2f >= 0.45", region, L(mid.Ambient), L(mid.OutdoorAmbient), mid.ExposureCompensation),
		L(mid.Ambient) >= 92 and L(mid.OutdoorAmbient) >= 120 and mid.ExposureCompensation >= 0.45)
	check(region .. " moonlight is blue (B leads R by > 25)", (mid.OutdoorAmbient.B - mid.OutdoorAmbient.R) * 255 > 25)
	check(region .. " midnight is still night: dimmer sky fill and sun than noon", L(mid.OutdoorAmbient) < L(day.OutdoorAmbient) and mid.Brightness < day.Brightness)
end
local ridgeNight = Profiles.compose({ Weights = { Snowfields = 1 }, Time = midnight, Mix = { Snow = 1 }, Vesperhold = 1 }).Lighting
check(string.format("the Vesperhold ridge at midnight in snow stays readable (fill %.0f >= 85, exposure %.2f >= 0.2)", L(ridgeNight.Ambient), ridgeNight.ExposureCompensation),
	L(ridgeNight.Ambient) >= 85 and ridgeNight.ExposureCompensation >= 0.2)
-- Glow life after dark (win-86): cold wisps over snow, the ridge and the Ashen Stair; bioluminescent spores off the forest floor.
check("Frostmere night: wisps, none by day", life("Snowfields", nil, midnight).Wisps > 0.6 and life("Snowfields").Wisps == 0)
check("the Vesperhold ridge keeps its wisps through snow", life("Snowfields", { Snow = 1 }, midnight).Wisps > 0.4)
check("Ashen Stair night: wisps", life("MountainAscent", nil, midnight).Wisps > 0.3)
check("Bellwood night: glowing spores, none by day", life("Forest", nil, midnight).Spores > 0.6 and day.Spores == 0)
check("Amberfall night: spores too", life("GoldenRavine", nil, midnight).Spores > 0.3)
check("rain washes the spores down", life("Forest", { Rain = 1 }, midnight).Spores < 0.3)
-- Lanterns light after dusk everywhere in the overworld, independent of weather.
for _, region in regions do
	check(region .. " lanterns: off at noon, full at midnight, lit by deep dusk", life(region).Lanterns == 0 and life(region, nil, midnight).Lanterns > 0.95
		and life(region, { Rain = 1 }, midnight).Lanterns > 0.95 and life(region, nil, hourT(19)).Lanterns > 0.3)
end
check("lantern lights keep shining under comfort (they are light, not motion)", life("Forest", nil, midnight, { Comfort = true }).Lanterns > 0.95)
-- The controller owns the one deck and feeds the ambience; both are gone outside the overworld.
table.clear(ambienceCalls)
local skyWeather = Weather.new(state)
place(-3000, 140, -2000)
skyWeather:Sample()
skyWeather:Update(0.016)
check("in the overworld the controller makes one cloud deck named OverworldClouds", skyWeather.Clouds ~= nil and skyWeather.Clouds.Name == "OverworldClouds" and skyWeather.Clouds.ClassName == "Clouds")
local fed = ambienceCalls[#ambienceCalls]
check("the ambience is fed the composed rates", type(fed) == "table" and fed.Leaves ~= nil)
place(gate.X - 100, Overworld.heightAt(gate.X - 100, gate.Z) + 6, gate.Z)
skyWeather:Sample()
check("the ridge thickens the same deck (no second Clouds)", skyWeather.Clouds ~= nil and skyWeather.Clouds.Cover >= 0.86)
own = nil
skyWeather:Sample()
check("outside the overworld the deck and ambience are destroyed", skyWeather.Clouds == nil and skyWeather.Ambience == nil and ambienceCalls[#ambienceCalls] == "destroyed")
skyWeather:Destroy()

-- The new landmark beds use the controller's existing voice lifecycle.
do
	local Layout = load("src/shared/LandmarkLayout.luau")
	local Castle = load("src/shared/VesperholdLayout.luau")
	local sounds = {}
	local function voice(key, position)
		local s = { Name = key, Parent = { Position = position, IsA = function() return position ~= nil end } }
		s.Destroy = function() s.Parent = nil end
		table.insert(sounds, s)
		return s
	end
	local audio = {
		id = function(key) return key end,
		zone = function() end,
		play = function(key, _, volume)
			local s = voice(key)
			s.Volume = volume
			return s
		end,
		at = function(key, position) return voice(key, position) end,
		destroy = function() for _, s in sounds do s:Destroy() end end,
		group = function() end,
	}
	local region = "Sanctuary"
	local position = roblox.Vector3.new(0, 600, 0)
	local boss = nil
	local weather = { Rates = { Lanterns = 0 } }
	local listening = true
	local signals = {
		SoundService = { GetAttribute = function(_, key) return if key == "AsuraBossMusic" then boss else nil end }, Players = { LocalPlayer = { GetAttribute = function() return nil end } },
		TweenService = { Create = function()
			local complete
			return { Completed = { Once = function(_, fn) complete = fn end }, Play = function() complete() end }
		end },
		ReplicatedStorage = { WaitForChild = function() return { Shared = {
			WorldDefinitions = { regionAt = function() return region end },
			EnvironmentProfiles = Profiles, Wind = Wind, Overworld = Overworld,
			LandmarkLayout = Layout, VesperholdLayout = Castle, ShenLakeRules = { PhaseAttribute = "AsuraShenLakePhase" },
			SfxCues = require("../src/shared/SfxCues"),
		} } end },
		CollectionService = { GetTagged = function() return {} end, GetInstanceAddedSignal = function()
			return { Connect = function() return { Disconnect = function() end } end }
		end },
	}
	local lakePhase: string? = nil
	local Soundscape = load("src/client/Controllers/SoundscapeController.luau", {
		game = { GetService = function(_, name) return signals[name] end },
		script = { Parent = { SpatialAudio = audio, Footsteps = { start = function() end, stop = function() end },
			SkillAudio = { foe = function(_, what) signals.Heard = (signals.Heard or "") .. what .. " " end } } },
		workspace = { GetAttribute = function(_, key) if key == "AsuraShenLakePhase" then return lakePhase end return key == "AsuraCavern" end, FindFirstChild = function()
			return { FindFirstChild = function()
				return { FindFirstChild = function() return { GetAttribute = function() return true end } end }
			end }
		end },
		TweenInfo = { new = function() return {} end }, require = function(module) return module end,
	})
	local foes = {}
	local space = Soundscape.new({ Entities = foes, Own = function()
		return if listening then { Root = { Position = position } } else nil
	end }, { State = "" }, weather)
	local function live(key)
		for _, s in sounds do if s.Name == key and s.Parent then return true end end
		return false
	end
	local function scored() return live("ThemeDay") or live("ThemeNight") or live("ThemeVesperhold") end
	space:Update(0.2)
	check("Sanctuary still uses its authored wind bed", live("Wind"))
	check("the lobby keeps its own soundscape: no overworld score", not scored())
	region = "Snowfields"
	position = roblox.Vector3.new(-4300, 535, -5800)
	space:Update(0.2)
	check("Frostmere replaces its wind bed with the blizzard", live("FrostmereBlizzard") and not live("Wind"))
	region, position = "Forest", roblox.Vector3.new(-3000, 140, -2000)
	local function rainVolume() for _, s in sounds do if s.Name == "VesperRain" and s.Parent then return s.Volume end end return nil end
	space:Update(0.2)
	check("with the living weather off the Bellwood's rain is as silent as before", rainVolume() == nil)
	weather.Falling = 1
	space:Update(0.2)
	local loud = rainVolume()
	weather.Falling = 0.5
	space:Update(0.2)
	check("falling rain is heard in the open land, and follows how much falls", loud ~= nil and near(rainVolume(), loud / 2))
	weather.Falling = 0
	space:Update(0.2)
	check("and ends with it", rainVolume() == nil)
	weather.Falling = nil
	region = "Forest"
	local basin = Layout.Landmarks.Bellwood
	local centre = Layout.basinCentre(basin)
	local bed = Layout.basinLevels(basin)
	position = roblox.Vector3.new(centre.X, bed + 6, centre.Z)
	space:Update(0.2)
	check("the hidden basin takes over the outdoor ambience below the rim", live("BasinBirdsInsects") and not live("FrostmereBlizzard"))
	check("the Hollow's vault makes the basin ring like a cave", signals.SoundService.AmbientReverb == roblox.Enum.ReverbType.Cave)
	lakePhase = "Stilled:100"
	space:Update(0.2)
	check("the basin birds fall silent while Shen's storm holds the lake", not live("BasinBirdsInsects") and live("Wind"))
	lakePhase = "Fight:140"
	space:Update(0.2)
	check("and stay silent through his fight", not live("BasinBirdsInsects"))
	lakePhase = "Dormant:200"
	space:Update(0.2)
	check("and sing again once he has fallen", live("BasinBirdsInsects") and not live("Wind"))
	lakePhase = nil
	local gate = Layout.gateSpot(basin)
	position = roblox.Vector3.new(gate.X, gate.Y + 17, gate.Z)
	space:Update(0.2)
	check("Bellwood ribbons play spatially beside the gate", live("BasinRibbons"))
	position += roblox.Vector3.new(0, 140, 0)
	space:Update(0.2)
	check("moving above the basin restores Bellwood wind and releases the gate loop",
		live("Wind") and not live("BasinBirdsInsects") and not live("BasinRibbons"))
	do -- a duel with the new fight has no music; an old foe, one far off and one that has not seen you leave it alone
		local attributes = { AsuraFoeTactics = true, AsuraAIMode = "Combat" }
		local foe = { Root = { Position = position + roblox.Vector3.new(8, 0, 0) }, Model = { GetAttribute = function(_, key) return attributes[key] end } }
		check("the theme plays before the duel", scored())
		foes[-1] = foe
		space:Update(0.2)
		check("it falls away when the new Monk is on you, and the wind stays", not scored() and live("Wind"))
		do -- what is heard of him himself
		foe.Snapshot = { State = "Idle" }
		local function hear(seconds) signals.Heard = ""; for _ = 1, math.round(seconds / 0.2) do space:Update(0.2) end; return signals.Heard end
		hear(6)
		local calm = select(2, string.gsub(hear(9), "Breath ", ""))
		check("in the quiet his breath is heard, every four seconds or so, and nothing else of him", (calm == 2 or calm == 3) and #signals.Heard == calm * 7)
		foe.Root.Position += roblox.Vector3.new(3, 0, 0)
		local stood = hear(1)
		foe.Snapshot.State = "Active"
		local struck = hear(4)
		check("his rope sounds once as he comes to a stand", select(2, string.gsub(stood, "Rope", "")) == 1)
		check("and nothing of it while he strikes", struck == "")
		do -- another Monk becomes the nearest: neither has moved
			foe.Snapshot.State = "Idle"; hear(3)
			local other = { Root = { Position = position + roblox.Vector3.new(4, 0, 0) }, Model = foe.Model, Snapshot = { State = "Idle" } }
			foes[-2] = other
			check("no rope sounds because another of them is nearer", not string.find(hear(2), "Rope"))
			foes[-2] = nil; hear(3)
		end
		attributes.AsuraFoeHurt, foe.Snapshot.State = true, "Blocking"
		check("wounded, he breathes harder and sooner", select(2, string.gsub(hear(5.4), "BreathHurt", "")) >= 2)
		attributes.AsuraFoeHurt = nil
		end
		attributes.AsuraAIMode = "Dead"
		for _ = 1, 19 do space:Update(0.2) end
		check("it waits after the kill", not scored())
		for _ = 1, 3 do space:Update(0.2) end
		check("and comes back", scored())
		for name, change in { ["an old foe"] = { "AsuraFoeTactics", nil, "Combat" }, ["one that has not seen you"] = { "AsuraFoeTactics", true, "Idle" } } do
			attributes[change[1]], attributes.AsuraAIMode = change[2], change[3]
			space:Update(0.2)
			check(name .. " leaves the theme alone", scored())
		end
		attributes.AsuraFoeTactics, attributes.AsuraAIMode, foe.Root.Position = true, "Combat", position + roblox.Vector3.new(60, 0, 0)
		space:Update(0.2)
		check("so does one far off", scored())
		foes[-1] = nil
	end
	-- win-87 (ElevenLabs): one overworld score by time of day, and a forest bed under the wind.
	check("Bellwood by day: the day theme and the forest day bed", live("ThemeDay") and live("ForestDay") and not live("ThemeNight"))
	weather.Rates.Lanterns = 1
	space:Update(0.2)
	check("Bellwood at night: the night theme and the insect bed replace the day ones",
		live("ThemeNight") and live("ForestNight") and not live("ThemeDay") and not live("ForestDay") and live("Wind"))
	boss = "GrandmasterShen"
	space:Update(0.2)
	check("a boss score silences the overworld score", not scored())
	boss = nil
	region = "Snowfields"
	position = roblox.Vector3.new(Overworld.Vesperhold.X - 100, Overworld.Vesperhold.Y + 10, Overworld.Vesperhold.Z)
	space:Update(0.2)
	check("the Vesperhold ridge takes its own theme over the night one", live("ThemeVesperhold") and not live("ThemeNight") and not live("ForestNight"))
	position = roblox.Vector3.new(-4300, 535, -5800)
	space:Update(0.2)
	check("Frostmere at night: the snow night bed and the night theme", live("SnowNight") and live("ThemeNight") and not live("ThemeVesperhold"))
	local function bed(name) for _, s in sounds do if s.Name == name and s.Parent then return s.Volume end end return nil end
	local outside, night, back = bed("FrostmereBlizzard"), bed("SnowNight"), position
	local G = Overworld.Vesperhold
	local turn = roblox.CFrame.new(G.X, G.Y, G.Z) * roblox.CFrame.Angles(0, math.rad(G.Yaw), 0)
	position = turn * roblox.Vector3.new(570, 286, -332)
	space:Update(0.2)
	check("the blizzard and the snow night stand full in the open and fall to two fifths inside the crypt", outside == 0.75 and night == 0.58
		and math.abs((bed("FrostmereBlizzard") or 0) - 0.30) < 1e-6 and math.abs((bed("SnowNight") or 0) - 0.232) < 1e-6)
	position = back
	space:Update(0.2)
	listening = false
	space:Update(0.2)
	check("losing the character releases environmental loops", not live("Wind") and not scored() and not live("SnowNight"))
	space:Destroy()
end

-- 12. Bellwood hidden-basin sub-region grade (LandmarkLayout.basinWeight -> compose input Basin) ----------------
do
	local LL = load("src/shared/LandmarkLayout.luau")
	local bw = LL.Landmarks.Bellwood
	local c = LL.basinCentre(bw)
	local fx, fz = LL.front(bw)
	local rainBase = Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Rain = 1 } })
	check("basin weight is 1 at the basin centre", near(LL.basinWeight(c.X, c.Z), 1))
	check("basin weight is 0 outside the ellipse (short axis, 60 studs past the rim)", LL.basinWeight(c.X + fx * (bw.Basin.Depth / 2 + 60), c.Z + fz * (bw.Basin.Depth / 2 + 60)) == 0)
	check("basin weight is 0 at the face origin and in the lobby-side world", LL.basinWeight(bw.Origin.X, bw.Origin.Z) == 0 and LL.basinWeight(0, 0) == 0)
	local rimW = LL.basinWeight(c.X + fx * (bw.Basin.Depth / 2 + 6), c.Z + fz * (bw.Basin.Depth / 2 + 6))
	check("basin weight blends at the rim (strictly between 0 and 1)", rimW > 0 and rimW < 1)
	check("Basin weight 0 or absent composes the exact forest grade", same(rainBase, Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Rain = 1 }, Basin = 0 })))
	local lit = Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Rain = 1 }, Basin = 1 })
	check("full basin grade lifts exposure and fill, warms the key and cools the shadows",
		lit.Lighting.ExposureCompensation > rainBase.Lighting.ExposureCompensation and L(lit.Lighting.OutdoorAmbient) > L(rainBase.Lighting.OutdoorAmbient)
		and lit.CB_ColorCorrection.Brightness > rainBase.CB_ColorCorrection.Brightness
		and lit.Lighting.ColorShift_Top.R - lit.Lighting.ColorShift_Top.B > rainBase.Lighting.ColorShift_Top.R - rainBase.Lighting.ColorShift_Top.B
		and lit.Lighting.ColorShift_Bottom.B - lit.Lighting.ColorShift_Bottom.R > rainBase.Lighting.ColorShift_Bottom.B - rainBase.Lighting.ColorShift_Bottom.R)
	-- mac-93 Play capture: +0.06 saturation and a 0.25 warm tint turned the grey storm sky olive; the warm lights carry the facades
	check("full basin grade keeps the storm palette (no saturation boost, tint within 0.06 of the forest grade)",
		lit.CB_ColorCorrection.Saturation <= rainBase.CB_ColorCorrection.Saturation
		and math.abs(lit.CB_ColorCorrection.TintColor.B - rainBase.CB_ColorCorrection.TintColor.B) <= 0.06
		and lit.Lighting.ExposureCompensation - rainBase.Lighting.ExposureCompensation <= 0.2 + 1e-6)
	local halfLit = Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Rain = 1 }, Basin = 0.5 })
	check("the basin grade blends with the weight", halfLit.Lighting.ExposureCompensation > rainBase.Lighting.ExposureCompensation and halfLit.Lighting.ExposureCompensation < lit.Lighting.ExposureCompensation)
	check("the lobby never composes, even with a basin weight", Profiles.compose({ Time = noon, Basin = 1 }) == nil)
	-- The Hollow (creator 2026-11-23): the vaulted basin grades as a lit cave at a fixed noon, with no sun rays, low contrast and thin haze.
	check("Cavern weight 0 composes the exact basin grade", same(lit, Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Rain = 1 }, Basin = 1, Cavern = 0 })))
	local cave = Profiles.compose({ Weights = { Forest = 1 }, Time = noon, Mix = { Clear = 1 }, Basin = 1, Cavern = 1 })
	local caveNight = Profiles.compose({ Weights = { Forest = 1 }, Time = midnight, Mix = { Clear = 1 }, Basin = 1, Cavern = 1 })
	check("the cave grade: a stone fill well above the night floor, no sun rays, flat grade, warm key over teal shadow",
		L(cave.Lighting.Ambient) > Profiles.Night.Ambient + 80 and cave.CB_SunRays.Intensity == 0 and cave.CB_ColorCorrection.Contrast <= 0.05
		and cave.Lighting.EnvironmentDiffuseScale >= 0.99 and cave.Lighting.ColorShift_Top.R > cave.Lighting.ColorShift_Top.B
		and cave.Lighting.ColorShift_Bottom.G > cave.Lighting.ColorShift_Bottom.R)
	check("the cave haze is thin and teal, and covers the sky", cave.CB_Atmosphere.Density < 0.3 and cave.CB_Atmosphere.Offset >= 0.99
		and cave.CB_Atmosphere.Color.G > cave.CB_Atmosphere.Color.R)
	check("the cave is noon at every hour", math.abs(cave.Lighting.ClockTime - 12) < 1e-6 and math.abs(caveNight.Lighting.ClockTime - 12) < 1e-6)
	local halfCave = Profiles.compose({ Weights = { Forest = 1 }, Time = midnight, Mix = { Clear = 1 }, Basin = 1, Cavern = 0.5 })
	local night0 = Profiles.compose({ Weights = { Forest = 1 }, Time = midnight, Mix = { Clear = 1 }, Basin = 1, Cavern = 0 })
	local function fromNoon(h: number): number return math.abs((h - 12 + 12) % 24 - 12) end
	check("at the doorway the clock eases halfway to noon the short way round", halfCave.Lighting.ClockTime >= 0 and halfCave.Lighting.ClockTime < 24
		and math.abs(fromNoon(halfCave.Lighting.ClockTime) - fromNoon(night0.Lighting.ClockTime) / 2) < 1e-6 and fromNoon(night0.Lighting.ClockTime) > 6)
	check("the cave keeps its fill at night", L(caveNight.Lighting.Ambient) > Profiles.Night.Ambient + 80 and caveNight.CB_SunRays.Intensity == 0)
	-- win-83: a pure black sky left PBR stone with no environment light; the uploaded flat dark-teal face (one image, all six) lights it
	check("EnvironmentController swaps in the dark-teal cave sky and lifts global shadows inside the Hollow, and restores both",
		has("src/client/Controllers/EnvironmentController.luau", "Lighting.GlobalShadows = false")
		and has("src/client/Controllers/EnvironmentController.luau", 'local CAVE_SKY = "rbxassetid://83866687618973"')
		and has("src/client/Controllers/EnvironmentController.luau", "Lighting.GlobalShadows = if self.Shadows")
		and has("src/client/Controllers/WeatherController.luau", "self.Cavern = basin, cavern")
		and has("src/client/Controllers/WeatherController.luau", "sky.Cover * (1 - cavern)"))
	check("EnvironmentController starts the Hollow temple's map download once, on the forest approach (win-85)",
		has("src/client/Controllers/EnvironmentController.luau", "Layout.hollowMaps(")
		and has("src/client/Controllers/EnvironmentController.luau", "bw.Basin.Cavern.Preload")
		and has("src/client/Controllers/EnvironmentController.luau", "self.HollowFetch = true"))
	check("WeatherController grades the Hollow only once the server flags it, and keeps rain out",
		has("src/client/Controllers/WeatherController.luau", "AsuraCavern") and has("src/client/Controllers/WeatherController.luau", "Cavern = cavern")
		and has("src/client/Controllers/WeatherController.luau", "or cavern > 0.5"))
	check("basin grade code is inside its own branch", string.find(fs.readFile("src/shared/EnvironmentProfiles.luau"), "if basin > 0 then", 1, true) ~= nil)
	check("WeatherController feeds the basin weight, only in the Forest, and does not write Lighting for it",
		has("src/client/Controllers/WeatherController.luau", "LandmarkLayout.basinWeight") and has("src/client/Controllers/WeatherController.luau", "Basin = basin"))
	-- Controller: inside the basin the composed profile is graded; outside it equals the forest-only profile.
	local bt = Overworld.heightAt(c.X, c.Z)
	place(c.X, bt + 6, c.Z)
	weather:Sample()
	local inside, insideBasin = weather:Profile(nil), weather.Basin
	place(-3000, 140, -2000)
	weather:Sample()
	local outside = weather:Profile(nil)
	check("controller: basin centre composes a lifted profile, a forest point does not",
		inside ~= nil and outside ~= nil and insideBasin == 1 and weather.Basin == 0 and inside.Lighting.ExposureCompensation > outside.Lighting.ExposureCompensation)
end

do
	local court = Overworld.Courts.AzureWyrm
	local x, y, z = court.Arena.Center.X, court.Floor, court.Arena.Center.Z
	local V = roblox.Vector3.new
	local crown = V(x, y, z)
	local below = Profiles.wyrmApexWeight(V(x, 1100, z), crown)
	local trail = Profiles.wyrmApexWeight(V(x, 1350, z + 500), crown)
	check("Wyrm storm fades in along the high trail", below == 0 and trail > 0 and trail < 1)

	local input = { Weights = { MountainAscent = 1 }, Time = noon, Mix = { Clear = 1 } }
	local clear, clearWind = Profiles.compose(input)
	local clearDeck = Profiles.clouds(input)
	input.WyrmApex = trail
	local approach, approachWind = Profiles.compose(input)
	local approachDeck = Profiles.clouds(input)
	input.WyrmApex = 1
	local storm = Profiles.compose(input)
	local stormDeck = Profiles.clouds(input)
	check("the trail blends brightness and wind into the summit storm",
		clear.Lighting.Brightness > approach.Lighting.Brightness and approach.Lighting.Brightness > storm.Lighting.Brightness
		and clearWind.WindGain < approachWind.WindGain and approachWind.WindGain < Profiles.WyrmApex.WindGain)
	check("the trail thickens the cloud deck into the cool summit cover",
		clearDeck.Cover < approachDeck.Cover and approachDeck.Cover < stormDeck.Cover
		and stormDeck.Cover == Profiles.WyrmApex.Cover and stormDeck.Color == Profiles.WyrmApex.Cloud)

	local model = newInstance("Model")
	model:SetAttribute("AsuraEncounter", court.Id)
	model:SetAttribute("AsuraBossAwaiting", true)
	local entity = { Model = model, Alive = true }
	local crownWeather = Weather.new({
		Own = state.Own, Entities = { entity }, IsAlive = function(_, boss) return boss.Alive end,
	})
	place(x, y, z)
	crownWeather:Sample()
	local sea = workspaceFake:FindFirstChild("WyrmApexCloudSea")
	check("the crown owns eight cloud banks in one folder and uses the storm deck",
		sea ~= nil and #sea:GetChildren() == 8 and crownWeather.Clouds.Cover == Profiles.WyrmApex.Cover)
	for _, bank in sea:GetChildren() do
		local p = bank.CFrame.Position
		check("a rolling cloud bank sits beyond and below the crown rim",
			(p - V(x, p.Y, z)).Magnitude > court.Arena.Size.X / 2 and p.Y >= 1400 and p.Y <= 1490
			and bank.CanCollide == false and bank.CanQuery == false and bank.CanTouch == false and bank.CastShadow == false
			and bank:FindFirstChild("RollingCloud") ~= nil)
	end

	player:SetAttribute("AsuraEncounter", court.Id)
	crownWeather:Sample()
	check("the arena gets the fixed storm grade while the waiting Wyrm has no lightning",
		crownWeather:Profile({ Phase = 1 }) == Profiles.get("Combat:AzureWyrm") and not crownWeather.WyrmLightning)
	model:SetAttribute("AsuraBossAwaiting", nil)
	crownWeather:Sample()
	check("the live Wyrm enables lightning with no combat precipitation", crownWeather.WyrmLightning and crownWeather.Fx == nil and crownWeather.SnowFx == nil)
	crownWeather:Update(10)
	crownWeather:Update(wyrmEffects.MinRamp)
	local bolt = sea:FindFirstChild("DistantLightning")
	local beam = bolt and bolt:FindFirstChildOfClass("Beam")
	check("the first pulse is a distant beam", beam ~= nil and beam.Enabled and (bolt.CFrame.Position - crown).Magnitude > 1000)
	crownWeather:Update(wyrmEffects.MinRamp)
	check("lightning fades between pulses", beam and not beam.Enabled)
	crownWeather:Update(0.12 + wyrmEffects.MinRamp)
	check("lightning swells again", beam and beam.Enabled)
	reducedEffects = true
	crownWeather:Update(0.016)
	check("reduced effects clear a live bolt immediately", bolt and bolt.Dead and sea:FindFirstChild("DistantLightning") == nil)
	reducedEffects = false
	wyrmEffects.set({ ReducedFlashes = true })
	crownWeather:Update(10)
	crownWeather:Update(wyrmEffects.MinRamp)
	local softer = sea:FindFirstChild("DistantLightning"):FindFirstChildOfClass("Beam")
	local key = softer.Transparency.Keypoints[1]
	check("reduced flashes lower the peak beam opacity", softer.Enabled and near(if type(key) == "number" then key else key.Value, 1 - 0.8 * wyrmEffects.FlashFloor))
	wyrmEffects.set({ ReducedFlashes = false })

	place(x, 1145, z)
	crownWeather:Sample()
	check("dropping below sea strength clears the current bolt and beam references",
		sea.Dead and softer.Dead and crownWeather.WyrmAtmos.Bolt == nil and #crownWeather.WyrmAtmos.Beams == 0)
	place(x, y, z)
	crownWeather:Sample()
	sea = workspaceFake:FindFirstChild("WyrmApexCloudSea")
	crownWeather:Update(10)
	local nextBolt = sea:FindFirstChild("DistantLightning")
	entity.Alive = false
	crownWeather:Sample()
	crownWeather:Update(0.016)
	check("the Wyrm's defeat removes lightning and keeps the sea", not crownWeather.WyrmLightning and nextBolt and nextBolt.Dead and not sea.Dead)
	player:SetAttribute("AsuraEncounter", nil)
	crownWeather:Sample()
	check("a storm he still owns stays whole", crownWeather.Clouds.Cover == Profiles.WyrmApex.Cover)
	player:SetAttribute("AsuraBosses", "GrandmasterShen,AzureWyrm")
	local cover, last, steepest = {}, crownWeather.Clouds.Cover, 0
	for i = 1, 60 do
		crownWeather:Sample()
		cover[i] = crownWeather.Clouds.Cover
		steepest = math.max(steepest, math.abs(cover[i] - last)); last = cover[i]
	end
	check("laid to rest, his storm eases over twelve seconds", cover[1] > cover[30] and cover[30] > cover[60] and crownWeather.Rest.AzureWyrm > 0.999)
	check("and never jumps", steepest < 0.03, steepest)
	check("the sea of cloud stays under the court", not sea.Dead)
	player:SetAttribute("AsuraEncounter", court.Id)
	for _ = 1, 61 do crownWeather:Sample() end
	check("a rematch raises it again", near(crownWeather.Clouds.Cover, Profiles.WyrmApex.Cover));
	(function() -- the hush; a function without a name: this file stands at the limit of 200 locals
		local base, start = Profiles.get("Combat:AzureWyrm"), now
		local calm = base.Lighting.ExposureCompensation
		local low = calm - Profiles.WyrmApex.Hush
		-- his storm: still from `from` for 0.8 s, 1.2 s of marks, seven bolts 0.24 s apart; spots until the last one
		local function storm(from, still, spots)
			return function(_, t)
				return { Wind = V(14, 0, 0), Rain = 1, Still = t >= from and t < from + still, SpotRadius = 8,
					Spots = if t >= from + still and t < from + still + spots then { crown } else nil }
			end
		end
		local function run(sample, seconds, boss)
			crownWeather:Conduct(court.Id, sample)
			local seen, last, steepest, flashed = {}, nil, 0, false
			for frame = 1, seconds * 60 do
				now += 1 / 60
				crownWeather:Update(1 / 60)
				seen[frame] = crownWeather:Profile(if boss == false then nil else { Phase = 1 }).Lighting.ExposureCompensation
				steepest = math.max(steepest, math.abs(seen[frame] - (last or seen[frame]))); last = seen[frame]
				for _, b in crownWeather.WyrmAtmos.Beams do flashed = flashed or (b.Enabled and seen[frame] < calm) end
			end
			return seen, steepest, flashed
		end
		entity.Alive = true
		crownWeather:Sample()
		check("off: nobody conducts, so his court keeps the very same grade, the open land its own, and nothing counts", (function()
			crownWeather:Conduct(nil)
			for frame = 1, 180 do
				local was = crownWeather.WyrmAtmos.UntilStrike
				now += 1 / 60
				crownWeather:Update(1 / 60)
				if crownWeather:Profile({ Phase = 1 }) ~= base or crownWeather:Profile(nil) ~= crownWeather.Composed or crownWeather.HushUntil ~= nil or crownWeather.Hush ~= nil
					or math.abs(was - crownWeather.WyrmAtmos.UntilStrike - 1 / 60) > 1e-6 then return false end
			end
			return true
		end)())
		crownWeather.WyrmAtmos.UntilStrike = 0.5 -- a far flash would be due in the middle of it
		local seen, steepest, flashed = run(storm(now + 0.2, 0.8, 2.64), 7)
		check("his light waits for the hush, then sinks with it", seen[10] == calm and near(seen[46], low))
		check("it stays down over his marks and all seven bolts", near(seen[60], low) and near(seen[140], low) and near(seen[217], low))
		check("then it comes all the way back", seen[290] > low and seen[290] < calm and seen[330] == calm and crownWeather:Profile({ Phase = 1 }) == base)
		check("half a second down, longer back, never a jump", steepest <= Profiles.WyrmApex.Hush / 0.5 / 60 + 1e-6)
		check("no new far flash falls into it", crownWeather.WyrmLightning and not flashed)
		check("the shared grade itself is never written", base.Lighting.ExposureCompensation == calm)
		seen = run(storm(now, 1, 0), 4) -- the first sight of him: still for a second, no spots
		check("the first sight: down for more than a second, then back", near(seen[60], low) and near(seen[140], low) and seen[225] == calm)
		local _, moved = run(storm(now - 1, 1, 9), 1)
		check("rain on spots without a hush before it leaves the light alone", moved == 0)
		run(storm(now, 0.8, 0), 1)
		local open = crownWeather.Composed.Lighting.ExposureCompensation
		seen, steepest = run(nil, 3, false) -- struck down in the middle: the fight's profile is gone, and so is its conductor
		check("struck down in the hush, the light still comes back slowly", seen[1] < open - 0.1 and near(seen[180], crownWeather.Composed.Lighting.ExposureCompensation)
			and steepest <= Profiles.WyrmApex.Hush / 0.5 / 60 + 0.002, steepest)
		entity.Alive, now = false, start
		crownWeather:Sample()
	end)()
	player:SetAttribute("AsuraEncounter", nil)
	place(-3000, 140, -2000)
	crownWeather:Sample()
	check("whoever felled him before climbs back into the eased sky", crownWeather.Rest.AzureWyrm == 1)
	player:SetAttribute("AsuraBosses", nil)
	check("leaving the crown destroys its cloud folder", sea.Dead and crownWeather.WyrmAtmos == nil)
	place(x, y, z)
	crownWeather:Sample()
	local respawnSea = workspaceFake:FindFirstChild("WyrmApexCloudSea")
	own = nil
	crownWeather:Sample()
	check("losing the character removes a recreated crown cloud folder", respawnSea ~= nil and respawnSea.Dead)
	crownWeather:Destroy()
end

-- Hester's stars (story sheet 5): for the player who laid her to rest the sky over her court is a clear midnight, whatever the hour.
do
	local court = Overworld.Courts.SovereignWu
	local x, y, z = court.Arena.Center.X, court.Floor + 3, court.Arena.Center.Z
	local V = roblox.Vector3.new
	local mid = V(x, court.Floor, z)
	check("her stars fill the ring and end on the plateau", Profiles.starWeight(V(x + 120, y, z), mid) == 1
		and Profiles.starWeight(V(x + 260, y, z), mid) > 0 and Profiles.starWeight(V(x + 260, y, z), mid) < 1
		and Profiles.starWeight(V(x + 341, y, z), mid) == 0 and Profiles.starWeight(V(x, y - 140, z), mid) == 0)
	for _, id in { "TwinSentinels", "AzureWyrm", "GrandmasterShen" } do
		local c = (Overworld.Courts[id] or World.Bosses[id]).Arena.Center
		check("no stars of hers over " .. id, Profiles.starWeight(V(c.X, c.Y, c.Z), mid) == 0)
	end
	local input = { Weights = { GoldenRavine = 1 }, Time = noon, Mix = { Rain = 1 } }
	local plain, plainInfo = Profiles.compose(input)
	input.Stars = 0
	local none = Profiles.compose(input)
	check("no weight changes nothing", same(plain, none))
	local last, widest = plainInfo.Hour, 0
	for i = 1, 60 do -- as she is laid to rest: the hour folds down in small steps, never the long way round
		input.Stars = i / 60
		local hour = select(2, Profiles.compose(input)).Hour
		local step = math.abs((hour - last + 12) % 24 - 12)
		widest, last = math.max(widest, step), hour
	end
	check("the day folds to midnight in even steps", near(math.min(last, 24 - last), 0, 1e-6) and widest < 0.35, widest)
	local night, nightInfo = Profiles.compose(input)
	check("a clear, dark, readable night with no rain on it", next(nightInfo.Precip) == nil and nightInfo.Daylight == 0
		and night.Lighting.Brightness < plain.Lighting.Brightness
		and Profiles.luminance(night.Lighting.OutdoorAmbient) >= Profiles.Night.Outdoor - 0.5)
	check("and an open sky", Profiles.clouds(input).Cover < 0.3 and Profiles.clouds({ Weights = input.Weights, Mix = input.Mix }).Cover > 0.6)

	local skyWeather = Weather.new({ Own = state.Own, Entities = {}, IsAlive = function() return false end })
	place(x, y, z)
	player:SetAttribute("AsuraBosses", "AzureWyrm")
	skyWeather:Sample()
	check("before she rests the court has the hour of the world", skyWeather.Stars == 0)
	player:SetAttribute("AsuraBosses", "AzureWyrm,SovereignWu")
	for _ = 1, 30 do skyWeather:Sample() end
	local half = skyWeather.Stars
	for _ = 1, 31 do skyWeather:Sample() end
	check("they come back over twelve seconds", half > 0.4 and half < 0.6 and skyWeather.Stars == 1, half)
	player:SetAttribute("AsuraEncounter", court.Id)
	for _ = 1, 61 do skyWeather:Sample() end
	check("a rematch puts them out again", skyWeather.Stars == 0)
	player:SetAttribute("AsuraEncounter", nil)
	place(-3000, 140, -2000)
	skyWeather:Sample()
	check("and nowhere else sees them", skyWeather.Stars == 0 and skyWeather.Rest.SovereignWu == 1)
	place(x, y, z)
	skyWeather:Sample()
	check("whoever comes back finds them there", skyWeather.Stars == 1)
	player:SetAttribute("AsuraBosses", nil)
	skyWeather:Destroy()
end

-- 13. Bellwood canopy
do
	local weight = Profiles.canopyWeight
	check("Gateway Glade stays open", weight(0, 0, 1, 0) == 0 and weight(60, 80, 1, 0) == 0)
	check("deep wood respects Forest and basin weights", weight(300, 0, 1, 0) == 1 and weight(300, 0, 0, 0) == 0
		and weight(300, 0, 1, 1) == 0 and weight(300, 0, 0.5, 0.5) == 0.25)
	local rising = true
	for d = 111, 230 do
		if weight(0, d, 1, 0) <= weight(0, d - 1, 1, 0) then rising = false end
	end
	check("canopy rises smoothly from 110 to 230 studs", rising and weight(0, 110, 1, 0) == 0
		and weight(0, 230, 1, 0) == 1 and near(weight(0, 140, 1, 0), 0.15625))
	local open = compose({ Canopy = 0 })
	local half = compose({ Canopy = 0.5 })
	local wood = compose({ Canopy = 1 })
	local wet = compose({ Canopy = 1, Mix = { Rain = 1 } })
	check("zero canopy preserves the whole open profile", same(clear, open))
	check("deep wood has grey mist and soft dim light", near(wood.CB_Atmosphere.Density, 0.42)
		and near(wood.CB_Atmosphere.Haze, 1.6) and near(wood.CB_ColorCorrection.Saturation, -0.15)
		and near(wood.Lighting.ShadowSoftness, 0.8) and wood.Lighting.Brightness < open.Lighting.Brightness
		and wood.Lighting.Ambient == open.Lighting.Ambient)
	-- Floor on the shade (stills 12 Dec: whole trees crushed to black): fill, sky light, exposure and contrast stay near the open forest's.
	local fill = wood.Lighting.OutdoorAmbient
	check("deep wood shade stays lit grey-green, never crushed", 0.2126 * fill.R + 0.7152 * fill.G + 0.0722 * fill.B >= 0.5
		and fill.G >= fill.R and fill.G >= fill.B and wood.Lighting.EnvironmentDiffuseScale >= 0.8
		and wood.Lighting.ExposureCompensation >= -0.1 and wood.CB_ColorCorrection.Contrast <= 0.06
		and wood.CB_ColorCorrection.Brightness >= 0 and wood.Lighting.Brightness >= 0.75 * open.Lighting.Brightness)
	check("rain thickens deep wood mist", wet.CB_Atmosphere.Density > wood.CB_Atmosphere.Density
		and wet.CB_Atmosphere.Haze > wood.CB_Atmosphere.Haze)
	check("partial canopy blends density and saturation", open.CB_Atmosphere.Density < half.CB_Atmosphere.Density
		and half.CB_Atmosphere.Density < wood.CB_Atmosphere.Density
		and open.CB_ColorCorrection.Saturation > half.CB_ColorCorrection.Saturation
		and half.CB_ColorCorrection.Saturation > wood.CB_ColorCorrection.Saturation)
	check("Forest combat ignores canopy", same(fight, compose({ Canopy = 1, Boss = { Phase = 1, Arena = "Forest" } })))
	local lane = compose({ Canopy = 1, Lane = 1 })
	check("a sunken lane thickens the deep-wood haze", near(lane.CB_Atmosphere.Density, 0.5) and near(lane.CB_Atmosphere.Haze, 2.2))
	local function lum(c) return c.R + c.G + c.B end
	check("a sunken lane lifts the shade and pales its haze, still dim", lane.Lighting.ExposureCompensation > wood.Lighting.ExposureCompensation
		and lane.Lighting.ExposureCompensation <= 0.3 and lum(lane.Lighting.OutdoorAmbient) > lum(wood.Lighting.OutdoorAmbient)
		and lum(lane.CB_Atmosphere.Decay) > lum(wood.CB_Atmosphere.Decay) and lane.Lighting.Brightness == wood.Lighting.Brightness)
	local woods = Weather.new(state)
	local function softness(distance)
		local x, z = glade.X - distance, glade.Z
		place(x, Overworld.heightAt(x, z) + 6, z)
		woods:Sample()
		return woods:Profile(nil).Lighting.ShadowSoftness
	end
	check("controller anchors the canopy to the Gateway Glade altar", near(softness(0), 0.4)
		and near(softness(100), 0.4) and near(softness(300), 0.8))
	now = epoch
	for _, snow in { false, true } do
		local previous, jump = nil, 0
		for offset = 100, -100, -20 do
			if snow then place(-3400, 300, -4200 + offset) else place(-5200 + offset, 100, -2400) end
			woods:Sample()
			local density = woods:Profile(nil).CB_Atmosphere.Density
			if previous then jump = math.max(jump, math.abs(density - previous)) end
			previous = density
		end
		check(string.format("Bellwood to %s fog step %.5f", if snow then "Snowfields" else "GoldenRavine", jump), jump <= 0.04)
	end
	woods:Destroy()
end

print(string.format("weather composition: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("weather composition regression failed")
end
