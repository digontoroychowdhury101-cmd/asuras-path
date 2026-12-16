--!strict
-- Aqueduct art kit: classes the boxes of the aqueduct fixes (MapGreybox fixes with Line = true) and plans their masonry
-- pieces in world terms. Pure: no Roblox types, so tools/test_aqueduct_kit.luau runs it under plain luau. Spec:
-- outputs/claude-open-world-2026-11-14/aqueduct-kit/KIT_SPEC.md (sections 1 to 3).
local hasScript = pcall(function() return script.Parent end)
local MapGreybox: any = if hasScript then require(script.Parent.MapGreybox) else require("./MapGreybox")

local AqueductKit = {}

local function set(names: { string }): { [string]: boolean }
	local out = {}
	for _, n in names do out[n] = true end
	return out
end

-- Every piece name plan() may emit.
AqueductKit.Pieces = set({
	"Aq_Main_PierFoot", "Aq_Main_PierShaft_24", "Aq_Main_BayTop_A", "Aq_Main_BayTop_B", "Aq_Main_EndBay_Long",
	"Aq_Main_PierStump", "Aq_Main_LowerTier", "Aq_Main_ChannelWall", "Aq_Branch_PierFoot", "Aq_Branch_PierShaft_20",
	"Aq_Branch_BayTop", "Aq_Branch_BayBroken", "Aq_Branch_Stump", "Aq_Branch_ChannelWall", "Aq_Tower_Shaft_16",
	"Aq_Tower_Shaft_22", "Aq_Tower_Top_16", "Aq_Tower_Top_22", "Aq_Tower_Top_22_Inlet", "Aq_Tower_Stump_24", "Aq_Basin_18", "Aq_Basin_26",
	"Aq_Ruin_FallenDeck", "Aq_RoadArch_Rim", "Aq_PassFootArch", "Aq_Hero_BankTower", "Aq_Hero_TheFall",
	"Aq_Hero_KnollTower", "Aq_Hero_Castellum", "Aq_Hero_RimTower", "Aq_Stop_SpringHouse_E1",
	"Aq_Stop_GallerySpring_E2", "Aq_Stop_DivideHouse", "Aq_Stop_KilnTank", "Aq_Main_EndRun", "Aq_Main_DeckRun",
	"Aq_Branch_DeckRun", "Aq_Branch_DeckRun_Arch", "Fort_TollGate_A4", "Shrine_NorthRim_B1",
})

-- The one mesh each hero or stop fix becomes. E7 (the broken span) is built from its boxes instead.
local HERO = {
	E1 = "Aq_Stop_SpringHouse_E1", E2 = "Aq_Stop_GallerySpring_E2", E3 = "Aq_Stop_DivideHouse", E4 = "Aq_RoadArch_Rim",
	E5 = "Aq_Hero_BankTower", E6 = "Aq_Hero_TheFall", E8 = "Aq_Hero_KnollTower", E9 = "Aq_Hero_Castellum",
	E10 = "Aq_PassFootArch", E11 = "Aq_Stop_KilnTank", E12 = "Aq_Hero_RimTower",
	-- the foothills road stops, keyed by Id (both have Item "A4"); they wear the same Amber stone
	A4_TollFort = "Fort_TollGate_A4", B1_NorthRimShrine = "Shrine_NorthRim_B1",
}
AqueductKit.Heroes = HERO

-- Shaft kinds: segment height; a foot (pier kinds only) stands at the bottom of the stack.
local MAIN = { shaft = "Aq_Main_PierShaft_24", seg = 24, foot = "Aq_Main_PierFoot", footH = 12, footX = 28, footZ = 32 }
local BRANCH = { shaft = "Aq_Branch_PierShaft_20", seg = 20, foot = "Aq_Branch_PierFoot", footH = 10, footX = 20, footZ = 24 }
local TOWER16 = { shaft = "Aq_Tower_Shaft_16", seg = 24 }
local TOWER22 = { shaft = "Aq_Tower_Shaft_22", seg = 24 }

-- A deck is a branch deck (sz 18) or a main deck (sz 28 past the impost's 38).
local function isDeck(d: { number }): boolean
	return d[6] == 18 or (d[6] == 28 and d[4] > 38)
end

-- Lowest ground under a box's four corners (MapGreybox.corners lists the centre fifth).
local function lowest(f: any, b: { number }, heightAt: (number, number) -> number): number
	local lo = math.huge
	local cs = MapGreybox.corners(f, b)
	for k = 1, 4 do lo = math.min(lo, heightAt(cs[k][1], cs[k][2])) end
	return lo
end

function AqueductKit.classify(f: any, heightAt: (number, number) -> number): { string }
	local roles: { string } = {}
	if f.Item ~= "E0" then
		for i, b in f.Boxes do
			roles[i] = if f.Id == "E7_BrokenSpan" then (if b[4] == 22 and b[6] == 26 then "MainStump" else "FallenDeck")
				elseif b[4] == 44 and b[6] == 4 then "Parapet"
				else "Hero"
		end
		return roles
	end

	local placed = MapGreybox.place(f, heightAt)
	-- Branch piers stand where a deck of their fix passes over them: the box top meets the deck underside (world, +-0.5).
	local function carried(i: number): boolean
		local b, top = f.Boxes[i], placed[i].Y + placed[i].SY / 2
		for j, d in f.Boxes do
			local q = placed[j]
			if isDeck(d) and math.abs(b[1] - d[1]) <= d[4] / 2 and math.abs(top - (q.Y - q.SY / 2)) <= 0.5 then return true end
		end
		return false
	end
	-- A 24-square tower is a stump unless a deck end falls within its x extent (0.5 for float edges such as 220.0 against 220).
	local function deckEndIn(b: { number }): boolean
		for _, d in f.Boxes do
			if isDeck(d) then
				for _, e in { d[1] - d[4] / 2, d[1] + d[4] / 2 } do
					if math.abs(e - b[1]) <= b[4] / 2 + 0.5 then return true end
				end
			end
		end
		return false
	end
	-- An 18 or 26 square box is a basin when its raw top sits under a tower's foot + 12 (basins stand 8 high).
	local function lowerThanTower(b: { number }): boolean
		for _, t in f.Boxes do
			if t[4] == t[6] and (t[4] == 16 or t[4] == 20 or t[4] == 22 or t[4] == 24) then
				if b[2] + b[5] / 2 < t[2] - t[5] / 2 + 12 then return true end
			end
		end
		return false
	end

	for i, b in f.Boxes do
		local sx, sz = b[4], b[6]
		local role = "Unclassed"
		if sx == 22 and sz == 26 then role = "MainPier"
		elseif sx == 38 and sz == 28 then role = "Impost"
		elseif isDeck(b) then role = if sz == 28 then "MainDeck" else "BranchDeck"
		elseif sx == 16 and sz == 20 then role = if carried(i) then "BranchPier" else "BranchStump"
		elseif sx == sz and (sx == 16 or sx == 20 or sx == 22 or sx == 24) then
			role = if sx == 24 and not deckEndIn(b) then "TowerStump" else "Tower"
		elseif sx == sz and (sx == 18 or sx == 26) and lowerThanTower(b) then role = "Basin"
		elseif sx == 30 and sz == 22 then role = "MainWall"
		elseif sx == 60 and sz == 16 then role = "BranchWall"
		elseif sx == 142 and sz == 26 then role = "LowerTier"
		elseif sx == 44 and sz == 4 then role = "Parapet"
		end
		roles[i] = role
	end
	return roles
end

local function add(out: { any }, name: string, p: any, y: number, sx: number, sy: number, sz: number, turn: number?)
	table.insert(out, { Piece = name, X = p.X, Y = y, Z = p.Z, Yaw = p.Yaw + (turn or 0), SX = sx, SY = sy, SZ = sz })
end

-- Pieces placed once by their top; the rest of their height is a rough foundation skirt that buries on a slope.
local BY_TOP = { MainWall = { "Aq_Main_ChannelWall", 20 }, BranchWall = { "Aq_Branch_ChannelWall", 24 } }
local RUN = 30 -- a deck run's modelled length along the line
local DECK_H = { [28] = 16, [18] = 14 } -- deck runs: deck thickness plus a 4-stud skirt

-- Whole segments hang from top until the stack's bottom passes below the lowest ground, then the foot (2 below that ground).
local function hang(out: { any }, kind: any, p: any, top: number, lo: number)
	local n = math.max(1, math.floor((top - lo) / kind.seg) + 1)
	for i = 1, n do add(out, kind.shaft, p, top - (i - 0.5) * kind.seg, p.SX, kind.seg, p.SZ, 180 * (i % 2)) end -- alternate faces so stacked segments do not repeat
	if kind.foot then add(out, kind.foot, p, lo - 2 + kind.footH / 2, kind.footX, kind.footH, kind.footZ) end
end

function AqueductKit.plan(f: any, heightAt: (number, number) -> number): { any }
	local roles = AqueductKit.classify(f, heightAt)
	local placed = MapGreybox.place(f, heightAt)
	local out: { any } = {}
	local mains, branches, lows: { number } = {}, {}, {}
	local broken: { { number } } = {} -- { pier index, side: +1 when the fallen bay is on its +x }

	if HERO[f.Id] or HERO[f.Item] then
		-- Modelled in the fix's own frame, base at its origin: the frame stands where place() put the boxes above the ground
		-- (base plus the slope shift), so a deck or cap meets its hidden collider; all-ground fixes stand on the base.
		local name, frame = HERO[f.Id] or HERO[f.Item], MapGreybox.base(f, heightAt)
		for i, b in f.Boxes do
			if MapGreybox.lift(b) > 0.5 and (b[7] or 0) == 0 then
				frame = placed[i].Y - b[2]
				break
			end
		end
		local box = AqueductKit.Box[name]
		table.insert(out, { Piece = name, X = f.X, Y = frame + box[2] / 2, Z = f.Z, Yaw = f.Yaw, SX = box[1], SY = box[2], SZ = box[3] })
	end

	for i, role in roles do
		local b, p = f.Boxes[i], placed[i]
		local top = p.Y + p.SY / 2
		local lo = if role == "MainPier" or role == "BranchPier" or role == "MainStump" or role == "BranchStump"
			or role == "Tower" or role == "TowerStump" or role == "MainWall" or role == "BranchWall" or role == "Basin"
			then lowest(f, b, heightAt) else 0
		if role == "MainPier" then
			table.insert(mains, i)
			hang(out, MAIN, p, top - 12, lo) -- the bay top covers the top 12
		elseif role == "BranchPier" then
			table.insert(branches, i)
			hang(out, BRANCH, p, top, lo)
		elseif role == "MainStump" then
			add(out, "Aq_Main_PierStump", p, top - 6, p.SX, 12, p.SZ)
			hang(out, MAIN, p, top - 12, lo)
		elseif role == "BranchStump" then
			add(out, "Aq_Branch_Stump", p, top - 6, p.SX, 12, p.SZ)
			hang(out, BRANCH, p, top - 12, lo)
		elseif role == "Tower" then
			local w = if p.SX == 16 then "16" else "22" -- 20 and 24 use the 22 cap and shaft, scaled across
			-- A deck ending at a face with its top 4 to 8 under the tower's gets the inlet top, turned to that face (KIT_SPEC 1.8).
			local side = 0
			for j, r2 in roles do
				local bj = f.Boxes[j]
				local rise = top - (placed[j].Y + placed[j].SY / 2)
				if (r2 == "MainDeck" or r2 == "BranchDeck") and rise > 4 and rise < 8 and math.abs(bj[3] - b[3]) < 4
					and math.abs(math.abs(bj[1] - b[1]) - (bj[4] + b[4]) / 2) < 3 then
					side = if bj[1] > b[1] then 1 else -1
				end
			end
			add(out, "Aq_Tower_Top_" .. w .. (if side ~= 0 then "_Inlet" else ""), p, top - 7, p.SX, 14, p.SZ, if side < 0 then 180 else nil)
			hang(out, if w == "16" then TOWER16 else TOWER22, p, top - 14, lo)
		elseif role == "TowerStump" then
			add(out, "Aq_Tower_Stump_24", p, top - 12, p.SX, 24, p.SZ)
			hang(out, TOWER22, p, top - 24, lo)
		elseif BY_TOP[role] then
			add(out, BY_TOP[role][1], p, top - BY_TOP[role][2] / 2, p.SX, BY_TOP[role][2], p.SZ)
		elseif role == "Basin" then
			add(out, "Aq_Basin_" .. p.SX, p, top - 8, p.SX, 16, p.SZ)
		elseif role == "FallenDeck" then
			add(out, "Aq_Ruin_FallenDeck", p, top - b[5] / 2, b[4], b[5], b[6])
		elseif role == "LowerTier" then
			table.insert(lows, i)
		end
	end

	-- Bays sit between neighbouring piers along the line. A branch gap no deck carries leaves both standing ends broken.
	local function along(list: { number })
		table.sort(list, function(a, c) return f.Boxes[a][1] < f.Boxes[c][1] end)
	end
	local function deckOver(mx: number, sz: number): number?
		for j, d in f.Boxes do
			if isDeck(d) and d[6] == sz and math.abs(mx - d[1]) <= d[4] / 2 then return j end
		end
		return nil
	end
	local function midpoint(a: any, c: any): any
		return { X = (a.X + c.X) / 2, Z = (a.Z + c.Z) / 2, Yaw = f.Yaw }
	end
	local h = 0
	for c = 1, #f.Id do h = (h * 31 + string.byte(f.Id, c)) % 997 end -- fixed per fix: the A/B choice is stable across runs

	along(mains)
	along(branches)
	along(lows)
	for k = 2, #mains do
		local i1, i2 = mains[k - 1], mains[k]
		local mx = (f.Boxes[i1][1] + f.Boxes[i2][1]) / 2
		local j = deckOver(mx, 28)
		if j then
			local pitch = math.abs(f.Boxes[i2][1] - f.Boxes[i1][1])
			local name = if pitch > 68 then "Aq_Main_EndBay_Long" elseif (h + k) % 3 == 0 then "Aq_Main_BayTop_B" else "Aq_Main_BayTop_A"
			add(out, name, midpoint(placed[i1], placed[i2]), placed[j].Y + placed[j].SY / 2 - 18, pitch, 36, 28)
		end
	end
	for k = 2, #branches do
		local i1, i2 = branches[k - 1], branches[k]
		local j = deckOver((f.Boxes[i1][1] + f.Boxes[i2][1]) / 2, 18)
		local pitch = math.abs(f.Boxes[i2][1] - f.Boxes[i1][1])
		if j and pitch < 0.9 * 32 then -- too close for an arch: the deck spans the gap as a flat lintel
			add(out, "Aq_Branch_DeckRun", midpoint(placed[i1], placed[i2]), placed[j].Y + placed[j].SY / 2 - DECK_H[18] / 2, pitch, DECK_H[18], 18)
		elseif j then
			add(out, "Aq_Branch_BayTop", midpoint(placed[i1], placed[i2]), placed[j].Y + placed[j].SY / 2 - 10, pitch, 20, 18)
		else
			table.insert(broken, { i1, 1 })
			table.insert(broken, { i2, -1 })
		end
	end
	for _, L in lows do
		local box, t = f.Boxes[L], placed[L]
		for k = 2, #mains do
			local mx = (f.Boxes[mains[k - 1]][1] + f.Boxes[mains[k]][1]) / 2
			if math.abs(mx - box[1]) <= box[4] / 2 then
				add(out, "Aq_Main_LowerTier", midpoint(placed[mains[k - 1]], placed[mains[k]]), t.Y + t.SY / 2 - 5, 38, 10, 26)
			end
		end
	end
	-- Deck stretches no bay covers (past the end piers into towers, walls and hillsides, or decks with no piers) are tiled with
	-- deck runs; a main deck's end pier also gets an end run for the outer half of its impost zone.
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local function at(lx: number, dz: number): any
		return { X = f.X + lx * c + dz * s, Z = f.Z - lx * s + dz * c, Yaw = f.Yaw }
	end
	-- A broken bay's piece runs from the pier centre to 6 past its face on the fallen side, turned to face it.
	for _, b in broken do
		local i, side = b[1], b[2]
		local top = placed[i].Y + placed[i].SY / 2
		add(out, "Aq_Branch_BayBroken", at(f.Boxes[i][1] + 7 * side, f.Boxes[i][3]), top, 14, 20, 18, if side < 0 then 180 else 0)
	end
	for j, role in roles do
		if role == "MainDeck" or role == "BranchDeck" then
			local d, q = f.Boxes[j], placed[j]
			local dtop, lo, hi = q.Y + q.SY / 2, d[1] - d[4] / 2, d[1] + d[4] / 2
			local xs = {}
			for _, i in (if role == "MainDeck" then mains else branches) do
				local x = f.Boxes[i][1]
				if x >= lo and x <= hi then table.insert(xs, x) end
			end
			table.sort(xs)
			local name, dh = if role == "MainDeck" then "Aq_Main_DeckRun" else "Aq_Branch_DeckRun", DECK_H[d[6]]
			local function tile(x0: number, x1: number)
				if x1 - x0 < 0.5 then return end
				local n = math.max(1, math.floor((x1 - x0) / RUN + 0.5))
				local len = (x1 - x0) / n
				for k = 1, n do
					local mx = x0 + (k - 0.5) * len
					local q = at(mx, d[3])
					-- a branch run 12 or longer with open air under its middle (no wall or pier box there, 6+ above the ground) springs
					-- an arch: a flat one reads as a door lintel (still 01). A pier at its end is where the arch springs from.
					local open = role == "BranchDeck" and len >= 12 and dtop - dh - heightAt(q.X, q.Z) >= 6
					for i, b in f.Boxes do
						if open and i ~= j and math.abs(mx - b[1]) < b[4] / 2 and math.abs(d[3] - b[3]) < (b[6] + d[6]) / 2 then open = false end
					end
					add(out, if open then "Aq_Branch_DeckRun_Arch" else name, q, dtop - dh / 2, len, dh, d[6])
				end
			end
			if #xs == 0 then
				tile(lo, hi)
			else
				local first, last = xs[1], xs[#xs]
				if role == "MainDeck" then -- the outer half of each end pier's impost zone, cut short where the deck ends sooner
					local wl, wr = math.min(19, first - lo), math.min(19, hi - last)
					if wl > 0.5 then add(out, "Aq_Main_EndRun", at(first - wl / 2, d[3]), dtop - 18, wl, 36, 28, 180) end
					if wr > 0.5 then add(out, "Aq_Main_EndRun", at(last + wr / 2, d[3]), dtop - 18, wr, 36, 28) end
					tile(lo, first - 19)
					tile(last + 19, hi)
				else
					tile(lo, first)
					tile(last, hi)
				end
			end
		end
	end
	return out
end

-- The box each uploaded piece was modelled to fill {along the line, height, across}: the world placer scales a piece by its plan
-- box over this, so a bay top stretches to its pitch and a 22 tower shaft fits a 20 or 24 tower.
AqueductKit.Box = {
	Aq_Main_PierFoot = { 28, 12, 32 }, Aq_Main_PierShaft_24 = { 22, 24, 26 }, Aq_Main_PierShaft_24_Cutwater = { 22, 24, 26 },
	Aq_Main_BeltCourse = { 26, 3, 30 }, Aq_Main_BayTop_A = { 60, 36, 28 }, Aq_Main_BayTop_B = { 60, 36, 28 },
	Aq_Main_EndRun = { 19, 36, 28 }, Aq_Main_DeckRun = { 30, 16, 28 }, Aq_Main_PierStump = { 22, 12, 26 },
	Aq_Main_LowerTier = { 38, 10, 26 }, Aq_Main_ChannelWall = { 30, 20, 22 },
	Aq_Branch_PierFoot = { 20, 10, 24 }, Aq_Branch_PierShaft_20 = { 16, 20, 20 }, Aq_Branch_BayTop = { 32, 20, 18 },
	Aq_Branch_BayBroken = { 14, 20, 18 }, Aq_Branch_Stump = { 16, 12, 20 }, Aq_Branch_ChannelWall = { 60, 24, 20 },
	Aq_Branch_DeckRun = { 30, 14, 18 }, Aq_Branch_DeckRun_Arch = { 30, 14, 18 },
	Aq_Tower_Shaft_16 = { 16, 24, 16 }, Aq_Tower_Shaft_22 = { 22, 24, 22 }, Aq_Tower_Top_16 = { 16, 14, 16 },
	Aq_Tower_Top_22 = { 22, 14, 22 }, Aq_Tower_Top_22_Inlet = { 22, 14, 22 }, Aq_Tower_Stump_24 = { 24, 24, 24 },
	Aq_Basin_18 = { 18, 16, 18 }, Aq_Basin_26 = { 26, 16, 26 }, Aq_Ruin_FallenDeck = { 24, 8, 16 },
	-- heroes and stops: their fix's box extents (along, top over base, across), so the placer's scale is 1
	Aq_Stop_SpringHouse_E1 = { 62, 26, 22 }, Aq_Stop_GallerySpring_E2 = { 76, 58, 44 }, Aq_Stop_DivideHouse = { 24, 41.1, 24 },
	Aq_RoadArch_Rim = { 106, 96.01, 28 }, Aq_Hero_BankTower = { 70, 117.8, 40 }, Aq_Hero_TheFall = { 190, 95.6, 30 },
	Aq_Hero_KnollTower = { 36, 77.8, 66 }, Aq_Hero_Castellum = { 326, 77.4, 78 }, Aq_PassFootArch = { 84, 56.21, 22 },
	Aq_Stop_KilnTank = { 148, 67.6, 28 }, Aq_Hero_RimTower = { 312, 62.6, 30 },
	Fort_TollGate_A4 = { 100, 70, 26 }, Shrine_NorthRim_B1 = { 40, 42, 24 },
}

-- Where a sub's centre sits in its piece's frame, and whether it turns 180. The upload re-based every model on its base centre
-- (bbox x, z and lowest y) and turned it 180 (16 Dec: ledger centre = R180(GLB centre - base centre) for all 41 pieces, within
-- 0.005). Kit pieces are modelled on that base, so only their facing differs; hero subs carry their GLB centre (design) and turn
-- back, which seats them on their colliders.
function AqueductKit.subPlace(entry: any): (number, number, number, boolean)
	local c = entry.design or entry.center
	return c[1], c[2], c[3], entry.design ~= nil
end

-- How far each hero sub rises off the rigid frame (keyed like the registry). MapGreybox seats each ground box on its own ground
-- while the art is one frame (16 Dec: E6's tower drew 58.7 under its lip collider, E9's far stump 36 over). Subs whose footprints
-- overlap move as one group, seated with the box under the group's crown (the box over the crown's centre whose top is nearest;
-- lifted and tilted boxes sit in the frame, 0); a group never lifts or stays so high that a sub reaching the ground floats over
-- the lowest ground under it, unless the piece stacks a fill sub (B1, A4). colliderTops then walks every ground box where drawn.
function AqueductKit.subSeats(f: any, reg: any, frame: number, heightAt: (number, number) -> number): { [string]: number }
	local name = HERO[f.Id] or HERO[f.Item]
	local placed = MapGreybox.place(f, heightAt)
	local c, sn = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local subs = {}
	for key, e in (name and reg[name]) or {} do
		if e.design then
			local x, y, z = AqueductKit.subPlace(e)
			table.insert(subs, { key = key, x = x, z = z, top = y + e.size[2] / 2, bottom = y - e.size[2] / 2, sx = e.size[1], sz = e.size[3] })
		end
	end
	local function seat(u): number
		local best, bi = math.huge, 1
		for i, b in f.Boxes do
			local over = math.abs(b[1] - u.x) <= b[4] / 2 and math.abs(b[3] - u.z) <= b[6] / 2
			local d = if over then math.abs(b[2] + b[5] / 2 - u.top) else 1e6 + (b[1] - u.x) ^ 2 + (b[3] - u.z) ^ 2
			if d < best then
				best, bi = d, i
			end
		end
		local b, p = f.Boxes[bi], placed[bi]
		return if (b[7] or 0) ~= 0 then 0 else p.Y + p.SY / 2 - (frame + b[2] + b[5] / 2)
	end
	local function low(u): number
		local lo = math.huge
		for i = -2, 2 do
			for j = -2, 2 do
				local lx, lz = u.x + i / 4 * u.sx, u.z + j / 4 * u.sz
				lo = math.min(lo, heightAt(f.X + lx * c + lz * sn, f.Z - lx * sn + lz * c))
			end
		end
		return lo
	end
	local group = {}
	local function root(i: number): number
		while group[i] ~= i do
			i = group[i]
		end
		return i
	end
	for i in subs do
		group[i] = i
	end
	for i, u in subs do
		for j, v in subs do
			if j > i and math.abs(u.x - v.x) < (u.sx + v.sx) / 2 and math.abs(u.z - v.z) < (u.sz + v.sz) / 2 then
				group[root(j)] = root(i)
			end
		end
	end
	local dy = {}
	for i, u in subs do
		local r = root(i)
		if not dy[r] or u.top > subs[dy[r]].top then
			dy[r] = i -- the crown so far
		end
	end
	local lift = {}
	for r, crown in dy do
		local d = seat(subs[crown])
		if not AqueductKit.Fill[name] then
			for i, u in subs do
				if root(i) == r and u.bottom < -0.5 then -- a skirted sub (piers, steps, stumps); arches spring on them
					d = math.min(d, low(u) - (frame + u.bottom))
				end
			end
		end
		lift[r] = d
	end
	local out = {}
	for i, u in subs do
		out[u.key] = lift[root(i)]
	end
	return out
end

-- The collider tops of a hero fix's ground boxes: each takes the seat of the sub standing on it (the sub over the box's centre
-- whose top is nearest the box's), so the box is walked where the art draws it. Lifted, tilted and bare boxes are absent.
-- Second result: raised boxes (decks, caps, roofs) carried down with the group seat of the sub they stand under.
function AqueductKit.colliderTops(f: any, reg: any, heightAt: (number, number) -> number): ({ [number]: number }, { [number]: number })
	local name = HERO[f.Id] or HERO[f.Item]
	if not (name and type(reg[name]) == "table") then
		return {}, {}
	end
	local e = AqueductKit.plan(f, heightAt)[1]
	local frame = e.Y - e.SY / 2
	local seats = AqueductKit.subSeats(f, reg, frame, heightAt)
	local out, shift = {}, {}
	for i, b in f.Boxes do
		local ground = MapGreybox.lift(b) <= 0.5 and (b[7] or 0) == 0
		if ground or MapGreybox.lift(b) > 0.5 then -- a tilted slab on the ground rests on the terrain instead
			local best = math.huge
			for key, entry in reg[name] do
				if entry.design then
					local x, y, z = AqueductKit.subPlace(entry)
					local d = math.abs(y + entry.size[2] / 2 - (b[2] + b[5] / 2))
					if math.abs(b[1] - x) <= entry.size[1] / 2 and math.abs(b[3] - z) <= entry.size[3] / 2 and d < best then
						best = d
						if ground then
							out[i] = frame + b[2] + b[5] / 2 + seats[key]
						else
							shift[i] = seats[key]
						end
					end
				end
			end
		end
	end
	return out, shift
end

-- Heroes on a falling brink: the sub stacked below itself where an edge-sampled gap is left under the seated model.
AqueductKit.Fill = { Shrine_NorthRim_B1 = "Shrine_NorthRim_B1__Footing", Fort_TollGate_A4 = "Fort_TollGate_A4__WallWEnd" }

-- Lowest ground every 2 studs along each bottom edge: every box's footprint and the fill sub's, so a brink falling away between
-- corners still counts.
function AqueductKit.edgeLow(f: any, name: string, reg: any, heightAt: (number, number) -> number): number
	local c, sn = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local lo = math.huge
	local function ring(cx: number, cz: number, sx: number, sz: number)
		for _, side in { { sx, sz, 1 }, { sz, sx, 0 } } do
			local n = math.max(1, math.ceil(side[1] / 2))
			for i = 0, n do
				local t = (i / n - 0.5) * side[1]
				for _, o in { -side[2] / 2, side[2] / 2 } do
					local lx, lz = cx + (if side[3] == 1 then t else o), cz + (if side[3] == 1 then o else t)
					lo = math.min(lo, heightAt(f.X + lx * c + lz * sn, f.Z - lx * sn + lz * c))
				end
			end
		end
	end
	for _, b in f.Boxes do
		ring(b[1], b[3], b[4], b[6])
	end
	local key = AqueductKit.Fill[name]
	local e = key and reg[name][key]
	if e then
		local x, _, z = AqueductKit.subPlace(e)
		ring(x, z, e.size[1], e.size[3])
	end
	return lo
end

-- The drops below its own place for each stacked copy of the fill sub: whole copies until the stack's bottom is 3 under the
-- lowest edge ground. frame: the piece's design base (the plan entry's Y less half its SY).
function AqueductKit.fill(f: any, name: string, reg: any, frame: number, heightAt: (number, number) -> number): { number }
	local key = AqueductKit.Fill[name]
	if not key then
		return {}
	end
	local e = reg[name][key]
	local _, y = AqueductKit.subPlace(e)
	local bottom = frame + y + (AqueductKit.subSeats(f, reg, frame, heightAt)[key] or 0) - e.size[2] / 2
	local target = AqueductKit.edgeLow(f, name, reg, heightAt) - 3
	local out, d = {}, 0
	while bottom - d > target do
		d += e.size[2]
		table.insert(out, d)
	end
	return out
end

return AqueductKit
