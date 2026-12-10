--!nonstrict
-- Altar ids are persistent: saves hold them in unlockedAltars and activeAltar. New altars are additive only (orchestrator,
-- 8 Dec: never rename, reuse or renumber an id). This pins every id that existed before the Ossuary Forecourt altar, the
-- retired map that saves still resolve through, and the new altar's place in the route graph and off the tracker's route.
-- Run from the project root: python3 tools/lune_compat.py tools/test_altar_ids.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path)
	local e = {}
	for _, k in { "Color3", "Vector3", "Vector2", "CFrame", "Enum", "NumberRange", "NumberSequence", "ColorSequence" } do e[k] = roblox[k] end
	return luau.load(fs.readFile(path), { debugName = path, environment = e })()
end

local O = load("src/shared/Overworld.luau")

-- 1. Every overworld altar id from before 8 Dec, with its region.
local OLD = {
	Altar_MonasteryGate = "Forest", Altar_BellTerrace = "Forest", Altar_BambooShrine = "Forest", Altar_DesecratedCloister = "Forest",
	Altar_ColosseumAntechamber = "MountainAscent", Altar_RavineOverlook = "GoldenRavine", Altar_BasinCistern = "AridBasin",
	Altar_SnowRefuge = "Snowfields", Altar_MountainRefuge = "MountainAscent",
}
for id, region in OLD do
	local a = O.Altars[id]
	check("old altar kept " .. id, a ~= nil and a.Id == id and a.Region == region)
	check("old altar node kept " .. id, O.Nodes[id] ~= nil and O.Nodes[id].Kind == "altar")
end

-- 2. Retired ids still resolve to the same live altars.
local RETIRED = { Altar_SanctuaryDepths = "Altar_MonasteryGate", Altar_CelestialPagoda = "Altar_MonasteryGate", Altar_SkyCitadel = "Altar_MonasteryGate" }
for id, target in RETIRED do
	check("retired map kept " .. id, O.RetiredAltars[id] == target)
	check("retired id not reused " .. id, O.Altars[id] == nil)
end

-- 3. The campaign altars in WorldDefinitions keep their ids (read as text: the module needs the game tree).
local defs = fs.readFile("src/shared/WorldDefinitions.luau")
for _, id in { "Altar_SanctuaryBonfire", "Altar_MonasteryGate", "Altar_DesecratedCloister", "Altar_BambooShrine", "Altar_BellTerrace", "Altar_ColosseumAntechamber" } do
	check("campaign altar kept " .. id, string.find(defs, "\t" .. id .. " = {", 1, true) ~= nil and string.find(defs, 'Id = "' .. id .. '"', 1, true) ~= nil)
end

-- 4. Additive only: the live set is the old set plus the new ids below, and no new id shadows an old or retired one.
local NEW = { Altar_OssuaryForecourt = "Snowfields", Altar_CanyonShoulder = "MountainAscent" } -- M1-08: test_short_way_back
local count = 0
for id, a in O.Altars do
	count += 1
	check("altar is old or new " .. id, OLD[id] ~= nil or NEW[id] ~= nil)
	check("altar table key matches its Id " .. id, a.Id == id)
end
local expected = 0
for _ in OLD do expected += 1 end
for id, region in NEW do
	expected += 1
	check("new altar present " .. id, O.Altars[id] ~= nil and O.Altars[id].Region == region)
	check("new altar is not a retired id " .. id, RETIRED[id] == nil)
end
check("altar count is old plus new", count == expected)

-- 5. The forecourt altar: on the Forecourt pad, off the way's axis, in the graph, off the tracker's route, no pad of its own.
local f = O.Altars.Altar_OssuaryForecourt
local def = O.TerrainDef
local pad
for _, p in def.Frostmere.Pads do if p.Id == "Forecourt" then pad = p end end
check("forecourt pad found", pad ~= nil)
if f and pad then
	check("altar on the forecourt pad", math.abs(f.Placement.X - pad.X) <= pad.HX - def.Pad.AltarRadius
		and math.abs(f.Placement.Z - pad.Z) <= pad.HZ - def.Pad.AltarRadius and f.Placement.Y == pad.Y)
	local way = def.Frostmere.Way
	check("altar clear of the way's axis band", math.abs(f.Placement.Z - way.B.Z) >= way.Width / 2 + 10)
	check("spawn and exit on the pad", math.abs(f.Spawn.Z - pad.Z) <= pad.HZ and math.abs(f.Exit.X - pad.X) <= pad.HX and math.abs(f.Exit.Z - pad.Z) <= pad.HZ)
end
check("forecourt altar not on the long route", table.find(O.LongRoute, "Altar_OssuaryForecourt") == nil)
check("forecourt altar node matches", O.Nodes.Altar_OssuaryForecourt ~= nil and O.Nodes.Altar_OssuaryForecourt.Position.X == -2190
	and O.Nodes.Altar_OssuaryForecourt.Position.Z == -4766)
local linked = 0
for _, e in O.Edges do
	if e.A == "Altar_OssuaryForecourt" or e.B == "Altar_OssuaryForecourt" then
		linked += 1
		check("forecourt edge is overlaid " .. e.A .. ">" .. e.B, def.Overlaid[e.A .. ">" .. e.B] == true)
	end
end
check("forecourt altar has one edge", linked == 1)
check("forecourt altar pins no terrain", def.RoadOnly.Altar_OssuaryForecourt == true and def.RoadOnly.S1_GateTerrace == true)
local terrain = O.terrainData()
for _, p in terrain.Pads do
	check("no pad for a road-only altar " .. tostring(p.Id), p.Id ~= "Altar_OssuaryForecourt")
end
local mainRoad
for _, r in terrain.Roads do
	check("no road graded over an overlaid edge " .. r.A .. ">" .. r.B, not def.Overlaid[r.A .. ">" .. r.B])
	if r.A == "Altar_BambooShrine" and r.B == "S1_HeadwaterGorge" then mainRoad = r end
end
-- The terrace edges are overlaid because the S1 road really passes the terrace: its centreline enters the GateTerrace pad's blend.
local tp, best = nil, math.huge
for _, p in def.Frostmere.Pads do if p.Id == "GateTerrace" then tp = p end end
if mainRoad and tp then
	for _, p in mainRoad.Points do
		local dx, dz = math.max(0, math.abs(p[1] - tp.X) - tp.HX), math.max(0, math.abs(p[2] - tp.Z) - tp.HZ)
		best = math.min(best, math.sqrt(dx * dx + dz * dz))
	end
end
check("the S1 road meets the gate terrace pad", tp ~= nil and best <= tp.Blend)
check("the terrace node stands on its pad", tp ~= nil and O.Nodes.S1_GateTerrace.Position.X == tp.X and O.Nodes.S1_GateTerrace.Position.Z == tp.Z)
-- The way edge is walkable along its straight line (the way's own bed; 30 degree limit as in test_overworld_blockout).
local wa, wb, worst = O.Nodes.S1_GateTerrace.Position, O.Nodes.Altar_OssuaryForecourt.Position, 0
local n = math.ceil(math.sqrt((wb.X - wa.X) ^ 2 + (wb.Z - wa.Z) ^ 2) / 8)
for k = 1, n do
	local x0, z0 = wa.X + (wb.X - wa.X) * (k - 1) / n, wa.Z + (wb.Z - wa.Z) * (k - 1) / n
	local x1, z1 = wa.X + (wb.X - wa.X) * k / n, wa.Z + (wb.Z - wa.Z) * k / n
	worst = math.max(worst, math.abs(O.heightAt(x1, z1) - O.heightAt(x0, z0)) / math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2))
end
check("the way edge is walkable", worst <= math.tan(math.rad(30)))

print(string.format("test_altar_ids: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_altar_ids failed") end
