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

-- Seated heroes (16 Dec): the upload re-based B1 and A4 on their lowest point, so the placer lowers them by the skirt the ledger
-- gives. The drawn seat meets its collider, the fill stack ends 3 under the lowest ground below every box corner, and no fill copy
-- stands above a road cell under it. Every other hero (E4 and E12 over their arches among them) keeps skirt 0 and no fill.
local R = require("../src/shared/AqueductKitRegistry")
local yawOf = function(f, lx, lz)
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	return f.X + lx * c + lz * s, f.Z - lx * s + lz * c
end
for _, f in G.Fixes do
	local name = K.Heroes[f.Id] or K.Heroes[f.Item]
	if name and (string.sub(f.Item, 1, 1) == "E" or K.Heroes[f.Id]) then
		local e = K.plan(f, O.heightAt)[1]
		local base = e.Y - e.SY / 2
		local seat = K.Seat[name]
		if not seat then
			check(f.Id .. " unseated: skirt 0, no fill", K.skirt(f, name, R) == 0 and #K.fill(f, name, R, base, O.heightAt) == 0)
		else
			local skirt = K.skirt(f, name, R)
			local se, b = R[name][seat.Sub], f.Boxes[seat.Box]
			local placed = G.place(f, O.heightAt)
			local drawnTop = base - skirt + se.center[2] + se.size[2] / 2
			check(f.Id .. " skirt from the ledger is 15 to 30 (" .. skirt .. ")", skirt > 15 and skirt < 30)
			check(f.Id .. " drawn seat within 1 of its collider top", math.abs(drawnTop - (placed[seat.Box].Y + placed[seat.Box].SY / 2)) < 1)
			local fe = R[name][seat.Fill]
			local drops = K.fill(f, name, R, base, O.heightAt)
			local bottom = base - skirt + fe.center[2] - fe.size[2] / 2 - (drops[#drops] or 0)
			-- independent of edgeLow: every stud along each box edge and the fill sub's edge (the brink side included)
			local under, worst = true, -math.huge
			local function edge(cx, cz, sx, sz)
				for t = -0.5, 0.5, 1 / math.max(1, math.ceil(math.max(sx, sz))) do
					for _, q in { { t * sx, -sz / 2 }, { t * sx, sz / 2 }, { -sx / 2, t * sz }, { sx / 2, t * sz } } do
						local x, z = yawOf(f, cx + q[1], cz + q[2])
						worst = math.max(worst, bottom - (O.heightAt(x, z) - 3))
						if bottom > O.heightAt(x, z) - 3 + 1e-6 then under = false end
					end
				end
			end
			for _, bx in f.Boxes do edge(bx[1], bx[3], bx[4], bx[6]) end
			edge(fe.center[1], fe.center[3], fe.size[1], fe.size[3])
			check(string.format("%s fill bottom 3 under the ground along every bottom edge (%d copies, worst %.2f)", f.Id, #drops, worst), under)
			-- each copy's top stays under the road wherever its footprint crosses one
			local clear = true
			for _, d in drops do
				local top = base - skirt + fe.center[2] + fe.size[2] / 2 - d
				for i = -4, 4 do for j = -4, 4 do
					local x, z = yawOf(f, fe.center[1] + i / 8 * fe.size[1], fe.center[3] + j / 8 * fe.size[3])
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
