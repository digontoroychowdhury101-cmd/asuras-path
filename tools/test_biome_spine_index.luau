--!nonstrict
-- BiomeDressing.spineIndex against the full scan it replaced in the planner's corridor weight.
-- Run from the project root:  work/bin/luau/luau.exe tools/test_biome_spine_index.luau
-- For every point of a grid (cell edges and off-grid points included) over each region's real spine and over made-up spines:
-- the index returns the full scan's float exactly whenever that is within reach, and a value above reach otherwise.
local S = require("../src/shared/SliceDressing")
local B = require("../src/shared/BiomeDressing")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local function fullScan(spine, x, z)
	local dmin = math.huge
	for _, path in spine do
		local pts = path.Points
		for k = 2, #pts do
			dmin = math.min(dmin, S.segDist(pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2], x, z))
		end
	end
	return dmin
end

local function sweep(label, spine, reach)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, path in spine do
		for _, p in path.Points do
			x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
		end
	end
	local pad = reach + 200
	local idx = B.spineIndex(spine, reach)
	local points, inside, exact, above = 0, 0, 0, 0
	local function probe(x, z)
		points += 1
		local want, got = fullScan(spine, x, z), idx(x, z)
		if want <= reach then
			inside += 1
			if got == want then exact += 1 end
		elseif got > reach then
			above += 1
		end
	end
	-- an off-grid lattice, then every 64 stud cell corner and edge midpoint
	for x = x0 - pad, x1 + pad, 23.7 do
		for z = z0 - pad, z1 + pad, 23.7 do
			probe(x, z)
		end
	end
	for gx = math.floor((x0 - pad) / 64), math.ceil((x1 + pad) / 64) do
		for gz = math.floor((z0 - pad) / 64), math.ceil((z1 + pad) / 64) do
			probe(gx * 64, gz * 64)
			probe(gx * 64 - 1e-9, gz * 64 + 32)
			probe(gx * 64 + 32, gz * 64 - 1e-9)
		end
	end
	check(label .. ": " .. inside .. " points within reach all exact", exact == inside)
	check(label .. ": " .. (points - inside) .. " points beyond reach all above it", above == points - inside)
	check(label .. ": the sweep reaches both sides of the reach", inside > 0 and points > inside)
	return idx, points
end

-- 1. Every region's real spine, at the planner's reach (Half + Fade + the block half diagonal)
for _, id in B.Order do
	local C = B.Defs[id].Corridor
	local spine = B.walks(id)
	check(id .. " has a spine", #spine > 0)
	sweep(id, spine, C.Half + C.Fade + 46)
end

-- 2. Made-up spines: negative coordinates, a zero-length segment, a long diagonal, a path of one point, and an empty spine
local fake = {
	{ Points = { { -3000.5, -4200.25 }, { -2800, -4100 }, { -2800, -4100 }, { -1500, -2600 } } },
	{ Points = { { 120, -60 }, { 121, 900 }, { -400, 1300 } } },
	{ Points = { { 50, 50 } } },
}
sweep("made-up spine", fake, 161)
sweep("made-up spine, small reach", fake, 12)
local empty = B.spineIndex({}, 200)
check("an empty spine is out of reach everywhere", empty(0, 0) > 200 and empty(-5000, 7000) > 200)

-- 3. Cost on the longest real spine (informational): full scan against the index over the same points
local longest, longestN = nil, -1
for _, id in B.Order do
	local n = 0
	for _, path in B.walks(id) do n += #path.Points end
	if n > longestN then longest, longestN = id, n end
end
do
	local spine, C = B.walks(longest), B.Defs[longest].Corridor
	local idx = B.spineIndex(spine, C.Half + C.Fade + 46)
	local q = {}
	for _, path in spine do
		for _, p in path.Points do
			for j = 1, 6 do table.insert(q, { p[1] + j * 37 - 120, p[2] - j * 29 + 90 }) end
		end
	end
	local t0 = os.clock()
	local a = 0
	for _, p in q do a += math.min(fullScan(spine, p[1], p[2]), 1e6) end
	local t1 = os.clock()
	local b = 0
	for _, p in q do b += math.min(idx(p[1], p[2]), 1e6) end
	local t2 = os.clock()
	print(string.format("%s: %d spine points, %d queries: full scan %.1f ms, index %.1f ms", longest, longestN, #q, (t1 - t0) * 1000, (t2 - t1) * 1000))
	check(longest .. ": the index is faster than the full scan", t2 - t1 < t1 - t0)
end

print(string.format("spine index: %d passed, %d failed", passed, failed))
if failed > 0 then error("spine index tests failed") end
