--!nonstrict
-- Weather that comes, stays and leaves (Profiles.Living, 24 Dec 2026): its order, its wet ground, its storm, and that the switch leaves the old
-- weather exactly as it was. Rules only; how it looks and what it costs is read in Studio.
-- Run from the project root: python3 tools/lune_compat.py tools/test_living_weather.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local path = "src/shared/EnvironmentProfiles.luau"
local P = luau.load(fs.readFile(path), { debugName = path, environment = { Color3 = roblox.Color3, Vector3 = roblox.Vector3 } })()
local L, SLOT = P.Living, P.Clock.SlotLength

-- 1. Off: the dice fall as they did before Storm and Fog joined the list (these rows were worked out outside the game's code).
check("the switch is off", L.Enabled == false)
local function row(region, n)
	local out = {}
	for slot = 0, n - 1 do
		local mix = P.weatherMix(region, slot * SLOT + SLOT * 0.5)
		for state, w in mix do if w == 1 then table.insert(out, string.sub(state, 1, 2)) end end
	end
	return table.concat(out, " ")
end
check("off: Bellwood", row("Forest", 24) == "Cl Cl Ov Ov Ra Ra Cl Cl Cl Ov Ov Ra Ra Ra Cl Cl Cl Ov Ov Ra Ra Ra Cl Cl")
check("off: Frostmere", row("Snowfields", 24) == "Sn Cl Cl Ov Ov Sn Sn Sn Sn Cl Cl Ov Sn Sn Sn Sn Cl Cl Ov Ov Sn Sn Sn Sn")
check("off: Ashen Stair", row("MountainAscent", 24) == "Ov Sn Sn Sn Cl Cl Cl Ov Ov Sn Sn Sn Cl Cl Ov Ov Sn Sn Sn Cl Cl Cl Ov Ov")
check("off: no living weather, no strikes", P.weatherAt({ Forest = 1 }, 1000) == nil and #P.strikes("Forest", 0, 1e5) == 0)

L.Enabled = true
-- 2. On: the story in order, the dry regions dry.
check("on: Bellwood tells its story", row("Forest", 14) == "Cl Ov Ov Ra St St Cl Cl Cl Ov Ra Ra St Fo")
for _, region in { "GoldenRavine", "AridBasin" } do
	local wet = false
	for slot = 0, 400 do wet = wet or P.weatherAt({ [region] = 1 }, slot * SLOT + 100).Wet > 0 end
	check("on: " .. region .. " never gets wet", not wet)
end

-- 3. Nothing jumps, and the shares stay whole, through 60 slots of every region.
local function sum(m) local s = 0; for _, v in m do s += v end; return s end
for _, region in { "Forest", "Snowfields", "MountainAscent", "AridBasin", "GoldenRavine" } do
	local last, worst, whole = nil, 0, true
	for t = 0, 60 * SLOT, 0.5 do
		local at = P.weatherAt({ [region] = 1 }, t)
		whole = whole and math.abs(sum(at.Sky) - 1) < 1e-9 and math.abs(sum(at.Light) - 1) < 1e-9
		for _, v in at.Fall do whole = whole and v >= 0 and v <= 1 end
		if last then
			worst = math.max(worst, math.abs(at.Wet - last.Wet))
			for _, part in { "Sky", "Light", "Fall" } do
				for k, v in at[part] do worst = math.max(worst, math.abs(v - (last[part][k] or 0))) end
				for k, v in last[part] do worst = math.max(worst, math.abs(v - (at[part][k] or 0))) end
			end
		end
		last = at
	end
	check(region .. ": shares sum to one", whole)
	check(string.format("%s: no jump (worst %.3f in half a second)", region, worst), worst < 0.03)
end

-- The colour of the clouds does not jump either, also where two regions with different weather meet.
for _, pair in { { "Forest", "Snowfields" }, { "Forest", "MountainAscent" }, { "Forest", "GoldenRavine" } } do
	local W, seen, last, most = { [pair[1]] = 0.5, [pair[2]] = 0.5 }, nil, nil, 0
	for t = 0, 24 * SLOT, 0.2 do
		seen = P.toward(seen, P.weatherAt(W, t), L.Ease * 0.2)
		local c = P.clouds({ Weights = W, Mix = seen.Sky, Time = 0 }).Color
		if last then most = math.max(most, math.abs(c.R - last.R) * 255) end
		last = c
	end
	check(string.format("clouds between %s and %s: at most %.1f of 255 in a fifth of a second", pair[1], pair[2], most), most < 4)
end

-- 4. The order of one change: slot 2 is overcast and slot 3 rain in the Bellwood; slot 5 is a storm and slot 6 clear.
local function at(t) return P.weatherAt({ Forest = 1 }, t) end
local rain = 3 * SLOT
check("coming, 30 s: the sky closes, the light has begun, nothing falls", at(rain + 30).Sky.Rain > 0.8 and at(rain + 30).Light.Rain > 0 and at(rain + 30).Light.Rain < 0.2 and (at(rain + 30).Fall.Rain or 0) == 0)
check("coming, 55 s: first drops, ground still nearly dry", at(rain + 55).Fall.Rain > 0.02 and at(rain + 55).Fall.Rain < 0.15 and at(rain + 55).Wet < 0.15)
check("coming, 110 s: full rain, soaked ground", at(rain + 110).Fall.Rain == L.Fall.Rain and at(rain + 110).Wet == 1)
check("rain grows into the storm without a pause", at(rain + SLOT + 20).Fall.Rain == L.Fall.Rain and at(rain + SLOT + 95).Fall.Rain == 1)
local clear = 6 * SLOT
check("leaving, 36 s: the drops are gone, the sky still closed, the ground wet", at(clear + 36).Fall.Rain == 0 and at(clear + 36).Sky.Storm > 0.9 and at(clear + 36).Wet > 0.99)
check("leaving, 125 s: the sky open, the ground half dry", at(clear + 125).Sky.Clear == 1 and math.abs(at(clear + 125).Wet - 0.5) < 0.01)
check("leaving: dry before the next change", at(clear + 220).Wet == 0)

-- 5. One player's view: a teleport from a storm into the dry takes the time it should, a first look none.
local storm, dry = at(4 * SLOT + 200), P.weatherAt({ AridBasin = 1 }, 200)
check("a first look is right at once", P.toward(nil, storm, 0.025) == storm)
local seen, steps, whole = storm, 0, true
while (seen.Fall.Rain or 0) > 0 or seen.Wet > 0 do
	local before = seen
	seen = P.toward(seen, dry, L.Ease * 0.2)
	steps += 1
	whole = whole and math.abs(sum(seen.Sky) - 1) < 1e-3 and math.abs((seen.Fall.Rain or 0) - (before.Fall.Rain or 0)) <= L.Ease * 0.2 + 1e-9
	if steps > 100 then break end
end
check("storm to dry in 8 s, evenly (" .. steps * 0.2 .. ")", whole and steps == 40)

-- 6. Strikes: the same for everyone however often they ask, only in a storm, 12 to 40 s apart.
local from, to = 3 * SLOT, 7 * SLOT
local all, pieces = P.strikes("Forest", from, to), {}
for t = from, to - 0.2, 0.2 do for _, s in P.strikes("Forest", t, t + 0.2) do table.insert(pieces, s) end end
local same, apart = #all == #pieces, true
for i, s in all do
	same = same and pieces[i] ~= nil and pieces[i].Time == s.Time and pieces[i].U == s.U
	if i > 1 then local gap = s.Time - all[i - 1].Time; apart = apart and gap >= 12 and gap <= 40 end
end
check("a storm has strikes (" .. #all .. ")", #all >= 15)
check("asked in small steps, the same strikes", same)
check("12 to 40 s apart", apart)
check("none before the storm has settled or after it", all[1].Time >= 4 * SLOT + L.Strike.From and all[#all].Time < 6 * SLOT)
-- They fall all over the region, not along one line, and in no fixed beat (a reader, 24 Dec: V - U was the same for all 501 of them).
local spread, beats, quarters = {}, {}, {}
for slot = 0, 400 do
	local before
	for _, s in P.strikes("Forest", slot * SLOT, (slot + 1) * SLOT) do
		spread[math.floor((s.V - s.U) % 1 * 10)] = true
		quarters[math.floor(s.U * 4) * 4 + math.floor(s.V * 4)] = true
		if before then beats[math.floor(s.Time - before)] = true end
		before = s.Time
	end
end
local function size(t) local n = 0; for _ in t do n += 1 end; return n end
check(string.format("they fall all over the region (%d of 16 parts, %d of 10 diagonals)", size(quarters), size(spread)), size(quarters) == 16 and size(spread) == 10)
check(string.format("and in no fixed beat (%d different gaps)", size(beats)), size(beats) >= 15)
check("none in the Saltreach", #P.strikes("AridBasin", 0, 50 * SLOT) == 0)

-- 7. What the light makes of it.
local function look(t, extra)
	local w = P.weatherAt({ Forest = 1 }, t)
	local input = { Weights = { Forest = 1 }, Time = 0, Mix = w.Light, Sky = w.Sky, Fall = w.Fall }
	for k, v in extra or {} do input[k] = v end
	return P.compose(input)
end
local clearLook, stormLook, fogLook = look(7 * SLOT + 200), look(4 * SLOT + 200), look(13 * SLOT + 200)
check("fog is by far the thickest air", fogLook.CB_Atmosphere.Density > stormLook.CB_Atmosphere.Density + 0.1 and stormLook.CB_Atmosphere.Density > clearLook.CB_Atmosphere.Density + 0.1)
check("a storm is darker than clear sky, never under the night floor", P.luminance(stormLook.Lighting.OutdoorAmbient) < P.luminance(clearLook.Lighting.OutdoorAmbient) and P.luminance(stormLook.Lighting.Ambient) >= P.Night.Ambient)
local _, info = look(4 * SLOT + 200)
local _, roofed = look(4 * SLOT + 200, { Sheltered = true })
local _, calm = look(4 * SLOT + 200, { Comfort = true })
check("full rain and strong wind in the storm", info.Precip.Rain == 1 and info.WindGain == P.Weather.Storm.Wind)
check("a roof keeps it out", next(roofed.Precip) == nil)
check("reduced effects keep a third of the drops", math.abs(calm.Precip.Rain - 0.35) < 1e-9)
L.Enabled = false
print(string.format("living weather: %d passed, %d failed", passed, failed))
if failed > 0 then error("living weather failed") end
