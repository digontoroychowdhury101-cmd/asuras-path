--!nonstrict
-- Regression for the map greybox fixes (src/shared/MapGreybox.luau; creator, 9 Dec 2026). Run from the project root:
--   work/bin/luau/luau.exe tools/test_map_greybox.luau
-- Pure checks: every fix stands in its region and the frame, beside the leg it serves, off the road (a gate straddles it with
-- the road clear between its towers), on ground flat enough that no block floats or buries, and clear of altars, nodes,
-- POIs, caches, lore, rings and encounters.
local O = require("../src/shared/Overworld")
local G = require("../src/shared/MapGreybox")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local D = O.terrainData()
local HALF = O.TerrainDef.Road.Half
local roadSegs, legSegs = {}, {}
for _, r in D.Roads do
	for k = 2, #r.Points do table.insert(roadSegs, { r.Points[k - 1], r.Points[k] }) end
	local segs = {}
	for k = 2, #r.Points do table.insert(segs, { r.Points[k - 1], r.Points[k] }) end
	legSegs[r.A .. ">" .. r.B], legSegs[r.B .. ">" .. r.A] = segs, segs
end
local function segDist(x, z, segs)
	local best = math.huge
	for _, s in segs do
		local a, b = s[1], s[2]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / math.max(dx * dx + dz * dz, 1e-6), 0, 1)
		best = math.min(best, math.sqrt((x - a[1] - t * dx) ^ 2 + (z - a[2] - t * dz) ^ 2))
	end
	return best
end

-- Points a fix must not sit on.
local points = {}
local function add(kind, p) if p then table.insert(points, { kind = kind, x = p.X, z = p.Z }) end end
for id, a in O.Altars do add("altar " .. id, a.Placement or a.Position) end
for id, n in O.Nodes do add("node " .. id, n.Position) end
for _, p in O.POIs do add("poi " .. p.Id, p.Position) end
for id, c in O.Caches do add("cache " .. id, c.Position) end
for id, l in O.Lore do add("lore " .. id, l.Position) end
for id, r in O.Rings do add("ring " .. id, r) end
for _, s in O.EncounterSpots do add("encounter " .. s.Spawn, s.Placement) end

local edges = {}
for _, e in O.Edges do edges[e.A .. ">" .. e.B], edges[e.B .. ">" .. e.A] = e, e end

local corners = G.corners
local LINE_LEG, LINE_RELIEF, ROAD_CLEAR = 240, 30, 40 -- the aqueduct line (fixes with Line = true)

local seen = {}
for _, f in G.Fixes do
	check(f.Id .. " id unique", not seen[f.Id]); seen[f.Id] = true
	local bounds = O.Regions[f.Region] and O.Regions[f.Region].Bounds
	check(f.Id .. " region exists", bounds ~= nil)
	if bounds then
		check(f.Id .. " inside its region", math.abs(f.X - bounds.Center.X) <= bounds.Size.X / 2 and math.abs(f.Z - bounds.Center.Z) <= bounds.Size.Z / 2)
	end
	check(f.Id .. " leg is a route edge", edges[f.Leg] ~= nil)
	check(f.Id .. " has blocks", #f.Boxes > 0)
	-- Beside its leg: within 120 of the leg's road, or of the straight line for a shortcut (no road is carved for one).
	local leg = legSegs[f.Leg]
	if not leg then
		local a, b = f.Leg:match("(.-)>(.*)")
		local na, nb = O.Nodes[a] or O.Altars[a], O.Nodes[b] or O.Altars[b]
		local pa, pb = na and (na.Position or na.Placement), nb and (nb.Position or nb.Placement)
		if pa and pb then leg = { { { pa.X, pa.Z }, { pb.X, pb.Z } } } end
	end
	local dLeg = leg and segDist(f.X, f.Z, leg) or math.huge
	check(f.Id .. " beside its leg (" .. math.floor(dLeg) .. ")", dLeg <= (if f.Line then LINE_LEG else 120))
	-- Off every road (box footprints clear of the carved road by 4), unless it is a gate the road passes through.
	local minRoad, lo, hi = math.huge, math.huge, -math.huge
	for _, b in f.Boxes do
		for _, p in corners(f, b) do
			minRoad = math.min(minRoad, segDist(p[1], p[2], roadSegs))
			local h = O.heightAt(p[1], p[2])
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
	end
	if f.OnLandmark then
		-- on the landmark it crowns: no road, relief or clearance rule
	elseif f.Straddles then
		check(f.Id .. " road runs through the gate (" .. math.floor(segDist(f.X, f.Z, roadSegs)) .. ")", segDist(f.X, f.Z, roadSegs) <= 10)
		local towersClear = true
		for _, b in f.Boxes do
			if b[5] >= 40 then -- the towers: inner faces clear the road's half width by 2
				local inner = math.abs(b[1]) - b[4] / 2
				towersClear = towersClear and inner >= HALF + 2
			end
		end
		check(f.Id .. " towers clear the road", towersClear)
	else
		check(f.Id .. " off the road (" .. math.floor(minRoad) .. ")", minRoad >= HALF + 4)
	end
	-- Ground relief under the whole fix: blocks neither float nor bury (Sink seats them).
	if f.Line or f.Stepped then
		-- a run of the aqueduct (or a gate's curtain walls) steps down a slope, so the limit is on the ground under each block
		local worst = 0
		for _, b in f.Boxes do
			if G.lift(b) <= 0.5 then
				local blo, bhi = math.huge, -math.huge
				for _, p in corners(f, b) do
					local h = O.heightAt(p[1], p[2])
					blo, bhi = math.min(blo, h), math.max(bhi, h)
				end
				worst = math.max(worst, bhi - blo)
			end
		end
		local limit = if f.Line then LINE_RELIEF else 20
		check(f.Id .. " ground relief under one block " .. math.floor(worst) .. " <= " .. limit, worst <= limit)
	elseif not f.OnLandmark then
		-- place() grows each ground block by the relief under it, so a steep site gives tall plinths: 14 at most, 20 for a gate
		-- the road climbs through.
		local limit = if f.Straddles then 20 else 14
		check(f.Id .. " ground relief " .. math.floor(hi - lo) .. " <= " .. limit, hi - lo <= limit)
	end
	-- Clear of gameplay points.
	local nearest, kind = math.huge, ""
	for _, p in points do
		local d = math.sqrt((f.X - p.x) ^ 2 + (f.Z - p.z) ^ 2)
		if d < nearest then nearest, kind = d, p.kind end
	end
	if not f.OnLandmark then
		check(f.Id .. " clear of " .. kind .. " (" .. math.floor(nearest) .. ")", nearest >= 40)
	end
	print(string.format("%-20s leg %4.0f road %5.0f relief %4.1f nearest %s %.0f", f.Id, dLeg, minRoad, hi - lo, kind, nearest))
end
for _, item in { "A1", "A2", "A3", "A4", "A5", "A6", "B2", "B3", "B5", "C1", "D1", "D2", "D3", "E0", "E1", "E2", "E3", "E4", "E5", "E6", "E7", "E8", "E9", "E10", "E11", "E12" } do
	local any = false
	for _, f in G.Fixes do any = any or f.Item == item end
	check("fix " .. item .. " has blocks", any)
end

-- place(): every ground block reaches down to the base (the lowest footprint ground less Sink), so none floats, and up
-- past the drawn surface over its own highest ground, so none is lost on the uphill side.
for _, f in G.Fixes do
	if f.OnLandmark then continue end
	local placed = G.place(f, O.heightAt)
	check(f.Id .. " placed every box", #placed == #f.Boxes)
	local floats, buried = false, nil
	for i, p in placed do
		local b = f.Boxes[i]
		if G.lift(b) <= 0.5 then -- a ground block (tilted slabs by their tilted extent)
			floats = floats or (p.Y - (b[2] - G.lift(b)) - (p.SY - b[5]) / 2) > O.heightAt(p.X, p.Z) + 0.01
			if (b[7] or 0) == 0 then
				-- and it shows: its top clears the drawn surface over the highest ground under its own footprint
				local hi = -math.huge
				for _, c in G.corners(f, b) do
					hi = math.max(hi, O.heightAt(c[1], c[2]))
				end
				if p.Y + p.SY / 2 < hi + G.Surface + 1 then
					buried = i
				end
			end
		end
	end
	check(f.Id .. " no ground block floats", not floats)
	check(f.Id .. " every ground block shows" .. (if buried then " (box " .. buried .. " buried)" else ""), buried == nil)
end
local GAP_CELLS = { { -7300, -6700 }, { -7500, -6500 }, { -7700, -6300 }, { -7500, -6300 }, { -7700, -6100 }, { -8300, -5900 }, { -7900, -5900 }, { -7700, -5900 }, { -8300, -5700 }, { -8300, -5500 }, { -8300, -5300 }, { -8100, -5100 }, { -8100, -4900 }, { -8100, -4700 }, { -7900, -4700 }, { -7700, -4700 }, { -8100, -4500 }, { -7700, -4500 }, { -7300, -4500 }, { -7100, -4500 }, { -8700, -4300 }, { -8500, -4300 }, { -8300, -4300 }, { -6700, -4300 }, { -8700, -4100 }, { -8300, -4100 }, { -8700, -3900 }, { -8300, -3900 }, { -8700, -3700 }, { -8300, -3700 }, { -8500, -3500 }, { -8300, -3500 }, { -8300, -3300 } } -- cell centres

-- The aqueduct (items E0..E12). Its blocks are checked one by one, because a run is long and its origin says little.
local function inBox(f, b, x, z) -- is (x, z) under the footprint of box b
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local ox, oz = x - f.X, z - f.Z
	local lx, lz = ox * c - oz * s, ox * s + oz * c
	return math.abs(lx - b[1]) <= b[4] / 2 and math.abs(lz - b[3]) <= b[6] / 2
end
local function edgeDist(f, b, x, z) -- from (x, z) to the nearest edge of box b's footprint
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local ox, oz = x - f.X, z - f.Z
	local lx, lz = ox * c - oz * s, ox * s + oz * c
	return math.sqrt(math.max(math.abs(lx - b[1]) - b[4] / 2, 0) ^ 2 + math.max(math.abs(lz - b[3]) - b[6] / 2, 0) ^ 2)
end
local cellHas = {}
for _, f in G.Fixes do
	if f.Item:sub(1, 1) ~= "E" then continue end
	local bounds = O.Regions[f.Region].Bounds
	local placed = G.place(f, O.heightAt)
	local offRoad, inRegion, clearPts, overRoad = true, true, true, math.huge
	for i, b in f.Boxes do
		local p = placed[i]
		local ground = G.lift(b) <= 0.5
		-- every block that stands on the ground keeps off every road, in a gate fix too
		if ground or not f.Straddles then
			for _, c in corners(f, b) do offRoad = offRoad and segDist(c[1], c[2], roadSegs) >= HALF + 4 end
		end
		if ground then
			inRegion = inRegion and math.abs(p.X - bounds.Center.X) <= bounds.Size.X / 2 and math.abs(p.Z - bounds.Center.Z) <= bounds.Size.Z / 2
		end
		for _, q in points do
			clearPts = clearPts and edgeDist(f, b, q.x, q.z) >= 40
		end
		if f.Straddles and not ground and inBox(f, b, f.X, f.Z) then
			overRoad = math.min(overRoad, p.Y - p.SY / 2 - (O.heightAt(f.X, f.Z) + G.Surface))
		end
		-- what a cell needs: three blocks, or one that shows 40 above its own ground, or one 60 long
		local key = math.floor(p.X / 200) .. "," .. math.floor(p.Z / 200)
		local hi = -math.huge
		for _, c in corners(f, b) do hi = math.max(hi, O.heightAt(c[1], c[2])) end
		local big = (ground and p.Y + p.SY / 2 - (hi + G.Surface) >= 40) or math.max(p.SX, p.SZ) >= 60
		cellHas[key] = (cellHas[key] or 0) + (if big then 3 else 1)
	end
	check(f.Id .. " every standing block is off the road", offRoad)
	check(f.Id .. " every standing block is in " .. f.Region, inRegion)
	check(f.Id .. " every block is clear of gameplay points", clearPts)
	if f.Straddles then check(f.Id .. " clears the road by " .. math.floor(overRoad) .. " >= " .. ROAD_CLEAR, overRoad >= ROAD_CLEAR) end
end
-- Coverage: each cell of the foothills gap the line was drawn to fill holds real mass (a fix origin alone does not count).
local filled = 0
for _, c in GAP_CELLS do
	local n = cellHas[math.floor(c[1] / 200) .. "," .. math.floor(c[2] / 200)] or 0
	if n >= 3 then filled += 1 else print("aqueduct leaves cell " .. c[1] .. ", " .. c[2] .. " empty") end
end
check("aqueduct fills " .. filled .. " of " .. #GAP_CELLS .. " gap cells", filled == #GAP_CELLS)

print(string.format("map greybox: %d passed, %d failed", passed, failed))
if failed > 0 then error("map greybox checks failed") end
