--!nonstrict
-- Gloam: Amberfall's cooler alternate lighting state (creator's brief section 11; orchestrator 8 Dec). A weather state of the
-- documented environment logic (EnvironmentProfiles: per-region slot rolls, composed by the one Lighting owner). Checks that the
-- cool look keeps paths, foes and hit tells readable against the clear look, that only Amberfall rolls it, and that its lavender
-- light goes to the ravine's holy sites. Studio captures remain the visual acceptance.
-- Run from the project root: python3 tools/lune_compat.py tools/test_gloam_state.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Color3 = roblox.Color3

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path)
	local e = {}
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum", "NumberRange", "NumberSequence", "ColorSequence" } do e[k] = roblox[k] end
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end
local function has(path, text) return string.find(fs.readFile(path), text, 1, true) ~= nil end

local Overworld = load("src/shared/Overworld.luau")
local P = load("src/shared/EnvironmentProfiles.luau")
local lum = P.luminance

-- The state and its odds
check("Gloam is a weather state", table.find(P.WeatherStates, "Gloam") ~= nil)
check("Gloam has no precipitation", P.Weather.Gloam.Precip == nil)
for region, odds in P.Climate do
	local sum = 0
	for _, w in odds do sum += w end
	check(region .. " odds sum to 1", math.abs(sum - 1) < 1e-9)
	check(region .. (if region == "GoldenRavine" then " rolls Gloam" else " never rolls Gloam"), (odds.Gloam ~= nil) == (region == "GoldenRavine"))
end
local slots, seen = 400, 0
for slot = 0, slots - 1 do
	local mix = P.weatherMix("GoldenRavine", slot * P.Clock.SlotLength + P.Clock.SlotLength * 0.5)
	if (mix.Gloam or 0) > 0.99 then seen += 1 end
end
print(string.format("  Amberfall: Gloam holds in %d of %d slots", seen, slots))
check("Gloam turns up in Amberfall (8% to 25% of slots)", seen >= slots * 0.08 and seen <= slots * 0.25)

-- Both looks at noon, dusk and night: the cool look may cool the air, never the readability.
local function hourTime(h) return ((h - P.Clock.StartHour) % 24) / 24 * P.Clock.DayLength end
local red = Color3.fromRGB(196, 40, 40) -- a ground telegraph's red fill, as tinted by the grade
for _, h in { 12, 18.2, 23 } do
	local tag = string.format("%.1fh", h)
	local base = { Weights = { GoldenRavine = 1 }, Time = hourTime(h) }
	local clear = P.compose({ Weights = base.Weights, Time = base.Time, Mix = { Clear = 1 } })
	local cool, info = P.compose({ Weights = base.Weights, Time = base.Time, Mix = { Gloam = 1 } })
	local L, C = cool.Lighting, clear.Lighting
	check(tag .. ": fill keeps the exploration floor", lum(L.Ambient) >= P.Night.Ambient - 0.5 and lum(L.OutdoorAmbient) >= P.Night.Outdoor - 0.5)
	check(tag .. ": fill stays within 90% of the clear look", lum(L.OutdoorAmbient) >= 0.9 * lum(C.OutdoorAmbient) - 0.5)
	check(tag .. ": exposure is the clear look's", math.abs(L.ExposureCompensation - C.ExposureCompensation) < 1e-6)
	local tint = cool.CB_ColorCorrection.TintColor
	check(tag .. ": the grade tint stays pale (luminance 195+)", lum(tint) >= 195)
	check(tag .. ": saturation within 0.05 of clear", cool.CB_ColorCorrection.Saturation >= clear.CB_ColorCorrection.Saturation - 0.05)
	check(tag .. ": the air is no thicker than overcast", cool.CB_Atmosphere.Density <= clear.CB_Atmosphere.Density + P.Weather.Overcast.Density
		and cool.CB_Atmosphere.Haze <= clear.CB_Atmosphere.Haze + P.Weather.Overcast.Haze + 0.25)
	local mist = cool.CB_Atmosphere.Color
	check(tag .. ": the distance reads cyan-blue", mist.B > mist.G and mist.G > mist.R and (mist.B - mist.R) * 255 >= 40)
	local shade = L.ColorShift_Bottom
	check(tag .. ": shadows go cold blue", shade.B > shade.R and shade.B > shade.G)
	local tell = Color3.new(red.R * tint.R, red.G * tint.G, red.B * tint.B)
	check(tag .. ": a red telegraph stays red under the grade", tell.R > 2.5 * tell.G and tell.R > 2.5 * tell.B)
	check(tag .. ": no precipitation", next(info.Precip) == nil)
end

-- Fights keep the arena treatment whatever the sky does (hit tells and the readability floor belong to the encounter).
local fight = P.compose({ Weights = { GoldenRavine = 1 }, Time = hourTime(12), Mix = { Gloam = 1 }, Boss = { Phase = 1, Arena = "GoldenRavine" } })
check("a fight under Gloam uses Combat:GoldenRavine", fight == P.get("Combat:GoldenRavine"))

-- Ambience: lavender light only in Gloam (and kept under comfort: light, not motion); the gold motes fade.
local noon = hourTime(12)
local inGloam = P.ambience({ Weights = { GoldenRavine = 1 }, Time = noon, Mix = { Gloam = 1 } })
local inClear = P.ambience({ Weights = { GoldenRavine = 1 }, Time = noon, Mix = { Clear = 1 } })
local comfort = P.ambience({ Weights = { GoldenRavine = 1 }, Time = noon, Mix = { Gloam = 1 }, Comfort = true })
check("lavender is full in Gloam", inGloam.Lavender == 1)
check("no lavender in the clear look", inClear.Lavender == 0)
check("comfort keeps the lavender light", comfort.Lavender == 1)
check("gold motes fade in Gloam", inGloam.Motes < 0.5 * inClear.Motes)
check("the clouds take a cool cast in Gloam", (function()
	local sky = P.clouds({ Weights = { GoldenRavine = 1 }, Mix = { Gloam = 1 } })
	return sky ~= nil and sky.Color.B > sky.Color.R
end)())

-- Holy sites: every lavender site resolves to an Amberfall altar or route node.
local G = P.Gloam
check("lavender is a violet-blue", G.Color.B > G.Color.G and G.Color.R > G.Color.G)
for _, id in G.Sites do
	local altar, node = Overworld.Altars[id], Overworld.Nodes[id]
	check("site " .. id .. " is an Amberfall altar or node", (altar and altar.Region == "GoldenRavine") or (node and node.Region == "GoldenRavine"))
end
check("WeatherController hands the sites to the ambience", has("src/client/Controllers/WeatherController.luau", "Profiles.Gloam"))
check("OverworldAmbience lights the sites by rates.Lavender and clears them at 0", has("src/client/Controllers/OverworldAmbience.luau", "rates.Lavender")
	and has("src/client/Controllers/OverworldAmbience.luau", "lavender(self, 0)"))
check("the lavender lights cast no shadows", has("src/client/Controllers/OverworldAmbience.luau", 'light.Name, light.Shadows, light.Color, light.Range = "Lavender", false'))

-- The compass draws in a ScreenGui, which neither the grade nor the atmosphere touches, so it reads the same in both looks.
check("the compass is a screen overlay", has("src/client/Controllers/SakuraCompass.luau", "function Compass.new(gui: ScreenGui)"))

print(string.format("gloam state: %d passed, %d failed", passed, failed))
if failed > 0 then error("gloam state failed") end
