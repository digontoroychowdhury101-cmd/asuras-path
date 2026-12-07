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

local function roadDist(x: number, z: number, roads: { any }): number
	local best = math.huge
	for _, road in roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
			best = math.min(best, dist(x, z, a[1] + dx * t, a[2] + dz * t))
		end
	end
	return best
end

local terrain = O.terrainData()
local pad
for _, p in terrain.Pads do
	if p.Id == "FrostObservatory" then
		pad = p
		break
	end
end
assert(pad, "FrostObservatory pad missing")
check("terrace radius and minimum blend", pad.R == 165 and pad.Blend >= 90)

local byId, clearance = {}, {}
local slots, markers = 0, 0
for _, h in B.build("Snowfields", true).Heroes do
	if h.Id:match("^Obs_") then
		check(h.Id .. " is unique", byId[h.Id] == nil)
		byId[h.Id] = h
		slots += 1
	else
		table.insert(clearance, { h.Id, h, 0 })
		if h.Id:match("^IceMarker_") then markers += 1 end
	end
end
check("existing IceMarkers are included in clearance", markers >= 10)
for id, a in O.Altars do table.insert(clearance, { id, a.Placement, a.Radius }) end
for _, spot in O.EncounterSpots do table.insert(clearance, { spot.Spawn, spot.Placement, spot.Radius }) end
for _, poi in O.POIs do table.insert(clearance, { poi.Id, poi.Position, 0 }) end
for _, entry in E.sites() do table.insert(clearance, { entry.Id, entry.Site, 0 }) end

local wanted = { Pier = 6, PierSnapped = 4, Rib = 3, RibBroken = 3, Armillary = 1, Balustrade = 8 }
check("exactly 25 observatory slots", slots == 25)
for suffix, count in wanted do
	for i = 1, count do
		local id = if suffix == "Armillary" then "Obs_Armillary" else string.format("Obs_%s_%02d", suffix, i)
		local piece = "Frost_Obs_" .. suffix
		local slot = byId[id]
		check(id .. " exists and uses " .. piece, slot ~= nil and slot.Piece == piece and B.Pieces[piece] ~= nil)
	end
end

check("the pad edge is at least 40 studs from a road", roadDist(pad.X, pad.Z, terrain.Roads) - pad.R >= 40)
local function siteDist(x: number, z: number): (number, string)
	local best, name = math.huge, ""
	for _, item in clearance do
		local d = dist(x, z, item[2].X, item[2].Z) - item[3]
		if d < best then best, name = d, item[1] end
	end
	return best, name
end
local siteGap, nearest = siteDist(pad.X, pad.Z)
check(string.format("the pad edge is at least 60 studs from %s (%.2f)", nearest, siteGap - pad.R), siteGap - pad.R >= 60)

local piers = {}
for id, h in byId do
	local radius = dist(h.X, h.Z, pad.X, pad.Z)
	check(id .. " stands on the pad", radius <= pad.R and math.abs(O.heightAt(h.X, h.Z) - pad.Y) <= 1)
	check(id .. " is at least 40 studs from a road", roadDist(h.X, h.Z, terrain.Roads) >= 40)
	local gap, landmark = siteDist(h.X, h.Z)
	check(id .. " is at least 60 studs from " .. landmark, gap >= 60)

	if id:match("^Obs_Pier") then
		check(id .. " is on the 140-stud ring", math.abs(radius - 140) <= 2)
		table.insert(piers, { Slot = h, Angle = math.deg(math.atan2(h.Z - pad.Z, h.X - pad.X)), Snapped = id:match("^Obs_PierSnapped_") ~= nil })
	end
end
table.sort(piers, function(a, b) return a.Angle < b.Angle end)
local snappedStarts = 0
for i, p in piers do
	local nextPier = piers[i % #piers + 1]
	check(p.Slot.Id .. " is 36 degrees from the next pier", math.abs((nextPier.Angle - p.Angle) % 360 - 36) <= 0.5)
	if not p.Snapped and nextPier.Snapped then snappedStarts += 1 end
end
check("ten piers with one contiguous snapped sector", #piers == 10 and snappedStarts == 1)

local function forward(h: any): (number, number)
	local yaw = math.rad(h.Yaw)
	return -math.cos(yaw), math.sin(yaw) -- The import negates the model's x: the rib and rail run along local -X.
end
local function facesCentre(h: any): boolean
	local dx, dz = forward(h)
	local toX, toZ = pad.X - h.X, pad.Z - h.Z
	local dot = (toX * dx + toZ * dz) / dist(h.X, h.Z, pad.X, pad.Z)
	return dot >= math.cos(math.rad(10))
end
for i = 1, 3 do
	local rib = byId[string.format("Obs_Rib_%02d", i)]
	if rib then
		local dx, dz = forward(rib)
		check(rib.Id .. " faces within 10 degrees of the centre", facesCentre(rib))
		local mounted = false
		for _, p in piers do
			local px, pz = forward(p.Slot)
			if not p.Snapped and dist(rib.X, rib.Z, p.Slot.X + 5.2 * px, p.Slot.Z + 5.2 * pz) <= 0.1
				and math.abs((rib.Y - rib.Sink) - (p.Slot.Y - p.Slot.Sink) - 59.2) <= 0.1 then
				mounted = true
			end
		end
		check(rib.Id .. " starts at an intact pier's bronze springer", mounted)
		check(rib.Id .. " brings its crown within 6 studs of the centre", dist(rib.X + 140 * dx, rib.Z + 140 * dz, pad.X, pad.Z) <= 6)
	end

	local broken = byId[string.format("Obs_RibBroken_%02d", i)]
	if broken then
		check(broken.Id .. " faces within 10 degrees of the centre", facesCentre(broken))
		local closest = math.huge
		local collapsed = false
		for _, p in piers do
			local d = dist(broken.X, broken.Z, p.Slot.X, p.Slot.Z)
			if d < closest then closest, collapsed = d, p.Snapped end
		end
		check(broken.Id .. " lies beside a snapped pier", collapsed and closest <= 25)
	end
end

for _, name in { "Frost_Obs_Pier", "Frost_Obs_PierSnapped" } do
	local piece = B.Pieces[name]
	if piece then
		local solid = 0
		for _, primitive in piece.Sil do
			if piece.Subs[primitive.Sub].Collide then
				solid += 1
				check(name .. " uses a 15-by-15 stone collider", piece.Subs[primitive.Sub].Name == "Stone"
					and math.abs(primitive.W * piece.Size[1] - 15) <= 0.01 and math.abs(primitive.D * piece.Size[3] - 15) <= 0.01)
			end
		end
		check(name .. " only has one collidable primitive", solid == 1)
	end
end

-- The builder seats each model by its bounding-box foot centre, which lies along the rib or rail from the slot origin.
local silhouetteX = { Frost_Obs_Rib = 69.79, Frost_Obs_RibBroken = 16.17, Frost_Obs_Balustrade = 7.9 }
for _, pl in B.plan("Snowfields", true).Placements do
	local slot, offset = byId[pl.Id], silhouetteX[pl.Piece]
	if slot and offset then
		local dx, dz = forward(slot)
		check(pl.Id .. " is seated by its foot centre", dist(pl.X, pl.Z, slot.X + offset * dx, slot.Z + offset * dz) < 0.01)
		if pl.Piece == "Frost_Obs_Rib" then
			local cx, cz = pl.X + (140 - offset) * dx, pl.Z + (140 - offset) * dz
			check(pl.Id .. " crown lands within 15 studs of the centre as built", dist(cx, cz, pad.X, pad.Z) <= 15)
		end
	end
end

local armillary = byId.Obs_Armillary
if armillary then
	local offset = dist(armillary.X, armillary.Z, pad.X, pad.Z)
	check("the armillary sits 30 to 50 studs off centre", offset >= 30 and offset <= 50)
end
for i = 1, 8 do
	local rail = byId[string.format("Obs_Balustrade_%02d", i)]
	if rail then
		check(rail.Id .. " follows the terrace edge", math.abs(dist(rail.X, rail.Z, pad.X, pad.Z) - 155) <= 2)
		local nextRail = byId[string.format("Obs_Balustrade_%02d", i % 8 + 1)]
		if nextRail then
			local dx, dz = forward(rail)
			local gap = dist(rail.X + 16 * dx, rail.Z + 16 * dz, nextRail.X, nextRail.Z)
			check(rail.Id .. " reaches the next rail or the arc gap", if i % 4 == 0 then gap > 16 else gap <= 0.1)
		end
	end
end

local rimSlope, radialSlope, rimHeightGap = 0, 0, 0
for degree = 0, 359 do
	local angle = math.rad(degree)
	local dx, dz = math.cos(angle), math.sin(angle)
	local rim = O.heightAt(pad.X + pad.R * dx, pad.Z + pad.R * dz)
	local previous = rim
	rimHeightGap = math.max(rimHeightGap, math.abs(rim - pad.Y))
	for r = pad.R + 1, pad.R + 80 do
		local h = O.heightAt(pad.X + r * dx, pad.Z + r * dz)
		radialSlope = math.max(radialSlope, math.abs(h - previous))
		previous = h
	end
	rimSlope = math.max(rimSlope, math.abs(previous - rim) / 80)
end
check("the full rim stays level with the pad", rimHeightGap <= 1)
check(string.format("rim slope %.4f and steepest radial step %.4f are under 0.35", rimSlope, radialSlope), rimSlope < 0.35 and radialSlope < 0.35)

print(string.format("frostmere observatory: %d passed, %d failed", passed, failed))
if failed > 0 then error("frostmere observatory failed") end
