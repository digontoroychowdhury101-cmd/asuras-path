--!nonstrict
-- Biome dressing DATA (open-world issues 13-16): Amberfall Ravine, The Saltreach, Frostmere Heads, The Ashen Stair.
-- Run from the project root:
--   work/bin/luau/luau.exe tools/test_biome_dressing.luau       (plain Luau)
--   python3 tools/lune_compat.py tools/test_biome_dressing.luau  (same checks on the Lune shim)
-- Checks per biome: kit slot data, placements stand on the surface (+-0.5) and inside their region, no scatter in an exclusion
-- (re-derived here from Overworld, not from the builder), same list on a fresh rebuild, counts, part / triangle budget, hero
-- footing, roofed interiors (cover, AsuraShelter spans, entrances, extents), lift end-structures, landmarks.
-- Planner (B.plan): part budget per region (and when tightened), nothing on roads / arena pads / altars / encounter spots, a three-scale set
-- piece per site, tiers, distance thinning, noise-mask clustering, determinism, silhouette validity, registered asset fits.
local O = require("../src/shared/Overworld")
local World = require("../src/shared/WorldDefinitions")
local S = require("../src/shared/SliceDressing")
local B = require("../src/shared/BiomeDressing")
local Layout = require("../src/shared/VesperholdLayout")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function dist(x0, z0, x1, z1) return math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) end
local function slopeAt(x, z)
	local h = O.heightAt(x, z)
	local sx, sz = (O.heightAt(x + 4, z) - h) / 4, (O.heightAt(x, z + 4) - h) / 4
	return math.sqrt(sx * sx + sz * sz)
end

-- 1. Kit slots
local slotCount = 0
for name, p in B.Pieces do
	slotCount += 1
	check(name .. " has a positive size", p.Size[1] > 0 and p.Size[2] > 0 and p.Size[3] > 0)
	local heroSlot = B.Slots[name] -- a hero slot is the uploaded hero's spec (same table, registry key = the hero's name)
	check(name .. " is not a slice piece, adopts its definition, or is a hero slot", if heroSlot then B.Pieces[heroSlot] == p and p.Key == heroSlot and B.Shared[name] == nil
		else (S.Pieces[name] == nil) ~= (B.Shared[name] == true) and (S.Pieces[name] == nil or p.Subs == S.Pieces[name].Subs))
	local subTris = 0
	for _, sb in p.Subs do
		check(name .. "__" .. sb.Name .. " under the 18k tri cap", sb.Tris < 18000)
		subTris += sb.Tris
	end
	check(name .. " tris are the sub-mesh sum", p.Tris == subTris and p.MeshParts == #p.Subs and p.PlaceholderParts >= 1)
	check(name .. " has a radius and sink", p.Radius > 0 and p.Sink >= 0)
end
check("kit slot list has the expected size (" .. slotCount .. ")", slotCount >= 140 and slotCount <= 320) -- win-118: 27 ravine and village pieces; win-132: Qasr courts, Sword v2; the Ice Dragon's 6
check("the four biomes are listed in order", #B.Order == 4 and B.Order[1] == "GoldenRavine" and B.Order[4] == "MountainAscent")

-- Exclusion circles re-derived from Overworld (the slice test's list; heroes are added per biome)
local K = S.Keep
local baseCircles = {}
local function circle(list, x, z, keep) table.insert(list, { X = x, Z = z, Keep = keep }) end
for _, a in O.Altars do circle(baseCircles, a.Placement.X, a.Placement.Z, K.Altar); circle(baseCircles, a.Spawn.X, a.Spawn.Z, K.Arrival); circle(baseCircles, a.Exit.X, a.Exit.Z, K.Arrival) end
for _, r in O.Rings do circle(baseCircles, r.X, r.Z, K.Ring) end
circle(baseCircles, O.Blockout.ReturnGate.X, O.Blockout.ReturnGate.Z, K.ReturnGate)
for _, sh in O.Blockout.Shelters do
	local half, k = 0.5 * math.sqrt(sh.W ^ 2 + sh.D ^ 2), {}
	for cls, pad in K.Shelter do k[cls] = half + pad end
	circle(baseCircles, sh.X, sh.Z, k)
end
for _, group in { O.Blockout.Bridges, O.Blockout.Ramps, O.Blockout.Lifts } do
	for _, b in group do circle(baseCircles, b.A.X, b.A.Z, K.SpanEnd); circle(baseCircles, b.B.X, b.B.Z, K.SpanEnd) end
end
for _, pt in O.Blockout.Portals do circle(baseCircles, pt.X, pt.Z, K.SpanEnd) end
local function home(x, z, mob)
	local leash = World.Mobs[mob].AI.LeashRange
	check("MobLeash " .. mob .. " matches WorldDefinitions", S.MobLeash[mob] == leash and B.MobLeash[mob] == leash)
	local k = {}
	for cls, f in K.Leash do k[cls] = f * leash end
	circle(baseCircles, x, z, k)
end
for _, e in O.EncounterSpots do home(e.Placement.X, e.Placement.Z, e.Mob) end
for _, m in O.Minibosses do
	home(m.Placement.X, m.Placement.Z, m.Id)
	for _, crew in m.Crew or {} do home(crew.Placement.X, crew.Placement.Z, crew.Mob) end -- M1-03: the captain's diggers
end
home(O.Training.Placement.X, O.Training.Placement.Z, "SparringPhantom")
local roads = {}
for _, road in O.terrainData().Roads do
	for k = 2, #road.Points do table.insert(roads, { road.Points[k - 1], road.Points[k] }) end
end

-- (Ravine hero min 70 -> 55: cliff-stair flights on flat or sheer ground are now dropped, see STAIR_FAMILY.)
-- Expected counts: { total min, total max, hero min, scatter min, interior min } and per-piece exact counts.
local EXPECT = {
	GoldenRavine = { 1100, 1900, 55, 900, 40, { Ravine_Lift_Station = 6, Cave_Mouth_Arch = 1, Ravine_Mausoleum = 1, Ravine_Span_Pylon = 4, Ravine_Rope_Post = 4, Ravine_Grotto_Landing = 1 } },
	AridBasin = { 1200, 1900, 60, 1000, 15, { Basin_Gate_Statue = 1, Cave_Mouth_Arch = 1, Basin_Kiln_Shed = 1, Basin_Cistern_Pavilion = 1, Basin_Kiln_Stack = 2 } },
	Snowfields = { 1200, 1900, 150, 1000, 0, { Snow_Watch_Beacon = 1, Snow_Refuge_Hut = 1, Snow_Windbreak = 8 } },
	MountainAscent = { 1000, 1900, 60, 900, 5, { Summit_Temple_Pagoda = 1, Summit_Temple_Wing = 1, Mtn_Thousand_Steps_Gate = 1, Mtn_Lift_Station = 2, Mtn_Refuge_Hall = 1, Mtn_Pass_Gate = 1,
		Ash_Guard_Post = 3, Ash_Pilgrim_Shelter = 2, Ash_Broken_Landing = 3, Ash_Chain_Anchor = 3, Ash_Chained_Rock_A = 1, Ash_Chained_Rock_B = 1 } },
}
local LANDMARK_REACH = 150
local summary, usedPieces = {}, {}

for _, id in B.Order do
	local def = B.Defs[id]
	local bounds = O.Regions[id].Bounds
	local t0 = os.clock()
	local R = B.build(id, true)
	local seconds = os.clock() - t0
	local E = EXPECT[id]
	local function signature(r)
		local out = {}
		for _, p in r.Placements do
			table.insert(out, string.format("%s|%s|%.3f|%.3f|%.3f|%.2f|%.3f", p.Id, p.Piece, p.X, p.Z, p.Y, p.Yaw, p.Scale))
		end
		return table.concat(out, ";")
	end
	check(id .. ": a fresh rebuild gives the same placements", signature(B.build(id, true)) == signature(R))
	check(id .. ": the memoised build is the same object", B.build(id) == B.build(id))
	check(id .. ": build takes under 20 s (" .. string.format("%.1f", seconds) .. ")", seconds < 20)

	local heroes, interior, scatter = {}, {}, {}
	local ids = {}
	for _, p in R.Placements do
		check(id .. ": unique id " .. p.Id, not ids[p.Id])
		ids[p.Id] = true
		usedPieces[p.Piece] = true
		usedPieces[B.Pieces[p.Piece].Key or p.Piece] = true
		if p.Kind == "Hero" then table.insert(heroes, p) elseif p.Kind == "Interior" then table.insert(interior, p) else table.insert(scatter, p) end
	end
	local n = #R.Placements
	check(id .. ": total placements in range (" .. n .. ")", n >= E[1] and n <= E[2])
	check(id .. ": hero count (" .. #heroes .. ")", #heroes >= E[3])
	check(id .. ": scatter count (" .. #scatter .. ")", #scatter >= E[4])
	check(id .. ": interior count (" .. #interior .. ")", #interior >= E[5])
	for _, class in B.Classes do check(id .. ": scatter has " .. class, (R.ByClass[class] or 0) > 20) end
	for piece, count in E[6] do check(id .. ": " .. piece .. " x" .. count .. " (" .. tostring(R.Counts[piece]) .. ")", R.Counts[piece] == count) end

	-- Budget (per biome, the slice's numbers)
	local Bd = B.Budget
	check(id .. ": mesh parts " .. R.MeshParts .. " <= " .. Bd.MeshParts, R.MeshParts <= Bd.MeshParts)
	check(id .. ": placeholder parts " .. R.PlaceholderParts .. " <= " .. Bd.PlaceholderParts, R.PlaceholderParts <= Bd.PlaceholderParts)
	check(id .. ": tris " .. R.Tris .. " <= " .. Bd.Tris, R.Tris <= Bd.Tris)
	check(id .. ": tris with detail dropped " .. R.TrisLod .. " <= " .. Bd.TrisLod, R.TrisLod <= Bd.TrisLod)
	check(id .. ": placements <= " .. Bd.Placements, n <= Bd.Placements)
	local worstCell = 0
	for key, c in R.Cells do
		check(id .. ": cell key " .. key, key:match("^%-?%d+,%-?%d+$") ~= nil and c.Needs[key] == true)
		local parts = 0
		for _, p in c.Placements do parts += B.Pieces[p.Piece].PlaceholderParts end
		worstCell = math.max(worstCell, parts)
	end
	check(id .. ": busiest cell " .. worstCell .. " placeholder parts <= 900", worstCell <= 900)

	-- Surface and region
	local worst = 0
	for _, p in R.Placements do
		local thru
		for _, c in R.Interiors do if c.Id == p.Cave and c.Through then thru = O.Regions[c.Through].Bounds end end
		check(id .. ": " .. p.Id .. " inside the region box", B.inBox(bounds, p.X, p.Z) or (thru ~= nil and B.inBox(thru, p.X, p.Z)))
		if p.Kind ~= "Interior" and not p.Masonry and not p.Hang then -- Masonry heroes stand on the castle (the masonry check seats them); Hang rows hang (the chasm check)
			worst = math.max(worst, math.abs(p.Y - O.heightAt(p.GX, p.GZ)))
		end
	end
	check(id .. ": every surface placement is on the surface (worst " .. string.format("%.3f", worst) .. ")", worst <= 0.5)

	-- Scatter exclusions and terrain, from the rules
	local circles = {}
	for _, c in baseCircles do table.insert(circles, c) end
	for _, h in heroes do
		local k = {}
		for cls, pad in K.Hero do k[cls] = B.Pieces[h.Piece].Radius * h.Scale + pad end
		circle(circles, h.X, h.Z, k)
	end
	local cuttings = {}
	for _, c in R.Interiors do
		local tx, tz = (c.B.X - c.A.X) / c.Length, (c.B.Z - c.A.Z) / c.Length
		for _, o in c.Open do
			local d = o.From
			while d <= o.To do
				table.insert(cuttings, { X = c.A.X + tx * d, Z = c.A.Z + tz * d, R = c.Width / 2 + 8 })
				d += 8
			end
		end
	end
	local violations, trees = {}, {}
	for _, p in scatter do
		local cls, rule = p.Class, def.Scatter[p.Class]
		for _, c in circles do
			if dist(p.X, p.Z, c.X, c.Z) < c.Keep[cls] - 1e-6 then table.insert(violations, p.Id .. " inside a circle at " .. c.X .. "," .. c.Z) end
		end
		for _, s in roads do
			if S.segDist(s[1][1], s[1][2], s[2][1], s[2][2], p.X, p.Z) < K.Road[cls] - 1e-6 then table.insert(violations, p.Id .. " on a road") break end
		end
		for _, w in B.walks(id) do
			for k = 2, #w.Points do
				if S.segDist(w.Points[k - 1][1], w.Points[k - 1][2], w.Points[k][1], w.Points[k][2], p.X, p.Z) < K.Road[cls] - 1e-6 then table.insert(violations, p.Id .. " on a walked route") break end
			end
		end
		for _, c in cuttings do
			if dist(p.X, p.Z, c.X, c.Z) < c.R - 1e-6 then table.insert(violations, p.Id .. " in a cave cutting") break end
		end
		if rule.Tall then
			for _, l in R.Lanes do
				if S.segDist(l[1], l[2], l[3], l[4], p.X, p.Z) < def.Lane.HalfWidth - 1e-6 then table.insert(violations, p.Id .. " blocks the landmark lane") break end
			end
		end
		local h, roadW, channelW, chasmW = O.sampleAt(p.X, p.Z)
		local slope = slopeAt(p.X, p.Z)
		local mat = O.materialAt(p.X, p.Z, h, slope, roadW, channelW, chasmW)
		if slope >= rule.MaxSlope then table.insert(violations, p.Id .. " too steep") end
		if channelW >= 0.05 or chasmW >= 0.01 or h <= 3 or roadW >= 0.5 then table.insert(violations, p.Id .. " in water, channel, chasm or road") end
		local allowed = if rule.ByMaterial and rule.ByMaterial[mat] then 1 else (rule.Material[mat] or 0)
		if allowed <= 0 then table.insert(violations, p.Id .. " on " .. mat) end
		if B.altFactor(rule.Alt, h) <= 0 then table.insert(violations, p.Id .. " outside its altitude band") end
		if (O.blendAt(p.X, p.Z)[id] or 0) <= 0 then table.insert(violations, p.Id .. " outside the region blend") end
		if cls == "Tree" then table.insert(trees, p) end
	end
	if #violations > 0 then print("  " .. id .. " first violations: " .. table.concat(violations, "; ", 1, math.min(#violations, 6))) end
	check(id .. ": no scatter placement lies in an exclusion (" .. #scatter .. " checked, " .. #violations .. " violations)", #violations == 0)
	check(id .. ": scatter was actually checked", #scatter > 500 and #circles >= 40 and #roads >= 100)
	local tight = 0
	for i = 1, #trees do
		for j = i + 1, #trees do
			local a, b = trees[i], trees[j]
			local ra, rb = B.Pieces[a.Piece].Radius * a.Scale, B.Pieces[b.Piece].Radius * b.Scale
			if dist(a.X, a.Z, b.X, b.Z) < 0.65 * (ra + rb) - 1e-6 then tight += 1 end
		end
	end
	check(id .. ": trees keep 0.65 crown spacing", tight == 0)
	check(id .. ": the landmark lane exists (" .. #R.Lanes .. " sight lines)", #R.Lanes >= 2)

	-- Heroes
	local bad = {}
	local worstRelief = 0
	-- A Masonry hero stands on a castle pinnacle, 150+ studs above the ground: only an altar or encounter home at its own level
	-- (within 30 studs of its Y) can sit under it, and the ground's slope, chasm, channel and roads lie far below.
	local function level(h, pl) return not h.Masonry or (pl.Y ~= nil and math.abs(pl.Y - h.Y) < 30) end
	for _, h in heroes do
		local p = B.Pieces[h.Piece]
		local _, roadW, channelW, chasmW = O.sampleAt(h.GX, h.GZ)
		local slope = slopeAt(h.GX, h.GZ)
		local onGround = not (h.Cliff or h.Shelf or h.Masonry)
		if onGround and slope >= 0.9 then table.insert(bad, h.Id .. " slope " .. string.format("%.2f", slope)) end
		if onGround and chasmW >= 0.01 then table.insert(bad, h.Id .. " in the chasm") end
		if channelW >= 0.5 and not h.Road and not h.Masonry then table.insert(bad, h.Id .. " in a channel") end
		if h.Shelf and chasmW < 0.01 then table.insert(bad, h.Id .. " is not on the chasm shelf") end
		if not h.Road and h.Kind == "Hero" and not h.Cliff and not h.Masonry then
			local d = math.huge
			for _, s in roads do d = math.min(d, S.segDist(s[1][1], s[1][2], s[2][1], s[2][2], h.X, h.Z)) end
			if d < 9 and not h.Shelter and not h.CaveMouth and not h.LiftEnd and not h.Landmark and p.Radius < 12 then table.insert(bad, h.Id .. " on a road (" .. string.format("%.1f", d) .. ")") end
		end
		for _, a in O.Altars do
			if h.Kind == "Hero" and not h.Cliff and level(h, a.Placement) and dist(h.X, h.Z, a.Placement.X, a.Placement.Z) < 14 then table.insert(bad, h.Id .. " on the altar " .. a.Id) end
		end
		for _, e in O.EncounterSpots do
			-- Go02_A stands on the ShelfWest ramp line (blockout data, not this lane's to move): cliff stairs are waived
			if not h.Cliff and level(h, e.Placement) and dist(h.X, h.Z, e.Placement.X, e.Placement.Z) < 12 then table.insert(bad, h.Id .. " on the encounter home " .. e.Spawn) end
		end
		if p.Structure and onGround and h.Kind == "Hero" and p.Radius > 12 then
			local lo, hi = math.huge, -math.huge
			local hw, hd = p.Size[1] / 2 * h.Scale, p.Size[3] / 2 * h.Scale
			local cy, sy = math.cos(math.rad(h.Yaw)), math.sin(math.rad(h.Yaw))
			for _, cx in { -hw, hw } do
				for _, cz in { -hd, hd } do
					local y = O.heightAt(h.X + cx * cy + cz * sy, h.Z - cx * sy + cz * cy)
					lo, hi = math.min(lo, y), math.max(hi, y)
				end
			end
			worstRelief = math.max(worstRelief, hi - lo)
			if hi - lo > 45 then table.insert(bad, h.Id .. " footprint relief " .. string.format("%.0f", hi - lo)) end
		end
	end
	if #bad > 0 then print("  " .. id .. " hero problems: " .. table.concat(bad, "; ", 1, math.min(#bad, 10))) end
	check(id .. ": hero footing (" .. #heroes .. " heroes, " .. #bad .. " problems, worst footprint relief " .. string.format("%.0f", worstRelief) .. ")", #bad == 0)

	-- Masonry heroes (win-132, the Vesperhold precincts): each seat is a pinnacle top (VesperholdLayout.Pinnacles; the top course is
	-- square, centred and unturned) at Overworld.Vesperhold.Y + Top. The footprint stays 2 studs inside that top, clear of every keep
	-- core whose height range it shares, 2 studs clear of the keep's wall cladding and buttresses (VesperholdLayout.slots), and 64
	-- studs above the terrain. BiomeDressingService casts no ground ray for a Masonry row: it stands the piece 2 studs above its Y,
	-- which its Sink takes back.
	local masonry, masonryBad = 0, {}
	local g = O.Vesperhold
	local gc, gs = math.cos(math.rad(g.Yaw)), math.sin(math.rad(g.Yaw))
	-- GothicCitadel.luau CLAD: these groups' bodies project outward from the slot along local +Z; every other group centres on it.
	local CLAD = { Arcade = true, Bastion = true, Balustrade = true, Lancet = true, Rose = true, Portal = true }
	local castleSlots
	-- An oriented rectangle in the castle plan as its corners in order (local X along (cos, -sin), local Z along (sin, cos)).
	local function rect(cx: number, cz: number, hx: number, hz: number, yaw: number): { { number } }
		local c, s = math.cos(yaw), math.sin(yaw)
		local out = {}
		for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			local lx, lz = k[1] * hx, k[2] * hz
			table.insert(out, { cx + lx * c + lz * s, cz - lx * s + lz * c })
		end
		return out
	end
	-- Separating-axis test on two convex corner lists: true unless some edge normal parts them by more than pad.
	local function near(A: { { number } }, C: { { number } }, pad: number): boolean
		for _, P in { A, C } do
			for i = 1, #P do
				local p, q = P[i], P[i % #P + 1]
				local ax, az = q[2] - p[2], p[1] - q[1]
				local len = math.sqrt(ax * ax + az * az)
				ax, az = ax / len, az / len
				local a0, a1, c0, c1 = math.huge, -math.huge, math.huge, -math.huge
				for _, v in A do
					local d = v[1] * ax + v[2] * az
					a0, a1 = math.min(a0, d), math.max(a1, d)
				end
				for _, v in C do
					local d = v[1] * ax + v[2] * az
					c0, c1 = math.min(c0, d), math.max(c1, d)
				end
				if a0 > c1 + pad or c0 > a1 + pad then return false end
			end
		end
		return true
	end
	for _, h in heroes do
		if h.Masonry then
			masonry += 1
			castleSlots = castleSlots or Layout.slots(function(x: number, z: number): number return O.heightAt(g.X - z, g.Z + x) - g.Y end)
			local p = B.Pieces[h.Piece]
			local pin
			for _, r in Layout.Pinnacles do
				if math.abs(g.Y + r.Top - h.Y) < 1e-6 then pin = r end
			end
			if pin == nil then
				table.insert(masonryBad, h.Id .. " Y " .. h.Y .. " is on no pinnacle top")
				continue
			end
			local hc, hs = math.cos(math.rad(h.Yaw)), math.sin(math.rad(h.Yaw))
			local hw, hd = p.Size[1] / 2 * h.Scale, p.Size[3] / 2 * h.Scale
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			local plan = {} -- the footprint's corners in the castle frame, in order
			for _, k in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
				local cx, cz = k[1] * hw, k[2] * hd
				local wx, wz = h.X + cx * hc + cz * hs, h.Z - cx * hs + cz * hc
				local dx, dz = wx - g.X, wz - g.Z
				local lx, lz = dx * gc - dz * gs, dx * gs + dz * gc -- castle frame: +X across the gate, +Z toward the approach
				table.insert(plan, { lx, lz })
				x0, x1, z0, z1 = math.min(x0, lx), math.max(x1, lx), math.min(z0, lz), math.max(z1, lz)
				if math.abs(lx - pin.X) > pin.HX - 2 or math.abs(lz - pin.Z) > pin.HZ - 2 then
					table.insert(masonryBad, h.Id .. string.format(" corner (%.0f, %.0f) off the pinnacle top", lx, lz))
				end
				if h.Y - O.heightAt(wx, wz) < 64 then table.insert(masonryBad, h.Id .. " within 64 studs of the terrain") end
			end
			local y0, y1 = pin.Top, pin.Top + p.Size[2] * h.Scale
			for _, k in Layout.KeepCores do
				if x0 < k[3] and x1 > k[2] and z0 < k[7] and z1 > k[6] and y0 < k[5] and y1 > k[4] then
					table.insert(masonryBad, h.Id .. " overlaps the keep core " .. k[1])
				end
			end
			for _, s in castleSlots do
				local d = Layout.Piece[s.Piece]
				if d and s.Y < y1 and s.Y + d[2] * s.SY > y0 then
					local dp = d[3] * s.SZ
					local off = if CLAD[s.Group] then dp / 2 else 0
					if near(plan, rect(s.X + off * math.sin(s.Yaw), s.Z + off * math.cos(s.Yaw), d[1] * s.SX / 2, dp / 2, s.Yaw), 2) then
						table.insert(masonryBad, h.Id .. " within 2 studs of slot " .. s.Id .. " " .. s.Piece .. " [" .. s.Group .. "]")
					end
				end
			end
		end
	end
	local masonryWant = if id == "Snowfields" then 9 else 0
	if #masonryBad > 0 then print("  " .. id .. " masonry problems: " .. table.concat(masonryBad, "; ", 1, math.min(#masonryBad, 10))) end
	check(id .. ": " .. masonry .. " masonry heroes (want " .. masonryWant .. ") seat inside a pinnacle top, clear of the keep cores and cladding", masonry == masonryWant and #masonryBad == 0)

	-- Stairs (mac-17): a flight climbs toward local -Z from its underside at the +Z end, so it must face the rising ground and sit 0..2 studs into the ground at the low end
	local stairs, stairBad = 0, {}
	for _, h in heroes do
		local p = B.Pieces[h.Piece]
		if p.Subs[1].Shape == "Steps" then
			stairs += 1
			local half = p.Size[3] / 2 * h.Scale
			local sy, cy = math.sin(math.rad(h.Yaw)), math.cos(math.rad(h.Yaw))
			local lowG, highG = O.heightAt(h.X + sy * half, h.Z + cy * half), O.heightAt(h.X - sy * half, h.Z - cy * half)
			local sink = lowG - (h.Y - h.Sink * h.Scale)
			if highG < lowG - 0.5 then table.insert(stairBad, h.Id .. " climbs down the slope") end
			if sink < 0 or sink > 2 then table.insert(stairBad, h.Id .. " low-end sink " .. string.format("%.1f", sink)) end
			-- Both ends, every region: columns stand from the flat underside, so the top tread must not end more than 1 stud below the ground at the high end, and the underside must not float more than 2 studs above the ground at either end
			local under = h.Y - h.Sink * h.Scale
			local topY = under + p.Subs[1].Steps * p.Subs[1].Rise * h.Scale
			if topY < highG - 1 then table.insert(stairBad, h.Id .. " high end buried " .. string.format("%.1f", highG - topY)) end
			if topY > highG + 2 then table.insert(stairBad, h.Id .. " top tread floats " .. string.format("%.1f", topY - highG) .. " above the high-end ground") end
			if under - lowG > 2 or under - highG > 2 then table.insert(stairBad, h.Id .. " floats " .. string.format("%.1f", math.max(under - lowG, under - highG))) end
		end
	end
	if #stairBad > 0 then print("  " .. id .. " stair problems: " .. table.concat(stairBad, "; ", 1, math.min(#stairBad, 10))) end
	check(id .. ": " .. stairs .. " stair flights face the rising slope, sit 0..2 studs into the ground at the low end, and neither bury nor float at the high end", #stairBad == 0)

	-- Landmarks
	for lid, lm in O.Landmarks do
		if lm.Region == id and not lm.Kit then -- a Kit entry's model is its LandmarkLayout kit, not a dressing hero
			local found
			for _, h in heroes do
				if h.Landmark and dist(h.X, h.Z, lm.Position.X, lm.Position.Z) <= LANDMARK_REACH then found = h end
			end
			check(id .. ": landmark " .. lid .. " has a Persistent hero within " .. LANDMARK_REACH, found ~= nil)
		end
	end

	-- Interiors: roofed, buried, with an entrance and AsuraShelter spans
	for _, c in R.Interiors do
		local tag = id .. ": " .. c.Id
		check(tag .. " is a known POI or shelter", c.Poi ~= nil)
		local poiOk = false
		for _, p in O.POIs do if p.Id == c.Poi and (p.Kind == "Cave" or p.Kind == "Gallery") then poiOk = true end end
		check(tag .. " matches a Cave or Gallery POI", poiOk)
		check(tag .. " roof is tagged AsuraShelter", c.Tag == "AsuraShelter" and #c.Roofs >= 1)
		check(tag .. " roof covers at least 60% of its length (" .. string.format("%.0f/%.0f", c.RoofLength, c.Length) .. ")", c.RoofLength >= 0.6 * c.Length)
		local spanSum = 0
		for _, rf in c.Roofs do
			spanSum += rf.Length
			check(tag .. " roof span carries the tag and a thickness", rf.Tag == "AsuraShelter" and rf.Thickness >= 3 and rf.Width > c.Width)
		end
		check(tag .. " roof spans add up to the roofed length", math.abs(spanSum - c.RoofLength) < 1e-6)
		for _, o in c.Open do
			check(tag .. " entrance cutting under 60 studs (" .. string.format("%.0f", o.To - o.From) .. ")", o.To - o.From <= 60)
		end
		-- extents inside the region (or the region the passage runs through)
		local ex = c.Extents
		local other = if c.Through then O.Regions[c.Through].Bounds else nil
		for _, pt in { { ex.X0, ex.Z0 }, { ex.X1, ex.Z0 }, { ex.X0, ex.Z1 }, { ex.X1, ex.Z1 } } do
			check(tag .. " extents corner inside the region or its through region", B.inBox(bounds, pt[1], pt[2]) or (other ~= nil and B.inBox(other, pt[1], pt[2])))
		end
		-- mouth arch at the portal
		if c.MouthA then
			local portalOk = false
			for _, pt in O.Blockout.Portals do
				if dist(pt.X, pt.Z, c.MouthA.X, c.MouthA.Z) < 1 then portalOk = true end
			end
			check(tag .. " mouth is a Blockout portal", portalOk)
			local arch
			for _, h in heroes do if h.CaveMouth == c.Id then arch = h end end
			check(tag .. " has a Cave_Mouth_Arch at its mouth", arch ~= nil and arch.Piece == "Cave_Mouth_Arch" and dist(arch.X, arch.Z, c.MouthA.X, c.MouthA.Z) < 6)
		end
		if c.Through then
			local fm = c.ForestMouth
			local ok = false
			for _, pt in O.Blockout.Portals do if pt.Region == c.Through and dist(pt.X, pt.Z, fm.X, fm.Z) < 1 then ok = true end end
			check(tag .. " far mouth is a " .. c.Through .. " portal (arch owned by that biome)", ok)
		end
		-- buried: re-derive the ground over every roof slab (centre and both walls) from the terrain
		local slabs, minCover = 0, math.huge
		if c.Mode == "Carved" then
			for _, p in interior do
				if p.Cave == c.Id and p.Roof then
					slabs += 1
					local rad = math.rad(p.Yaw)
					local fx, fz = math.sin(rad), math.cos(rad) -- along the passage
					local w = c.Width / 2
					local g = math.min(O.heightAt(p.X, p.Z), O.heightAt(p.X - fz * w, p.Z + fx * w), O.heightAt(p.X + fz * w, p.Z - fx * w),
						O.heightAt(p.X + fx * 12, p.Z + fz * 12), O.heightAt(p.X - fx * 12, p.Z - fz * 12))
					minCover = math.min(minCover, g - (p.Y + c.RoofThickness))
				end
			end
			check(tag .. " every roof slab lies under the ground (" .. slabs .. " slabs, least cover " .. string.format("%.1f", minCover) .. ")", slabs >= 2 and minCover >= 1.5)
		else
			for _, p in interior do if p.Cave == c.Id and p.Roof then slabs += 1 end end
			check(tag .. " built roof has slabs (" .. slabs .. ")", slabs >= 2)
		end
		check(tag .. " has ribs, stairs or lights inside", c.Ribs >= 2)
		local pieceSet = {}
		for _, p in interior do if p.Cave == c.Id then pieceSet[p.Piece] = true; check(tag .. " " .. p.Id .. " stands on the interior floor", p.Y >= ex.Y0 - 0.5 and p.Y <= ex.Y1) end end
		check(tag .. " uses roof slabs and rib arches", pieceSet.Cave_Roof_Slab and pieceSet.Cave_Rib_Arch)
	end

	-- Lifts: both ends are built stations, the map shows the link
	for _, lf in B.Lifts[id] do
		local tag = id .. ": lift " .. lf.Id
		local bl
		for _, l in O.Blockout.Lifts do if l.Id == lf.Id then bl = l end end
		check(tag .. " exists in the blockout", bl ~= nil)
		local a, b2
		for _, h in heroes do
			if h.LiftEnd == lf.Id then
				if dist(h.X, h.Z, bl.A.X, bl.A.Z) < 4 then a = h end
				if dist(h.X, h.Z, bl.B.X, bl.B.Z) < 4 then b2 = h end
			end
		end
		check(tag .. " has a station at each end", a ~= nil and b2 ~= nil and a ~= b2)
		local e
		for _, ed in O.Edges do if ed.A .. ">" .. ed.B == lf.Edge then e = ed end end
		check(tag .. " the map link is a shortcut edge", e ~= nil and e.Kind == "shortcut" and O.Nodes[e.A] ~= nil and O.Nodes[e.B] ~= nil)
		check(tag .. " the lift is carried by its edge", e ~= nil and table.find(bl.Edges, lf.Edge) ~= nil)
		local poi = false
		for _, p in O.POIs do if p.Id == lf.Poi and p.Kind == "Lift" then poi = true end end
		check(tag .. " is a Lift POI", poi)
	end

	table.insert(summary, string.format("%-15s placements %4d = hero %3d + interior %2d + scatter %4d (%s)  parts %4d/%4d  tris %.2fM (%.2fM lod)  cells %d  dropped %d  %.1fs",
		id, n, #heroes, #interior, #scatter,
		string.format("R%d T%d S%d F%d G%d", R.ByClass.Rock, R.ByClass.Tree, R.ByClass.Shrub, R.ByClass.Fern, R.ByClass.Grass),
		R.MeshParts, R.PlaceholderParts, R.Tris / 1e6, R.TrisLod / 1e6, (function() local c = 0 for _ in R.Cells do c += 1 end return c end)(), R.Dropped, seconds))
end

-------------------------------------------------------------------------------------------------
-- Planner: B.plan(region). Silhouettes and tiers (data), then per region: part budget, exclusions, set piece per site, tiers,
-- thinning, noise-mask clustering, determinism.
-------------------------------------------------------------------------------------------------

local SHAPES = { Block = true, Cylinder = true, Wedge = true }
local tierSeen = { Large = 0, Medium = 0, Small = 0 }
for name, p in B.Pieces do
	local tag = "silhouette " .. name
	local longest = math.max(p.Size[1], p.Size[2], p.Size[3])
	check(tag .. ": tier " .. tostring(p.Tier) .. " matches its longest side",
		tierSeen[p.Tier] ~= nil and (p.Tier == "Large") == (longest >= B.TierMin.Large) and (p.Tier == "Small") == (longest < B.TierMin.Medium))
	if tierSeen[p.Tier] then tierSeen[p.Tier] += 1 end
	if p.Arch == "Steps" then
		check(tag .. ": step count is the part count", p.Parts == p.Subs[1].Steps and p.Parts >= 2)
	else
		check(tag .. ": archetype " .. tostring(p.Arch) .. " has 1 to 4 primitives (" .. #p.Sil .. ")", B.Silhouettes[p.Arch] ~= nil and #p.Sil >= 1 and #p.Sil <= 4 and p.Parts == #p.Sil)
		local top, lo, hi = 0, math.huge, -math.huge
		for i, t in p.Sil do
			local inside = SHAPES[t.Shape] ~= nil and t.W > 0 and t.D > 0 and t.Y1 > t.Y0 and t.Y0 >= -1e-9 and t.Y1 <= 1 + 1e-9
				and math.abs(t.Cx) + t.W / 2 <= 0.5 + 1e-9 and math.abs(t.Cz) + t.D / 2 <= 0.5 + 1e-9 and p.Subs[t.Sub] ~= nil
			check(tag .. " primitive " .. i .. " sits inside the box on a real sub-mesh", inside)
			check(tag .. " primitive " .. i .. " is at least 0.2 studs each way", t.W * p.Size[1] >= 0.2 and t.D * p.Size[3] >= 0.2 and (t.Y1 - t.Y0) * p.Size[2] >= 0.2)
			top, lo, hi = math.max(top, t.Y1), math.min(lo, t.Cx - t.W / 2), math.max(hi, t.Cx + t.W / 2)
		end
		check(tag .. ": the silhouette reaches the box top and most of its width", top >= 0.98 and hi - lo >= 0.7)
	end
end
for tier, n in tierSeen do check("tier " .. tier .. " holds at least 8 kit slots (" .. n .. ")", n >= 8) end
local assetCount = 0
for name, a in B.Assets do
	assetCount += 1
	check("asset fit " .. name .. " names a registry file, a numeric id and a ServerStorage path",
		type(a.Registry) == "string" and a.Registry:match("^assets/[%w_]+_UPLOADED%.json$") ~= nil and type(a.Id) == "number" and a.Id > 0 and type(a.Path) == "string" and a.Path ~= "")
end
check("registered asset fits exist (" .. assetCount .. ")", assetCount >= 10)
for id, kitDef in B.SetKits do
	for tier, list in kitDef do
		check(id .. " set kit " .. tier .. " is not empty", #list >= 2)
		for _, name in list do check(id .. " set kit " .. name .. " is a " .. tier .. " piece", B.Pieces[name] ~= nil and B.Pieces[name].Tier == tier) end
	end
end

-- Upload kits (lanes D5, K): every piece of the Amberfall, Saltreach, Frostmere and Ashen manifests has a placeholder spec. Rows are this test's own copy of
-- upload_manifest.json { piece, size_studs_xyz_roblox (X, Y up, Z), tris_total, sub_meshes }.
local AMBERFALL = {
	{ "Amber_Maple_Red", 37.2, 42.0, 40.5, 14698, "Bark:1602 Leaves_Detail:9640 Leaves_Mass:3456" },
	{ "Amber_Stump", 15.2, 7.3, 15.2, 774, "Bark:756 Ends:18" },
	{ "Amber_Grass_Pale", 6.8, 5.1, 7.1, 770, "Blades:770" },
	{ "Amber_Maple_Gold", 45.2, 36.5, 40.5, 18368, "Bark:1984 Leaves_Detail:12064 Leaves_Mass:4320" },
	{ "Amber_RedTrunk_A", 34.0, 44.7, 31.9, 9620, "Bark:1036 Leaves_Detail:6280 Leaves_Mass:2304" },
	{ "Amber_RedTrunk_B", 25.4, 57.7, 25.5, 8428, "Bark:940 Leaves_Detail:5472 Leaves_Mass:2016" },
	{ "Amber_Cliff_Pine", 30.4, 31.6, 25.8, 5328, "Bark:768 Leaves_Detail:2832 Leaves_Mass:1728" },
	{ "Amber_Maple_Sapling", 20.6, 19.2, 19.3, 8344, "Bark:856 Leaves_Detail:5472 Leaves_Mass:2016" },
	{ "Amber_Dead_Snag", 15.5, 37.9, 12.4, 712, "Bark:698 Ends:14" },
	{ "Amber_Fallen_Log", 26.8, 6.1, 10.4, 868, "Bark:840 Ends:28" },
	{ "Amber_Root_Tangle", 20.1, 5.8, 20.9, 864, "Bark:864" },
	{ "Amber_Shrub_Dry", 12.2, 6.8, 13.8, 6464, "Leaves:3872 Stems:2592" },
	{ "Amber_Shrub_Sumac", 11.2, 7.0, 9.1, 4992, "Leaves:2976 Stems:2016" },
	{ "Amber_Fern_Bronze", 10.8, 2.7, 10.9, 2112, "Fronds:2112" },
	{ "Amber_Leaf_Litter_A", 20.6, 0.6, 21.1, 5960, "Leaves:5760 Twigs:200" },
	{ "Amber_Leaf_Litter_B", 16.5, 2.5, 16.6, 7200, "Leaves:7200" },
	{ "Amber_Grass_Dry", 5.3, 2.5, 5.9, 600, "Blades:600" },
	{ "Amber_Grass_Seed", 5.6, 5.5, 5.1, 1160, "Blades:392 Seeds:768" },
	{ "Amber_Boulder_A", 20.7, 8.8, 12.9, 8000, "Stone:8000" },
	{ "Amber_Cliff_Wall_A", 42.3, 33.8, 27.1, 9040, "Stone:9040" },
	{ "Amber_Ledge_Overhang", 27.6, 19.5, 21.4, 4228, "Stone:4228" },
	{ "Amber_Cliff_Corner", 45.2, 29.9, 38.8, 14912, "Stone:14912" },
	{ "Amber_Spire", 12.9, 41.3, 13.2, 7124, "Stone:7124" },
	{ "Amber_Boulder_B", 13.6, 12.5, 8.9, 7680, "Stone:7680" },
	{ "Amber_Boulder_C", 32.1, 4.4, 12.0, 6720, "Stone:6720" },
	{ "Amber_Scree_A", 21.5, 2.6, 20.0, 1620, "Stone:1620" },
	{ "Amber_Scree_B", 17.5, 2.6, 18.5, 2200, "Stone:2200" },
	{ "Amber_Cliff_Wall_B", 29.8, 48.1, 21.2, 11632, "Stone:11632" },
	{ "Amber_Ledge_Long", 33.6, 5.2, 14.7, 2948, "Stone:2948" },
	{ "Amber_Aqueduct_Span_A", 24.0, 32.8, 8.9, 2928, "Arches:772 Deck:836 Piers:1320" },
	{ "Amber_Aqueduct_Span_Tall", 24.0, 50.8, 10.0, 5036, "Arches:1472 Deck:1144 Piers:2420" },
	{ "Amber_Footbridge_Rope", 64.2, 11.5, 9.4, 2496, "Rope:1088 Stone:352 Timber:1056" },
	{ "Amber_Aqueduct_Span_Ruined", 24.0, 29.8, 13.9, 2728, "Arches:1540 Deck:176 Piers:1012" },
	{ "Amber_Aqueduct_Abutment", 23.0, 32.8, 22.6, 3188, "Arches:196 Deck:836 Piers:2156" },
	{ "Amber_Stair_Run", 12.4, 13.6, 24.1, 2640, "Steps:528 Walls:2112" },
	{ "Amber_Stair_Worn", 12.4, 13, 24.1, 1188, "Steps:396 Walls:792" },
	{ "Amber_Retaining_Wall_A", 22.2, 11.1, 6.9, 2200, "Coping:308 Wall:1892" },
	{ "Amber_Retaining_Wall_B", 24.1, 10.1, 13.7, 2552, "Coping:264 Wall:2288" },
	{ "Amber_Shrine", 21.0, 22.3, 21.7, 2804, "Bronze:436 Glow:44 Roof:1312 Stone:660 Timber:352" },
	{ "Amber_Lantern_Stone", 4.1, 10.6, 4.1, 524, "Bronze:248 Glow:44 Stone:232" },
	{ "Amber_Lantern_Hanging", 6.5, 12.2, 2.2, 308, "Bronze:136 Glow:44 Rope:12 Timber:116" },
	{ "Amber_Rope_Rail", 13.4, 5.2, 1.4, 284, "Rope:172 Timber:112" },
	{ "Amber_Cart", 21.4, 6.8, 8.7, 1920, "Timber:1920" },
	{ "Amber_Crate_Stack", 12.9, 6.7, 9.2, 2248, "Rope:408 Timber:1840" },
	{ "Amber_Aqueduct_Hero", 120, 82.1, 25.9, 30204, "Arches:8732 Deck:4752 Piers:16720" },
	{ "Amber_Mausoleum", 38.07, 30.6, 44.75, 10524, "Bronze:1144 Coping:1860 Glow:88 Roof:2680 Stone:1320 Timber:3432" },
	{ "Amber_Overlook_Pavilion", 34.77, 24.3, 34.73, 16748, "Bronze:840 Floor:176 Glow:560 Roof:2624 Stone:9020 Timber:3528" },
	{ "Amber_Parapet", 14.5, 4.9, 2.4, 1252, "Coping:328 Stone:924" },
	{ "Amber_Span_Pylon", 7.0, 16.5, 8.25, 1318, "Bronze:162 Coping:952 Glow:44 Stone:160" },
	{ "Amber_Rope_Post", 2.47, 9.5, 1.89, 342, "Cloth:28 Rope:258 Timber:56" },
	{ "Amber_Lift_Station", 22.67, 25.21, 23.93, 3168, "Roof:1312 Rope:72 Stone:220 Timber:1564" },
	{ "Amber_Lift_Pylon", 6, 42.6, 24.07, 904, "Bronze:140 Rope:72 Stone:44 Timber:648" },
	{ "Amber_Cliff_Stair", 6, 22.1, 11.03, 2228, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Low", 6, 17.9, 11.03, 2228, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Mid", 6, 24.2, 11.03, 2228, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Steep", 6, 27.35, 11.03, 2228, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Cliff_Stair_Gentle", 6, 11.6, 11.03, 2228, "Steps:968 Rope:92 Timber:200 Walls:968" },
	{ "Amber_Grotto_Landing", 20.4, 2.55, 14.17, 1196, "Bronze:168 Coping:88 Glow:60 Stone:880" },
	{ "Amber_Bell_Post", 5.91, 12.02, 3.48, 1148, "Bronze:144 Cloth:32 Roof:736 Stone:88 Timber:148" },
	{ "Amber_Cairn", 2.93, 3.65, 2.9, 400, "Stone:400" },
	{ "Amber_Cave_Rib", 18, 17.05, 3.0, 508, "Stone:508" },
	{ "Amber_Cave_Roof", 24.7, 2.9, 23.75, 320, "Stone:320" },
	{ "Amber_Cave_Stair", 10, 8.57, 20.02, 880, "Steps:440 Walls:440" },
	{ "Amber_House_A", 19.14, 18.7, 16.87, 3856, "Cloth:24 Glow:280 Plaster:176 Roof:1088 Stone:448 Timber:1840" },
	{ "Amber_Cliff_Dwelling_A", 18.5, 14.56, 13.65, 6932, "Cloth:24 Glow:324 Plaster:588 Roof:924 Stone:572 Timber:2784 Walls:1716" },
	{ "Amber_Cliff_Dwelling_B", 18.85, 14.77, 13.65, 7804, "Bronze:100 Cloth:132 Glow:340 Plaster:588 Roof:1504 Rope:84 Stone:536 Timber:2804 Walls:1716" },
	{ "Amber_House_B", 16.94, 12.53, 14.66, 2508, "Cloth:24 Glow:280 Roof:1088 Stone:448 Timber:668" },
	{ "Amber_TeaHouse", 28.41, 21.8, 23.84, 9004, "Bronze:1080 Cloth:24 Glow:980 Goods:960 Plaster:220 Roof:2400 Stone:792 Timber:2548" },
	{ "Amber_Market_Stall", 11.69, 6.72, 7.83, 2184, "Cloth:132 Goods:1700 Rope:32 Timber:320" },
	{ "Amber_Market_Stall_Wide", 14.7, 6.72, 8.83, 2600, "Cloth:168 Goods:2080 Rope:32 Timber:320" },
	{ "Amber_Bell_Cluster", 11.24, 12.32, 3.73, 1792, "Bronze:720 Cloth:40 Roof:736 Stone:132 Timber:164" },
	{ "Amber_Banner_Pole", 3.7, 19.2, 2.6, 444, "Bronze:216 Cloth:144 Stone:44 Timber:40" },
	{ "Amber_Lantern_String", 20.9, 9.5, 1.1, 1474, "Cloth:192 Glow:980 Rope:222 Timber:80" },
	{ "Amber_Well", 8.58, 9.75, 5.8, 1678, "Roof:736 Rope:26 Stone:676 Timber:240" },
	{ "Amber_Village_Gate", 22.23, 17.6, 5.06, 3500, "Bronze:260 Cloth:24 Roof:2368 Stone:528 Timber:320" },
}
local SALTREACH = {
	{ "Salt_Pan_Frame", 27.2, 9.0, 17.0, 1374, "Bund:528 Crust:264 Timber:582" },
	{ "Boardwalk_Straight", 16, 7.0, 5.4, 1360, "Rope:288 Timber:1072" },
	{ "Fisher_Hut_A", 17.2, 14.8, 14.6, 7324, "Roof:836 Stone:3608 Timber:2880" },
	{ "Salt_Pan_Channel", 32, 8.7, 12, 7844, "Crust:44 Stone:7040 Timber:760" },
	{ "Boardwalk_Steps", 11.3, 11.0, 5.5, 872, "Rope:88 Timber:784" },
	{ "Pier_Section", 22, 12.6, 8.6, 1964, "Timber:1964" },
	{ "Pier_End", 12.1, 19, 8.8, 1500, "Iron:156 Lantern:44 Rope:172 Timber:1128" },
	{ "Net_Rack", 23.0, 11.8, 7.6, 1144, "Net:1008 Timber:136" },
	{ "Boat_Hull_A", 24.7, 7.3, 7.9, 2542, "Canvas:160 Hull:1440 Ribs:942" },
	{ "Boat_Hull_B", 21.0, 6.0, 6.4, 1932, "Hull:884 Ribs:1048" },
	{ "Fisher_Hut_B", 16.4, 17.8, 13.4, 4388, "Roof:396 Stone:1056 Timber:2936" },
	{ "Stone_Lantern_Salt", 6.1, 13.9, 7.0, 516, "Glow:28 Iron:28 Stone:460" },
	{ "Gate_Pier", 10.7, 25.1, 8.8, 4588, "Iron:144 Stone:4400 Timber:44" },
	{ "Gate_Arch", 36.8, 28.7, 8.8, 9384, "Iron:456 Stone:8800 Timber:128" },
	{ "Saltreach_Gate_Statue", 70.2, 142.8, 46.6, 22204, "Anchor:532 Arms:1336 Base:9328 Body:6832 Cords:156 Head:4020" },
	{ "Sea_Stack_Base", 30.7, 18.5, 25.0, 8000, "Stone:8000" },
	{ "Tide_Boulder_A", 20.5, 9.2, 13.8, 8000, "Stone:8000" },
	{ "Salt_Crust_Slab_A", 33.4, 2.4, 22.1, 528, "Crust:528" },
	{ "Sea_Stack_Mid", 17.5, 16, 18.7, 5120, "Stone:5120" },
	{ "Sea_Stack_Cap", 15.3, 16.3, 15.4, 5440, "Stone:5440" },
	{ "Tide_Boulder_B", 14.0, 11.4, 8.8, 7680, "Stone:7680" },
	{ "Tide_Boulder_C", 28.3, 4.4, 12.9, 6720, "Stone:6720" },
	{ "Salt_Crust_Slab_B", 29.0, 2.5, 26.1, 440, "Crust:440" },
	{ "Shore_Cliff_A", 44.8, 24.6, 11.3, 5120, "Stone:5120" },
	{ "Shore_Cliff_B", 47.9, 27.5, 11.7, 6400, "Stone:6400" },
	{ "Shore_Cliff_Corner", 32.6, 27.3, 38.6, 6400, "Stone:6400" },
	{ "Salt_Pine_A", 36.9, 53.8, 31.5, 22884, "Bark:1188 Needles_Detail:14016 Needles_Mass:7680" },
	{ "Dune_Scrub_A", 7.9, 3.1, 8.1, 1494, "Leaves:1080 Stems:414" },
	{ "Driftwood_Log", 23.4, 6.6, 7.2, 586, "Wood:586" },
	{ "Salt_Pine_B", 26.6, 35.8, 23.8, 18380, "Bark:1004 Needles_Detail:11232 Needles_Mass:6144" },
	{ "Salt_Pine_Dead", 21.7, 42.2, 15.8, 1572, "Bark:1572" },
	{ "Salt_Grass_Tuft", 6.6, 3.3, 4.8, 770, "Blades:770" },
	{ "Salt_Grass_Tall", 9.5, 6.1, 6.2, 630, "Blades:630" },
	{ "Dune_Scrub_B", 4.3, 1.7, 5.0, 1162, "Leaves:840 Stems:322" },
	{ "Driftwood_Pile", 17.9, 8.2, 15.7, 1722, "Wood:1722" },
	{ "Kelp_Wrack", 25.9, 1.1, 25.4, 656, "Blades:336 Holdfast:320" },
	{ "Shore_Reeds", 9.9, 14.2, 8.1, 1190, "Blades:630 Heads:560" },
}
local FROSTMERE = {
	{ "Frost_Fir_A", 16.6, 47.5, 16.3, 9302, "Bark:254 Boughs:4524 Snow:4524" },
	{ "Frost_Fir_B", 12.4, 61.5, 12.3, 11126, "Bark:254 Boughs:5436 Snow:5436" },
	{ "Frost_Fir_Broad", 20.5, 35.5, 21.8, 6686, "Bark:254 Boughs:3216 Snow:3216" },
	{ "Frost_Fir_Sapling", 8.2, 15.9, 8.7, 3494, "Bark:254 Boughs:1620 Snow:1620" },
	{ "Frost_Birch_A", 19.3, 31.2, 24.1, 4268, "Bark:908 Twigs:3360" },
	{ "Frost_Birch_B", 25.3, 23.1, 20.1, 3596, "Bark:796 Twigs:2800" },
	{ "Frost_Shrub_Frozen", 9, 5.5, 11, 5844, "Ice:980 Snow:2792 Stems:2072" },
	{ "Frost_Shrub_Small", 3.3, 2.7, 3.3, 1476, "Ice:260 Snow:712 Stems:504" },
	{ "Frost_Grass_Tuft_A_One", 4.6, 2.9, 4.5, 446, "Blades:446" },
	{ "Frost_Grass_Tuft_B_One", 7.1, 4.9, 6.2, 726, "Blades:726" },
	{ "Frost_Dead_Snag", 14.8, 36.7, 11.6, 1056, "Bark:698 Ends:14 Snow:344" },
	{ "Frost_Fallen_Log", 25.8, 6.4, 13.4, 2660, "Bark:520 Ends:28 Snow:2112" },
	{ "Frost_Boulder_A", 16.4, 7.3, 10, 7680, "Stone:7680" },
	{ "Frost_Boulder_B", 11.3, 10.3, 7.3, 7680, "Stone:7680" },
	{ "Frost_Boulder_C", 23.8, 3.9, 9.9, 6720, "Stone:6720" },
	{ "Frost_Ice_Shards_A", 14.7, 12.9, 16.4, 2084, "Base:1600 Ice:484" },
	{ "Frost_Ice_Shards_B", 9.2, 8.8, 7.8, 1908, "Base:1600 Ice:308" },
	{ "Frost_Cliff_Wall_A", 41.8, 34, 23.8, 8176, "Stone:8176" },
	{ "Frost_Cliff_Wall_B", 29.5, 47.5, 23, 11200, "Stone:11200" },
	{ "Frost_Cliff_Corner", 45.8, 29.8, 36.5, 17504, "Stone:17504" },
	{ "Frost_Scree_A", 20.1, 2.8, 19.8, 1620, "Stone:1620" },
	{ "Frost_Scree_B", 16.8, 2.4, 18.2, 2200, "Stone:2200" },
	{ "Frost_Fishing_Hut", 19.6, 14.4, 20.3, 3362, "Ice:44 Iron:56 Roof:24 Rope:14 Snow:536 Timber:2688" },
	{ "Frost_Cairn", 11.4, 17.2, 9.9, 4800, "Stone:4800" },
	{ "Frost_Dock_Section", 29.2, 5.6, 19.8, 2460, "Ice:420 Snow:1056 Timber:984" },
	{ "Frost_Prayer_Flags", 34.4, 16, 8.6, 3364, "Flags:480 Footing:2560 Poles:184 Rope:140" },
	{ "Frost_Brazier", 8.2, 10.5, 7.7, 1018, "Fire:456 Iron:406 Snow:112 Stone:44" },
	{ "Frost_Stair_Run", 12.4, 13.9, 24.1, 3784, "Snow:1144 Steps:528 Walls:2112" },
	{ "Frost_Retaining_Wall", 25.9, 10.6, 11.2, 3068, "Coping:308 Snow:692 Wall:2068" },
	{ "Frost_Sled", 15.9, 4.6, 4.5, 1508, "Iron:232 Rope:104 Snow:192 Timber:980" },
	{ "Frost_Lantern", 7, 12.3, 6.9, 740, "Glow:44 Iron:248 Snow:216 Stone:232" },
	{ "Frost_Beacon_Hero", 18, 100, 18.1, 10208, "Fire:516 Stone:6432 Timber:3260" },
}
local ASHEN = {
	{ "Ash_Pine_A", 17.3, 54.6, 19.8, 6476, "Bark:884 Boughs:2304 Boughs_Detail:3288" },
	{ "Ash_Lichen_B", 6.3, 0.7, 7.7, 400, "Crust:400" },
	{ "Ash_Pine_B", 15.8, 68.6, 16.3, 8020, "Bark:1036 Boughs:2880 Boughs_Detail:4104" },
	{ "Ash_Pine_C", 19.4, 31, 17.8, 4864, "Bark:680 Boughs:1728 Boughs_Detail:2456" },
	{ "Ash_Snag_A", 13.9, 40.2, 12.3, 804, "Bark:790 Ends:14" },
	{ "Ash_Snag_B", 12.2, 32.8, 12.8, 774, "Bark:760 Ends:14" },
	{ "Ash_Snag_Fallen", 23.6, 5.5, 9.4, 708, "Bark:680 Ends:28" },
	{ "Ash_Shrub", 12.7, 6.7, 11.5, 6616, "Leaves:3952 Stems:2664" },
	{ "Ash_Shrub_Small", 5.8, 3.7, 7.1, 4404, "Leaves:2640 Stems:1764" },
	{ "Ash_Tussock_A", 7.3, 3, 7.5, 910, "Blades:910" },
	{ "Ash_Tussock_B", 5.1, 2.5, 4.9, 350, "Blades:350" },
	{ "Ash_Lichen_A", 8.2, 0.8, 8.6, 720, "Crust:720" },
	{ "Ash_Boulder_A", 19.4, 9.9, 12.1, 8000, "Stone:8000" },
	{ "Ash_Boulder_B", 13.5, 11.3, 8.4, 7680, "Stone:7680" },
	{ "Ash_Boulder_C", 30.5, 4.6, 11.7, 6720, "Stone:6720" },
	{ "Ash_Scree_A", 18.2, 2.8, 21.3, 1620, "Stone:1620" },
	{ "Ash_Scree_B", 17.8, 2.5, 19, 2200, "Stone:2200" },
	{ "Ash_Cliff_Switchback_A", 40.7, 33.9, 23.7, 6820, "Stone:6820" },
	{ "Ash_Cliff_Switchback_B", 30.6, 46.1, 20, 6856, "Stone:6856" },
	{ "Ash_Cliff_Corner", 45, 32.2, 37.6, 8000, "Stone:8000" },
	{ "Ash_Ledge", 33.5, 5.1, 15.8, 2948, "Stone:2948" },
	{ "Ash_Crag", 16.3, 41.3, 10.8, 16004, "Stone:16004" },
	{ "Ash_Stair_Run_Straight", 14.4, 14.7, 22.6, 3080, "Steps:616 Walls:2464" },
	{ "Ash_Stair_Run_Long", 10.8, 26.6, 45, 6160, "Steps:1232 Walls:4928" },
	{ "Ash_Stair_Run_Turn", 25.1, 16.4, 25.1, 3740, "Steps:748 Walls:2992" },
	{ "Ash_Retaining_Wall_A", 18.2, 12.1, 7, 1804, "Coping:264 Wall:1540" },
	{ "Ash_Retaining_Wall_B", 22.1, 11.1, 12.3, 2288, "Coping:220 Wall:2068" },
	{ "Ash_Shrine_Pilgrim", 13, 15.8, 15.3, 3024, "Bronze:1028 Glow:44 Roof:1088 Stone:264 Timber:600" },
	{ "Ash_Prayer_Flags", 29.8, 17.4, 3.7, 792, "Flags:336 Poles:144 Rope:136 Stone:176" },
	{ "Ash_Lantern_Stone", 4.1, 10.6, 4.1, 524, "Bronze:248 Glow:44 Stone:232" },
	{ "Ash_Rest_Pavilion", 30.3, 24.1, 30.4, 4340, "Bronze:656 Roof:1568 Stone:528 Timber:1588" },
	{ "Ash_Gate_Broken", 25, 18.2, 12.1, 1180, "Stone:1144 Timber:36" },
	{ "Ash_Summit_Pagoda", 60, 160.6, 60, 28856, "Bronze:4544 Roof:9440 Stone:4048 Timber:10824" },
	{ "Ash_Summit_Wing", 40, 60, 50, 9852, "Roof:3168 Stone:792 Timber:5892" },
	-- revision 2 of the climb kit (win-133), in the kit rows' sub order
	{ "Ash_Guard_Post", 15.21, 28, 15, 4288, "Masonry:2112 Soot_Hearth:628 Iron_Brazier:1292 Pennant_Cloth:256" },
	{ "Ash_Pilgrim_Shelter", 26.83, 19.6, 19.29, 9642, "Rock_Overhang:4000 Masonry_Cairns:3328 Timber_Hearth:596 Iron_Hardware:342 Prayer_Cloth:1376" },
	{ "Ash_Broken_Landing", 31.13, 15.65, 23.88, 4008, "Stair_Masonry:2024 Sheared_Rubble:1600 Iron_Cramps:384" },
	{ "Ash_Chain_Anchor", 10.11, 15.81, 9.72, 3736, "Bedrock_Base:960 Rock_Collar:288 Iron_Ring:2488" },
	{ "Ash_Chained_Rock_A", 65.66, 53.55, 56.36, 14968, "Rock_Mass:7680 Iron_Bands:2736 Anchor_Stubs:3936 Soot_Clefts:616" },
	{ "Ash_Chained_Rock_B", 52.97, 46.09, 45.98, 11332, "Rock_Mass:6400 Iron_Bands:1744 Anchor_Stubs:2792 Soot_Clefts:396" },
	{ "Ash_Chain_Segment", 19.95, 3.43, 3.43, 2496, "Iron_Links:2496" },
}
local KITS = { GoldenRavine = AMBERFALL, AridBasin = SALTREACH, Snowfields = FROSTMERE, MountainAscent = ASHEN }
check("the manifests hold 75 + 37 + 32 + 41 pieces", #AMBERFALL == 75 and #SALTREACH == 37 and #FROSTMERE == 32 and #ASHEN == 41)
local function within(a, b) return math.abs(a - b) <= 0.05 * b end
for id, rows in KITS do
	for _, m in rows do
		local name = m[1]
		local p = B.Pieces[name]
		check(id .. " kit " .. name .. " has a placeholder spec", p ~= nil and p.Key == name)
		if p then
			check(name .. " bbox " .. p.Size[1] .. "x" .. p.Size[2] .. "x" .. p.Size[3] .. " within 5% of the manifest", within(p.Size[1], m[2]) and within(p.Size[2], m[3]) and within(p.Size[3], m[4]))
			local n, sum, same = 0, 0, true
			for subName, tris in string.gmatch(m[6], "(%S+):(%d+)") do
				n += 1
				sum += tonumber(tris)
				local sb = p.Subs[n] -- the registry key of sub n is <piece>__<sub>
				same = same and sb ~= nil and sb.Name == subName and sb.Tris == tonumber(tris)
			end
			check(name .. " sub-mesh names and tris match the manifest (" .. sum .. ")", same and n == #p.Subs and sum == m[5] and p.Tris == m[5])
			if p.Arch ~= "Steps" then
				local top, lo, hi, front0, front1 = 0, math.huge, -math.huge, math.huge, -math.huge
				for _, t in p.Sil do
					top, lo, hi = math.max(top, t.Y1), math.min(lo, t.Cx - t.W / 2), math.max(hi, t.Cx + t.W / 2)
					front0, front1 = math.min(front0, t.Cz - t.D / 2), math.max(front1, t.Cz + t.D / 2)
				end
				check(name .. " silhouette (" .. p.Arch .. ") spans the box height within 5% and most of its footprint", top >= 0.95 and hi - lo >= 0.7 and front1 - front0 >= 0.35)
			end
		end
	end
end
-- Hero slots: the landmark slot names resolve to the new heroes (spec, registry key, and the hero placements stand on them)
check("Ravine_Aqueduct_Arch is Amber_Aqueduct_Hero", B.Slots.Ravine_Aqueduct_Arch == "Amber_Aqueduct_Hero" and B.Pieces.Ravine_Aqueduct_Arch == B.Pieces.Amber_Aqueduct_Hero and B.Pieces.Ravine_Aqueduct_Arch.Key == "Amber_Aqueduct_Hero")
-- win-118: every Amberfall placeholder resolves to its mesh; the flights keep their tread data so the family pick and the facing still work
for slot, hero in { Ravine_Mausoleum = "Amber_Mausoleum", Ravine_Overlook_Pavilion = "Amber_Overlook_Pavilion", Ravine_Overlook_Parapet = "Amber_Parapet",
	Ravine_Span_Pylon = "Amber_Span_Pylon", Ravine_Rope_Post = "Amber_Rope_Post", Ravine_Lift_Station = "Amber_Lift_Station", Ravine_Lift_Pylon = "Amber_Lift_Pylon",
	Ravine_Cliff_Stair = "Amber_Cliff_Stair", Ravine_Cliff_Stair_Low = "Amber_Cliff_Stair_Low", Ravine_Cliff_Stair_Mid = "Amber_Cliff_Stair_Mid",
	Ravine_Cliff_Stair_Steep = "Amber_Cliff_Stair_Steep", Ravine_Cliff_Stair_Gentle = "Amber_Cliff_Stair_Gentle", Ravine_Grotto_Landing = "Amber_Grotto_Landing",
	Ravine_Bell_Post = "Amber_Bell_Post",
	Ravine_Cairn = "Amber_Cairn", Cave_Rib_Arch = "Amber_Cave_Rib", Cave_Roof_Slab = "Amber_Cave_Roof", Cave_Stair_Run = "Amber_Cave_Stair" } do
	check(slot .. " is " .. hero, B.Slots[slot] == hero and B.Pieces[slot] == B.Pieces[hero] and B.Pieces[slot].Key == hero)
end
for name, climb in { Ravine_Cliff_Stair_Gentle = 8.8, Ravine_Cliff_Stair_Low = 15.4, Ravine_Cliff_Stair = 19.8, Ravine_Cliff_Stair_Mid = 22, Ravine_Cliff_Stair_Steep = 25.3, Cave_Stair_Run = 8 } do
	local sb = B.Pieces[name].Subs[1]
	check(name .. " climbs " .. climb .. " on its Steps sub", sb.Name == "Steps" and sb.Shape == "Steps" and math.abs(sb.Steps * sb.Rise - climb) < 0.05)
end
check("Basin_Gate_Statue is Saltreach_Gate_Statue", B.Slots.Basin_Gate_Statue == "Saltreach_Gate_Statue" and B.Pieces.Basin_Gate_Statue == B.Pieces.Saltreach_Gate_Statue and B.Pieces.Basin_Gate_Statue.Key == "Saltreach_Gate_Statue")
check("the hero slots are the 120 x 82 x 26 aqueduct and the 70 x 143 x 47 statue", within(B.Pieces.Ravine_Aqueduct_Arch.Size[1], 120) and within(B.Pieces.Ravine_Aqueduct_Arch.Size[2], 82.1) and within(B.Pieces.Basin_Gate_Statue.Size[2], 142.8))
do
	local a, st = nil, nil
	for _, h in B.build("GoldenRavine").Heroes do if h.Id == "Aqueduct" then a = h end end
	for _, h in B.build("AridBasin").Heroes do if h.Id == "GateStatue" then st = h end end
	-- 8 Dec (Amberfall originality): the aqueduct hero is dropped; its slot and kit rows stay. The far side's sight lane aims at the Cliff Monastery.
	check("no Aqueduct hero stands in Amberfall", a == nil and (B.build("GoldenRavine").Counts.Ravine_Aqueduct_Arch or 0) == 0)
	check("the ravine's sight lane aims at the Cliff Monastery", B.Defs.GoldenRavine.Lane.Landmark == "AmberfallMonastery" and B.Defs.GoldenRavine.Lane.Hero == nil)
	check("the GateStatue landmark hero is the slot of Saltreach_Gate_Statue", st ~= nil and st.Landmark == true and B.Pieces[st.Piece].Key == "Saltreach_Gate_Statue")
end
check("Snow_Watch_Beacon is Frost_Beacon_Hero (18 x 100 x 18)", B.Slots.Snow_Watch_Beacon == "Frost_Beacon_Hero" and B.Pieces.Snow_Watch_Beacon == B.Pieces.Frost_Beacon_Hero and B.Pieces.Snow_Watch_Beacon.Key == "Frost_Beacon_Hero" and within(B.Pieces.Snow_Watch_Beacon.Size[2], 100))
check("Summit_Temple_Pagoda / Wing are Ash_Summit_Pagoda / Wing", B.Slots.Summit_Temple_Pagoda == "Ash_Summit_Pagoda" and B.Pieces.Summit_Temple_Pagoda == B.Pieces.Ash_Summit_Pagoda and B.Slots.Summit_Temple_Wing == "Ash_Summit_Wing"
	and B.Pieces.Summit_Temple_Wing == B.Pieces.Ash_Summit_Wing and within(B.Pieces.Summit_Temple_Pagoda.Size[2], 160.56))
-- Every landmark hero slot name is a piece of the hero pack (upload/hero), so HeroKitRegistry rows (keyed by the slot name) resolve it when the refined hero has
-- no registry. The win-118 ravine slots were plain placeholders, never in the hero pack: their fallback is the Amber_* row's own placeholder.
local HERO_PACK = { Ravine_Aqueduct_Arch = true, Basin_Gate_Statue = true, Snow_Watch_Beacon = true, Summit_Temple_Pagoda = true, Summit_Temple_Wing = true }
for slot, hero in B.Slots do
	if HERO_PACK[slot] then
		check("hero slot " .. slot .. " is a hero-pack piece with a slice definition", S.Pieces[slot] ~= nil)
	else
		check("slot " .. slot .. " resolves to the upload-kit row " .. hero, B.Pieces[hero] ~= nil and B.Pieces[hero].Fam ~= nil and S.Pieces[slot] == nil)
	end
end
do
	local hero = B.build("Snowfields").Heroes
	local beacon = nil
	for _, h in hero do if h.Id == "WatchBeacon" then beacon = h end end
	check("the WatchBeacon landmark hero is the slot of Frost_Beacon_Hero", beacon ~= nil and beacon.Landmark == true and B.Pieces[beacon.Piece].Key == "Frost_Beacon_Hero")
	local pagoda = nil
	for _, h in B.build("MountainAscent").Heroes do if h.Id == "SummitPagoda" then pagoda = h end end
	check("the SummitPagoda landmark hero is the slot of Ash_Summit_Pagoda", pagoda ~= nil and pagoda.Landmark == true and B.Pieces[pagoda.Piece].Key == "Ash_Summit_Pagoda")
end
-- No kit registry module exists until real uploads: every registry is absent here, so the registry is empty and every biome still built (above)
do
	local n = 0
	for _ in B.Registry do n += 1 end
	check("with every kit registry absent (Hero, Amberfall, Saltreach, Frostmere, Ashen) the registry is empty and all four biomes build", n == 0 and #B.Order == 4 and B.build("Snowfields") ~= nil and B.build("MountainAscent") ~= nil)
end
-- Old placeholder-only scatter pieces are gone where the kits replaced them; a real-mesh swap resolves by registry key (data only)
for _, gone in { "Sandstone_Boulder_A", "Red_Trunk_Tree_A", "Dry_Shrub", "Pale_Grass_Clump", "Basin_Boulder_A", "Dead_Acacia", "Desert_Scrub", "Agave_Clump", "Dry_Grass_Clump",
	"Snow_Pine_A", "Snow_Boulder_A", "Snow_Shrub", "Frost_Tussock", "Snow_Grass_Tuft", "Mtn_Pine_A", "Mtn_Boulder_A", "Mtn_Crag", "Mtn_Fern", "Mtn_Grass_Tuft" } do
	check(gone .. " no longer holds a kit slot", B.Pieces[gone] == nil)
end

-- Noise mask: smooth (no lattice steps), varied, never constant
do
	local lo, hi, step = math.huge, -math.huge, 0
	for k = 1, 400 do
		local x, z = -9000 + (k * 7919) % 8000, -9000 + (k * 6151) % 8000
		for _, class in B.Classes do
			local m = B.mask(class, x, z)
			lo, hi = math.min(lo, m), math.max(hi, m)
			step = math.max(step, math.abs(m - B.mask(class, x + 6, z)), math.abs(m - B.mask(class, x, z + 6)))
		end
	end
	check(string.format("the cluster mask varies (%.2f..%.2f) and moves smoothly (largest 6 stud step %.3f)", lo, hi, step), hi - lo >= 0.45 and step < 0.25)
end

-- tick hook: build() yields through it and gives the same list
do
	local ticks = 0
	local a = B.build("GoldenRavine", true, function() ticks += 1 end)
	local b = B.build("GoldenRavine", true)
	local same = #a.Placements == #b.Placements
	for i, p in a.Placements do
		local q = b.Placements[i]
		if not q or q.Id ~= p.Id or q.X ~= p.X or q.Z ~= p.Z then same = false break end
	end
	check("build() calls its tick hook (" .. ticks .. ") and the list does not change", ticks > 500 and same)
end

local KEEP_OF = { Large = "Tree", Medium = "Rock", Small = "Fern" }
local arenas = { O.Barrier.Arena }
for _, ra in O.ReservedArenas do table.insert(arenas, ra.Arena) end
local function inArena(x, z)
	for _, a in arenas do
		if math.abs(x - a.Center.X) <= a.Size.X / 2 and math.abs(z - a.Center.Z) <= a.Size.Z / 2 then return true end
	end
	return false
end
local function planSig(P)
	local out = {}
	for _, p in P.Placements do
		table.insert(out, string.format("%s|%s|%.3f|%.3f|%.3f|%.2f|%.3f|%s|%.6f|%d", p.Id, p.Piece, p.X, p.Z, p.Y, p.Yaw, p.Scale, p.Tier, p.Rank, p.Parts))
	end
	return table.concat(out, ";")
end
local baseBudget = B.PartBudget
check("the part budget is a stated number within the slice budget (" .. tostring(baseBudget) .. " per region)", type(baseBudget) == "number" and baseBudget > 0 and baseBudget <= B.Budget.PlaceholderParts)
local planLines, kitLines = {}, {}

for _, id in B.Order do
	local bounds = O.Regions[id].Bounds
	local t0 = os.clock()
	local P = B.plan(id, true)
	local secs = os.clock() - t0
	local tag = id .. " plan"
	local firstSig = planSig(P)

	-- budget, in the plan and when it is made tighter
	local sum, fixed, fixedN = 0, 0, 0
	for _, p in P.Placements do
		sum += p.Parts
		check(tag .. ": " .. p.Id .. " parts match its kit slot", p.Parts == B.Pieces[p.Piece].Parts and p.Tier == B.Pieces[p.Piece].Tier)
		if p.Kind ~= "Scatter" then fixed += p.Parts; fixedN += 1 end
	end
	check(tag .. ": parts " .. P.Parts .. " add up and stay within the budget " .. B.PartBudget, sum == P.Parts and P.Parts <= B.PartBudget and P.Budget == B.PartBudget)
	local tight = math.max(fixed + 50, math.floor(P.Parts * 0.8))
	B.PartBudget = tight
	local T = B.plan(id, true)
	B.PartBudget = baseBudget
	local fixedT = 0
	for _, p in T.Placements do if p.Kind ~= "Scatter" then fixedT += 1 end end
	check(tag .. ": a tighter budget (" .. tight .. ") is enforced (" .. T.Parts .. " parts, " .. T.Trimmed .. " trimmed)", T.Parts <= tight and T.Trimmed > 0 and T.Budget == tight)
	check(tag .. ": a tighter budget keeps every structure, interior and set piece", fixedT == fixedN)
	local P2 = B.plan(id, true)
	check(tag .. ": deterministic (a fresh plan is identical, " .. #P2.Placements .. " placements)", planSig(P2) == firstSig and B.plan(id) == P2)
	P = P2

	-- no scatter or set piece on a road, arena pad, altar, ring, encounter spot or cave cutting
	local heroes = {}
	for _, p in P.Placements do if p.Kind == "Hero" then table.insert(heroes, p) end end
	local circles = {}
	for _, c in baseCircles do table.insert(circles, c) end
	for _, h in heroes do
		local k = {}
		for cls, pad in K.Hero do k[cls] = B.Pieces[h.Piece].Radius * h.Scale + pad end
		circle(circles, h.X, h.Z, k)
	end
	local cuttings = {}
	for _, c in P.Build.Interiors do
		local tx, tz = (c.B.X - c.A.X) / c.Length, (c.B.Z - c.A.Z) / c.Length
		for _, o in c.Open do
			local d = o.From
			while d <= o.To do
				table.insert(cuttings, { X = c.A.X + tx * d, Z = c.A.Z + tz * d, R = c.Width / 2 + 8 })
				d += 8
			end
		end
	end
	local bad, checked = {}, 0
	for _, p in P.Placements do
		if p.Kind == "Scatter" or p.Kind == "Set" then
			checked += 1
			local cls = if p.Kind == "Scatter" then p.Class else KEEP_OF[p.Tier]
			for _, c in circles do
				if dist(p.X, p.Z, c.X, c.Z) < c.Keep[cls] - 1e-6 then table.insert(bad, p.Id .. " inside an altar, ring, arrival, shelter, span, hero or encounter keep-out at " .. c.X .. "," .. c.Z) break end
			end
			for _, sg in roads do
				if S.segDist(sg[1][1], sg[1][2], sg[2][1], sg[2][2], p.X, p.Z) < K.Road[cls] - 1e-6 then table.insert(bad, p.Id .. " on a road") break end
			end
			for _, w in B.walks(id) do
				for k = 2, #w.Points do
					if S.segDist(w.Points[k - 1][1], w.Points[k - 1][2], w.Points[k][1], w.Points[k][2], p.X, p.Z) < K.Road[cls] - 1e-6 then table.insert(bad, p.Id .. " on a walked route") break end
				end
			end
			for _, c in cuttings do
				if dist(p.X, p.Z, c.X, c.Z) < c.R - 1e-6 then table.insert(bad, p.Id .. " in a cave cutting") break end
			end
			if inArena(p.X, p.Z) then table.insert(bad, p.Id .. " on an arena pad") end
			if not B.inBox(bounds, p.X, p.Z) then table.insert(bad, p.Id .. " outside the region box") end
			local h, roadW, channelW, chasmW = O.sampleAt(p.X, p.Z)
			if roadW >= 0.5 or channelW >= 0.05 or chasmW >= 0.01 or h <= 3 then table.insert(bad, p.Id .. " on road, water or chasm ground") end
			if math.abs(p.Y - O.heightAt(p.GX, p.GZ)) > 0.5 then table.insert(bad, p.Id .. " off the surface") end
			if p.Kind == "Set" and slopeAt(p.X, p.Z) >= 0.75 then table.insert(bad, p.Id .. " on a cliff") end
		end
	end
	if #bad > 0 then print("  " .. tag .. " first violations: " .. table.concat(bad, "; ", 1, math.min(#bad, 6))) end
	check(tag .. ": no scatter or set piece on a road, arena pad, altar, ring, encounter spot or cave cutting (" .. checked .. " checked, " .. #bad .. " violations)", #bad == 0 and checked > 400)

	-- a composed set piece at every site: one large, two medium, three small, from the biome's kit, around the site
	local sites = B.sites(id)
	check(tag .. ": " .. #sites .. " sites, each with a record", #sites >= 3 and #P.Sites == #sites)
	local siteIds = {}
	for _, r in P.Sites do siteIds[r.Id] = r end
	for aid, a in O.Altars do if a.Region == id then check(tag .. ": the altar " .. aid .. (if B.CourtOwned[aid] then " is the court's, not a site" else " is a site"), (siteIds[aid] ~= nil) ~= (B.CourtOwned[aid] == true)) end end
	-- a Kit entry is not a site: a ruin set round the Cliff Monastery's origin would stand on its ledge inside the chasm wall
	for lid, lm in O.Landmarks do if lm.Region == id then check(tag .. ": the landmark " .. lid .. (if lm.Kit then " is not a site" else " is a site"), (siteIds["Landmark_" .. lid] ~= nil) ~= (lm.Kit ~= nil)) end end
	local bySite = {}
	for _, p in P.Placements do
		if p.Kind == "Set" then bySite[p.Site] = bySite[p.Site] or {}; table.insert(bySite[p.Site], p) end
	end
	local setCount = 0
	for _, r in P.Sites do
		local list = bySite[r.Id] or {}
		local tiers = { Large = 0, Medium = 0, Small = 0 }
		local inKit = true
		for _, p in list do
			tiers[p.Tier] += 1
			setCount += 1
			if not table.find(B.SetKits[id][p.Tier], p.Piece) then inKit = false end
			check(tag .. ": " .. p.Id .. " stands within 175 studs of its site " .. r.Id, dist(p.X, p.Z, r.X, r.Z) <= 175)
			if O.Altars[r.Id] then check(tag .. ": " .. p.Id .. " waits for its altar's own terrain", p.SiteReady == r.Id) end
		end
		check(tag .. ": the site " .. r.Id .. " has a set piece of three scales (L" .. tiers.Large .. " M" .. tiers.Medium .. " S" .. tiers.Small .. ")", tiers.Large >= 1 and tiers.Medium >= 2 and tiers.Small >= 3)
		check(tag .. ": the set at " .. r.Id .. " is drawn from the " .. id .. " kit", inKit and #list == #r.Pieces)
	end
	check(tag .. ": every set piece belongs to a site (" .. setCount .. "/" .. #P.Sets .. ")", setCount == #P.Sets and #P.Sets >= 3 * 6)
	local overlap = 0
	for i = 1, #P.Sets do
		for j = i + 1, #P.Sets do
			local a, b = P.Sets[i], P.Sets[j]
			if dist(a.X, a.Z, b.X, b.Z) < 0.5 * (B.Pieces[a.Piece].Radius * a.Scale + B.Pieces[b.Piece].Radius * b.Scale) + 2 - 1e-6 then overlap += 1 end
		end
	end
	check(tag .. ": set pieces do not overlap each other", overlap == 0)

	-- three scales across the region
	check(tag .. ": large, medium and small pieces are all placed (" .. P.ByTier.Large .. "/" .. P.ByTier.Medium .. "/" .. P.ByTier.Small .. ")", P.ByTier.Large >= 20 and P.ByTier.Medium >= 40 and P.ByTier.Small >= 200)

	-- distance thinning
	local monotone, structOk, landOk, band, bandHit = true, true, true, 0, 0
	for _, p in P.Placements do
		local reach, from = B.Reach[p.Tier], B.ThinFrom[p.Tier]
		local was = true
		for _, d in { 0, from * 0.5, from, (from + reach) / 2, reach - 1, reach, reach + 50 } do
			local v = B.visibleAt(p, d)
			if v and not was and not p.Landmark then monotone = false end
			was = v
		end
		if not B.visibleAt(p, 0) then monotone = false end
		if p.Landmark then
			if not B.visibleAt(p, 5000) then landOk = false end
		else
			if B.visibleAt(p, reach) then monotone = false end
			if p.Kind ~= "Scatter" and not B.visibleAt(p, reach - 1) then structOk = false end
		end
		if p.Kind == "Scatter" and p.Tier == "Small" then
			band += 1
			if B.visibleAt(p, (from + reach) / 2) then bandHit += 1 end
		end
	end
	check(tag .. ": thinning never brings a piece back with distance and hides everything at Reach", monotone)
	check(tag .. ": structures, set pieces and interiors hold to Reach; landmarks always show", structOk and landOk)
	check(tag .. ": small scatter keeps about half at mid-thinning (" .. bandHit .. "/" .. band .. ")", band > 200 and bandHit / band > 0.35 and bandHit / band < 0.65)

	-- clustering: survival follows the noise mask
	local kept = {}
	for _, p in P.Placements do kept[p.Id] = true end
	local hi, hiKept, lo, loKept = 0, 0, 0, 0
	for _, p in P.Build.Placements do
		if p.Kind == "Scatter" then
			local m = B.mask(p.Class, p.X, p.Z) - B.Cluster[p.Class][2]
			if m >= 0.22 then hi += 1; if kept[p.Id] then hiKept += 1 end
			elseif m <= -0.05 then lo += 1; if kept[p.Id] then loKept += 1 end end
		end
	end
	check(tag .. string.format(": scatter gathers where the mask is high (%d/%d kept) and thins where it is low (%d/%d)", hiKept, hi, loKept, lo),
		hi > 50 and lo > 50 and hiKept / hi >= 0.8 and loKept / lo <= 0.25)

	-- the biome's own uploaded kit: scatter tiers, set kits (built pieces) and the hero slot cover at least 80% of it
	local usedHere, kitRows, usedCount = {}, KITS[id], 0
	for _, p in P.Placements do usedHere[B.Pieces[p.Piece].Key or p.Piece] = true; usedPieces[p.Piece] = true; usedPieces[B.Pieces[p.Piece].Key or p.Piece] = true end
	if kitRows then
		local missing = {}
		for _, m in kitRows do if usedHere[m[1]] then usedCount += 1 else table.insert(missing, m[1]) end end
		table.sort(missing)
		check(tag .. string.format(": uses %d of its %d kit pieces (>= 80%%; unused: %s)", usedCount, #kitRows, table.concat(missing, ",")), usedCount >= 0.8 * #kitRows)
		local setBuilt, setTotal = 0, 0
		for _, pl in P.Sets do
			setTotal += 1
			if B.Pieces[pl.Piece].Fam == "b" then setBuilt += 1 end
		end
		check(tag .. string.format(": built kit pieces stand in the site set pieces (%d of %d)", setBuilt, setTotal), setBuilt >= 6)
		table.insert(kitLines, string.format("%-15s kit use %d/%d (%s)  set pieces %d (built %d)  parts %d/%d", id, usedCount, #kitRows, if #missing > 0 then "unused " .. table.concat(missing, ",") else "all", setTotal, setBuilt, P.Parts, B.PartBudget))
	end
	table.insert(planLines, string.format("%-15s plan %4d placements, parts %4d/%d (trimmed %3d, masked %3d), sites %2d, sets %3d, scales L%d M%d S%d  %.1fs", id, #P.Placements, P.Parts, B.PartBudget, P.Trimmed, P.Masked, #P.Sites, #P.Sets,
		P.ByTier.Large, P.ByTier.Medium, P.ByTier.Small, secs))
end

-- Street fronts face their road (win-133). A street piece carries its door, counter or awning on its authored front, which the import
-- lands on local -Z, so a row's final yaw must turn that front to its street. The Play look on 2 Dec found every one facing away.
-- The Amberfall wells and bells are left out: their buckets and ropes already face the road.
do
	local FRONTED = { Amber_House_A = true, Amber_House_B = true, Amber_TeaHouse = true, Amber_Market_Stall = true, Amber_Market_Stall_Wide = true,
		Bazaar_House_A = true, Bazaar_House_B = true, Bazaar_Tower_House = true, Bazaar_Stall_Spice = true, Bazaar_Stall_Rugs = true,
		Bazaar_Stall_Pottery = true, Bazaar_Arcade = true, Bazaar_Goods_Pile = true, Bazaar_Tent = true, Bazaar_Well = true }
	local streets = { B.pathOf("G4_FarSide>B1_CaravanDescent"), B.pathOf("G1_MouthSurface>Altar_RavineOverlook"), B.pathOf("B3_KilnWorks>B4_SaltPan") }
	local function nearestOnStreet(x, z)
		local bx, bz, bd = x, z, math.huge
		for _, road in streets do
			local pts = road.Points
			for k = 2, #pts do
				local ax, az = pts[k - 1][1], pts[k - 1][2]
				local dx, dz = pts[k][1] - ax, pts[k][2] - az
				local len2 = dx * dx + dz * dz
				local t = if len2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1) else 0
				local d = dist(x, z, ax + dx * t, az + dz * t)
				if d < bd then bx, bz, bd = ax + dx * t, az + dz * t, d end
			end
		end
		return bx, bz
	end
	local fronts, away = 0, {}
	for _, id in { "GoldenRavine", "AridBasin" } do
		for _, p in B.build(id).Placements do
			local street = string.match(p.Id, "^(%a+)_")
			if FRONTED[p.Piece] and (street == "Village" or street == "Market" or street == "Bazaar") then
				fronts += 1
				local rx, rz = nearestOnStreet(p.X, p.Z)
				local tx, tz = rx - p.X, rz - p.Z
				local len = math.sqrt(tx * tx + tz * tz)
				local r = math.rad(p.Yaw)
				if len > 0 and (-math.sin(r) * tx - math.cos(r) * tz) / len < math.cos(math.rad(60)) then table.insert(away, p.Id) end
			end
		end
	end
	check(string.format("the Village, Market and Bazaar streets place %d fronted pieces", fronts), fronts >= 100)
	check(string.format("every street front faces its road within 60 degrees (%d face away: %s)", #away, table.concat(away, ", ", 1, math.min(#away, 6))), #away == 0)
end

-- Every kit slot is placed somewhere (the slot list stays honest)
local unplaced = {}
local function familyUsed(name)
	for _, member in B.StairFamily[name] or {} do if usedPieces[member] then return true end end
	return false
end
-- A stair flight takes whichever family member fits its ground, so a family counts as placed when any member is.
for name in B.Pieces do if not usedPieces[name] and not familyUsed(name) then table.insert(unplaced, name) end end
table.sort(unplaced)
-- (the two uploaded kits may leave up to 20% of their own pieces unused per biome; that bound is checked per biome above)
local unplacedOther = {}
-- Slots kept on purpose with nothing placed: the aqueduct hero, dropped on 8 Dec (Amberfall originality); its kit rows stay. The statue
-- head and the salt crystals have no uploaded art and nothing of ours fits (18 Dec): left out until their models exist, specs kept.
local RETIRED = { Ravine_Aqueduct_Arch = true, Basin_Statue_Head = true, Salt_Crystal_Cluster = true }
for _, name in unplaced do
	local inKit = RETIRED[name] == true
	for _, rows in KITS do for _, m in rows do if m[1] == name then inKit = true end end end
	if not inKit then table.insert(unplacedOther, name) end
end
check("every older kit slot is placed at least once (unplaced: " .. table.concat(unplacedOther, ",") .. ")", #unplacedOther == 0)

-- The chained rocks (win-134): BiomeDressing.Chasm publishes each chain run; the tiles are re-read from the MountainAscent heroes.
do
	local heroes = {}
	for _, h in B.build("MountainAscent").Heroes do heroes[h.Id] = h end
	local function v(a, b, k) return { a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k } end
	local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
	local function len(a) return math.sqrt(dot(a, a)) end
	local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
	local function cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
	local function ang(a, b) return math.deg(math.acos(math.clamp(dot(a, b) / (len(a) * len(b)), -1, 1))) end
	local function roadDist(x, z)
		local m = math.huge
		for _, sg in roads do
			local p, q = sg[1], sg[2]
			local dx, dz = q[1] - p[1], q[2] - p[2]
			local l2 = dx * dx + dz * dz
			local t = if l2 > 0 then math.clamp(((x - p[1]) * dx + (z - p[2]) * dz) / l2, 0, 1) else 0
			m = math.min(m, dist(x, z, p[1] + dx * t, p[2] + dz * t))
		end
		return m
	end
	check("chasm: four chain runs", #B.Chasm.Runs == 4)
	local tiles = 0
	for _, run in B.Chasm.Runs do
		local tag = "chasm " .. run.Id
		check(tag .. ": tile scale " .. string.format("%.3f", run.Scale) .. " within 0.9..1.1", run.Scale >= 0.9 and run.Scale <= 1.1)
		local links, bad = {}, {}
		for m = 1, run.Tiles do
			local h = heroes[string.format("%s_%02d", run.Id, m)]
			if not h then table.insert(bad, "tile " .. m .. " missing"); continue end
			tiles += 1
			local b = h.Basis
			local X, Y = { b[1], b[2], b[3] }, { b[4], b[5], b[6] }
			if math.abs(len(X) - 1) > 1e-6 or math.abs(len(Y) - 1) > 1e-6 or math.abs(dot(X, Y)) > 1e-6 then table.insert(bad, "tile " .. m .. " basis not orthonormal") end
			if not (h.Hang and h.Sink == 0 and math.abs(h.Scale - run.Scale) < 1e-9) then table.insert(bad, "tile " .. m .. " not a Hang row at the run's scale") end
			local c = v({ h.X, h.Y, h.Z }, Y, 1.71 * h.Scale)
			-- the segment's links sit at local x +6.75, +2.25, -2.25, -6.75 (scale 1); local +X points back up the run
			for _, lx in { 6.75, 2.25, -2.25, -6.75 } do table.insert(links, { pos = v(c, X, lx * h.Scale), width = if lx == 6.75 or lx == -2.25 then cross(X, Y) else Y }) end
		end
		check(tag .. ": " .. run.Tiles .. " tiles placed as Hang rows (" .. table.concat(bad, "; ") .. ")", #bad == 0)
		-- one chain: each link one pitch from the last, the first one pitch from the stub link, link widths alternating
		local gaps = {}
		local prev, prevW = run.From, run.StubWidth
		for i, l in links do
			local g = len(sub(l.pos, prev))
			if math.abs(g - run.Pitch) > 0.01 then table.insert(gaps, string.format("link %d gap %.2f", i, g)) end
			if i > 1 and math.abs(dot(l.width, prevW)) > 1e-6 then table.insert(gaps, "link " .. i .. " not turned 90 degrees") end
			prev, prevW = l.pos, l.width
		end
		if run.Extra == 1 then
			local g = len(sub(run.To, prev))
			if math.abs(g - run.Pitch) > 0.01 then table.insert(gaps, string.format("far stub gap %.2f", g)) end
		elseif len(sub(run.To, prev)) > 0.01 then
			table.insert(gaps, "last link off the hook")
		end
		check(tag .. ": " .. #links .. " links at pitch " .. string.format("%.2f", run.Pitch) .. ", stub to end (" .. table.concat(gaps, "; ", 1, math.min(#gaps, 4)) .. ")", #gaps == 0 and #links == 4 * run.Tiles)
		local bend = ang(run.StubDir, run.Dir)
		check(tag .. ": leaves its stub within 12 degrees (" .. string.format("%.1f", bend) .. ")", bend <= 12)
		if run.FarStubDir then
			local far = ang(run.FarStubDir, { -run.Dir[1], -run.Dir[2], -run.Dir[3] })
			check(tag .. ": meets the far stub within 12 degrees (" .. string.format("%.1f", far) .. ")", far <= 12)
			check(tag .. ": first link turned 90 degrees to the stub link", math.abs(dot(links[1].width, run.StubWidth)) < 0.05)
		else
			-- the last link threads the ring: its width crosses the ring tube's tangent at the hook, and the hook is on the ring
			local u = sub(run.Hook, run.Ring)
			local tangent = cross(run.RingAxis, u)
			check(tag .. ": hook on the ring (" .. string.format("%.3f", len(u)) .. ")", math.abs(len(u) - 2.15) < 1e-6)
			check(tag .. ": last link threads the ring tube", math.abs(dot(links[#links].width, tangent)) / len(tangent) < 0.02)
			check(tag .. ": ring axis level and within 10 degrees of the run", math.abs(run.RingAxis[2]) < 1e-9
				and ang({ run.RingAxis[1], 0, run.RingAxis[3] }, { run.Dir[1], 0, run.Dir[3] }) <= 10)
		end
		-- clear of the ground (voxel surface 2 studs above heightAt, plus 2) except the last 10 studs into the anchor; and off the road
		local D = len(sub(run.To, run.From))
		local low, nearRoad = math.huge, math.huge
		for t = 0, D, 2 do
			local p = v(run.From, run.Dir, t)
			if run.Extra == 1 or D - t > 10 then low = math.min(low, p[2] - (O.heightAt(p[1], p[3]) + 2)) end
			nearRoad = math.min(nearRoad, math.max(roadDist(p[1], p[3]), p[2] - O.heightAt(p[1], p[3]) - 30))
		end
		check(tag .. ": clears the ground by 2+ studs (" .. string.format("%.1f", low) .. ")", low >= 2)
		check(tag .. ": keeps 30 studs off every road or 30 above it (" .. string.format("%.0f", nearRoad) .. ")", nearRoad >= 30)
	end
	for id, r in B.Chasm.Rocks do
		local top = -math.huge
		for rr = 0, 32, 4 do for k = 0, 15 do
			local a = k * math.pi / 8
			top = math.max(top, O.heightAt(r.X + math.cos(a) * rr, r.Z + math.sin(a) * rr) + 2)
		end end
		check("chasm " .. id .. " hangs 10+ studs over the ground within 32 studs (" .. string.format("%.1f", r.Y - top) .. ")", r.Y - top >= 10)
		check("chasm " .. id .. " is a Hang row at its pose", heroes[id] ~= nil and heroes[id].Hang and heroes[id].Y == r.Y and heroes[id].Sink == 0)
	end
	local a, b = B.Chasm.Rocks.Chasm_Rock_A, B.Chasm.Rocks.Chasm_Rock_B
	check("chasm rocks stand 60+ studs apart (centres)", dist(a.X, a.Z, b.X, b.Z) >= 60)
	for id, an in B.Chasm.Anchors do
		local hi = -math.huge
		for k = 0, 7 do hi = math.max(hi, O.heightAt(an.X + math.cos(k * math.pi / 4) * 5, an.Z + math.sin(k * math.pi / 4) * 5)) end
		check("chasm " .. id .. " anchor foot at or under the ground, its ring clear (uphill burial " .. string.format("%.1f", hi - an.Y) .. " < 9)", an.Y <= O.heightAt(an.X, an.Z) and hi - an.Y < 9)
		check("chasm " .. id .. " anchor 30+ studs off the road", roadDist(an.X, an.Z) >= 30)
	end
	check("chasm: " .. tiles .. " chain tiles placed", tiles >= 20)
end

-- Carved interiors (win-134): the grotto's carve boxes give its passage a floor at the GrottoSeat's height, its mouth opens at A,
-- and the rock tube keeps clear of the GrottoLift's lower station.
do
	local spec
	for _, c in B.Interiors.GoldenRavine do if c.Id == "UnderCrossingGrotto" then spec = c end end
	check("carve: the grotto is marked Carve", spec ~= nil and spec.Carve == true)
	local boxes = B.carveBoxes(spec)
	local tube, air = boxes[1], boxes[2]
	check("carve: rock tube first, then the Air passage", #boxes == 2 and tube.Material ~= "Air" and air.Material == "Air")
	local seat = O.TerrainDef.Pad.GrottoSeat
	check("carve: the passage floor is the seat's height", math.abs((air.Center[2] - air.Size[2] / 2) - seat.Y) < 1e-6)
	check("carve: the tube's floor is 4 under the passage floor", math.abs((tube.Center[2] - tube.Size[2] / 2) - (seat.Y - 4)) < 1e-6)
	-- along the passage: the Air cut starts at A; the tube starts TubeFrom in and ends 4 past B
	local function startAlong(b) return math.sqrt((b.Center[1] - spec.A.X) ^ 2 + (b.Center[3] - spec.A.Z) ^ 2) - b.Size[3] / 2 end
	check("carve: the Air cut starts at the mouth (A)", math.abs(startAlong(air)) < 1e-6)
	check("carve: the tube starts TubeFrom in from A", math.abs(startAlong(tube) - spec.TubeFrom) < 1e-6)
	check("carve: the seat is level at the mouth", math.abs(O.heightAt(spec.A.X, spec.A.Z) - seat.Y) < 0.75)
	local lift
	for _, l in O.Blockout.Lifts do if l.Id == "GrottoLift" then lift = l end end
	local p = B.Pieces.Ravine_Lift_Station or B.Pieces.Amber_Lift_Station
	local half = math.max(p.Size[1], p.Size[3]) / 2
	-- the tube's west end (x = A.X + TubeFrom along +x) against the station's east edge
	check("carve: the tube clears the lower lift station", spec.A.X + spec.TubeFrom >= lift.B.X + half - 0.5)
end

-- The Amber Cave (win-134): a sloped floor buried under 50-80 of ground, cut in voxel steps. Tubes come before cuts, the cuts run
-- end to end at the floor its pieces stand on, every step is walkable, the tubes never raise the surface, both mouths open to
-- the sky, and every roof slab sits over a roofed cut (one whose top is the passage height, not the surface).
do
	local spec
	for _, c in B.Interiors.GoldenRavine do if c.Id == "AmberCave" then spec = c end end
	check("amber carve: the Amber Cave is marked Carve", spec ~= nil and spec.Carve == true)
	local boxes = B.carveBoxes(spec)
	local cuts, tubes, order = {}, {}, true
	for _, b in boxes do
		if b.Material == "Air" then table.insert(cuts, b) else
			if #cuts > 0 then order = false end
			table.insert(tubes, b)
		end
	end
	check("amber carve: rock tubes first, then the Air cuts", order and #tubes > 0 and #cuts > 0)
	local A, Bm
	for _, pt in O.Blockout.Portals do
		if pt.Id == spec.Portal then A = pt elseif pt.Id == spec.ThroughPortal then Bm = pt end
	end
	local len = dist(A.X, A.Z, Bm.X, Bm.Z)
	local function along(b) return ((b.Center[1] - A.X) * (Bm.X - A.X) + (b.Center[3] - A.Z) * (Bm.Z - A.Z)) / len end
	local function bottom(b) return b.Center[2] - b.Size[2] / 2 end
	local function top(b) return b.Center[2] + b.Size[2] / 2 end
	-- end to end, no gap between slices, steps a character walks (under 2 studs)
	local reach, gap, maxStep = 0, 0, 0
	for k, b in cuts do
		local d0 = along(b) - b.Size[3] / 2
		gap = math.max(gap, d0 - reach)
		reach = math.max(reach, d0 + b.Size[3])
		if k > 1 then maxStep = math.max(maxStep, math.abs(bottom(b) - bottom(cuts[k - 1]))) end
	end
	check("amber carve: the cuts start at the mouth and leave no gap", along(cuts[1]) - cuts[1].Size[3] / 2 <= 0 and gap <= 0)
	check("amber carve: the cuts reach the far mouth", reach >= len)
	check(string.format("amber carve: every floor step under 2 studs (%.2f)", maxStep), maxStep < 2)
	-- the tubes stay under the ground beside them
	local proud = 0
	for _, b in tubes do
		local d = along(b)
		local cx, cz = A.X + (Bm.X - A.X) * d / len, A.Z + (Bm.Z - A.Z) * d / len
		local px, pz = -(Bm.Z - A.Z) / len, (Bm.X - A.X) / len
		local w = spec.Width / 2 + 4
		local low = math.min(O.heightAt(cx, cz), O.heightAt(cx + px * w, cz + pz * w), O.heightAt(cx - px * w, cz - pz * w))
		proud = math.max(proud, top(b) - low)
	end
	check(string.format("amber carve: no tube rises through the ground (%.2f)", proud), proud <= 0)
	check("amber carve: the near mouth is open to the sky", top(cuts[1]) > O.heightAt(A.X, A.Z) + 2)
	check("amber carve: the far mouth is open to the sky", top(cuts[#cuts]) > O.heightAt(Bm.X, Bm.Z) + 2)
	-- the pieces stand on the cut floor, and roof slabs sit over roofed cuts
	local ravine = B.build("GoldenRavine")
	local worst, roofOpen, nPieces, flights, backward = 0, 0, 0, 0, 0
	for _, p in ravine.Placements do
		if p.Cave == spec.Id then
			nPieces += 1
			if p.Climb then
				-- a flight climbs toward local -Z: where the floor rises along the way (Climb > 0) its +Z points back along it
				flights += 1
				local fwd = math.sin(math.rad(p.Yaw)) * (Bm.X - A.X) / len + math.cos(math.rad(p.Yaw)) * (Bm.Z - A.Z) / len
				if (p.Climb > 0) ~= (fwd < 0) then backward += 1 end
			end
			local d = ((p.X - A.X) * (Bm.X - A.X) + (p.Z - A.Z) * (Bm.Z - A.Z)) / len
			local cut
			for _, b in cuts do
				if math.abs(along(b) - d) <= b.Size[3] / 2 then cut = b end
			end
			if p.Roof then
				if not cut or math.abs(top(cut) - p.Y) > 2 then roofOpen += 1 end
			elseif cut then
				-- a flight's Y is its foot: the lower cut floor half its run either side of its middle
				local foot = bottom(cut)
				if p.Climb then
					local half = B.Pieces.Cave_Stair_Run.Size[3] / 2
					foot = math.huge
					for _, dd in { math.max(d - half, 0), math.min(d + half, len) } do
						for _, b in cuts do
							if math.abs(along(b) - dd) <= b.Size[3] / 2 then foot = math.min(foot, bottom(b)) end
						end
					end
				end
				worst = math.max(worst, math.abs(foot - p.Y))
			end
		end
	end
	check("amber carve: its pieces stand at their own height (Fixed)", nPieces > 0)
	check("amber carve: " .. flights .. " flights climb toward local -Z up the rising floor (" .. backward .. " face down it)", flights > 0 and backward == 0)
	for _, p in ravine.Placements do if p.Cave == spec.Id and not p.Fixed then check("amber carve: " .. p.Id .. " is Fixed", false) end end
	check(string.format("amber carve: every piece is within 2 of the cut floor (%.2f)", worst), worst <= 2)
	check("amber carve: every roof slab sits over a roofed cut (" .. roofOpen .. " do not)", roofOpen == 0)
	-- its braziers find the rounded rock floor with a short ray from inside the passage, under the roof
	local nProbe = 0
	for _, p in ravine.Placements do
		if p.Cave == spec.Id and p.Piece == "Cave_Brazier" then
			nProbe += 1
			check("amber carve: " .. p.Id .. " probes from inside the passage", p.Probe ~= nil and p.Probe > 2 and p.Probe < spec.Height)
		end
	end
	check("amber carve: the cave has braziers", nProbe > 0)
end
-- The dwelling stair (win-134): its 39-degree bed takes the gentle flight (8.8 over 11), which the steeper four all miss
do
	local n = 0
	for _, p in B.build("GoldenRavine").Placements do
		if string.find(p.Id, "^DwellingStair_Stair_") then
			n += 1
			check(p.Id .. " is the gentle flight", p.Piece == "Ravine_Cliff_Stair_Gentle")
		end
	end
	check(string.format("dwelling stair: most of its 8 flights stand (%d)", n), n >= 6)
	-- a ramp's Cut is open: none of its flights stands there
	local inCut = {}
	for _, r in O.Blockout.Ramps do
		if r.Cut then
			for _, p in B.build(r.Region).Placements do
				local k = tonumber(string.match(p.Id, "^" .. r.Id .. "_Stair_(%d+)$"))
				if k then
					local nFlights = math.max(1, math.ceil(math.abs(r.A.Y - r.B.Y) / 20))
					local t = (k - 0.5) / nFlights
					if t >= r.Cut[1] and t <= r.Cut[2] then table.insert(inCut, p.Id) end
				end
			end
		end
	end
	check("no flight stands in a ramp's Cut (" .. table.concat(inCut, ", ") .. ")", #inCut == 0)
end
-- The cliff dwellings (win-134): on the terrace below the dwelling stair, fronts east toward the chasm, back rock in the wall.
-- The frame is the foot; the threshold's top is 3.4 above it, the lowest step 6.3 in front of the frame and the back rock's rear 6.8 behind.
do
	local foot = O.Nodes.G6_WestShelf.Position
	local seen = {}
	for _, p in B.build("GoldenRavine").Placements do
		if p.Piece == "Amber_Cliff_Dwelling_A" or p.Piece == "Amber_Cliff_Dwelling_B" then
			seen[p.Piece] = true
			local r = math.rad(p.Yaw)
			local fx, fz = -math.sin(r), -math.cos(r) -- the authored front, after ImportYaw
			check(p.Id .. " faces east toward the chasm", fx > math.cos(math.rad(30)))
			local top = O.heightAt(p.X, p.Z) - p.Sink + 3.4
			local below = top - O.heightAt(p.X + fx * 6.3, p.Z + fz * 6.3)
			check(string.format("%s: its lowest step meets the terrace (threshold %.1f above the ground there)", p.Id, below), below >= 0.5 and below <= 3.5)
			local behind = O.heightAt(p.X - fx * 6.8, p.Z - fz * 6.8) - top
			check(string.format("%s: its back rock is in the wall (ground %.1f over the threshold)", p.Id, behind), behind >= 8)
			check(p.Id .. " keeps 30 clear of the stair foot", dist(p.X, p.Z, foot.X, foot.Z) >= 30)
		end
	end
	check("both cliff dwellings stand", seen.Amber_Cliff_Dwelling_A == true and seen.Amber_Cliff_Dwelling_B == true)
end

-- The one-piece snow tufts lean with the ground (Studio 6d, 9 Dec): their baked pad is flat, so upright on a slope one edge stood
-- proud of the snow. Each carries a Basis from the ground's gradient, tipped back to ConformMaxTilt; no other scatter piece does.
do
	local function dot3(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
	local cap = math.cos(math.rad(B.ConformMaxTilt))
	local flat = B.conformBasis(0, 0, 90)
	check("conformBasis: flat ground stands upright, +X turned by the yaw",
		math.abs(flat[5] - 1) < 1e-9 and math.abs(flat[1]) < 1e-9 and math.abs(flat[3] + 1) < 1e-9)
	local steep = B.conformBasis(2, 0, 0)
	check("conformBasis: a 2-in-1 slope tips only to the cap (" .. B.ConformMaxTilt .. " degrees), downhill", math.abs(steep[5] - cap) < 1e-9 and steep[4] < 0)
	local plan = B.plan("Snowfields")
	local n, bad, worst = 0, {}, 0
	for _, pl in plan.Placements do
		local b = pl.Basis
		if pl.Kind == "Scatter" and B.Conform[pl.Piece] then
			n += 1
			if not b then table.insert(bad, pl.Id .. " has no Basis"); continue end
			local X, Y = { b[1], b[2], b[3] }, { b[4], b[5], b[6] }
			if math.abs(dot3(X, X) - 1) > 1e-6 or math.abs(dot3(Y, Y) - 1) > 1e-6 or math.abs(dot3(X, Y)) > 1e-6 then table.insert(bad, pl.Id .. " basis not orthonormal") end
			if Y[2] < cap - 1e-9 then table.insert(bad, pl.Id .. " tilts past the cap") end
			-- up follows the planner's own ground gradient (heightAt 4 studs out), up to the cap
			local h = O.sampleAt(pl.X, pl.Z)
			local sx, sz = (O.heightAt(pl.X + 4, pl.Z) - h) / 4, (O.heightAt(pl.X, pl.Z + 4) - h) / 4
			local m = math.sqrt(sx * sx + 1 + sz * sz)
			local nrm = { -sx / m, 1 / m, -sz / m }
			if nrm[2] >= cap and dot3(nrm, Y) < 1 - 1e-9 then table.insert(bad, pl.Id .. " up is not the ground normal") end
			if nrm[2] < cap and (Y[1] * nrm[1] + Y[3] * nrm[3]) <= 0 then table.insert(bad, pl.Id .. " capped tilt does not lean downhill") end
			worst = math.max(worst, math.deg(math.acos(math.min(Y[2], 1))))
		elseif pl.Kind == "Scatter" and b then
			table.insert(bad, pl.Id .. " (" .. pl.Piece .. ") carries a Basis but does not conform")
		end
	end
	check(string.format("Snowfields: %d one-piece tufts lean with the ground, at most %.1f degrees (%s)", n, worst, table.concat(bad, "; ", 1, math.min(#bad, 4))), n > 100 and #bad == 0)
end

-- The Gate Terrace waystone (ROUTE_STUDY.md 7.1): the stele and its lantern stand on the terrace pad, west of the processional way's
-- start, the lantern on the way's axis and built at any distance, both clear of every road and turned east down the way.
do
	local plan = B.plan("Snowfields")
	local got: { [string]: any } = {}
	for _, pl in plan.Placements do
		if pl.Id == "GateWaystone_Stele" or pl.Id == "GateWaystone_Lantern" then got[pl.Id] = pl end
	end
	local pad, way = nil, O.TerrainDef.Frostmere.Way
	for _, p in O.TerrainDef.Frostmere.Pads do if p.Id == "GateTerrace" then pad = p end end
	local function roadGap(x: number, z: number): number
		local best = math.huge
		for _, r in O.terrainData().Roads do
			for k = 2, #r.Points do
				local ax, az = r.Points[k - 1][1], r.Points[k - 1][2]
				local dx, dz = r.Points[k][1] - ax, r.Points[k][2] - az
				local t = math.clamp(((x - ax) * dx + (z - az) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
				best = math.min(best, math.sqrt((ax + dx * t - x) ^ 2 + (az + dz * t - z) ^ 2))
			end
		end
		return best
	end
	for id, piece in { GateWaystone_Stele = "Route_Waystone_Snow", GateWaystone_Lantern = "Frost_Lantern" } do
		local pl = got[id]
		check(id .. " is planned with " .. piece, pl ~= nil and pl.Piece == piece)
		if pl and pad then
			check(id .. " stands on the gate terrace pad", math.abs(pl.X - pad.X) <= pad.HX and math.abs(pl.Z - pad.Z) <= pad.HZ)
			check(id .. " stands west of the way's start", pl.X < way.A.X - 40)
			check(id .. " is clear of every road (20)", roadGap(pl.X, pl.Z) >= 20)
			check(id .. " faces east down the way", (pl.Yaw - (B.ImportYaw[piece] or 0) - 90) % 360 == 0) -- plan adds the import half turn
		end
	end
	local lantern = got.GateWaystone_Lantern
	check("the waystone lantern stands on the way's axis", lantern ~= nil and lantern.Z == way.A.Z)
	check("the waystone lantern is built at any distance", lantern ~= nil and lantern.Landmark == true)

	-- The carved lines (WaystoneSigns): each sign names a stele placed here; each arm is one of the sign piece's arms, used
	-- once, follows a walkable edge out of the node the stele stands at, and is a line of 60 characters or fewer.
	local Signs = require("../src/shared/WaystoneSigns")
	local edges: { [string]: any } = {}
	for _, e in O.Edges do edges[e.A .. ">" .. e.B] = e end
	for name, sign in Signs.Signs do
		check(name .. ": its stele is placed", got[sign.Stele] ~= nil)
		local used: { [string]: boolean } = {}
		for _, arm in sign.Arms do
			check(name .. ": " .. arm.Arm .. " is an arm of the sign, used once", (arm.Arm == "ArmHigh" or arm.Arm == "ArmLow") and not used[arm.Arm])
			used[arm.Arm] = true
			local e = edges[arm.Leg]
			check(name .. ": " .. arm.Leg .. " is a walkable edge", e ~= nil and #B.pathOf(arm.Leg).Points >= 2)
			local node = e and O.Nodes[e.A]
			check(name .. ": " .. arm.Leg .. " leaves from within 60 studs of the stele", node ~= nil and got[sign.Stele] ~= nil and dist(node.Position.X, node.Position.Z, got[sign.Stele].X, got[sign.Stele].Z) <= 60)
			check(name .. ": " .. arm.Arm .. " carries one line of 60 characters or fewer", utf8.len(arm.Text) ~= nil and utf8.len(arm.Text) <= 60 and not string.find(arm.Text, "\n"))
		end
	end

	-- The Gate Terrace arch: on the way's axis just below its head, its passage along the way (yaw 90 turns local Z onto world X),
	-- its opening (plinths' inner edges at 22 either side) no narrower than the way's bed, built at any distance.
	local arch, sign = nil, {}
	for _, pl in plan.Placements do
		if pl.Id == "GateArch" then arch = pl end
		local part = string.match(pl.Id, "^GateTerraceSign_(.+)$")
		if part then sign[part] = pl end
	end
	check("the gate arch is planned with Frost_Gate_Arch", arch ~= nil and arch.Piece == "Frost_Gate_Arch")
	if arch then
		check("the gate arch stands on the way's axis", arch.Z == way.A.Z)
		check("the gate arch stands within 20 of the way's head, its depth inside the way", arch.X > way.A.X and arch.X - way.A.X <= 20
			and arch.X - B.Pieces.Frost_Gate_Arch.Size[3] / 2 >= way.A.X)
		check("the gate arch's passage runs along the way", (arch.Yaw - 90) % 180 == 0)
		check("the gate arch's opening (44) is no narrower than the way's bed", 44 >= way.Bed)
		check("the gate arch is built at any distance", arch.Landmark == true)
	end

	-- The fingerpost: a post and its two arms, all three on the post's grade (each arm samples the ground at the post), each arm
	-- turned so its board (local -X) points at its leg's point B.SignAim studs out, its tip clear of the stele and the lantern, and its
	-- line WaystoneSigns' own. The post stands clear of every road, as the stele.
	local post = sign.Post
	check("the fingerpost's post is planned", post ~= nil and post.Piece == "Waystone_Sign_Post")
	if post then
		check("the fingerpost's post is clear of every road (20)", roadGap(post.X, post.Z) >= 20)
		for _, arm in Signs.Signs.GateTerrace.Arms do
			local pl = sign[arm.Arm]
			check("the fingerpost's " .. arm.Arm .. " is planned", pl ~= nil and pl.Piece == "Waystone_Sign_" .. arm.Arm)
			if pl then
				local path = B.pathOf(arm.Leg)
				local sx, sz = path.Points[1][1], path.Points[1][2]
				local bx, bz = path.Points[2][1] - sx, path.Points[2][2] - sz
				local bl = math.sqrt(bx * bx + bz * bz)
				local ax, az = sx + bx / bl * B.SignAim, sz + bz / bl * B.SignAim -- the leg's aim point (its first segment is straight here)
				local r = math.rad(pl.Yaw)
				local dx, dz = -math.cos(r), math.sin(r) -- local -X under the row's yaw
				local wx, wz = ax - post.X, az - post.Z
				local wl = math.sqrt(wx * wx + wz * wz)
				local c = (dx * wx + dz * wz) / wl
				check(string.format("%s points down %s (%.2f degrees off)", arm.Arm, arm.Leg, math.deg(math.acos(math.clamp(c, -1, 1)))), c >= math.cos(math.rad(0.5)))
				check(arm.Arm .. " samples the ground at the post", math.abs(pl.GX - post.X) < 1e-6 and math.abs(pl.GZ - post.Z) < 1e-6)
				check(arm.Arm .. " shows its road's heading (within 10 degrees)", (dx * bx + dz * bz) / bl >= math.cos(math.rad(10)))
				local tipX, tipZ = post.X + dx * 8.8, post.Z + dz * 8.8
				for _, other in { { got.GateWaystone_Stele, 3.65 }, { got.GateWaystone_Lantern, 3.5 } } do
					check(arm.Arm .. "'s tip clears " .. other[1].Id .. " by a stud", dist(tipX, tipZ, other[1].X, other[1].Z) >= other[2] + 1)
				end
				check(arm.Arm .. " carries its WaystoneSigns line", pl.Sign == arm.Text)
			end
		end
		if sign.ArmHigh and sign.ArmLow then
			check("the two arms point 40 degrees or more apart", math.abs(((sign.ArmHigh.Yaw - sign.ArmLow.Yaw) + 180) % 360 - 180) >= 40)
		end
	end
end

for _, line in summary do print(line) end
for _, line in planLines do print(line) end
for _, line in kitLines do print(line) end
print(string.format("test_biome_dressing: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_biome_dressing failed") end
