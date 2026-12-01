--!nonstrict
-- Unit check for Overworld.routeFace (route markers, win-132). Run from the project root:
--   work/bin/luau/luau.exe tools/test_route_face.luau
-- Four roads, 5 sample points per side at 15 to 30 studs off the centre line (40 cases). For each case:
-- the yaw must point local +Z at the true nearest road point (found by brute force over 0.25-stud steps of
-- every segment, not by routeFace's maths) within 1 degree; fall >= 0 and equals the largest drop below
-- heightAt over the sx by sz footprint (8 points) within 0.01. An unknown key must raise an error.
require("../src/shared/WorldDefinitions")
local O = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local D = O.terrainData()
local roads = D.Roads
assert(#roads >= 4, "test_route_face: need at least 4 roads")

-- Four distinct roads spread across the list, each with at least one segment.
local picked = {}
for k = 1, 4 do
	local idx = math.max(1, math.floor(#roads * k / 5))
	local r = roads[idx]
	assert(#r.Points >= 2, "test_route_face: road has fewer than 2 points")
	table.insert(picked, r)
end

local SX, SZ = 6, 4
local OFFSETS = { 15, 18.75, 22.5, 26.25, 30 }
local cases = 0

local function wrap(deg: number): number
	local d = (deg + 180) % 360 - 180
	return d
end

for _, r in picked do
	local key = r.A .. ">" .. r.B
	local pts = r.Points
	-- Mid-road anchor: the midpoint of the middle segment, with its unit normal.
	local m = math.clamp(math.floor(#pts / 2), 1, #pts - 1)
	local p, q = pts[m], pts[m + 1]
	local mx, mz = (p[1] + q[1]) / 2, (p[2] + q[2]) / 2
	local dx, dz = q[1] - p[1], q[2] - p[2]
	local len = math.sqrt(dx * dx + dz * dz)
	local nx, nz = -dz / len, dx / len

	for _, side in { 1, -1 } do
		for _, off in OFFSETS do
			local x = mx + side * nx * off
			local z = mz + side * nz * off
			cases += 1

			-- Brute force: nearest point on the road, walking every segment in 0.25-stud steps.
			local bestD2, tx, tz = math.huge, x, z
			for k = 2, #pts do
				local a, b = pts[k - 1], pts[k]
				local sl = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
				local n = math.max(1, math.ceil(sl / 0.25))
				for i = 0, n do
					local t = i / n
					local px, pz = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
					local d2 = (px - x) ^ 2 + (pz - z) ^ 2
					if d2 < bestD2 then bestD2, tx, tz = d2, px, pz end
				end
			end
			local trueYaw = math.deg(math.atan2(tx - x, tz - z))

			local yaw, fall = O.routeFace(key, x, z, SX, SZ)
			local yawErr = math.abs(wrap(yaw - trueYaw))
			local tag = string.format("%s @(%.1f,%.1f) off %+.2f", key, x, z, side * off)
			check("yaw within 1 deg: " .. tag .. string.format(" (got %.2f, want %.2f)", yaw, trueYaw), yawErr <= 1)

			-- Footprint: 8 points (corners and edge midpoints), rotated by the returned yaw.
			local rad = math.rad(yaw)
			local cs, sn = math.cos(rad), math.sin(rad)
			local h0 = O.heightAt(x, z)
			local maxDrop = 0
			for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
				local lx, lz = c[1] * SX / 2, c[2] * SZ / 2
				local wx, wz = x + lx * cs + lz * sn, z - lx * sn + lz * cs
				maxDrop = math.max(maxDrop, h0 - O.heightAt(wx, wz))
			end
			check("fall >= 0: " .. tag, fall >= 0)
			check("fall matches footprint: " .. tag .. string.format(" (got %.3f, want %.3f)", fall, maxDrop), math.abs(fall - maxDrop) <= 0.01)
		end
	end
end

check("40 cases", cases == 40)

-- Unknown key must raise.
do
	local ok = pcall(O.routeFace, "NoSuchRoad>Nowhere", 0, 0, SX, SZ)
	check("unknown key raises", ok == false)
end

print(string.format("test_route_face: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_route_face checks failed") end
