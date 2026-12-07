--!nonstrict
-- R5 region thresholds: level bands in Overworld.Regions and the sealing pillars at every main-road border crossing (RegionGates).
local fs = require("@lune/fs") -- also puts this suite in lune_compat --all
local O = require("../src/shared/Overworld")
local G = require("../src/shared/RegionGates")

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end
local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- Bands: the orchestrator's decision of 8 Dec, in order.
local decided = { Forest = { 1, 4 }, Snowfields = { 3, 5 }, GoldenRavine = { 3, 5 }, AridBasin = { 4, 6 }, MountainAscent = { 5, 7 } }
for _, id in O.RegionIds do
	local band = O.Regions[id].LevelBand
	check(id .. " has a level band", band ~= nil)
	if band then
		check(id .. " band Min <= Max", band.Min <= band.Max)
		check(id .. " band matches the decision", decided[id] ~= nil and band.Min == decided[id][1] and band.Max == decided[id][2])
	end
end
check("the Ash Colosseum has no band", O.Regions.AshColosseum.LevelBand == nil)
local B = function(id) return O.Regions[id].LevelBand.Min end
check("bands rise Bellwood < Frostmere = Amberfall < Saltreach < Ashen Stair",
	B("Forest") < B("Snowfields") and B("Snowfields") == B("GoldenRavine") and B("GoldenRavine") < B("AridBasin") and B("AridBasin") < B("MountainAscent"))

-- Sigil states.
check("L2 entering Frostmere reads ember", G.state(2, "Snowfields") == "Ember")
check("L3 entering Frostmere reads gold", G.state(3, "Snowfields") == "Gold")
check("no level attribute counts as L1", G.state(nil, "Forest") == "Gold" and G.state(nil, "AridBasin") == "Ember")
check("a region without a band never warns", G.state(1, "AshColosseum") == "Gold")

-- Power counts the forge (LEVEL_BANDS_RESEARCH_2026-12-08.md Q1): level plus the weapon's tier. The Saltreach band starts at 4.
check("power is level plus tier", G.power(3, 1) == 4 and G.power(5, 0) == 5 and G.power(nil, nil) == 1 and G.power(2, nil) == 2)
check("Saltreach: L4 with +0 reads gold", G.state(4, "AridBasin", 0) == "Gold")
check("Saltreach: L3 with +1 reads gold", G.state(3, "AridBasin", 1) == "Gold")
check("Saltreach: L3 with +0 reads ember", G.state(3, "AridBasin", 0) == "Ember")
for _, id in O.RegionIds do
	for lv = 1, 8 do
		check("no tier reads as before " .. id .. " L" .. lv, G.state(lv, id) == G.state(lv, id, 0)
			and G.state(lv, id) == (if O.Regions[id].LevelBand == nil or lv >= O.Regions[id].LevelBand.Min then "Gold" else "Ember"))
	end
end
check("boss levels decided", G.BossLevels.GrandmasterShen == 6 and G.BossLevels.TwinSentinels == 8 and G.BossLevels.SovereignWu == 9
	and G.BossLevels.AzureWyrm == 10)
check("boss levels are one frozen table", table.isfrozen(G.BossLevels))
local sigils = fs.readFile("src/client/Controllers/RegionSigils.client.luau")
check("sigils pass the forge tier", string.find(sigils, "RegionGates.state(level(), region, tier())", 1, true) ~= nil
	and string.find(sigils, 'GetAttribute("AsuraReinforce")', 1, true) ~= nil)
check("sigils reapply when the tier changes", string.find(sigils, 'GetAttributeChangedSignal("AsuraReinforce"):Connect(applyAll)', 1, true) ~= nil)

-- Crossings: all five main-road borders, each once.
local want = { "AridBasin_MountainAscent", "Forest_GoldenRavine", "Forest_Snowfields", "GoldenRavine_AridBasin", "Snowfields_MountainAscent" }
local crossings = G.crossings()
local ids = {}
for _, c in crossings do table.insert(ids, c.Id) end
check("five crossings: " .. table.concat(ids, ", "), #crossings == 5 and table.concat(ids, ",") == table.concat(want, ","))
for _, c in crossings do
	if c.Edge ~= G.Underground[1].Edge then
		check(c.Id .. " stands inside the region it opens on", G.regionXZ(c.X, c.Z) == c.To)
	end
	check(c.Id .. " heading is a unit vector", math.abs(c.DirX ^ 2 + c.DirZ ^ 2 - 1) < 1e-6)
end

-- Pillars: two per crossing, off the road, facing the new region, clear of the barrier and the boss gates.
local pillars = G.pillars()
check("ten pillars", #pillars == 10)
local clear = G.keepClear()
check("keep-clear covers the barrier node, the summit gate and the lake gate", #clear == 3)
for _, p in pillars do
	local c = p.Crossing
	local off = dist(p.X, p.Z, c.X, c.Z)
	check(p.Id .. " stands beside the road, not on it", math.abs(off - G.Spread) < 1e-6)
	local yaw = math.rad(p.Yaw)
	local fx, fz = -math.sin(yaw), -math.cos(yaw) -- local -Z, the Ahead sigil
	check(p.Id .. " Ahead sigil faces the new region", fx * c.DirX + fz * c.DirZ > 0.999)
	check(p.Id .. " stands on terrain", p.Y == p.Y and p.Y > -500 and p.Y < 2000)
	for _, k in clear do
		check(p.Id .. " is 30 studs or more from " .. k.Id, dist(p.X, p.Z, k.X, k.Z) >= G.Clearance)
	end
end
local left, right = 0, 0
for _, p in pillars do if p.Side < 0 then left += 1 else right += 1 end end
check("each crossing has a left and a right pillar", left == 5 and right == 5)

print(string.format("region gates: %d passed, %d failed", passed, failed))
if failed > 0 then error("region gates failed") end
