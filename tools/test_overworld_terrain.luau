--!nonstrict
-- Regression for the canonical overworld terrain (ticket 03, condition E). Run from the project root:
--   work/bin/luau/luau.exe tools/test_overworld_terrain.luau   (plain Luau CLI, ~10 s)
-- Pure checks on heightAt / surfaceAt: determinism, continuity across region borders, flat pads, road
-- grade, summit, divide ridge, materials and ragged transition bands.
local O = require("../src/shared/Overworld")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local F = O.Frame
local D = O.terrainData()
local def = O.TerrainDef
-- st9 (20 Dec): road trodden line
do
	local roads = {}
	for _, road in D.Roads do roads[road.A .. ">" .. road.B] = road.Points end
	local function section(key, x, z, dx, dz, road)
		local step = 40 / math.sqrt(dx^2 + dz^2)
		x, z = x + step * dx, z + step * dz
		-- Project the sightline onto the bend before measuring perpendicular offsets.
		local best, cx, cz, nx, nz = math.huge
		local points = roads[road]
		for i = 2, #points do
			local a, b = points[i-1], points[i]
			local u, v = b[1]-a[1], b[2]-a[2]
			local len = math.sqrt(u^2 + v^2)
			local t = math.clamp(((x-a[1])*u + (z-a[2])*v) / len^2, 0, 1)
			local px, pz = a[1]+t*u, a[2]+t*v
			local d = (px-x)^2 + (pz-z)^2
			if d < best then best, cx, cz, nx, nz = d, px, pz, -v/len, u/len end
		end
		for _, off in { 0, -5, 5, -7, 7 } do
			local xx, zz = cx + nx*off, cz + nz*off
			local h, w, channel, chasm = O.sampleAt(xx, zz)
			local _, mat, slope = O.surfaceAt(xx, zz)
			local paint = O.materialAt(xx, zz, h, slope, w, channel, chasm, true)
			local want = if off == 0 then "Mud" else "Moss" -- st10: bladeless verge (Paint.Moss = LeafyGrass)
			-- 7 studs out is on the dithered paint edge: the verge or the forest floor beyond it, never the tread
			local ok = mat == want and paint == want or (math.abs(off) == 7 and mat == "LeafyGrass" and paint == "LeafyGrass")
			check(key .. " road at " .. off .. " got " .. mat .. "/" .. paint, ok)
		end
	end
	local hut = "Altar_BellTerrace>F2_HermitHut"
	section("A", -3136, -2234, -110, -51, hut)
	section("B", -3271, -2316, 1, -137, hut)
	section("C", -2651, -1650, -92, -175, "Altar_MonasteryGate>Altar_BellTerrace")
	for road, want in { ["Altar_SnowRefuge>S5_WhitePass"] = "Slate", ["Altar_MonasteryGate>F3_RiverRavine"] = "Ground" } do
		local points = roads[road]
		local p = points[if want == "Ground" then 10 else math.ceil(#points/2)] -- River Ravine's midpoint is a grass clearing
		check(road .. " keeps " .. want, select(2, O.surfaceAt(p[1], p[2])) == want)
	end
end
do
	local hash = 0
	for x = -2328, -2072 do
		for z = -1528, -1272 do
			local bytes = string.pack("<d", O.heightAt(x, z))
			for i = 1, 8 do hash = (hash * 131 + bytes:byte(i)) % 2147483647 end
		end
	end
	-- HEAD 799a7802, all 66,049 double-precision heights in the perf-lag square.
	check("Gateway height grid unchanged", hash == 541626429)
	local compute = require("../src/server/Services/OverworldTerrainCompute")
	local leafy, changes, moss = 0, 0, 0
	for x = -2328, -2200, 128 do
		for z = -1528, -1400, 128 do
			local packed = compute.tile(O, x, z, 32, 32, 0)
			for i = compute.Header + 32 * 32 * 4, buffer.len(packed) - 2, 2 do
				if compute.Materials[buffer.readu8(packed, i) + 1] == "LeafyGrass" then leafy += 1 end
			end
			for xx = x + 2, x + 126, 4 do
				for zz = z + 2, z + 126, 4 do
					local h, road, channel, chasm = O.sampleAt(xx, zz)
					local _, canonical, slope = O.surfaceAt(xx, zz)
					local paint = O.materialAt(xx, zz, h, slope, road, channel, chasm, true)
					if (O.Paint[paint] or paint) ~= (O.Paint[canonical] or canonical) then changes += 1 end
					if paint == "Moss" then moss += 1 end
				end
			end
		end
	end
	print("Gateway heights 66049, LeafyGrass voxels", leafy, "paint changes", changes, "moss columns", moss)
	-- st10: plain LeafyGrass voxels come only from the Bellwood moss verge, which starts at the Gateway altar
	check("writer feathers Gateway paint, LeafyGrass only under the moss verge", changes > 0 and moss > 0 and leafy > 0)
end

-- Start-forest floor (12 Dec reference): the terrain paint is mossy mud and litter with grass in clumps near the Gateway, and
-- unchanged beyond the feather; the dressing's materialAt (no forTerrain) keeps its grass.
do
	local g = O.Altars[O.Gateway].Placement
	local function share(r0, r1, forTerrain)
		local mud, n = 0, 0
		for a = 0, 359, 3 do
			for r = r0, r1, 6 do
				local x, z = g.X + r * math.cos(math.rad(a)), g.Z + r * math.sin(math.rad(a))
				local h, road, channel, chasm = O.sampleAt(x, z)
				local _, canonical, slope = O.surfaceAt(x, z)
				if canonical == "Grass" or canonical == "LeafyGrass" or canonical == "Mud" then
					n += 1
					if O.materialAt(x, z, h, slope, road, channel, chasm, forTerrain) == "Mud" then mud += 1 end
				end
			end
		end
		return mud / math.max(n, 1)
	end
	local glade, wood, far, plan = share(6, 40, true), share(200, 400, true), share(620, 700, true), share(200, 400, false)
	print(string.format("start floor mud share: glade %.2f, wood %.2f, beyond feather %.2f (plan %.2f)", glade, wood, far, plan))
	check("start-forest floor is mostly mud and litter, glade lawn broken, far forest unchanged",
		glade >= 0.25 and glade <= 0.6 and wood >= 0.5 and wood <= 0.85 and plan < wood - 0.2 and math.abs(far - share(620, 700, false)) < 1e-9)
end

do
	local g, term = O.Altars[O.Gateway].Placement, O.startRelief
	for _, r in { 0, 150, 190, 680, 700 } do
		check("no start relief at radius " .. r, term(g.X + r, g.Z) == 0)
	end
	for _, p in { { -2484.1, -1946.7 }, { -2432.2, -1824.5 }, { -2540, -1606 }, { -2546, -1616 }, { -2667, -1588 } } do
		check("held start site " .. p[1], term(p[1], p[2]) == 0 and term(p[1] + 40, p[2]) == 0)
	end
	local n, sum, squares, peak, slope = 0, 0, 0, 0, 0
	for dx = -600, 600, 4 do
		for dz = -600, 600, 4 do
			local r2 = dx * dx + dz * dz
			if r2 < 300^2 or r2 > 600^2 then continue end
			local x, z = g.X + dx, g.Z + dz
			local y = term(x, z)
			n += 1
			sum += y
			squares += y * y
			peak = math.max(peak, math.abs(y))
			slope = math.max(slope, math.sqrt((term(x + 2, z) - y)^2 + (term(x, z + 2) - y)^2) / 2)
		end
	end
	local sd = math.sqrt(squares / n - (sum / n)^2)
	print(string.format("start relief max %.4f, stdev %.4f, slope %.4f", peak, sd, slope))
	check("start mounds and hollows", peak >= 3 and peak <= 10 and sd >= 1.5)
	check("start relief slope", slope <= 0.35)
	for _, road in D.Roads do
		if road.A ~= O.Gateway then continue end
		local totalGrade, bankGrade, vergeLow, vergeHigh = 0, 0, 0, 0
		local low, high, grade, cross, cut, fill, bankSlope = 0, 0, 0, 0, 0, 0, 0
		for i = 2, #road.Points do
			local p, q = road.Points[i - 1], road.Points[i]
			local dx, dz = q[1] - p[1], q[2] - p[2]
			local length = math.sqrt(dx^2 + dz^2)
			local steps = math.ceil(length)
			local prev = O.heightAt(p[1], p[2])
			for j = 1, steps do
				local x, z = p[1] + dx * j / steps, p[2] + dz * j / steps
				local h = O.heightAt(x, z)
				local r = math.sqrt((x - g.X)^2 + (z - g.Z)^2)
				if r > 190 and r < 680 then
					local change = term(x, z)
					low, high = math.min(low, change), math.max(high, change)
					grade = math.max(grade, math.abs(h - prev) * steps / length)
					for _, side in { -1, 1 } do
						local last, edge = h, h
						local offset = change
						for d = 1, def.Road.Half + 22 do
							local sx, sz = x - side * d * dz / length, z + side * d * dx / length
							local rise = term(sx, sz)
							bankGrade = math.max(bankGrade, math.abs(rise - offset))
							offset = rise
							if d > def.Road.Half + 9 then continue end
							local y = O.heightAt(sx, sz)
							if d <= def.Road.Half then
								cross = math.max(cross, math.abs(y - last))
								edge = y
							else
								local slope = math.abs(y - last)
								totalGrade = math.max(totalGrade, slope)
								if math.abs(change) >= 3 then bankSlope = math.max(bankSlope, slope) end
							end
							last = y
						end
						vergeLow, vergeHigh = math.min(vergeLow, last - edge), math.max(vergeHigh, last - edge)
						if math.abs(change) >= 3 then
							cut, fill = math.max(cut, last - edge), math.min(fill, last - edge)
						end
					end
				end
				prev = h
			end
		end
		print(string.format("%s delta %.4f..%.4f grade %.4f cross %.4f verges %.4f..%.4f, slope %.4f, added slope %.4f", road.B, low, high, grade, cross, vergeLow, vergeHigh, totalGrade, bankGrade))
		check("bank relief slope", bankGrade <= 0.35)
		if road.B == "Altar_BellTerrace" then
			print(string.format("Bell crests and dips, 9 studs from edge %.4f..%.4f, slope %.4f", fill, cut, bankSlope))
			check("cut and raised verges", fill >= -4 and fill <= -1.5 and cut >= 1.5 and cut <= 4 and bankSlope <= 0.35)
		end
		check("road crests and dips", high >= 2 and low <= -2)
		check("walkable road grade", grade <= def.Road.MaxGrade)
		check("level across road", cross < 0.05)
	end
end

-- 1. Deterministic, and heightAt is the first return of sampleAt.
do
	local same = true
	for _, p in { { -2200, -1400 }, { -7123.5, -8001.25 }, { -5950, -3150 }, { -9500, -3000 } } do
		same = same and O.heightAt(p[1], p[2]) == O.heightAt(p[1], p[2]) and O.heightAt(p[1], p[2]) == (O.sampleAt(p[1], p[2]))
		local h, m, s = O.surfaceAt(p[1], p[2])
		same = same and h == O.heightAt(p[1], p[2]) and type(m) == "string" and s >= 0
	end
	check("deterministic", same)
end

-- 2. Continuity: 4-stud neighbours over the whole frame (borders included) never step more than ~6 studs
-- except across the chasm and channel carves. A handful of converging-road banks may reach 12.
-- A Late ramp's bed is a carve too (win-134): a stair cut down the chasm wall, whose uphill side is the cut rock face.
-- So is a Storm Trail landing (Wyrm apex): a level shelf cut into the crown's 1.25 face, its back wall the cut face.
local function inLateBed(x: number, z: number): boolean
	for _, l in O.TerrainDef.WyrmApex.Landings do
		local at = O.Nodes[l.Node].Position
		if math.max(math.abs(x - at.X) - l.HX, math.abs(z - at.Z) - l.HZ) <= l.Blend + 4 then return true end
	end
	for _, r in O.Blockout.Ramps do
		if r.Bed and r.Late then
			local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
			local t = math.clamp(((x - r.A.X) * dx + (z - r.A.Z) * dz) / (dx * dx + dz * dz), 0, 1)
			if math.sqrt((r.A.X + dx * t - x) ^ 2 + (r.A.Z + dz * t - z) ^ 2) <= r.Width / 2 + 1 + r.Bed + 4 then return true end
		end
	end
	return false
end
do
	local over6, worst, pairsN = 0, 0, 0
	for x = F.MinX, F.MaxX - 4, 16 do
		for z = F.MinZ, F.MaxZ - 4, 16 do
			local h, _, c, ch = O.sampleAt(x, z)
			for _, d in { { 4, 0 }, { 0, 4 } } do
				local h2, _, c2, ch2 = O.sampleAt(x + d[1], z + d[2])
				-- The edge ring (cliffs up to the outer ranges) is steep on purpose; section 10 checks it separately.
				if c == 0 and ch == 0 and c2 == 0 and ch2 == 0 and O.edgeInset(x, z) > 40 and not inLateBed(x, z) then
					local s = math.abs(h2 - h)
					pairsN += 1
					worst = math.max(worst, s)
					if s > 6 then over6 += 1 end
				end
			end
		end
	end
	print(string.format("continuity: %d pairs, worst step %.1f, %d over 6", pairsN, worst, over6))
	check("no step over 12 outside carves", worst <= 12)
	check("steps over 6 are rare (<0.02%)", over6 <= pairsN * 0.0002)
end

-- 3. Pads flat within tolerance (centre and ring at 0.9 radius).
do
	for _, p in D.Pads do
		local lo, hi = math.huge, -math.huge
		for k = 0, 8 do
			local a = k * math.pi / 4
			local r = if k == 8 then 0 else p.R * 0.9
			local h = O.heightAt(p.X + math.cos(a) * r, p.Z + math.sin(a) * r)
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
		check("pad flat " .. p.Id .. string.format(" (%.2f..%.2f vs %d)", lo, hi, p.Y), lo >= p.Y - 0.75 and hi <= p.Y + 0.75)
	end
	check("a pad per altar", #D.Pads >= 9 + 1)
end

-- 4. Roads: sampled grade <= 30 degrees outside channels, chasm, pads and bedded ramps (a ramp carries its edges over
-- the 30 degree rule: Overworld.Blockout).
local function onBed(x: number, z: number): boolean
	for _, r in O.Blockout.Ramps do
		if r.Bed then
			local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
			local len = math.sqrt(dx * dx + dz * dz)
			local along = ((x - r.A.X) * dx + (z - r.A.Z) * dz) / len
			local side = math.abs((x - r.A.X) * dz - (z - r.A.Z) * dx) / len
			if along >= 0 and along <= len and side <= r.Width / 2 + 1 + r.Bed then return true end
		end
	end
	return false
end
do
	local worst, samples = 0, 0
	for _, r in D.Roads do
		local prev
		local run = 0
		for k = 2, #r.Points do
			local p, q = r.Points[k - 1], r.Points[k]
			local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			for step = 0, 1, 0.25 do
				local x, z = p[1] + (q[1] - p[1]) * step, p[2] + (q[2] - p[2]) * step
				local h, _, c, ch = O.sampleAt(x, z)
				local inPad = onBed(x, z)
				for _, pad in D.Pads do
					if math.sqrt((x - pad.X) ^ 2 + (z - pad.Z) ^ 2) < pad.R + pad.Blend then inPad = true end
				end
				if c == 0 and ch == 0 and not inPad and prev then
					worst = math.max(worst, math.abs(h - prev.h) / math.max(prev.d, 1e-6))
					samples += 1
				end
				run += seg * 0.25
				prev = if c == 0 and ch == 0 and not inPad then { h = h, d = seg * 0.25, run = run } else nil
				if prev then prev.d = seg * 0.25 end
			end
		end
	end
	print(string.format("roads: %d, %d grade samples, worst grade %.3f (30 deg = 0.577)", #D.Roads, samples, worst))
	check("road grade <= 30 degrees", worst <= math.tan(math.rad(30)) and samples > 1000)
	local kinds = { main = 0, alternate = 0, optional = 0 }
	for _, r in D.Roads do kinds[r.Kind] += 1 end
	check("main, alternate and optional roads exist", kinds.main > 10 and kinds.alternate > 3 and kinds.optional > 3)
end

-- 4b. Ramp beds (win-132): away from the 6-stud end fades, the ground under a bedded ramp lies on its slab, centre and
-- both edges, so its stairs never sink into the slope (the summit flight was buried 11 studs).
do
	local beds = 0
	for _, r in O.Blockout.Ramps do
		if r.Bed then
			beds += 1
			local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
			local len = math.sqrt(dx * dx + dz * dz)
			local nx, nz = -dz / len, dx / len
			local worst = 0
			for k = 0, 20 do
				local t = (6 + (len - 12) * k / 20) / len
				local x, z, y = r.A.X + dx * t, r.A.Z + dz * t, r.A.Y + (r.B.Y - r.A.Y) * t
				for _, o in { -r.Width / 2, 0, r.Width / 2 } do
					worst = math.max(worst, math.abs(O.heightAt(x + nx * o, z + nz * o) - y))
				end
			end
			check(string.format("ramp %s: ground on its slab (worst %.2f)", r.Id, worst), worst <= 0.25)
			check(string.format("ramp %s: foot on the ground (%.2f vs %.2f)", r.Id, O.heightAt(r.A.X, r.A.Z), r.A.Y), math.abs(O.heightAt(r.A.X, r.A.Z) - r.A.Y) <= 0.5)
			check(string.format("ramp %s: top on the ground (%.2f vs %.2f)", r.Id, O.heightAt(r.B.X, r.B.Z), r.B.Y), math.abs(O.heightAt(r.B.X, r.B.Z) - r.B.Y) <= 0.5)
			-- The end fades hand the slab to the road and the pad: 1 stud in from each end the ground is still within a stud.
			local fade = 0
			for _, d in { 1, len - 1 } do
				local t = d / len
				fade = math.max(fade, math.abs(O.heightAt(r.A.X + dx * t, r.A.Z + dz * t) - (r.A.Y + (r.B.Y - r.A.Y) * t)))
			end
			check(string.format("ramp %s: end fades within a stud of the slab (worst %.2f)", r.Id, fade), fade <= 1)
			-- The bank eases into the hillside: across the first 3 studs beside each stair edge the ground rises or falls
			-- no steeper than 45 degrees, so no trench or wall opens beside the stairs. A Late ramp is cut down a cliff: its
			-- uphill side is the cut face (any grade, but it must rise), and only its open side keeps the 45-degree shoulder.
			local bank, wallRises = 0, true
			for k = 0, 20 do
				local t = (6 + (len - 12) * k / 20) / len
				local x, z = r.A.X + dx * t, r.A.Z + dz * t
				for _, s in { -1, 1 } do
					local e = r.Width / 2 + 1
					local h0 = O.heightAt(x + nx * s * e, z + nz * s * e)
					local h3 = O.heightAt(x + nx * s * (e + 3), z + nz * s * (e + 3))
					local far = O.heightAt(x + nx * s * (e + r.Bed), z + nz * s * (e + r.Bed))
					local other = O.heightAt(x - nx * s * (e + r.Bed), z - nz * s * (e + r.Bed))
					if r.Late and far > other then
						wallRises = wallRises and h3 >= h0 - 0.5 -- the wall side
					else
						bank = math.max(bank, math.abs(h3 - h0) / 3)
					end
				end
			end
			check(string.format("ramp %s: bank grade beside the stairs %.2f (45 deg = 1.00)", r.Id, bank), bank <= 1)
			if r.Late then check("ramp " .. r.Id .. ": its cut face rises beside the stairs", wallRises) end
		end
	end
	check("the summit flight has a bed", beds >= 1)
	-- Ramps that cross in plan (win-134): one of them leaves its slab open (Cut) wherever its line passes within both half widths and 4
	-- studs of the other's, or its slab stands across the other's stairs (ShelfWest stood 8 studs proud across the dwelling stair).
	local function segDist(px, pz, r)
		local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
		local t = math.clamp(((px - r.A.X) * dx + (pz - r.A.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		return math.sqrt((px - r.A.X - dx * t) ^ 2 + (pz - r.A.Z - dz * t) ^ 2)
	end
	local function openNear(r, other)
		local clear = r.Width / 2 + other.Width / 2 + 4
		for k = 0, 400 do
			local t = k / 400
			local x, z = r.A.X + (r.B.X - r.A.X) * t, r.A.Z + (r.B.Z - r.A.Z) * t
			if segDist(x, z, other) < clear and not (r.Cut and t >= r.Cut[1] and t <= r.Cut[2]) then return false end
		end
		return true
	end
	local ramps = O.Blockout.Ramps
	for i = 1, #ramps do
		for j = i + 1, #ramps do
			local r1, r2 = ramps[i], ramps[j]
			if r1.Region == r2.Region and r1.Width and r2.Width then
				local touches = false
				for k = 0, 400 do
					local t = k / 400
					if segDist(r1.A.X + (r1.B.X - r1.A.X) * t, r1.A.Z + (r1.B.Z - r1.A.Z) * t, r2) < (r1.Width + r2.Width) / 2 then touches = true; break end
				end
				if touches then
					check("ramps " .. r1.Id .. " and " .. r2.Id .. " cross: one leaves its slab open there (Cut)", openNear(r1, r2) or openNear(r2, r1))
				end
			end
		end
	end
end

-- 5. Summit is the highest point of the frame.
do
	local best, bx, bz = -math.huge, 0, 0
	for x = F.MinX, F.MaxX, 50 do
		for z = F.MinZ, F.MaxZ, 50 do
			local h = O.heightAt(x, z)
			if h > best then best, bx, bz = h, x, z end
		end
	end
	local S = def.Summit
	print(string.format("summit: max %.1f at %d,%d", best, bx, bz))
	-- The crag crown only adds height round the arena; the outer ranges are capped well under the summit.
	check("summit is the highest point", math.sqrt((bx - S.Peak.X) ^ 2 + (bz - S.Peak.Z) ^ 2) <= 150 and best >= S.Y - 30 and best <= S.Y + 60)
end

-- 6. Divide ridge: crest higher than the ground 150 studs either side, along the interior of its length.
do
	local ok, n, worstMargin = true, 0, math.huge
	for k = 2, #O.Divide do
		local p, q = O.Divide[k - 1], O.Divide[k]
		local len = math.sqrt((q.X - p.X) ^ 2 + (q.Z - p.Z) ^ 2)
		local nx, nz = -(q.Z - p.Z) / len, (q.X - p.X) / len
		for t = 0.15, 0.85, 0.1 do
			local x, z = p.X + (q.X - p.X) * t, p.Z + (q.Z - p.Z) * t
			local crest = O.heightAt(x, z)
			local a, b = O.heightAt(x + nx * 150, z + nz * 150), O.heightAt(x - nx * 150, z - nz * 150)
			n += 1
			worstMargin = math.min(worstMargin, crest - a, crest - b)
			ok = ok and crest > a + 5 and crest > b + 5
		end
	end
	print(string.format("divide: %d samples, smallest crest margin %.1f", n, worstMargin))
	check("divide ridge higher than both sides", ok and n > 40)
end

-- 7. Materials: each biome shows its set; Amberfall dries westward; water only in the Forest lake.
do
	local seen = {}
	for _, id in O.RegionIds do seen[id] = {} end
	local lowAmberfall, lowDry = 0, 0
	for x = F.MinX, F.MaxX, 40 do
		for z = F.MinZ, F.MaxZ, 40 do
			local h, m = O.surfaceAt(x, z)
			local id = O.regionAt(x, h, z)
			if id and seen[id] then seen[id][m] = (seen[id][m] or 0) + 1 end
		end
	end
	local function has(id, ...) for _, m in { ... } do if not seen[id][m] then return false end end return true end
	check("Bellwood materials", has("Forest", "Grass", "LeafyGrass", "Mud"))
	check("Amberfall materials", has("GoldenRavine", "Grass", "Sand", "Sandstone"))
	check("Saltreach materials", has("AridBasin", "Sand", "Limestone", "Salt"))
	check("Frostmere materials", has("Snowfields", "Snow", "Rock", "Glacier"))
	check("Ashen Stair materials", has("MountainAscent", "Rock", "Slate", "Basalt", "Snow"))
	-- Amberfall: grass share falls from the divide side to the Saltreach side.
	local function grassShare(x0, x1)
		local g, t = 0, 0
		for x = x0, x1, 20 do
			for z = -4000, -1400, 20 do
				local _, m = O.surfaceAt(x, z)
				t += 1
				if m == "Grass" then g += 1 end
			end
		end
		return g / t
	end
	local east, west = grassShare(-5500, -5300), grassShare(-7400, -7200)
	print(string.format("amberfall grass share east %.2f west %.2f", east, west))
	check("rain shadow: Amberfall grass thins westward", east > west + 0.2)
end

-- 8. Transition band: the first Sand/Sandstone going west from the Bellwood wanders by > 150 studs
-- along the Forest / Amberfall border, so no biome ends on a straight line.
do
	local firstX = {}
	for z = -4000, -1500, 100 do
		for x = -4900, -7000, -8 do
			local h, m = O.surfaceAt(x, z)
			if m == "Sand" or m == "Sandstone" then
				table.insert(firstX, x)
				break
			end
		end
	end
	local lo, hi = math.huge, -math.huge
	for _, x in firstX do lo, hi = math.min(lo, x), math.max(hi, x) end
	print(string.format("band: first dry material x from %d to %d over %d rows", lo, hi, #firstX))
	check("Forest/Amberfall material border is ragged", #firstX >= 20 and hi - lo > 150)
end

-- 9. Shen's fog gate is exposed: written terrain (heightAt + 2) is the gate's floor +-1 across the gate's width
-- from the Outside point through the wall to the Inside point, never above floor + 1, and the way up from the
-- Antechamber altar has no lip (never higher than the ground nearer the gate by more than 1 stud).
do
	local gate = O.Barrier.Gate
	local floor = gate.Placement.Y - gate.Size.Y / 2
	local half, worstLo, worstHi = gate.Size.X / 2, math.huge, -math.huge
	for z = gate.Outside.Z, gate.Inside.Z, -2 do
		for x = gate.Placement.X - half, gate.Placement.X + half, 2 do
			local s = O.heightAt(x, z) + 2
			worstLo, worstHi = math.min(worstLo, s), math.max(worstHi, s)
		end
	end
	print(string.format("gate corridor surface %.2f..%.2f vs floor %d", worstLo, worstHi, floor))
	check("gate corridor surface equals the gate floor +-1", worstLo >= floor - 1 and worstHi <= floor + 1)
	local altar, lip = O.Altars.Altar_ColosseumAntechamber.Placement, 0
	local prev = math.huge
	for z = gate.Outside.Z, altar.Z, 4 do -- walking back from the gate toward the altar
		local s = O.heightAt(gate.Placement.X, z) + 2
		if prev ~= math.huge then lip = math.max(lip, s - prev) end -- the ground must not rise toward the altar
		prev = s
	end
	print(string.format("antechamber approach: worst drop toward the gate %.2f", lip))
	check("no terrain lip between the Antechamber and the gate", lip <= 1)
end

-- 9b. Shen's arena is open: the whole footprint and the corridor stand at the floor (written surface = heightAt + 2,
-- never above floor + 1, no pit below floor - 1), so there is sky over the wall height and a walkable line from
-- the Outside point through the gate to the arena centre with no step over 2 studs.
do
	local B = O.Barrier
	local floor = B.Gate.Placement.Y - B.Gate.Size.Y / 2
	local c, sz = B.Arena.Center, B.Arena.Size
	local lo, hi = math.huge, -math.huge
	for x = c.X - sz.X / 2, c.X + sz.X / 2, 4 do
		for z = c.Z - sz.Z / 2, c.Z + sz.Z / 2, 4 do
			local s = O.heightAt(x, z) + 2
			lo, hi = math.min(lo, s), math.max(hi, s)
		end
	end
	for z = B.Gate.Outside.Z, c.Z - sz.Z / 2, -4 do -- corridor and gate
		for x = B.Gate.Placement.X - B.Gate.Size.X / 2, B.Gate.Placement.X + B.Gate.Size.X / 2, 4 do
			local s = O.heightAt(x, z) + 2
			lo, hi = math.min(lo, s), math.max(hi, s)
		end
	end
	local step, prev = 0, nil
	for z = B.Gate.Outside.Z, c.Z, -2 do
		local s = O.heightAt(c.X, z) + 2
		if prev then step = math.max(step, math.abs(s - prev)) end
		prev = s
	end
	print(string.format("arena + corridor surface %.2f..%.2f vs floor %d, walk line worst step %.2f", lo, hi, floor, step))
	check("arena and corridor surface within floor +-1 (open sky over the wall height " .. sz.Y .. ")", lo >= floor - 1 and hi <= floor + 1)
	check("gate to arena centre walk line has no step over 2", step <= 2)
end

-- 10. World edge (C2 art a): no walkable ground or straight cut at the Frame edge. Each side is sampled every 42
-- studs; the reference is the ground at the nominal foot line (Foot / side scale inland).
do
	local E = def.Edge
	local sides = {
		W = { function(t) return F.MinX, F.MinZ + t * (F.MaxZ - F.MinZ), 1, 0 end, E.Scale.W },
		E = { function(t) return F.MaxX, F.MinZ + t * (F.MaxZ - F.MinZ), -1, 0 end, E.Scale.E },
		N = { function(t) return F.MinX + t * (F.MaxX - F.MinX), F.MinZ, 0, 1 end, E.Scale.N },
		S = { function(t) return F.MinX + t * (F.MaxX - F.MinX), F.MaxZ, 0, -1 end, E.Scale.S },
	}
	local water, high, total = 0, 0, 0
	for name, side in sides do
		local at, scale = side[1], side[2]
		local lo, hi, run, longest, prev = math.huge, -math.huge, 0, 0, nil
		local footLo, footHi = math.huge, -math.huge
		for i = 0, 200 do
			local x, z, nx, nz = at(i / 200)
			local h = O.heightAt(x, z)
			local ref = O.heightAt(x + nx * E.Foot / scale, z + nz * E.Foot / scale)
			lo, hi = math.min(lo, h), math.max(hi, h)
			total += 1
			local top = 0 -- the region's height band caps the ranges, so the crest may stop short of ref + 100
			for _, id in O.RegionIds do
				local b = O.Regions[id].Bounds
				if math.abs(x - b.Center.X) <= b.Size.X / 2 and math.abs(z - b.Center.Z) <= b.Size.Z / 2 then top = b.Center.Y + b.Size.Y / 2 end
			end
			if h <= -15 then water += 1 elseif h >= ref + 100 or h >= top - 230 then high += 1 end
			run = if prev and h > -15 and math.abs(h - prev) < 6 then run + 1 else 0 -- open water is flat by nature
			longest, prev = math.max(longest, run), h
			-- Where the walkable inset reaches 0 going inland: the foot line wanders.
			local d = 0
			while O.edgeInset(x + nx * d, z + nz * d) < 0 and d < 600 do d += 4 end
			footLo, footHi = math.min(footLo, d), math.max(footHi, d)
		end
		check(name .. " edge heights vary (" .. math.floor(lo) .. ".." .. math.floor(hi) .. ")", hi - lo >= 120)
		check(name .. " edge has no flat run (" .. longest .. " samples)", longest < 16)
		check(name .. " foot line wanders (" .. footLo .. ".." .. footHi .. ")", footHi - footLo >= 0.2 * E.Foot / scale)
	end
	print(string.format("edge: %d samples, %d above reach, %d sea, %d between", total, high, water, total - high - water))
	check("outer band is above walkable reach or water (>= 90%)", high + water >= total * 0.9)
	check("sea cliffs and ranges both exist", water >= 60 and high >= 300)
	-- No vertical slab: 4 stud steps stay under 40 studs through the cliff band (west and north sides).
	local worst = 0
	for i = 0, 400 do
		for _, name in { "N", "W" } do
			local x, z, nx, nz = sides[name][1](i / 400)
			for d = 0, 360, 4 do
				worst = math.max(worst, math.abs(O.heightAt(x + nx * d, z + nz * d) - O.heightAt(x + nx * (d + 4), z + nz * (d + 4))))
			end
		end
	end
	print(string.format("edge cliff worst 4-stud step %.1f", worst))
	check("edge cliffs are continuous (no slab)", worst <= 40)
	-- Every surface point of the whole Frame (cliff bands included) lies inside its region's height band.
	local outside = 0
	for x = F.MinX, F.MaxX, 70 do
		for z = F.MinZ, F.MaxZ, 70 do
			if not O.regionAt(x, O.heightAt(x, z) + 3, z) then outside += 1 end
		end
	end
	check("surface stays inside every region's height band on a 70 stud grid (" .. outside .. " outside)", outside == 0)
	-- Everything authored is on the walkable side of the foot with a margin.
	local least, who = math.huge, ""
	local function clear(id, x, z)
		local inset = O.edgeInset(x, z)
		if inset < least then least, who = inset, id end
	end
	for id, n in O.Nodes do clear(id, n.Position.X, n.Position.Z) end
	for id, a in O.Altars do clear(id, a.Placement.X, a.Placement.Z) end
	for id, c in O.Caches do clear(id, c.Position.X, c.Position.Z) end
	for id, l in O.Landmarks do clear(id, l.Position.X, l.Position.Z) end
	for id, r in O.Rings do clear(id, r.X, r.Z) end
	for _, g in O.Encounters.Groups do for _, s in g.Spawns do clear(s.Id, s.X, s.Z) end end
	for id, a in O.ReservedArenas do
		for _, k in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			clear(id, a.Arena.Center.X + k[1] * a.Arena.Size.X / 2, a.Arena.Center.Z + k[2] * a.Arena.Size.Z / 2)
		end
	end
	for _, r in D.Roads do for _, p in r.Points do clear(r.A .. ">" .. r.B, p[1], p[2]) end end
	print(string.format("edge: least inset of any authored place %.0f (%s)", least, who))
	check("every route, altar, cache, arena and spawn stays inside the foot (>= 40)", least >= 40)
end

-- 11. Line of sight: the summit temple is readable from the glade altar over the Bellwood, the Frostmere
-- shoulder and the massif (eye 7.5 above the altar floor; terrain surface is heightAt + 2).
do
	local g = O.Altars[O.Gateway].Placement
	local T = O.Landmarks.SummitTemple
	for _, ty in { T.Position.Y + T.Height / 2, T.Position.Y + T.Height } do
		local ex, ey, ez = g.X, g.Y + 7.5, g.Z
		local dx, dz, dy = T.Position.X - ex, T.Position.Z - ez, ty - ey
		local n = math.floor(math.sqrt(dx * dx + dz * dz) / 10)
		local worst, far = math.huge, math.huge
		for k = 3, n - 5 do
			local t = k / n
			local c = ey + dy * t - (O.heightAt(ex + dx * t, ez + dz * t) + 2)
			worst = math.min(worst, c)
			if k >= 30 then far = math.min(far, c) end
		end
		print(string.format("line of sight to y %.0f: clearance %.1f (%.1f beyond 300 studs)", ty, worst, far))
		check("temple readable from the glade (y " .. ty .. ")", worst >= 8 and far >= 25)
	end
end

-- 12. Relief: meadows are flatter than the ground round them, the massif has cliffs and ledges, the Bellwood has
-- ridges, and the Headwater runs in a gorge (ground 25+ studs above its bed within 150 studs).
do
	local function sd(cx, cz, r0, r1)
		local n, s, s2 = 0, 0, 0
		for a = 0, 23 do
			for r = r0, r1, (r1 - r0) / 6 do
				local h = O.heightAt(cx + r * math.cos(a * math.pi / 12), cz + r * math.sin(a * math.pi / 12))
				n += 1; s += h; s2 += h * h
			end
		end
		return math.sqrt(math.max(s2 / n - (s / n) ^ 2, 0))
	end
	for _, c in def.Clearings do
		local inside, ring = sd(c.X, c.Z, 0.3 * c.R, 0.7 * c.R), sd(c.X, c.Z, 1.4 * c.R, 2.2 * c.R)
		check(string.format("clearing %d,%d is flatter than its surroundings (%.1f vs %.1f)", c.X, c.Z, inside, ring), inside < ring * 0.6)
	end
	local n, cliff, tread = 0, 0, 0
	for x = -9800, -5800, 40 do
		for z = -9000, -4400, 40 do
			if O.heightAt(x, z) > 700 and O.edgeInset(x, z) > 40 then
				local _, _, s = O.surfaceAt(x, z)
				n += 1
				if s > 0.9 then cliff += 1 end
				if s < 0.15 then tread += 1 end
			end
		end
	end
	print(string.format("massif above 700: %d samples, cliffs %.3f, ledges %.3f", n, cliff / n, tread / n))
	check("massif has cliffs and ledges", cliff / n >= 0.04 and tread / n >= 0.08)
	local d = {}
	for x = -5000, -1700, 60 do
		for z = -4100, -900, 60 do
			if O.edgeInset(x, z) > 40 then table.insert(d, O.heightAt(x, z) - O.baseAt(x, z)) end
		end
	end
	table.sort(d)
	local spread = d[math.floor(#d * 0.95)] - d[math.floor(#d * 0.05)]
	print(string.format("bellwood ridge relief p05..p95 spread %.1f", spread))
	check("Bellwood ridges stand out (>= 40)", spread >= 40)
	local deep = 0
	for _, p in { { -2500, -3100 }, { -2600, -2500 } } do
		local bed = O.heightAt(p[1], p[2])
		deep = math.max(deep, math.min(O.heightAt(p[1] + 150, p[2]), O.heightAt(p[1] - 150, p[2])) - bed)
	end
	check("river gorge (" .. string.format("%.0f", deep) .. " studs)", deep >= 25)
	-- win-87 (creator: "elevation changes throughout instead of just flat terrain"): the lowlands carry kilometre swells.
	-- Before the pass the median rise over 50 studs (both axes summed) was ~10 and the relief over the base surface spanned
	-- 13 (Saltreach), 22 (Frostmere) and 45 (Bellwood) studs p05..p95; now the rise is 13+ and the swells span 75+ (extremes
	-- near +-120). Taller swells broke the 4-stud step budget on road banks and the band floors, so 75 is the guard.
	local rise, swell = { Forest = {}, AridBasin = {}, Snowfields = {} }, { Forest = {}, AridBasin = {}, Snowfields = {} }
	for x = F.MinX, F.MaxX, 100 do
		for z = F.MinZ, F.MaxZ, 100 do
			if O.edgeInset(x, z) > 60 then
				local h = O.heightAt(x, z)
				local list = rise[O.regionAt(x, h + 3, z) or ""]
				if list then
					table.insert(list, math.abs(O.heightAt(x + 50, z) - h) + math.abs(O.heightAt(x, z + 50) - h))
					table.insert(swell[O.regionAt(x, h + 3, z)], h - O.baseAt(x, z))
				end
			end
		end
	end
	for id, list in rise do
		table.sort(list)
		local median = list[math.floor(#list / 2)]
		check(string.format("%s rolls: median 50-stud rise %.1f >= 13", id, median), median >= 13)
		local sw = swell[id]
		table.sort(sw)
		local spread = sw[math.floor(#sw * 0.95)] - sw[math.floor(#sw * 0.05)]
		check(string.format("%s swells: relief over the base spans %.0f >= 75 studs (p05..p95)", id, spread), spread >= 75)
	end
end

-- 13. Writer shell (OverworldTerrain.writeTile uses O.shellBottom, SHELL = 8 since C3 ruling 1a): on steep faces each
-- column is filled down to its lowest neighbour minus the shell, so neighbouring columns' filled intervals overlap (no
-- see-through gap over 1 voxel), flat ground is unchanged and the extra voxels stay within 1.25x of the fixed own-height shell.
do
	local RES, SHELL, TILE = 4, 8, 128
	local function grid(x0, z0)
		local hs = {}
		for i = -1, TILE // RES do
			hs[i] = {}
			for j = -1, TILE // RES do hs[i][j] = (O.sampleAt(x0 + (i + 0.5) * RES, z0 + (j + 0.5) * RES)) end
		end
		return hs
	end
	local function voxels(h, bottom) -- voxels the writer keeps (occupancy >= 0.02) in one column
		local n = 0
		for yc = math.floor(bottom / RES) * RES - 2, h + RES, RES do
			if math.min(math.clamp((h - yc) / RES + 0.5, 0, 1), math.clamp((yc - bottom) / RES + 0.5, 0, 1)) >= 0.02 then n += 1 end
		end
		return n
	end
	local n = TILE // RES
	local function tile(name, x0, z0)
		local hs = grid(x0, z0)
		local oldV, newV, gapsOld, gapsNew, flatSame, flatN = 0, 0, 0, 0, 0, 0
		for i = 0, n - 1 do
			for j = 0, n - 1 do
				local h = hs[i][j]
				local bo, bn = h - SHELL, O.shellBottom(hs, i, j, SHELL)
				oldV += voxels(h, bo)
				newV += voxels(h, bn)
				local flat = true
				for di = -1, 1 do for dj = -1, 1 do flat = flat and hs[i + di][j + dj] >= h end end
				if flat then flatN += 1; if bn == bo then flatSame += 1 end end
				for _, d in { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } } do
					local ni, nj = i + d[1], j + d[2]
					if ni < n and nj >= 0 and nj < n then
						local nh = hs[ni][nj]
						local nbo, nbn = nh - SHELL, O.shellBottom(hs, ni, nj, SHELL)
						if math.max(bo, nbo) > math.min(h, nh) + RES then gapsOld += 1 end
						if math.max(bn, nbn) > math.min(h, nh) + RES then gapsNew += 1 end
					end
				end
			end
		end
		return oldV, newV, gapsOld, gapsNew, flatSame == flatN
	end
	local E, S = F.MaxX - TILE * 2, F.MaxZ - TILE * 2
	local steep = {
		{ "east edge", F.MaxX - TILE, (F.MinZ + F.MaxZ) / 2 }, { "east edge 2", E, F.MinZ + 0.3 * (F.MaxZ - F.MinZ) },
		{ "south edge", (F.MinX + F.MaxX) / 2, F.MaxZ - TILE }, { "south edge 2", F.MinX + 0.7 * (F.MaxX - F.MinX), S },
		{ "SW coast", F.MinX, F.MaxZ - TILE }, { "SW coast 2", F.MinX + TILE * 3, F.MaxZ - TILE },
		{ "summit north face", def.Summit.Peak.X - 64, def.Summit.Peak.Z - 300 }, { "summit north face 2", def.Summit.Peak.X - 64, def.Summit.Peak.Z - 700 },
		{ "N cliffs", def.Summit.Peak.X - 64, F.MinZ },
	}
	local totO, totN, steepGapsOld = 0, 0, 0
	for _, t in steep do
		local o, nn, go, gn, flat = tile(t[1], t[2], t[3])
		totO, totN, steepGapsOld = totO + o, totN + nn, steepGapsOld + go
		print(string.format("shell %-20s voxels %6d -> %6d (x%.2f), gaps %d -> %d", t[1], o, nn, nn / o, go, gn))
		check("no see-through gap over 1 voxel: " .. t[1], gn == 0)
		check("columns never fill less than the old shell: " .. t[1], nn >= o and flat)
	end
	check("the old fixed shell does leave gaps on these steep faces (cause)", steepGapsOld > 0)
	-- Flat ground: a clearing tile is voxel-for-voxel unchanged.
	local c = def.Clearings[1]
	local fo, fn, _, fg, flatOk = tile("clearing", c.X - 64, c.Z - 64)
	print(string.format("shell clearing tile voxels %d -> %d (x%.3f)", fo, fn, fn / fo))
	check("flat ground unchanged (columns at or below all neighbours identical, tile <= 1.15x)", fn <= fo * 1.15 and fg == 0 and flatOk)
	-- Overall cost over a coarse grid of tiles across the whole frame.
	local allO, allN = 0, 0
	for x = F.MinX, F.MaxX - TILE, TILE * 7 do
		for z = F.MinZ, F.MaxZ - TILE, TILE * 7 do
			local o, nn = tile("grid", x, z)
			allO, allN = allO + o, allN + nn
		end
	end
	print(string.format("shell: steep tiles x%.2f, whole-frame grid sample x%.3f voxels", totN / totO, allN / allO))
	check("whole-frame voxel growth <= 1.25x", allN <= allO * 1.25)
end

-- 14. Server memory (C3 ruling 1a). Voxel count of one frame, same rule as OverworldTerrain.writeTile (solid, water, the
-- shell from O.shellBottom), on every third tile each way and scaled up. Calibration: 9.45 MB per million voxels, from both
-- Studio points (172 MB at 18.2M voxels; 198-202 MB at 21.3M, which is the SHELL 12 count below). test_overworld_order.luau
-- checks that the writer's SHELL is the 8 used here.
do
	local RES, TILE, STRIDE, MB_PER_MVOX = 4, 128, 3, 9.45
	local SHELL_NOW, SHELL_THEN = 8, 12
	local nTiles = math.ceil((F.MaxX - F.MinX) / TILE) * math.ceil((F.MaxZ - F.MinZ) / TILE)
	local sampled, now, then_ = 0, 0, 0
	for ti = 0, math.ceil((F.MaxX - F.MinX) / TILE) - 1, STRIDE do
		for tj = 0, math.ceil((F.MaxZ - F.MinZ) / TILE) - 1, STRIDE do
			local x0, z0 = F.MinX + ti * TILE, F.MinZ + tj * TILE
			local hs, ch = {}, {}
			for i = -1, TILE // RES do
				hs[i], ch[i] = {}, {}
				for j = -1, TILE // RES do
					local h, _, _, k = O.sampleAt(x0 + (i + 0.5) * RES, z0 + (j + 0.5) * RES)
					hs[i][j], ch[i][j] = h, k
				end
			end
			sampled += 1
			for i = 0, TILE // RES - 1 do
				for j = 0, TILE // RES - 1 do
					local h = hs[i][j]
					local lake = h < F.WaterY and ch[i][j] == 0
					for r, shell in { SHELL_NOW, SHELL_THEN } do
						local b = O.shellBottom(hs, i, j, shell)
						local n = 0
						for yc = math.floor(b / RES) * RES - 2, (if lake then math.max(h, F.WaterY) else h) + RES, RES do
							local occ = math.min(math.clamp((h - yc) / RES + 0.5, 0, 1), math.clamp((yc - b) / RES + 0.5, 0, 1))
							if occ >= 0.02 or (lake and yc < F.WaterY) then n += 1 end
						end
						if r == 1 then now += n else then_ += n end
					end
				end
			end
		end
	end
	local scale = nTiles / sampled
	local mNow, mThen = now * scale / 1e6, then_ * scale / 1e6
	print(string.format("memory: %d of %d tiles sampled; voxels shell %d = %.2fM (%.0f MB expected), shell %d = %.2fM (%.0f MB, Studio read 198-202)",
		sampled, nTiles, SHELL_NOW, mNow, mNow * MB_PER_MVOX, SHELL_THEN, mThen, mThen * MB_PER_MVOX))
	check("harness reproduces the shipped SHELL 12 reading (195..208 MB)", mThen * MB_PER_MVOX >= 195 and mThen * MB_PER_MVOX <= 208)
	check("SHELL 8 expected server memory <= 185 MB", mNow * MB_PER_MVOX <= 185)
	check("SHELL 8 holds the voxel count under the SHELL 12 count by >= 15%", mNow <= mThen * 0.85)
end

-- 15. Fault B (C3): the glade road climbs to Bell Terrace over a ridge, and the terrace stands on a rise.
do
	local g, t = O.Altars.Altar_MonasteryGate.Placement, O.Altars.Altar_BellTerrace.Placement
	local road
	for _, r in D.Roads do if r.A == "Altar_MonasteryGate" and r.B == "Altar_BellTerrace" then road = r end end
	check("the glade road to Bell Terrace exists", road ~= nil)
	-- Climb and grade, every 4 studs along the centreline.
	local worstUp, worstDown, prev, len = 0, 0, nil, 0
	for k = 2, #road.Points do
		local p, q = road.Points[k - 1], road.Points[k]
		local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		for s = 0, seg - 1e-6, 4 do
			local h = O.heightAt(p[1] + (q[1] - p[1]) * s / seg, p[2] + (q[2] - p[2]) * s / seg)
			if prev then
				worstUp, worstDown = math.max(worstUp, (h - prev) / 4), math.max(worstDown, (prev - h) / 4)
			end
			prev = h
		end
		len += seg
	end
	local climb = O.heightAt(t.X, t.Z) - O.heightAt(g.X, g.Z)
	print(string.format("fault B: road %.0f long, climbs %.0f, worst grade up %.2f down %.2f (30 deg = 0.577)", len, climb, worstUp, worstDown))
	check("the road climbs 60+ studs from the glade to the terrace", climb >= 60)
	check("road grade <= 30 degrees (up and down)", worstUp <= math.tan(math.rad(30)) and worstDown <= math.tan(math.rad(30)))
	check("the road never drops more than 15 studs on the way up", (function()
		local top, drop = -math.huge, 0
		for k = 1, #road.Points do
			local h = O.heightAt(road.Points[k][1], road.Points[k][2])
			top = math.max(top, h)
			drop = math.max(drop, top - h)
		end
		return drop <= 15
	end)())
	-- A ridge between: crest samples 30+ above the ground 120 studs either side, lying between the two altars.
	local R = def.Slice.Ridge
	local rdx, rdz = R.X1 - R.X0, R.Z1 - R.Z0
	local rlen = math.sqrt(rdx * rdx + rdz * rdz)
	local nx, nz = -rdz / rlen, rdx / rlen
	local axX, axZ = t.X - g.X, t.Z - g.Z
	local strong, between = 0, 0
	for u = 0.2, 0.5, 0.05 do
		local x, z = R.X0 + rdx * u, R.Z0 + rdz * u
		local crest = O.heightAt(x, z)
		if crest - O.heightAt(x + nx * 120, z + nz * 120) >= 30 and crest - O.heightAt(x - nx * 120, z - nz * 120) >= 30 then strong += 1 end
		local along = ((x - g.X) * axX + (z - g.Z) * axZ) / (axX * axX + axZ * axZ)
		if along > 0.1 and along < 0.9 then between += 1 end
	end
	print(string.format("fault B: ridge crest samples 30+ above both flanks: %d of 7, between the altars: %d", strong, between))
	check("a ridge stands 30+ studs over its flanks between the glade and the terrace", strong >= 5 and between >= 5)
	-- The terrace stands on a rise: the swale ring round it (250 studs out) lies well below the altar on every side
	-- that is not the road or the view lane.
	local lowest, below, n = math.huge, 0, 36
	for a = 0, n - 1 do
		local h = O.heightAt(t.X + 250 * math.cos(a * 2 * math.pi / n), t.Z + 250 * math.sin(a * 2 * math.pi / n))
		lowest = math.min(lowest, h)
		if h <= t.Y - 10 then below += 1 end
	end
	print(string.format("fault B: terrace %d, ring at 250 lowest %.0f, %d of %d points 10+ below", t.Y, lowest, below, n))
	check("Bell Terrace is on a rise (ring 250 studs out: lowest 30+ below, 40% 10+ below)", lowest <= t.Y - 30 and below >= n * 0.4)
end

-- 16. Fault D (C3): within 30 studs of the glade altar the ground is forest floor, never a bare Ground / Rock slab.
do
	local g = O.Altars[O.Gateway].Placement
	local floorMat = { LeafyGrass = true, Grass = true, Mud = true }
	local bad, n = {}, 0
	for x = g.X - 30, g.X + 30, 2 do
		for z = g.Z - 30, g.Z + 30, 2 do
			if math.sqrt((x - g.X) ^ 2 + (z - g.Z) ^ 2) <= 30 then
				local _, m = O.surfaceAt(x, z)
				n += 1
				if not floorMat[m] then bad[m] = (bad[m] or 0) + 1 end
			end
		end
	end
	local list = {}
	for m, c in bad do table.insert(list, m .. " x" .. c) end
	print(string.format("fault D: %d samples within 30 studs of the glade altar, not forest floor: %s", n, if #list == 0 then "none" else table.concat(list, ", ")))
	check("glade altar surroundings (30 studs) are forest floor", n > 400 and #list == 0)
end

-- 17. Fault E (C3): no pale blue-grey material (Slate, Glacier, Limestone, Salt, Snow) on the road or within 40 studs of it
-- along the slice corridor (glade, Bell Terrace, hermit hut): distant biomes must not leak into Bellwood roads.
do
	local PALE = { Slate = true, Glacier = true, Limestone = true, Salt = true, Snow = true }
	local slice = { Altar_MonasteryGate = true, Altar_BellTerrace = true, F2_HermitHut = true }
	local roads, onRoad, total, pale = 0, 0, 0, {}
	for _, r in D.Roads do
		if slice[r.A] and slice[r.B] then
			roads += 1
			for k = 2, #r.Points do
				local p, q = r.Points[k - 1], r.Points[k]
				local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
				local nx, nz = -(q[2] - p[2]) / seg, (q[1] - p[1]) / seg
				for s = 0, seg - 1e-6, 2 do
					for _, d in { 0, 40, -40 } do
						local x, z = p[1] + (q[1] - p[1]) * s / seg + nx * d, p[2] + (q[2] - p[2]) * s / seg + nz * d
						local _, m = O.surfaceAt(x, z)
						local _, rw = O.sampleAt(x, z)
						total += 1
						if rw > 0.5 then onRoad += 1 end
						if PALE[m] then pale[m] = (pale[m] or 0) + 1 end
					end
				end
			end
		end
	end
	local list = {}
	for m, c in pale do table.insert(list, m .. " x" .. c) end
	print(string.format("fault E: %d corridor roads, %d samples (%d on the carriageway), pale materials: %s", roads, total, onRoad, if #list == 0 then "none" else table.concat(list, ", ")))
	check("slice corridor has road samples to judge", roads >= 2 and onRoad >= 300)
	check("no pale blue-grey material on or beside the slice roads", #list == 0)
end

-- 15. padsNear (T4b): culling pads per 128-stud tile never changes sampleAt (bit-identical on every column centre of the
-- tiles that hold each altar, ring, the gate corridor and the arena, plus the margin ring), and does cull.
do
	local D = O.terrainData()
	local seen, tiles, same, culled, samples = {}, {}, true, 0, 0
	for _, p in D.Pads do
		local i, j = math.floor((p.X - F.MinX) / 128), math.floor((p.Z - F.MinZ) / 128)
		if not seen[i .. "," .. j] and p.X >= F.MinX and p.X < F.MaxX and p.Z >= F.MinZ and p.Z < F.MaxZ then
			seen[i .. "," .. j] = true
			table.insert(tiles, { F.MinX + i * 128, F.MinZ + j * 128 })
		end
	end
	for _, t in tiles do
		local pads = O.padsNear(t[1] - 4, t[2] - 4, t[1] + 132, t[2] + 132)
		culled += #D.Pads - #pads
		for i = -1, 32 do
			for j = -1, 32 do
				local x, z = t[1] + (i + 0.5) * 4, t[2] + (j + 0.5) * 4
				local a, b, c, d = O.sampleAt(x, z)
				local a2, b2, c2, d2 = O.sampleAt(x, z, pads)
				samples += 1
				if a ~= a2 or b ~= b2 or c ~= c2 or d ~= d2 then same = false end
			end
		end
	end
	print(string.format("padsNear: %d pad tiles, %d samples identical=%s, %d of %d pads culled per tile on average", #tiles, samples, tostring(same), culled / #tiles, #D.Pads))
	check("padsNear: sampleAt is bit-identical with the culled pad list on every pad tile", same and #tiles >= 10)
	check("padsNear: it culls most pads (a tile far from every pad keeps none)", culled / #tiles >= 10 and #O.padsNear(F.MinX, F.MinZ, F.MinX + 8, F.MinZ + 8) <= #D.Pads)
end

-- 18. Qasr Melh (win-132): the cistern court's pit, and the salt rim and the street's paving edge as dithered bands, not lines.
do
	local C = O.TerrainDef.Pad.Cistern
	local r = math.rad(C.Yaw)
	local cs, sn = math.cos(r), math.sin(r)
	local rim = O.heightAt(C.X + (C.HX + C.Blend + 1.5) * cs, C.Z - (C.HX + C.Blend + 1.5) * sn)
	-- every 4-stud voxel column within a voxel of the pool (local x +-6.32, z -7.34..+6.15 before the stair) is under the floor slab (3.85 down)
	local worst, columns = -math.huge, 0
	for i = math.floor((C.X - 30) / 4), math.floor((C.X + 30) / 4) do
		for j = math.floor((C.Z - 30) / 4), math.floor((C.Z + 30) / 4) do
			local x, z = i * 4 + 2, j * 4 + 2
			local dx, dz = x - C.X, z - C.Z
			local lx, lz = dx * cs - dz * sn, dx * sn + dz * cs
			if math.abs(lx) <= 10.32 and lz >= -11.34 and lz <= 8 then
				columns += 1
				worst = math.max(worst, O.heightAt(x, z) - (rim - 3.85))
			end
		end
	end
	local outside = 0
	for k = 0, 63 do
		local a = k * math.pi / 32
		local s = 15.2 / math.max(math.abs(math.cos(a)), math.abs(math.sin(a))) -- the square just outside the 30 x 30 court
		local lx, lz = math.cos(a) * s, math.sin(a) * s
		outside = math.max(outside, O.sunkAt(C.X + lx * cs + lz * sn, C.Z - lx * sn + lz * cs))
	end
	print(string.format("cistern pit: rim %.2f, %d pool columns, the highest %.2f below the floor slab; %.3f cut outside the court", rim, columns, -worst, outside))
	check("the cistern pit keeps every pool voxel column under the floor slab", columns >= 20 and worst < -0.3)
	check("the cistern pit is Depth deep at the centre and stays inside the court", outside == 0 and O.sunkAt(C.X, C.Z) == C.Depth)

	-- the street: full limestone paving at the crown, a mixed band where the hard roadW > 0.5 edge was (Off 18..23), along d 300..680
	local road
	for _, rd in D.Roads do if rd.A == "B3_KilnWorks" and rd.B == "B4_SaltPan" then road = rd end end
	local crown, crownLime, band, bandLime, run = 0, 0, 0, 0, 0
	for k = 2, #road.Points do
		local p, q = road.Points[k - 1], road.Points[k]
		local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
		local nx, nz = -(q[2] - p[2]) / seg, (q[1] - p[1]) / seg
		for s = 0, seg - 1e-6, 3 do
			if run + s >= 300 and run + s <= 680 then
				for _, off in { -6, -3, 0, 3, 6, -23, -21, -19, 19, 21, 23 } do
					local x, z = p[1] + (q[1] - p[1]) * s / seg + nx * off, p[2] + (q[2] - p[2]) * s / seg + nz * off
					local _, m = O.surfaceAt(x, z)
					if math.abs(off) <= 6 then
						crown += 1
						if m == "Limestone" then crownLime += 1 end
					else
						band += 1
						if m == "Limestone" then bandLime += 1 end
					end
				end
			end
		end
		run += seg
	end
	print(string.format("qasr street paint: crown %d/%d limestone, edge band (Off 19..23) %d/%d limestone", crownLime, crown, bandLime, band))
	check("the street's crown is limestone paving", crown >= 300 and crownLime == crown)
	check("the street's paving edge is a mixed band, not a line", band >= 300 and bandLime > 0.1 * band and bandLime < 0.9 * band)

	-- the salt pan's rim: flat columns within 6 studs of the wobbling radius are a mix of salt and other paint; 40 studs in, all salt
	local p = O.TerrainDef.SaltPan
	local edge, edgeSalt, inner, innerSalt = 0, 0, 0, 0
	for k = 0, 359 do
		local a = math.rad(k)
		for dr = -60, 10, 2 do
			local x0, z0 = p.X + math.cos(a) * (p.R + dr), p.Z + math.sin(a) * (p.R + dr)
			local x, z = math.floor(x0 / 4) * 4 + 2, math.floor(z0 / 4) * 4 + 2
			local h, m = O.surfaceAt(x, z)
			local _, rw = O.sampleAt(x, z)
			local sx, sz = (O.heightAt(x + 4, z) - h) / 4, (O.heightAt(x, z + 4) - h) / 4
			if rw < 0.05 and math.sqrt(sx * sx + sz * sz) < 0.08 and O.regionAt(x, h, z) == "AridBasin" then
				local n1, nf = math.noise(x / 47 + 5.5, z / 47 + 9.1), math.noise(x / 9 + 1.3, z / 9 - 4.4)
				local gap = p.R * (1 + 0.25 * n1 + 0.08 * nf) - math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
				if math.abs(gap) < 6 then
					edge += 1
					if m == "Salt" then edgeSalt += 1 end
				elseif gap > 40 then
					inner += 1
					if m == "Salt" then innerSalt += 1 end
				end
			end
		end
	end
	print(string.format("salt rim: %d of %d flat rim columns salt; %d of %d flat columns 40+ studs in", edgeSalt, edge, innerSalt, inner))
	check("the salt pan's rim is a dithered band", edge >= 50 and edgeSalt > 0.2 * edge and edgeSalt < 0.8 * edge)
	check("the salt pan's flat interior stays solid salt", inner >= 50 and innerSalt == inner)
end

-- 19. Rectangular pads with optional yaw.
do
	local x, z = -2000, -4720
	local y = O.heightAt(x, z) + 20
	local pad = { X = x, Z = z, Y = y, HX = 40, HZ = 10, R = 0, Blend = 20 }
	local axisAligned = { table.clone(pad) }
	pad.Yaw = 30
	local r = math.rad(pad.Yaw)
	pad.C, pad.S = math.cos(r), math.sin(r)
	local turned = { pad }
	local along = O.sampleAt(x + pad.C * 35, z - pad.S * 35, turned)
	check("turned pad is flat 35 studs along local X", math.abs(along - y) < 0.01)
	-- 35 studs along world X gives local Z = 17.5, so the point is 7.5 studs into the blend.
	local across = O.sampleAt(x + 35, z, turned)
	check("turned pad blends away from its top along world X", math.abs(across - y) > 1)

	for _, point in { { 35, 0 }, { 0, 20 }, { 0, 31 } } do
		local px, pz = x + point[1], z + point[2]
		local dx, dz = math.max(math.abs(px - x) - pad.HX, 0), math.max(math.abs(pz - z) - pad.HZ, 0)
		local t = math.clamp((math.sqrt(dx * dx + dz * dz) - pad.R) / pad.Blend, 0, 1)
		local w = 1 - t * t * (3 - 2 * t)
		local expected = O.sampleAt(px, pz, {})
		if w > 0 then expected += w * (y - expected) end
		check(string.format("pad without yaw matches the original box at (%d, %d)", point[1], point[2]),
			O.sampleAt(px, pz, axisAligned) == expected)
	end
end

-- 20. The Frostmere basin (win-134): Baize's court under the frozen falls, cut into a cirque open to the west.
do
	local fm = def.Frostmere
	local byId = {}
	for _, p in D.Pads do byId[p.Id] = p end
	local listed = true
	for _, p in fm.Pads do
		local q = byId["Frostmere_" .. p.Id]
		listed = listed and q ~= nil and q.X == p.X and q.Z == p.Z and q.Y == p.Y and q.HX == p.HX and q.HZ == p.HZ
	end
	check("every Frostmere pad is in the pad list", listed)
	local function span(x0, x1, z0, z1)
		local lo, hi = math.huge, -math.huge
		for x = x0, x1, 4 do
			for z = z0, z1, 4 do
				local h = O.heightAt(x, z)
				lo, hi = math.min(lo, h), math.max(hi, h)
			end
		end
		return lo, hi
	end
	-- the 220 ring and its 6-stud margin, the forecourt and the approach slab before the west entrance
	local lo, hi = span(-2116, -1884, -4836, -4604)
	check(string.format("the court is flat at the floor (%.2f..%.2f)", lo, hi), lo >= fm.Floor - 0.25 and hi <= fm.Floor + 0.25)
	lo, hi = span(-2236, -2120, -4786, -4654)
	check(string.format("the forecourt is level with the court (%.2f..%.2f)", lo, hi), lo >= fm.Floor - 0.25 and hi <= fm.Floor + 0.25)
	for _, p in fm.Pads do
		check("Frostmere " .. p.Id .. " stands at its height", math.abs(O.heightAt(p.X, p.Z) - p.Y) <= 0.25)
	end
	-- the processional way only descends from the gate terrace to the forecourt, in steps a walker takes
	local rises, worst = 0, 0
	for x = -2600, -2120, 4 do
		local d = O.heightAt(x + 4, -4720) - O.heightAt(x, -4720)
		if d > 0.05 then rises += 1 end
		worst = math.max(worst, math.abs(d))
	end
	check(string.format("the way descends to the court (%d rises, worst step %.2f)", rises, worst), rises == 0 and worst <= 6)
	-- the S1 road keeps its grade past the gate terrace, and Sn01 its ground
	local roadWorst, n = 0, 0
	for _, r in D.Roads do
		if r.A == "Altar_BambooShrine" and r.B == "S1_HeadwaterGorge" then
			for _, p in r.Points do
				if p[2] > -4800 and p[2] < -4600 then
					n += 1
					roadWorst = math.max(roadWorst, math.abs(O.heightAt(p[1], p[2]) - p[3]))
				end
			end
		end
	end
	check(string.format("the S1 road keeps its grade past the gate terrace (worst %.2f)", roadWorst), n >= 5 and roadWorst <= 3)
	local sn01
	for _, g in O.Encounters.Groups do for _, s in g.Spawns do if s.Id == "Sn01_A" then sn01 = s end end end
	check("Sn01 keeps its ground", sn01 ~= nil and math.abs(O.heightAt(sn01.X, sn01.Z) - sn01.Y) <= 0.5)
	-- the cirque closes round the court on the north, east and south and leaves the west open
	local function at(a, r)
		return O.heightAt(fm.X + r * math.cos(math.rad(a)), fm.Z + r * math.sin(math.rad(a)))
	end
	local north, south, ring = 0, 0, true
	for _, a in { -90, -60, -30, 30, 60, 90 } do
		ring = ring and at(a, 420) >= fm.Floor + 100
		if a < 0 then north += at(a, 420) / 3 else south += at(a, 420) / 3 end
	end
	check("the cirque stands 100+ over the floor round the court", ring)
	check(string.format("its north shoulder is the higher (%.0f vs %.0f)", north, south), north > south)
	check(string.format("the west stays open (%.0f)", at(180, 300)), at(180, 300) < fm.Floor + 60)
	local inside = true
	for k = 0, 15 do inside = inside and math.abs(at(k * 22.5, 110) - fm.Floor) <= 0.25 end
	check("no scree reaches into the ring", inside)
	-- the south shoulder lookout (ROUTE_STUDY 7.1): its legs climb at a walking grade on their beds to a level ledge that
	-- overlooks the court and sees the tower and the gate terrace's lantern, the way home on foot
	local look, legWorst, stepWorst = fm.Lookout, 0, 0
	check("the approach ends at the climb's foot", look.Approach[#look.Approach].X == look.Path[1].X and look.Approach[#look.Approach].Z == look.Path[1].Z)
	local legs = {}
	for _, line in { look.Approach, look.Path } do
		for k = 2, #line do table.insert(legs, { A = line[k - 1], B = line[k], First = k == 2 }) end
	end
	for index, leg in legs do
		local a, b = leg.A, leg.B
		local len = math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2)
		local grade = math.abs(b.Y - a.Y) / len
		check(string.format("lookout segment %d is at a walking grade, or is a short level landing (%.2f over %.0f)", index, grade, len),
			(grade > 0 and grade <= 0.36) or (grade == 0 and len <= 16))
		local steps = math.floor(len / 4)
		local prev = O.heightAt(a.X, a.Z)
		for i = 1, steps do
			local t = i / steps
			local h = O.heightAt(a.X + (b.X - a.X) * t, a.Z + (b.Z - a.Z) * t)
			-- a line's first segment fades in from the ground it leaves (the terrace, the climb's foot)
			if not leg.First or t >= 0.1 then legWorst = math.max(legWorst, math.abs(h - (a.Y + (b.Y - a.Y) * t))) end
			stepWorst = math.max(stepWorst, math.abs(h - prev))
			prev = h
		end
	end
	check(string.format("the lookout path lies on its beds, hairpins too (worst %.2f off)", legWorst), legWorst <= 1)
	local painted, samples = 0, 0
	for _, leg in legs do
		local a, b = leg.A, leg.B
		for i = 1, 9 do
			local _, mat = O.surfaceAt(a.X + (b.X - a.X) * i / 10, a.Z + (b.Z - a.Z) * i / 10)
			samples += 1
			if mat == "Slate" or mat == "Ground" then painted += 1 end -- the Snowfields road, or the Forest's where the blend picks it
		end
	end
	check(string.format("the lookout path is painted as a road (%d of %d)", painted, samples), painted == samples)
	check(string.format("the lookout path has no step a walker cannot take (worst %.2f per 4)", stepWorst), stepWorst <= 2)
	local ledge
	for _, p in fm.Pads do if p.Id == "LookoutLedge" then ledge = p end end
	lo, hi = span(ledge.X - ledge.HX + 2, ledge.X + ledge.HX - 2, ledge.Z - ledge.HZ + 2, ledge.Z + ledge.HZ - 2)
	check(string.format("the lookout ledge is level (%.2f..%.2f)", lo, hi), lo >= ledge.Y - 0.25 and hi <= ledge.Y + 0.25)
	check("the ledge stands 60 to 100 over the court floor", ledge.Y - fm.Floor >= 60 and ledge.Y - fm.Floor <= 100)
	local function clear(bx, by, bz)
		local ax, ay, az = ledge.X, ledge.Y + 5.5, ledge.Z
		local worst = math.huge
		for i = 1, 79 do
			local t = i / 80
			local x, z = ax + (bx - ax) * t, az + (bz - az) * t
			worst = math.min(worst, ay + (by - ay) * t - O.heightAt(x, z))
		end
		return worst
	end
	local seeCourt, seeTower, seeLantern = clear(-1990, 376, -4720), clear(-1758, 700, -4720), clear(-2636, 418, -4720)
	check(string.format("from the ledge the court, the tower and the terrace lantern are in sight (%.1f, %.1f, %.1f)", seeCourt, seeTower, seeLantern),
		seeCourt > 1 and seeTower > 1 and seeLantern > 1)
end

-- 21. The Storm Crown (Wyrm apex, 4 Dec 2026): the Azure Wyrm's open summit court, under Shen's peak, reached by the Storm Trail.
do
	local court, A = O.Courts.AzureWyrm, def.WyrmApex
	local lo, hi = math.huge, -math.huge
	local half = court.Arena.Size.X / 2
	for x = court.Arena.Center.X - half, court.Arena.Center.X + half, 8 do
		for z = court.Arena.Center.Z - half, court.Arena.Center.Z + half, 8 do
			local h = O.heightAt(x, z)
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
	end
	check(string.format("the crown is flat at the court's pad under the whole arena (%.2f..%.2f)", lo, hi), lo >= court.PadY - 0.25 and hi <= court.PadY + 0.25)
	check("the crown stays under Shen's summit", A.Y < def.Summit.Y)
	-- the rim matters: 60 studs past the grounds on every side the ground has dropped well below the fall line
	local g = court.Gate.Grounds
	local edge = g.Size.X / 2 + 60
	local drops = 0
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local worst = -math.huge
		for k = -3, 3 do
			local x = g.Center.X + d[1] * edge + d[2] * k * 60
			local z = g.Center.Z + d[2] * edge + d[1] * k * 60
			worst = math.max(worst, O.heightAt(x, z))
		end
		if worst < court.Floor - court.FallBelow - 40 then drops += 1 end
	end
	check(string.format("the crown falls away on all four sides (%d of 4)", drops), drops == 4)
	-- the gate, the muster and the crown stair's head stand on the floor
	local gate = court.Gate
	check("the crown gate stands on the pad", math.abs(O.heightAt(gate.Placement.X, gate.Placement.Z) - court.PadY) <= 0.25)
	check("the crown muster stands on the pad", math.abs(O.heightAt(gate.Muster.Center.X, gate.Muster.Center.Z) - court.PadY) <= 0.25)
	local top
	for _, r in O.Blockout.Ramps do if r.Id == "CrownStair" then top = r.B end end
	check("the crown stair ends on the crown", top ~= nil and math.abs(O.heightAt(top.X, top.Z) - court.PadY) <= 0.5)
	-- the trail: on each landing the walk from one flight's head to the next flight's foot is level at the node
	local byEnd = {}
	for _, r in O.Blockout.Ramps do
		if string.sub(r.Id, 1, 10) == "StormLedge" or r.Id == "CrownStair" then byEnd[r.Edges[1]] = r end
	end
	for _, l in A.Landings do
		local at = O.Nodes[l.Node].Position
		local inn, out
		for key, r in byEnd do
			if string.sub(key, -#l.Node - 1) == ">" .. l.Node then inn = r end
			if string.sub(key, 1, #l.Node + 1) == l.Node .. ">" then out = r end
		end
		local llo, lhi = math.huge, -math.huge
		if inn and out then
			for k = 0, 10 do
				local x = inn.B.X + (out.A.X - inn.B.X) * k / 10
				local z = inn.B.Z + (out.A.Z - inn.B.Z) * k / 10
				local h = O.heightAt(x, z)
				llo, lhi = math.min(llo, h), math.max(lhi, h)
			end
		end
		check(string.format("Storm Trail landing %s is level between its flights (%.2f..%.2f)", l.Node, llo, lhi), llo >= at.Y - 0.5 and lhi <= at.Y + 0.5)
	end
	local flights = 0
	for _, r in O.Blockout.Ramps do
		if string.sub(r.Id, 1, 10) == "StormLedge" or r.Id == "CrownStair" then
			flights += 1
			local run = math.sqrt((r.B.X - r.A.X) ^ 2 + (r.B.Z - r.A.Z) ^ 2)
			check(string.format("Storm Trail flight %s climbs at %.1f degrees", r.Id, math.deg(math.atan((r.B.Y - r.A.Y) / run))), (r.B.Y - r.A.Y) / run <= math.tan(math.rad(33)))
		end
	end
	check("the Storm Trail has its five flights", flights == 5)
end

check("every sunken lane is built", #D.lanes == #O.Lanes and #D.lanes >= 3)
for _, ln in D.lanes do
	print("Sunken lane", ln.L.Road)
	local L, P, cum = ln.L, ln.P, ln.cum
	local function at(sAlong, t)
		for i = 1, #P - 1 do
			if sAlong <= cum[i + 1] then
				local dx, dz = P[i + 1][1] - P[i][1], P[i + 1][2] - P[i][2]
				local len = math.sqrt(dx * dx + dz * dz)
				local u = (sAlong - cum[i]) / len
				return P[i][1] + dx * u + dz / len * t, P[i][2] + dz * u - dx / len * t
			end
		end
		error("past the road end")
	end
	local function hAt(sAlong, t) local x, z = at(sAlong, t) return O.heightAt(x, z) end
	local worst = 0
	for sAlong = L.S0 - 20, L.S1 + 20, 2 do
		worst = math.max(worst, math.abs(hAt(sAlong + 1, 0) - hAt(sAlong - 1, 0)) / 2)
	end
	check(string.format("the lane's long grade stays under 0.2 (%.3f)", worst), worst < 0.2)
	local rise = hAt(L.Crest, 0) - math.min(hAt(L.S0, 0), hAt(L.Dip, 0))
	check(string.format("the crest stands at least 8 studs over the lane's ends and dip (%.1f)", rise), rise >= 8)
	local banks, nb = { [-1] = 0, [1] = 0 }, 0
	for sAlong = L.S0 + 60, L.S1 - 60, 20 do
		nb += 1
		local floor = hAt(sAlong, 0)
		for side = -1, 1, 2 do
			local top = -math.huge
			for t = L.Half, L.Half + 40, 2 do top = math.max(top, hAt(sAlong, side * t)) end
			if top - floor >= 8 then banks[side] += 1 end
		end
	end
	-- the banks are broken by gaps on purpose (players leave the road through them), and up to s 440 the road runs along a natural
	-- ridge where the banks only cancel the fall on either side, so a third of the samples is the bar
	check(string.format("banks of 8+ studs rise on both sides along the lane (%d, %d of %d)", banks[-1], banks[1], nb), banks[-1] >= nb / 3 and banks[1] >= nb / 3)
	local pinched, painted, n = 0, 0, 0
	for sAlong = L.S0, L.S1 - 80, 10 do -- from S0: the pinch must already read at the near camera (s 318)
		n += 1
		local x, z = at(sAlong, 0)
		local _, w = O.sampleAt(x, z)
		if w > 0.5 then painted += 1 end
		local xo, zo = at(sAlong, L.Half * 0.6)
		local _, wo = O.sampleAt(xo, zo)
		if wo < 0.5 then pinched += 1 end
	end
	check(string.format("the road stays painted down the middle and pinched to 0.6 of its old half width (%d, %d of %d)", painted, pinched, n), painted == n and pinched >= n - 2)
	-- the lane runs through woodland with a litter floor (stage 2b, 15 Dec): no mud or bare earth within 150 studs of the road, off the path
	local bare, seen = 0, 0
	for sAlong = L.S0 + 20, L.S1 - 60, 10 do
		for t = -150, 150, 10 do
			local x, z = at(sAlong, t)
			local _, m = O.surfaceAt(x, z)
			if select(2, O.sampleAt(x, z)) > 0.05 then continue end -- the worn path itself is Ground paint
			seen += 1
			if m == "Mud" or m == "Ground" then bare += 1 end
		end
	end
	check(string.format("no mud or bare earth in sight of the lane (%d of %d)", bare, seen), bare == 0)
	local wx, wz = at(L.S0 + 100, 60)
	local fx, fz = at(L.S0 + 100, 200)
	check("the lane woodland covers the banks and fades out beyond", O.laneWood(wx, wz, 80) == 1 and O.laneWood(fx, fz, 80) == 0)
end

print(string.format("overworld terrain: %d passed, %d failed", passed, failed))
if failed > 0 then error("overworld terrain checks failed") end
