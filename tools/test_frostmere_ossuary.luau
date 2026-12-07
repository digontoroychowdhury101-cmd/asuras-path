--!nonstrict
local O = require("../src/shared/Overworld")
local B = require("../src/shared/BiomeDressing")
local E = require("../src/shared/EasterEggs")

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

local function segDist(ax: number, az: number, bx: number, bz: number, x: number, z: number): number
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
	return dist(x, z, ax + dx * t, az + dz * t)
end

local expected = {
	Ossuary_BellTower = { "Frost_OssuaryBellTower", 34, 226267 },
	Ossuary_GreatBell = { "Frost_OssuaryGreatBell", 2, 2404 },
	Ossuary_MourningBell = { "Frost_OssuaryMourningBell", 2, 1392 },
}
local plan = B.plan("Snowfields", true)
local slots, count = {}, 0
for _, h in plan.Placements do
	if expected[h.Id] then
		slots[h.Id] = h
		count += 1
	end
end
check("exactly three Ossuary slots", count == 3)
for id, row in expected do
	local slot, piece = slots[id], B.Pieces[row[1]]
	check(id .. " is a hero slot at a fixed elevation", slot ~= nil and slot.Piece == row[1] and slot.Kind == "Hero"
		and (if id == "Ossuary_BellTower" then slot.Fixed == true else slot.Hang == true) and slot.Landmark == true and slot.Scale == 1)
	check(row[1] .. " matches manifest sub and triangle counts", piece ~= nil and piece.MeshParts == row[2] and piece.Tris == row[3])
end

local tower
for _, h in plan.Build.Heroes do
	if h.Id == "Ossuary_BellTower" then tower = h end
end
local towerPlan, great, mourning = slots.Ossuary_BellTower, slots.Ossuary_GreatBell, slots.Ossuary_MourningBell
if tower and towerPlan and great and mourning then
	local base = tower.Y - tower.Sink
	local yaw = math.rad(tower.Yaw)
	local c, s = math.cos(yaw), math.sin(yaw)
	local function worldXZ(x: number, z: number): (number, number)
		return tower.X + x * c + z * s, tower.Z - x * s + z * c
	end
	local corners = {}
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	-- The import negates the model's x and z: the glTF box (x -88.34..86.83, z -134.37..78) lands on these local spans.
	for _, x in { -86.83, 88.34 } do
		for _, z in { -78, 134.37 } do
			local wx, wz = worldXZ(x, z)
			table.insert(corners, { wx, wz })
			x0, x1 = math.min(x0, wx), math.max(x1, wx)
			z0, z1 = math.min(z0, wz), math.max(z1, wz)
		end
	end
	check("all three fronts face west", math.abs(c) < 1e-6 and s > 0 and great.Yaw == tower.Yaw and mourning.Yaw == tower.Yaw)
	check("tower base is between 372 and 376", base >= 372 and base <= 376)
	check("builder uses the tower's bounding-box foot", dist(towerPlan.X, towerPlan.Z, (x0 + x1) / 2, (z0 + z1) / 2) < 0.01
		and math.abs(towerPlan.Y - towerPlan.Sink - (base - 3)) < 0.01)
	local porchX, porchZ = worldXZ(0, -68)
	check("mourning bell is on the west porch", mourning.X < tower.X and dist(mourning.X, mourning.Z, porchX, porchZ) < 0.01)
	check("mourning bell lip is within 12 studs of base plus 9", math.abs(mourning.Y - mourning.Sink - (base + 9)) <= 12)
	local greatHeight = great.Y - great.Sink - base
	check("great bell lip is 267 to 295 studs above the shaft base", greatHeight >= 267 and greatHeight <= 295
		and dist(great.X, great.Z, tower.X, tower.Z) < 0.01)

	local function boxDist(x: number, z: number): number
		return dist(x, z, math.clamp(x, x0, x1), math.clamp(z, z0, z1))
	end

	local function segmentGap(ax: number, az: number, bx: number, bz: number): number
		local enter, leave = 0, 1
		for _, axis in { { ax, bx, x0, x1 }, { az, bz, z0, z1 } } do
			local a, b, lo, hi = table.unpack(axis)
			if b == a then
				if a < lo or a > hi then enter = math.huge end
			else
				local t0, t1 = (lo - a) / (b - a), (hi - a) / (b - a)
				enter, leave = math.max(enter, math.min(t0, t1)), math.min(leave, math.max(t0, t1))
			end
		end
		if enter <= leave then return 0 end
		local gap = math.min(boxDist(ax, az), boxDist(bx, bz))
		for _, corner in corners do gap = math.min(gap, segDist(ax, az, bx, bz, corner[1], corner[2])) end
		return gap
	end

	local terrain = O.terrainData()
	local pads = {}
	for _, pad in terrain.Pads do pads[pad.Id] = pad end
	local court, foot = pads.Frostmere_Court, pads.Frostmere_TowerFoot
	local arena = O.ReservedArenas.VenerableBaize.Arena
	local arenaGap = x0 - (arena.Center.X + arena.Size.X / 2)
	local courtGap = x0 - (court.X + court.HX)
	check(string.format("Baize's arena has its 6-stud margin (%.2f)", arenaGap), arenaGap >= 6 - 1e-6)
	check(string.format("tower clears the court pad (%.2f)", courtGap), courtGap >= -1e-6)

	local way = O.TerrainDef.Frostmere.Way
	local wayGap = segmentGap(way.A.X, way.A.Z, way.B.X, way.B.Z) - (way.Width / 2 + 1 + way.Bed)
	check(string.format("tower clears the processional way and bed (%.2f)", wayGap), wayGap > 0)
	local roadGap = math.huge
	for _, road in terrain.Roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			roadGap = math.min(roadGap, segmentGap(a[1], a[2], b[1], b[2]) - O.TerrainDef.Road.Half)
		end
	end
	check(string.format("tower clears all roads (%.2f)", roadGap), roadGap > 0 and roadGap < math.huge)

	local clearance, markers = {}, 0
	for _, h in plan.Build.Heroes do
		if expected[h.Id] then continue end
		table.insert(clearance, { h.Id, h, B.Pieces[h.Piece].Radius * h.Scale })
		if h.Id:match("^IceMarker_") then markers += 1 end
	end
	check("existing IceMarkers are included in clearance", markers >= 10)
	for id, a in O.Altars do table.insert(clearance, { id, a.Placement, a.Radius }) end
	for _, spot in O.EncounterSpots do table.insert(clearance, { spot.Spawn, spot.Placement, spot.Radius }) end
	for _, poi in O.POIs do table.insert(clearance, { poi.Id, poi.Position, 0 }) end
	for _, entry in E.sites() do
		table.insert(clearance, { entry.Id, entry.Site, dist(0, 0, entry.Site.Foot[1], entry.Site.Foot[2]) / 2 })
	end
	local siteGap, nearest = math.huge, ""
	for _, item in clearance do
		local gap = boxDist(item[2].X, item[2].Z) - item[3]
		if gap < siteGap then siteGap, nearest = gap, item[1] end
	end
	check(string.format("tower clears other heroes and sites (nearest %s, %.2f)", nearest, siteGap), siteGap > 0)

	local farCorner = 0
	for _, corner in corners do farCorner = math.max(farCorner, dist(tower.X, tower.Z, corner[1], corner[2])) end
	local cover = false
	for _, circle in plan.Build.Circles do
		if circle.X == tower.X and circle.Z == tower.Z
			and math.min(circle.Keep.Grass, circle.Keep.Shrub, circle.Keep.Tree) > farCorner then
			cover = true
			break
		end
	end
	check("the tower keep-out covers every footprint corner", cover)
	local scatter = 0
	for _, pl in plan.Build.Placements do
		if pl.Kind == "Scatter" and (pl.Class == "Grass" or pl.Class == "Shrub" or pl.Class == "Tree")
			and boxDist(pl.X, pl.Z) == 0 then
			scatter += 1
		end
	end
	check("no grass, shrub or tree scatter inside the footprint", scatter == 0)

	local overlapX = math.max(0, math.min(x1, foot.X + foot.HX) - math.max(x0, foot.X - foot.HX))
	local overlapZ = math.max(0, math.min(z1, foot.Z + foot.HZ) - math.max(z0, foot.Z - foot.HZ))
	print(string.format("REPORT tower-foot fit %s: footprint %.2f x %.2f, pad %.2f x %.2f, overlap %.2f x %.2f (X x Z studs)",
		if overlapX >= x1 - x0 and overlapZ >= z1 - z0 then "yes" else "no", x1 - x0, z1 - z0, 2 * foot.HX, 2 * foot.HZ, overlapX, overlapZ))
	print(string.format("  gaps: arena %.2f, court %.2f, processional bed %.2f, road %.2f, %s %.2f studs",
		arenaGap, courtGap, wayGap, roadGap, nearest, siteGap))
else
	check("all three Ossuary slots are available for geometry checks", false)
end

print(string.format("frostmere ossuary: %d passed, %d failed", passed, failed))
if failed > 0 then error("frostmere ossuary failed") end
