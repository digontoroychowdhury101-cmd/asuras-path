--!nonstrict
-- Regression for the aqueduct art kit (src/shared/AqueductKit.luau). Run from the project root:
--   work/bin/luau/luau.exe tools/test_aqueduct_kit.luau
-- Every MapGreybox fix with Item "E*" is classed (no box Unclassed), each pier stack reaches its target top and buries
-- below its lowest ground, every bay top's pitch sits in its range, and every planned piece is a known name.
local O = require("../src/shared/Overworld")
local G = require("../src/shared/MapGreybox")
local K = require("../src/shared/AqueductKit")

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local counts = {}
local function lowestCorner(f, b)
	local lo = math.huge
	local cs = G.corners(f, b)
	for k = 1, 4 do lo = math.min(lo, O.heightAt(cs[k][1], cs[k][2])) end
	return lo
end

for _, f in G.Fixes do
	if string.sub(f.Item, 1, 1) == "E" then
		local roles = K.classify(f, O.heightAt)
		local placed = G.place(f, O.heightAt)
		local plan = K.plan(f, O.heightAt)

		local unclassed = 0
		for _, r in roles do if r == "Unclassed" then unclassed += 1 end end
		check(f.Id .. " every box classed (" .. unclassed .. " unclassed)", unclassed == 0)

		-- each pier's shafts: those at its X, Z with the Shaft piece name
		for i, role in roles do
			local p = placed[i]
			if role == "MainPier" or role == "BranchPier" then
				local target = p.Y + p.SY / 2 - (if role == "MainPier" then 12 else 0)
				local top, bottom = -math.huge, math.huge
				for _, e in plan do
					if string.find(e.Piece, "PierShaft", 1, true) and math.abs(e.X - p.X) < 0.01 and math.abs(e.Z - p.Z) < 0.01 then
						top = math.max(top, e.Y + e.SY / 2)
						bottom = math.min(bottom, e.Y - e.SY / 2)
					end
				end
				check(f.Id .. " " .. role .. " top " .. string.format("%.2f", top) .. " target " .. string.format("%.2f", target),
					math.abs(top - target) <= 0.1)
				local lo = lowestCorner(f, f.Boxes[i])
				check(f.Id .. " " .. role .. " buried (bottom " .. string.format("%.2f", bottom) .. ", ground " .. string.format("%.2f", lo) .. ")",
					bottom < lo)
			end
		end

		local unknown = {}
		for _, e in plan do
			counts[e.Piece] = (counts[e.Piece] or 0) + 1
			if not K.Pieces[e.Piece] then table.insert(unknown, e.Piece) end
			-- every non-hero piece has its modelled box, and the placer's scale stays in range (deck runs and fallen slabs vary most)
			if e.SX then
				local box = K.Box[e.Piece]
				local loose = e.Piece == "Aq_Main_DeckRun" or e.Piece == "Aq_Branch_DeckRun" or e.Piece == "Aq_Branch_DeckRun_Arch" or e.Piece == "Aq_Ruin_FallenDeck"
					or e.Piece == "Aq_Main_EndRun" -- its width is the overhang past the end pier, 11 to 19
				check(f.Id .. " " .. e.Piece .. " box and scale", box ~= nil
					and e.SX / box[1] >= (if loose then 0.25 else 0.75) and e.SX / box[1] <= (if loose then 1.5 else 1.1)
					and math.abs(e.SY / box[2] - 1) <= (if loose then 0.25 else 1e-9)
					and e.SZ / box[3] >= (if loose then 0.75 else 0.79) and e.SZ / box[3] <= (if loose then 1.25 else 1.1))
			end
			-- every bay top's along-line stretch against its modelled pitch
			if e.Piece == "Aq_Main_BayTop_A" or e.Piece == "Aq_Main_BayTop_B" then
				local r = e.SX / 60
				check(f.Id .. " main bay pitch " .. string.format("%.2f", e.SX) .. " (" .. string.format("%.3f", r) .. ")", r >= 0.98 - 1e-9 and r <= 1.08 + 1e-9) -- epsilon: 58.8 is exactly 0.98 of 60 in float
			elseif e.Piece == "Aq_Branch_BayTop" then
				local r = e.SX / 32
				check(f.Id .. " branch bay pitch " .. string.format("%.2f", e.SX) .. " (" .. string.format("%.3f", r) .. ")", r >= 0.9 - 1e-9 and r <= 1.1 + 1e-9)
			end
		end
		check(f.Id .. " piece names known (" .. table.concat(unknown, ", ") .. ")", #unknown == 0)

		-- a hero or stop fix resolves to one sized entry at its fix origin, framed with its boxes' slope shift
		if f.Item ~= "E0" and f.Item ~= "E7" then
			local heroes = {}
			for _, e in plan do
				if string.find(e.Piece, "^Aq_Hero_") or string.find(e.Piece, "^Aq_Stop_") or e.Piece == "Aq_RoadArch_Rim" or e.Piece == "Aq_PassFootArch" then
					table.insert(heroes, e)
				end
			end
			local e = heroes[1]
			check(f.Id .. " resolves to one hero piece (" .. #heroes .. ")", #heroes == 1 and e.SX ~= nil and K.Box[e.Piece] ~= nil
				and e.X == f.X and e.Z == f.Z and e.Yaw == f.Yaw)
			if e and e.SY then
				local frame = e.Y - e.SY / 2
				for i, b in f.Boxes do
					if G.lift(b) > 0.5 and (b[7] or 0) == 0 then
						check(f.Id .. " box " .. i .. " on the hero frame", math.abs(frame + b[2] - placed[i].Y) < 1e-6)
					end
				end
			end
		end
	end
end

-- The foothills road stops (Item "A4") wear the kit's stone: each fix resolves to its one mesh, keyed by Id. The toll fort is
-- framed on the lintel's slope shift (the west tower's highest ground) so the arch meets its hidden collider.
for _, f in G.Fixes do
	if f.Item == "A4" then
		local plan = K.plan(f, O.heightAt)
		if f.Id == "A4_TollFort" then
			local e = plan[1]
			check("A4 resolves to Fort_TollGate_A4", #plan == 1 and e.Piece == "Fort_TollGate_A4" and K.Pieces[e.Piece]
				and K.Box[e.Piece] ~= nil and e.SX == K.Box[e.Piece][1] and e.X == f.X and e.Z == f.Z and e.Yaw == f.Yaw)
			local placed = G.place(f, O.heightAt)
			check("A4 lintel on the fort frame", e and math.abs(e.Y - e.SY / 2 + f.Boxes[3][2] - placed[3].Y) < 1e-6)
			check("A4 is built by the art pass", K.Heroes[f.Id] ~= nil)
			-- toll_fort.py builds the walls, paving and heap on the ground and colliders in assets/source/aqueduct/parts/a4_site.json
			-- (tools/blender/aqueduct/fort_site.luau); a moved frame means that export, and so the mesh, no longer fit: re-export, rebuild.
			check("A4 frame is the one the art was built on (251.41)", e and math.abs(e.Y - e.SY / 2 - 251.41) < 0.01)
		else
			local e = plan[1]
			check(f.Id .. " resolves to " .. tostring(K.Heroes[f.Id]), #plan == 1 and e.Piece == K.Heroes[f.Id] and K.Pieces[e.Piece]
				and e.SX == K.Box[e.Piece][1] and e.X == f.X and e.Z == f.Z and e.Yaw == f.Yaw
				and math.abs(e.Y - e.SY / 2 - 370.464) < 0.01) -- the frame rim_shrine.py was built on (b1_site.json)
		end
	end
end

-- Heroes drawn where their colliders stand (16 Dec): every hero sub sits at its GLB design centre, turned back from the upload's
-- 180 (AqueductKit.subPlace). Named subs line up with their boxes across the ground within 1, tops meet collider tops within 1,
-- B1's gate stands on its stair's side, and the brink fill ends 3 under the ground along every bottom edge, under any road.
-- On 73714ea1 (centre-based placer, B1/A4 skirt) this block fails: subPlace is absent there, so the legacy rule is used.
local R = require("../src/shared/AqueductKitRegistry")
local function drawn(f, name, e)
	if K.subPlace then
		local x, y, z = K.subPlace(e)
		return x, y, z
	end
	return e.center[1], e.center[2] - (if K.skirt then K.skirt(f, name, R) else 0), e.center[3]
end
-- { fix Id, sub, box, "xz" | "top" }: pairs the GLBs line up within 1 in the design frame (work/win-134/hero_pairs, 16 Dec)
local PAIRS = {
	{ "A4_TollFort", "Gate", 3, "xz" }, { "A4_TollFort", "TowerE", 2, "xz" }, { "A4_TollFort", "TowerW", 1, "xz" },
	{ "B1_NorthRimShrine", "Tower", 1, "xz" }, { "B1_NorthRimShrine", "Gate", 7, "xz" }, { "B1_NorthRimShrine", "Floor", 1, "top" },
	{ "E2_GallerySpring", "Piers", 1, "xz" }, { "E2_GallerySpring", "Tower", 2, "xz" }, { "E2_GallerySpring", "Piers", 1, "top" },
	{ "E3_DivideHouse", "Piers", 1, "xz" },
	{ "E4_RimRoadArch", "PierE", 1, "xz" }, { "E4_RimRoadArch", "PierW", 2, "xz" }, { "E4_RimRoadArch", "Deck", 5, "top" },
	{ "E5_BankTower", "Arches", 1, "xz" },
	{ "E6_TheFall", "Piers", 1, "xz" }, { "E6_TheFall", "Steps", 3, "xz" }, { "E6_TheFall", "Deck", 1, "top" },
	{ "E8_KnollTower", "Piers", 1, "xz" }, { "E8_KnollTower", "LeanTo", 2, "xz" }, { "E8_KnollTower", "Piers", 1, "top" },
	{ "E9_Castellum", "Outfall", 2, "xz" }, { "E9_Castellum", "Stump1", 3, "xz" }, { "E9_Castellum", "Stump2", 4, "xz" }, { "E9_Castellum", "Piers", 1, "top" }, { "E9_Castellum", "Stump1", 3, "top" }, { "E9_Castellum", "Stump2", 4, "top" }, { "E12_RimTower", "Stump1", 2, "top" },
	{ "E10_PassFootArch", "Piers", 3, "xz" },
	{ "E12_RimTower", "Piers", 1, "xz" }, { "E12_RimTower", "Stump1", 2, "xz" }, { "E12_RimTower", "Stump2", 3, "xz" }, { "E12_RimTower", "Piers", 1, "top" }, { "E12_RimTower", "Stump2", 3, "top" },
}
local byId = {}
for _, f in G.Fixes do byId[f.Id] = f end
for _, q in PAIRS do
	local f = byId[q[1]]
	local name = K.Heroes[f.Id] or K.Heroes[f.Item]
	local e, b = R[name][name .. "__" .. q[2]], f.Boxes[q[3]]
	local x, y, z = drawn(f, name, e)
	if q[4] == "xz" then
		local d = math.sqrt((x - b[1]) ^ 2 + (z - b[3]) ^ 2)
		check(string.format("%s %s over box %d within 1 (%.2f)", q[1], q[2], q[3], d), d <= 1)
	else -- world terms: the plan frame plus the sub's seat against the collider the builder makes (MapGreybox.place, its top moved by colliderTops)
		local pe = K.plan(f, O.heightAt)[1]
		local frame = pe.Y - pe.SY / 2
		local seat = if K.subSeats then K.subSeats(f, R, frame, O.heightAt)[name .. "__" .. q[2]] else 0
		local p = G.place(f, O.heightAt)[q[3]]
		local top = (K.colliderTops and K.colliderTops(f, R, O.heightAt)[q[3]]) or (p.Y + p.SY / 2)
		local d = frame + y + seat + e.size[2] / 2 - top
		check(string.format("%s %s top meets box %d top within 1 (%.2f)", q[1], q[2], q[3], d), math.abs(d) <= 1)
	end
end
do -- every walked hero box stands where the art's floor is (art tops: GLB raycast at each box centre, work/win-134/t/all_tops.py, 16 Dec);
	-- the E1 and E11 open tanks: a floor in the basin and a rim of thin walls round it
	local WALK = {
		{ "A4_TollFort", 1, "TowerWTop", 61.6 },
		{ "A4_TollFort", 2, "Arches", 23.2 },
		{ "A4_TollFort", 3, "Gate", 51.5 },
		{ "A4_TollFort", 4, "WallW", 19.06 },
		{ "A4_TollFort", 5, "WallW", 13.03 },
		{ "A4_TollFort", 6, "WallWEnd", -6.87 },
		{ "A4_TollFort", 7, "WallWEnd", -11.38 },
		{ "A4_TollFort", 8, "WallE", 22.0 },
		{ "A4_TollFort", 9, "WallE", 22.0 },
		{ "A4_TollFort", 10, "WallE", 12.95 },
		{ "A4_TollFort", 12, "Rubble", 18.3 },
		{ "A4_TollFort", 14, "WallWEnd", -2.43 },
		{ "A4_TollFort", 15, "WallWEnd", 2.38 },
		{ "A4_TollFort", 16, "WallWEnd", 2.23 },
		{ "A4_TollFort", 17, "WallWEnd", 2.31 },
		{ "A4_TollFort", 18, "WallWEnd", 2.37 },
		{ "A4_TollFort", 19, "WallWEnd", -2.37 },
		{ "B1_NorthRimShrine", 3, "Arches", 42.1 },
		{ "B1_NorthRimShrine", 4, "Posts", 12.35 },
		{ "B1_NorthRimShrine", 5, "Posts", 12.79 },
		{ "E1_RefugeSpring", 2, "Arches", 25.6 },
		{ "E1_RefugeSpring", 3, "Arches", 6.2 },
		{ "E2_GallerySpring", 2, "Deck", 58.0 },
		{ "E2_GallerySpring", 3, "Deck", 28.0 },
		{ "E3_DivideHouse", 2, "Deck", 41.1 },
		{ "E4_RimRoadArch", 5, "Deck", 96.01 },
		{ "E5_BankTower", 2, "Piers", 30.0 },
		{ "E5_BankTower", 3, "Deck", 117.8 },
		{ "E6_TheFall", 1, "Deck", 95.6 },
		{ "E6_TheFall", 2, "Steps", 62.0 },
		{ "E6_TheFall", 3, "Steps", 48.0 },
		{ "E6_TheFall", 4, "Steps", 36.0 },
		{ "E8_KnollTower", 3, "Deck", 77.8 },
		{ "E9_Castellum", 2, "Outfall", 30.0 },
		{ "E9_Castellum", 3, "Stump1", 39.92 },
		{ "E9_Castellum", 4, "Stump2", 21.87 },
		{ "E9_Castellum", 5, "Deck", 77.4 },
		{ "E10_PassFootArch", 3, "Deck", 46.21 },
		{ "E10_PassFootArch", 4, "Deck", 56.21 },
		{ "E10_PassFootArch", 5, "Deck", 56.21 },
		{ "E11_KilnTank", 1, "Arches", 5.2 },
		{ "E11_KilnTank", 2, "Deck", 67.6 },
		{ "E11_KilnTank", 6, "Deck", 29.2 },
		{ "E12_RimTower", 2, "Stump1", 16.06 },
		{ "E12_RimTower", 3, "Stump2", 25.59 },
		{ "E12_RimTower", 4, "Deck", 62.6 },
		{ "E8_KnollTower", 4, "Arches", 17.05 },
		{ "E1_RefugeSpring", 1, "Arches", 7.2 },
		{ "E1_RefugeSpring", 4, "Arches", 10.0 },
		{ "E1_RefugeSpring", 5, "Arches", 10.0 },
		{ "E1_RefugeSpring", 6, "Arches", 10.0 },
		{ "E1_RefugeSpring", 7, "Arches", 10.0 },
		{ "E11_KilnTank", 3, "Arches", 9.2 },
		{ "E11_KilnTank", 7, "Arches", 12.0 },
		{ "E11_KilnTank", 8, "Arches", 12.0 },
		{ "E11_KilnTank", 9, "Arches", 12.0 },
		{ "E11_KilnTank", 10, "Arches", 12.0 },
	}
	for _, q in WALK do
		local f = byId[q[1]]
		local name = K.Heroes[f.Id] or K.Heroes[f.Item]
		local pe = K.plan(f, O.heightAt)[1]
		local frame = pe.Y - pe.SY / 2
		local seat = if K.subSeats then (K.subSeats(f, R, frame, O.heightAt)[name .. "__" .. q[3]] or 0) else 0
		local b, p = f.Boxes[q[2]], G.place(f, O.heightAt)[q[2]]
		local tops, shifts = {}, {}
		if K.colliderTops then
			tops, shifts = K.colliderTops(f, R, O.heightAt)
		end
		local top = tops[q[2]] or (p.Y + (shifts and shifts[q[2]] or 0) + b[5] / 2 * math.cos(math.rad(b[7] or 0)))
		local d = top - (frame + q[4] + seat)
		check(string.format("%s box %d walks on the drawn %s within 1 (%.2f)", q[1], q[2], q[3], d), math.abs(d) <= 1)
	end
end
do -- no seated hero sub that reaches the ground floats over the lowest ground under it (B1/A4 stack fill instead)
	for _, f in G.Fixes do
		local name = K.Heroes[f.Id] or K.Heroes[f.Item]
		if name and R[name] and not (K.Fill and K.Fill[name]) then
			local pe = K.plan(f, O.heightAt)[1]
			local frame = pe.Y - pe.SY / 2
			local seats = if K.subSeats then K.subSeats(f, R, frame, O.heightAt) else {}
			local c, sn = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
			for key, e in R[name] do
				local x, y, z = drawn(f, name, e)
				if y - e.size[2] / 2 < -0.5 then
					local lo = math.huge
					for i = -2, 2 do for j = -2, 2 do
						local lx, lz = x + i / 4 * e.size[1], z + j / 4 * e.size[3]
						lo = math.min(lo, O.heightAt(f.X + lx * c + lz * sn, f.Z - lx * sn + lz * c))
					end end
					local gap = frame + y + (seats[key] or 0) - e.size[2] / 2 - lo
					check(string.format("%s %s bottom on the ground (%.2f over)", f.Id, key, gap), gap <= 1e-6)
				end
			end
		end
	end
end
do -- B1's gate on the side its stair climbs from the road
	local f = byId["B1_NorthRimShrine"]
	local _, _, gz = drawn(f, "Shrine_NorthRim_B1", R.Shrine_NorthRim_B1.Shrine_NorthRim_B1__Gate)
	check("B1 gate faces its stair", gz * f.Boxes[7][3] > 0)
end
local yawOf = function(f, lx, lz)
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	return f.X + lx * c + lz * s, f.Z - lx * s + lz * c
end
for name, key in K.Fill or {} do
	for _, f in G.Fixes do
		if K.Heroes[f.Id] == name then
			local base = K.plan(f, O.heightAt)[1].Y - K.Box[name][2] / 2
			local fe = R[name][key]
			local fx, fy, fz = drawn(f, name, fe)
			local drops = K.fill(f, name, R, base, O.heightAt)
			fy += if K.subSeats then K.subSeats(f, R, base, O.heightAt)[key] else 0
			local bottom = base + fy - fe.size[2] / 2 - (drops[#drops] or 0)
			local under, worst = true, -math.huge
			local function edge(cx, cz, sx, sz)
				for t = -0.5, 0.5, 1 / math.max(1, math.ceil(math.max(sx, sz))) do
					for _, p in { { t * sx, -sz / 2 }, { t * sx, sz / 2 }, { -sx / 2, t * sz }, { sx / 2, t * sz } } do
						local x, z = yawOf(f, cx + p[1], cz + p[2])
						worst = math.max(worst, bottom - (O.heightAt(x, z) - 3))
						if bottom > O.heightAt(x, z) - 3 + 1e-6 then under = false end
					end
				end
			end
			for _, bx in f.Boxes do edge(bx[1], bx[3], bx[4], bx[6]) end
			edge(fx, fz, fe.size[1], fe.size[3])
			check(string.format("%s fill bottom 3 under the ground along every bottom edge (%d copies, worst %.2f)", f.Id, #drops, worst), under)
			local clear = true
			for _, d in drops do
				local top = base + fy + fe.size[2] / 2 - d
				for i = -4, 4 do for j = -4, 4 do
					local x, z = yawOf(f, fx + i / 8 * fe.size[1], fz + j / 8 * fe.size[3])
					local h, roadW = O.sampleAt(x, z)
					if roadW >= 0.5 and top > h then clear = false end
				end end
			end
			check(f.Id .. " fill stays under the road", clear)
		end
	end
end

local names = {}
for name in counts do table.insert(names, name) end
table.sort(names)
for _, name in names do print(string.format("  %-26s %d", name, counts[name])) end

print(string.format("aqueduct kit: %d passed, %d failed", passed, failed))
if failed > 0 then error("aqueduct kit checks failed") end
