-- Expansion M1-08 (EX-04): each new arena is under 40 s at run speed from an altar, measured along the graded road it uses,
-- and the altar added for it is additive only. Run: python3 tools/lune_compat.py tools/test_short_way_back.luau
local O = require("../src/shared/Overworld")
local Combat = require("../src/shared/CombatSettings")

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- 1. Existing altars keep their ids and positions (placement and exit), exactly as before this card.
local OLD = {
	Altar_MonasteryGate = { -2200, 60, -1400, -2200, -1440 },
	Altar_BellTerrace = { -3000, 140, -2000, -2980, -2040 },
	Altar_BambooShrine = { -2600, 220, -3600, -2570, -3640 },
	Altar_DesecratedCloister = { -4400, 200, -3900, -4440, -3940 },
	Altar_ColosseumAntechamber = { -7200, 1550, -8000, -7200, -8040 },
	Altar_RavineOverlook = { -5550, 300, -3150, -5600, -3150 },
	Altar_BasinCistern = { -8100, 40, -2300, -8100, -2340 },
	Altar_SnowRefuge = { -3400, 620, -6400, -3400, -6440 },
	Altar_OssuaryForecourt = { -2190, 373, -4766, -2150, -4750 },
	Altar_MountainRefuge = { -7750, 1000, -6500, -7750, -6540 },
}
for id, p in OLD do
	local a = O.Altars[id]
	check("old altar kept " .. id, a ~= nil and a.Id == id and a.Placement.X == p[1] and a.Placement.Y == p[2] and a.Placement.Z == p[3]
		and a.Exit.X == p[4] and a.Exit.Z == p[5])
	local n = O.Nodes[id]
	check("old altar node kept " .. id, n ~= nil and n.Position.X == p[1] and n.Position.Z == p[3])
end

-- 2. The new altar: a new id, not retired, in the graph on one overlaid edge, off the tracker's route, a pad of its own,
-- and no terrain pin (a pin moves the whole inverse-distance surface, and with it every placed Y in the world).
local NEW = "Altar_CanyonShoulder"
local a, def = O.Altars[NEW], O.TerrainDef
check("new altar present", a ~= nil and a.Id == NEW and OLD[NEW] == nil and O.RetiredAltars[NEW] == nil)
check("new altar is in its region", a ~= nil and O.regionAt(a.Placement.X, a.Placement.Y, a.Placement.Z) == a.Region)
check("new altar node matches", a ~= nil and O.Nodes[NEW] ~= nil and O.Nodes[NEW].Position.X == a.Placement.X
	and O.Nodes[NEW].Position.Z == a.Placement.Z and O.Nodes[NEW].Kind == "altar")
check("new altar pins no terrain", def.Unpinned[NEW] == true and not def.RoadOnly[NEW])
check("new altar not on the long route", table.find(O.LongRoute, NEW) == nil)
local linked = 0
for _, e in O.Edges do
	if e.A == NEW or e.B == NEW then
		linked += 1
		check("new altar edge is overlaid " .. e.A .. ">" .. e.B, def.Overlaid[e.A .. ">" .. e.B] == true)
	end
end
check("new altar has one edge", linked == 1)
local terrain = O.terrainData()
local pinned = false
for i = 1, terrain.n do
	if a and terrain.px[i] == a.Placement.X and terrain.pz[i] == a.Placement.Z then pinned = true end
end
check("no terrain pin at the new altar", a ~= nil and not pinned)
local pad = false
for _, p in terrain.Pads do if p.Id == NEW then pad = true end end
check("new altar has a pad", pad)
if a then
	check("new altar on its pad's ground", math.abs(O.heightAt(a.Placement.X, a.Placement.Z) - a.Placement.Y) <= 0.5)
	check("new exit on the ground", math.abs(O.heightAt(a.Exit.X, a.Exit.Z) - (a.Exit.Y - 3)) <= 2)
end

-- 3. Walk times. Each arena names its altar and the graded road between them; a walk is the straight leg from the altar
-- to its nearest road point, along the road, and the straight leg from the road to the arena. Each straight leg must be
-- walkable (30 degrees, as in test_overworld_blockout).
-- shortcut: assumes an unbroken sprint, but stamina (100, 9 a second) makes a held-key run about 8% slower; the Play probe
-- (tools/probes/m1_08_short_way_back.luau) records the real time, so trust it over this figure near 40 s.
local SPEED = Combat.Movement.SprintSpeed
local function roadOf(key: string)
	for _, r in terrain.Roads do
		if r.A .. ">" .. r.B == key then return r end
	end
	return nil
end
local function onRoad(r, x: number, z: number): (number, number, number, number)
	local cum, best, bk = 0, math.huge, 1
	local along = { 0 }
	for k = 2, #r.Points do
		cum += math.sqrt((r.Points[k][1] - r.Points[k - 1][1]) ^ 2 + (r.Points[k][2] - r.Points[k - 1][2]) ^ 2)
		along[k] = cum
	end
	for k, q in r.Points do
		local d = math.sqrt((q[1] - x) ^ 2 + (q[2] - z) ^ 2)
		if d < best then best, bk = d, k end
	end
	return along[bk], best, r.Points[bk][1], r.Points[bk][2]
end
local function walkable(x0: number, z0: number, x1: number, z1: number): boolean
	local n = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / 8))
	for k = 1, n do
		local ax, az = x0 + (x1 - x0) * (k - 1) / n, z0 + (z1 - z0) * (k - 1) / n
		local bx, bz = x0 + (x1 - x0) * k / n, z0 + (z1 - z0) * k / n
		local run = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
		if math.abs(O.heightAt(bx, bz) - O.heightAt(ax, az)) / run > math.tan(math.rad(30)) then return false end
	end
	return true
end
local ARENAS = {
	{ Id = "GraveRobberCaptain", Altar = NEW, Road = "B5_Canyon>M1_PassFoot" },
	{ Id = "DeserterQuartermaster", Altar = NEW, Road = "B5_Canyon>M1_PassFoot" },
	{ Id = "TollCaptain", Altar = "Altar_BasinCistern", Road = "Altar_BasinCistern>B6_DuneRuin" },
}
for _, row in ARENAS do
	local boss, altar, r = O.Minibosses[row.Id], O.Altars[row.Altar], roadOf(row.Road)
	check(row.Id .. ": arena, altar and road exist", boss ~= nil and altar ~= nil and r ~= nil)
	if boss and altar and r then
		local p, q = boss.Placement, altar.Placement
		local la, da, ax, az = onRoad(r, q.X, q.Z)
		local lb, db, bx, bz = onRoad(r, p.X, p.Z)
		local seconds = (da + math.abs(la - lb) + db) / SPEED
		print(string.format("  %s from %s: %.1f s (off %.0f, along %.0f, off %.0f)", row.Id, row.Altar, seconds, da, math.abs(la - lb), db))
		check(row.Id .. ": under 40 s at run speed", seconds < 40)
		check(row.Id .. ": altar leg walkable", walkable(q.X, q.Z, ax, az))
		check(row.Id .. ": arena leg walkable", walkable(bx, bz, p.X, p.Z))
	end
end

print(string.format("test_short_way_back: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_short_way_back failed") end
