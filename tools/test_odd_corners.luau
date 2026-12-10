--!nonstrict
-- Expansion card M3-04, "Odd corners: the kit and the first three" (DESIGN.md EX-30, templates T1 and T2). The offline
-- half of its acceptance:
--   1. one room kit: a walk-in shell (footing, walls, a door gap a character walks through, a roof) and its props, at
--      most 150 parts a room, raised near players only as Atomic models;
--   2. three rooms, at most two to a region (M3-05 adds three more): a hut where a goat was taught three bells (Bellwood), a store of unlabelled bowls
--      (Saltreach) and a floor of three marked tiles (Amberfall);
--   3. solving a room's one puzzle saves its discovery once through the real WorldService.ReadFind against the real
--      ProfileStore and pays nothing (the tablet rule pays Qi only for NarrativeCatalog inscriptions, and these rooms
--      are not inscriptions); schema 4, the DataStore keys and the remotes are unchanged;
--   4. the Play probe is tools/probes/m3_04_corners.luau.
-- The server owns each player's puzzle state for the session only. A wrong step resets it quietly. Every press is
-- checked for the room, the prop's reach, a clear line of sight and a loaded session. Each room stands on level built
-- ground off its road, clear of every keep-out list (the M3-01 walls, the M3-02 eggs and notices, the M3-03 crow posts
-- and the three Ashen Stair guard posts among them), with its floor flush with the ground at the door.
-- Run from the project root: python3 tools/lune_compat.py tools/test_odd_corners.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/OddCorners")
local Walls = require("../src/shared/HiddenWalls")
local Eggs = require("../src/shared/EasterEggs")
local Birds = require("../src/shared/WitnessBirds")
local Layout = require("../src/shared/LandmarkLayout")
local Camp = require("../src/shared/GraveRobberCamp")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end
local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
local function segDist(px: number, pz: number, ax: number, az: number, bx: number, bz: number): (number, number, number)
	local dx, dz = bx - ax, bz - az
	local L = dx * dx + dz * dz
	local t = if L > 0 then math.clamp(((px - ax) * dx + (pz - az) * dz) / L, 0, 1) else 0
	local qx, qz = ax + t * dx, az + t * dz
	return dist(px, pz, qx, qz), qx, qz
end
local function rowsNamed(room, name: string): { any }
	local out = {}
	for _, row in room.Parts do
		if row.Name == name then table.insert(out, row) end
	end
	return out
end

-------------------------------------------------------------------------------------------------
-- 2. Six rooms, at most two to a region, one puzzle and one line each
-------------------------------------------------------------------------------------------------
local REGIONS = { Forest = true, GoldenRavine = true, AridBasin = true, Snowfields = true, MountainAscent = true }
check("six rooms", #Kit.Rooms == 6, #Kit.Rooms)
local seenIds, seenRegions = {}, {}
for _, room in Kit.Rooms do
	check(room.Id .. ": a unique id", not seenIds[room.Id])
	seenIds[room.Id] = true
	check(room.Id .. ": a region the card names", REGIONS[room.Region] == true, room.Region)
	seenRegions[room.Region] = (seenRegions[room.Region] or 0) + 1
	check(room.Id .. ": at most two rooms in its region", seenRegions[room.Region] <= 2, room.Region)
	check(room.Id .. ": the id is a save identifier", string.match(room.Id, "^[%w_]+$") ~= nil and #room.Id <= 64)
	check(room.Id .. ": byId finds it", Kit.byId(room.Id) == room)
	check(room.Id .. ": not another find's id", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == room.Id then return false end
		end
		for _, wall in Walls.Walls do
			if wall.Id == room.Id then return false end
		end
		for _, egg in Eggs.Eggs do
			if egg.Id == room.Id then return false end
		end
		for _, story in Birds.Stories do
			if story.Id == room.Id then return false end
		end
		return Overworld.Landmarks[room.Id] == nil and Overworld.Caches[room.Id] == nil and Overworld.Lore[room.Id] == nil
			and room.Id ~= "GraveRobberLedger"
	end)())
	check(room.Id .. ": a spot note", #room.Site.Why > 20 and #room.Name > 0)
end
check("Kit.byId refuses an unknown id", Kit.byId("NoSuchRoom") == nil)

-- Each puzzle: its props are rows with the Prop role, each with a prompt, a place to stand and a verb.
for _, room in Kit.Rooms do
	local puzzle = room.Puzzle
	check(room.Id .. ": a known puzzle kind", puzzle.Kind == "Order" or puzzle.Kind == "Match", puzzle.Kind)
	local propRows = 0
	for _, row in room.Parts do
		if row.Role == "Prop" then propRows += 1 end
	end
	check(room.Id .. ": one prompt per prop row", propRows == #room.Props, string.format("%d rows, %d props", propRows, #room.Props))
	local names = {}
	for _, prop in room.Props do
		names[prop.Name] = true
		local rows = rowsNamed(room, prop.Name)
		check(room.Id .. "/" .. prop.Name .. ": one row, the prop", #rows == 1 and rows[1].Role == "Prop")
		check(room.Id .. "/" .. prop.Name .. ": a verb and an object", #prop.Action > 0 and #prop.Action <= 10 and #prop.Object > 0
			and #prop.Object <= 24)
		check(room.Id .. "/" .. prop.Name .. ": a place to stand", type(prop.Stand) == "table" and #prop.Stand == 2)
		check(room.Id .. ": Kit.prop finds " .. prop.Name, Kit.prop(room, prop.Name) == prop)
	end
	if puzzle.Kind == "Order" then
		check(room.Id .. ": three steps in order", #puzzle.Order == 3 and #room.Props == 3)
		local used = {}
		for _, name in puzzle.Order do
			check(room.Id .. ": the order names a prop (" .. name .. ")", names[name] == true and not used[name])
			used[name] = true
		end
		local laid = {}
		for k, prop in room.Props do laid[k] = prop.Name end
		check(room.Id .. ": the props are not laid out in the answer's order", table.concat(laid, ",") ~= table.concat(puzzle.Order, ","))
	else
		check(room.Id .. ": three bowls to take and one stand", #puzzle.Take == 3 and names[puzzle.Into] == true)
		local matches = 0
		for _, name in puzzle.Take do
			check(room.Id .. ": a takeable prop (" .. name .. ")", names[name] == true and name ~= puzzle.Into)
			if name == puzzle.Match then matches += 1 end
		end
		check(room.Id .. ": exactly one bowl matches", matches == 1)
	end
end
check("Kit.prop refuses an unknown prop", Kit.prop(Kit.Rooms[1], "Nothing") == nil)

-- The clue is in the room: each Order room shows its steps as marks with 1, 2 and 3 dots, and the Match room's stand
-- carries the matching bowl's outline and chip.
local bells = Kit.byId("GoatBellHut")
local bowls = Kit.byId("BowlStore")
local tiles = Kit.byId("TileFloor")
check("the three rooms are the card's three", bells ~= nil and bowls ~= nil and tiles ~= nil)
check("the bell hut: ring three bells in the board's order", bells.Puzzle.Kind == "Order" and #rowsNamed(bells, "BoardDot") == 6
	and #rowsNamed(bells, "BoardMark") == 3 and bells.Sound ~= nil)
check("the bells are three sizes", (function()
	local sizes = {}
	for _, prop in bells.Props do
		local row = rowsNamed(bells, prop.Name)[1]
		sizes[row.Size[2]] = true
	end
	local n = 0
	for _ in sizes do n += 1 end
	return n == 3
end)())
check("the board's marks match the bells' sizes in the order", (function()
	local marks = rowsNamed(bells, "BoardMark")
	for k, name in bells.Puzzle.Order do
		local bell = rowsNamed(bells, name)[1]
		local mark = marks[k]
		if not mark or mark.Scale ~= bell.Size[2] then return false end
	end
	return true
end)())
check("the tile floor: press three tiles in the strip's order", tiles.Puzzle.Kind == "Order" and #rowsNamed(tiles, "StripDot") == 6
	and #rowsNamed(tiles, "StripMark") == 3)
check("the strip's marks name the tiles in the order", (function()
	local marks = rowsNamed(tiles, "StripMark")
	for k, name in tiles.Puzzle.Order do
		if not marks[k] or marks[k].Mark ~= name then return false end
	end
	return true
end)())
check("the bowl store: set the one bowl that matches the stand", bowls.Puzzle.Kind == "Match" and #rowsNamed(bowls, "Outline") == 1
	and #rowsNamed(bowls, "Notch") == 1)
check("the stand's outline is the matching bowl's width, and only it", (function()
	local outline = rowsNamed(bowls, "Outline")[1]
	local fits = 0
	for _, name in bowls.Puzzle.Take do
		local row = rowsNamed(bowls, name)[1]
		local chipped = false
		for _, chip in rowsNamed(bowls, "Chip") do
			if chip.On == name then chipped = true end
		end
		if math.abs(row.Size[2] - outline.Size[2]) < 1e-6 and chipped then fits += 1 end
		if name == bowls.Puzzle.Match and not (math.abs(row.Size[2] - outline.Size[2]) < 1e-6 and chipped) then return false end
	end
	return fits == 1
end)())
check("the bowl store holds unlabelled bowls on its shelves", #rowsNamed(bowls, "ShelfBowl") >= 10)

-- Kit.step: the pure puzzle rules.
do
	local s = Kit.fresh()
	local o = bells.Puzzle.Order
	local outcome
	s, outcome = Kit.step(bells, s, o[1])
	check("Order: the first right step counts", outcome == "Step" and s.Count == 1)
	s, outcome = Kit.step(bells, s, o[2])
	check("Order: the second right step counts", outcome == "Step" and s.Count == 2)
	s, outcome = Kit.step(bells, s, o[3])
	check("Order: the third right step solves", outcome == "Solved" and s.Count == 0)
	s, outcome = Kit.step(bells, Kit.fresh(), o[2])
	check("Order: a wrong first step resets", outcome == "Reset" and s.Count == 0)
	s = Kit.step(bells, Kit.fresh(), o[1])
	s, outcome = Kit.step(bells, s, o[3])
	check("Order: a wrong later step resets", outcome == "Reset" and s.Count == 0)
	s = Kit.step(bells, Kit.fresh(), o[1])
	s, outcome = Kit.step(bells, s, o[1])
	check("Order: the first step again starts over at one", outcome == "Reset" and s.Count == 1)
	s, outcome = Kit.step(bells, Kit.fresh(), "Nothing")
	check("Order: an unknown prop changes nothing", outcome == "NoProp" and s.Count == 0)
	local m = bowls.Puzzle
	local wrong = if m.Take[1] ~= m.Match then m.Take[1] else m.Take[2]
	s, outcome = Kit.step(bowls, Kit.fresh(), m.Into)
	check("Match: setting with empty hands does nothing", outcome == "Empty" and s.Held == nil)
	s, outcome = Kit.step(bowls, Kit.fresh(), wrong)
	check("Match: taking a bowl holds it", outcome == "Step" and s.Held == wrong)
	s, outcome = Kit.step(bowls, s, m.Match)
	check("Match: taking another swaps it", outcome == "Step" and s.Held == m.Match)
	s, outcome = Kit.step(bowls, Kit.step(bowls, Kit.fresh(), wrong), m.Into)
	check("Match: setting the wrong bowl resets", outcome == "Reset" and s.Held == nil)
	s, outcome = Kit.step(bowls, Kit.step(bowls, Kit.fresh(), m.Match), m.Into)
	check("Match: setting the matching bowl solves", outcome == "Solved" and s.Held == nil)
	local before = Kit.fresh()
	Kit.step(bells, before, o[1])
	check("Kit.step returns a new state and leaves the old one", before.Count == 0 and before.Held == nil)
end

-- The writing: short, plain and in-world; no line explains the seventh vow.
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secret", "beckon", "!", "—", "–", ";", "...", "blood", "corpse", "gore", "seventh" }
local EXPLAINS = { "vow", "because", "why", "reason", "fail", "broke", "betray", "so that", "since", "cause", "curse", "punish",
	"sin", "shame", "fault", "blame" }
local function plain(owner: string, line: string, limit: number)
	check(owner .. ": a short line: " .. line, #line > 0 and #line <= limit and not has(line, "\n"))
	local lower = " " .. string.lower(line) .. " "
	for _, word in BANNED do
		check(owner .. ": plain (" .. word .. ")", not has(lower, word))
	end
	for _, word in EXPLAINS do
		local found = if #word <= 4 then string.find(lower, "[^%a]" .. word .. "[^%a]") ~= nil else has(lower, word)
		check(owner .. ": explains nothing (" .. word .. ")", not found)
	end
end
for _, room in Kit.Rooms do
	plain(room.Id, room.Line, 100)
	plain(room.Id .. " name", room.Name, 24)
	for _, prop in room.Props do
		plain(room.Id .. "/" .. prop.Name .. " prompt", prop.Action .. " " .. prop.Object, 34)
		if prop.Carry then
			plain(room.Id .. "/" .. prop.Name .. " carry note", prop.Carry, 40)
		end
	end
	if room.Puzzle.Wrong then
		plain(room.Id .. " wrong-bowl note", room.Puzzle.Wrong, 40)
	end
end
-- The bowls' labels and carry notes tell them apart by place only: the answer still rests on the stand's ring and notch.
do
	local labels = {}
	for _, name in bowls.Puzzle.Take do
		local prop = Kit.prop(bowls, name)
		local text = string.lower(prop.Object .. " " .. (prop.Carry or ""))
		check(name .. ": its own label", labels[prop.Object] == nil and prop.Object ~= "Bowl", prop.Object)
		labels[prop.Object] = true
		for _, word in { "chip", "crack", "wide", "deep", "whole", "narrow", "shallow", "tall", "broad", "match", "mine" } do
			check(name .. ": the label does not give the answer away (" .. word .. ")", not has(text, word))
		end
		check(name .. ": a carry note that names its label", prop.Carry ~= nil and has(string.lower(prop.Carry), string.lower(prop.Object)))
	end
	check("the wrong bowl on the stand has a note", type(bowls.Puzzle.Wrong) == "string" and #bowls.Puzzle.Wrong > 0)
	-- Left to right for a player facing the table (local -X): local +Z is on their left.
	local byZ = {}
	for _, name in bowls.Puzzle.Take do table.insert(byZ, { Z = rowsNamed(bowls, name)[1].At[3], Label = Kit.prop(bowls, name).Object }) end
	table.sort(byZ, function(a, b) return a.Z > b.Z end)
	check("the labels run left, middle, right for a player facing the table", byZ[1].Label == "Left bowl" and byZ[2].Label == "Middle bowl"
		and byZ[3].Label == "Right bowl")
	for _, name in bowls.Puzzle.Take do
		local stand = Kit.prop(bowls, name).Stand
		check(name .. ": taken while facing the table (from the room side, -X of it)", stand[1] > rowsNamed(bowls, name)[1].At[1])
	end
end
for _, room in Kit.Rooms do
	if room.Id ~= "BowlStore" then
		check(room.Id .. ": no step notes (a wrong step stays quiet)", room.Puzzle.Wrong == nil and (function()
			for _, prop in room.Props do
				if prop.Carry then return false end
			end
			return true
		end)())
	end
end

-------------------------------------------------------------------------------------------------
-- 1. The kit: the shell is walk-in, the props are in reach, the budget holds
-------------------------------------------------------------------------------------------------
local MATERIALS = { Slate = true, Sandstone = true, Basalt = true, Wood = true, WoodPlanks = true, Fabric = true, SmoothPlastic = true,
	Cobblestone = true, Rock = true, Limestone = true, Granite = true, Metal = true, Grass = true, Plaster = true, Brick = true }
check("the part cap is 150 a room", Kit.MaxParts == 150)
check("at most one sound a room", Kit.MaxSounds == 1)
check("the door is wide and tall enough to walk through", Kit.Door.Width >= 5 and Kit.Door.Height >= 7.5 and Kit.WallHeight >= Kit.Door.Height + 0.5)
check("a character steps in without jumping", Kit.MaxStep <= 1.0)

-- A row's box in the room's frame (turned rows by their rotated extents).
local function rowBox(row): (Vector3, Vector3)
	local half = Vector3.new(row.Size[1] / 2, row.Size[2] / 2, row.Size[3] / 2)
	local cf = CFrame.new(row.At[1], row.At[2], row.At[3])
	if row.Turn then
		cf = cf * CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
	end
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local p = cf * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
				lo, hi = lo:Min(p), hi:Max(p)
			end
		end
	end
	return lo, hi
end
local function overlaps(lo, hi, x0, x1, y0, y1, z0, z1): boolean
	return lo.X < x1 and hi.X > x0 and lo.Y < y1 and hi.Y > y0 and lo.Z < z1 and hi.Z > z0
end
local function solidIn(room, x0, x1, y0, y1, z0, z1): string?
	for _, row in room.Parts do
		if row.Solid and row.Role ~= "Footing" then
			local lo, hi = rowBox(row)
			if overlaps(lo, hi, x0, x1, y0, y1, z0, z1) then return row.Name end
		end
	end
	return nil
end

local totalParts, totalSounds = 0, 0
local audio = read("src/shared/PresentationAssets.luau")
for _, room in Kit.Rooms do
	local id, at = room.Id, room.Site
	local W, D = at.Foot[1], at.Foot[2]
	local T = Kit.Wall
	totalParts += #room.Parts
	check(id .. ": within " .. Kit.MaxParts .. " parts", #room.Parts <= Kit.MaxParts, #room.Parts)
	if room.Sound then
		totalSounds += 1
		check(id .. ": its sound sits on a prop", Kit.prop(room, room.Sound.On) ~= nil)
		check(id .. ": its sound is a project audio slot", string.find(audio, "%f[%w]" .. room.Sound.Key .. " = \"rbxassetid://") ~= nil)
	end
	local footing = room.Parts[1]
	check(id .. ": the first row is the footing", footing.Name == "Footing" and footing.Role == "Footing" and footing.Solid == true)
	check(id .. ": the footing is the site's footprint", math.abs(footing.Size[1] - W) < 1e-6 and math.abs(footing.Size[3] - D) < 1e-6)
	check(id .. ": the footing's top is the floor", math.abs(footing.At[2] + footing.Size[2] / 2) < 1e-6 and footing.Size[2] >= 2)
	for _, row in room.Parts do
		check(id .. "/" .. row.Name .. ": colour and material are known", Kit.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true,
			tostring(row.Color) .. " " .. tostring(row.Material))
		check(id .. "/" .. row.Name .. ": not Neon or glass", row.Material ~= "Neon" and row.Material ~= "Glass" and row.Material ~= "ForceField")
		check(id .. "/" .. row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		check(id .. "/" .. row.Name .. ": a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
		check(id .. "/" .. row.Name .. ": a known role", row.Role == "Footing" or row.Role == "Shell" or row.Role == "Roof" or row.Role == "Dress"
			or row.Role == "Prop")
		local lo, hi = rowBox(row)
		local eave = if row.Role == "Roof" then 1.6 else 0.05
		check(id .. "/" .. row.Name .. ": over the footing", lo.X >= -W / 2 - eave and hi.X <= W / 2 + eave and lo.Z >= -D / 2 - eave
			and hi.Z <= D / 2 + eave and (row.Role == "Footing" or lo.Y >= -0.35), string.format("%.2f %.2f %.2f / %.2f %.2f %.2f", lo.X, lo.Y, lo.Z, hi.X, hi.Y, hi.Z))
	end
	-- The shell: walls on all four sides, the door gap in the front (local -Z), and a roof over the room.
	local H = Kit.WallHeight
	check(id .. ": a back wall across the room", (function()
		for _, row in room.Parts do
			local lo, hi = rowBox(row)
			if row.Solid and row.Role == "Shell" and lo.Z >= D / 2 - T - 0.05 and hi.X - lo.X >= W - 0.05 and hi.Y >= H - 0.05 then return true end
		end
		return false
	end)())
	for _, side in { -1, 1 } do
		check(id .. ": a side wall (" .. side .. ")", (function()
			local cover = 0
			for _, row in room.Parts do
				local lo, hi = rowBox(row)
				if row.Solid and row.Role == "Shell" and (if side < 0 then hi.X <= -W / 2 + T + 0.05 else lo.X >= W / 2 - T - 0.05) and lo.Y <= 0.05 then
					cover = math.max(cover, hi.Z - lo.Z)
				end
			end
			return cover >= D - 2 * T - 0.05
		end)())
	end
	check(id .. ": the door gap is open, " .. Kit.Door.Width .. " wide and " .. Kit.Door.Height .. " tall", solidIn(room, -Kit.Door.Width / 2 + 0.05,
		Kit.Door.Width / 2 - 0.05, 0.05, Kit.Door.Height - 0.05, -D / 2 - 0.5, -D / 2 + T + 0.5) == nil)
	check(id .. ": the front wall closes beside the door", solidIn(room, -W / 2 + T, -Kit.Door.Width / 2 - 0.1, 1, 6, -D / 2, -D / 2 + T) ~= nil
		and solidIn(room, Kit.Door.Width / 2 + 0.1, W / 2 - T, 1, 6, -D / 2, -D / 2 + T) ~= nil)
	check(id .. ": a lintel over the door", solidIn(room, -1, 1, Kit.Door.Height + 0.05, H - 0.05, -D / 2, -D / 2 + T) ~= nil)
	check(id .. ": a roof over the room", (function()
		for _, row in room.Parts do
			local lo, hi = rowBox(row)
			if row.Role == "Roof" and row.Solid and lo.Y >= H - 0.6 and hi.X - lo.X >= W / 2 then return true end
		end
		return false
	end)())
	-- Walk in: a corridor from outside the door to the room's middle is clear of every solid row (a tile's low lip aside).
	local corridor = solidIn(room, -2, 2, 0.3, 6, -D / 2 - 2, 0)
	check(id .. ": the way in from the door to the middle is clear", corridor == nil, corridor)
	check(id .. ": nothing solid stands proud of the floor in the way in", (function()
		for _, row in room.Parts do
			if row.Solid and row.Role ~= "Footing" then
				local lo, hi = rowBox(row)
				if overlaps(lo, hi, -2, 2, -0.5, 6, -D / 2 - 2, 0) and hi.Y > 0.35 then return false end
			end
		end
		return true
	end)())
	for _, prop in room.Props do
		local sx, sz = prop.Stand[1], prop.Stand[2]
		local inside = math.abs(sx) <= W / 2 - T - 1 and sz >= -D / 2 + T + 0.6 and sz <= D / 2 - T - 0.6
		check(id .. "/" .. prop.Name .. ": its stand spot is inside the room", inside, string.format("%.1f %.1f", sx, sz))
		local block = solidIn(room, sx - 1, sx + 1, 0.3, 5.5, sz - 0.6, sz + 0.6)
		check(id .. "/" .. prop.Name .. ": a character fits on its stand spot", block == nil, block)
		local row = rowsNamed(room, prop.Name)[1]
		local reach = (Vector3.new(sx, 3, sz) - Vector3.new(row.At[1], row.At[2], row.At[3])).Magnitude
		check(id .. "/" .. prop.Name .. ": in reach from its stand spot", reach <= Kit.TouchDistance - 1, reach)
	end
end
check("one sound in the whole kit (the bells)", totalSounds == 1 and bells.Sound ~= nil, totalSounds)
local chime = Kit.Chime
check("the chime is quiet and near", chime.Peak <= 0.3 and chime.Reach <= 60)
check("the chime eases in over half a second or more, in small steps", chime.Ramp >= 0.5 and chime.Step <= 0.05)
for _, prop in bells.Props do
	check("each bell has its own pitch (" .. prop.Name .. ")", type(prop.Pitch) == "number" and prop.Pitch > 0.5 and prop.Pitch < 2)
end
check("the larger bell rings lower", (function()
	local list = {}
	for _, prop in bells.Props do
		table.insert(list, { Size = rowsNamed(bells, prop.Name)[1].Size[2], Pitch = prop.Pitch })
	end
	table.sort(list, function(a, b) return a.Size < b.Size end)
	return list[1].Pitch > list[2].Pitch and list[2].Pitch > list[3].Pitch
end)())

-------------------------------------------------------------------------------------------------
-- Placement: every room against every keep-out list, floor flush at the door
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local points: { any } = {}
local function keep(x: number, z: number, r: number, why: string) table.insert(points, { X = x, Z = z, R = r, Why = why }) end
for id, a in Overworld.Altars do keep(a.Placement.X, a.Placement.Z, 150, id) end
for id, n in Overworld.Nodes do keep(n.Position.X, n.Position.Z, 90, id) end
for _, p in Overworld.POIs do keep(p.Position.X, p.Position.Z, 100, p.Id) end
for id, l in Overworld.Landmarks do keep(l.Position.X, l.Position.Z, 250, id) end
for id, m in Overworld.Minibosses do
	keep(m.Placement.X, m.Placement.Z, 160, id)
	for _, c in m.Crew or {} do keep(c.Placement.X, c.Placement.Z, 160, c.Spawn) end
end
for _, s in Overworld.EncounterSpots do keep(s.Placement.X, s.Placement.Z, 140, s.Spawn) end
for id, c in Overworld.Caches do keep(c.Position.X, c.Position.Z, 90, id) end
for id, c in Overworld.Lore do keep(c.Position.X, c.Position.Z, 90, id) end
for id, c in Overworld.Rings do keep(c.X, c.Z, 100, id) end
keep(Overworld.Training.Placement.X, Overworld.Training.Placement.Z, 250, "Training")
keep(Overworld.Vesperhold.X, Overworld.Vesperhold.Z, 650, "Vesperhold")
local lake = Overworld.TerrainDef.FrozenLake
keep(lake.X, lake.Z, lake.R + 80, "FrozenLake")
keep(Camp.Frame.X, Camp.Frame.Z, 160, "the grave-robber camp")
local wallCount, eggCount, crowCount, guardCount = 0, 0, 0, 0
for _, wall in Walls.Walls do keep(wall.X, wall.Z, 120, wall.Id); wallCount += 1 end -- the M3-01 hidden walls
for _, site in Eggs.sites() do keep(site.Site.X, site.Site.Z, 100, site.Id); eggCount += 1 end -- the M3-02 eggs and notices
for _, crow in Birds.Crows do keep(crow.Site.X, crow.Site.Z, 100, crow.Id); crowCount += 1 end -- the M3-03 crow posts
for _, q in Biome.plan("MountainAscent").Placements do -- the Ashen Stair guard posts (card M1-05 sets a fight at one)
	if string.sub(tostring(q.Id), 1, 16) == "Climb_GuardPost_" then keep(q.X, q.Z, 160, q.Id); guardCount += 1 end
end
check("the M3-01 walls, M3-02 sites and M3-03 posts are kept out", wallCount == 4 and eggCount == 10 and crowCount == 8,
	string.format("%d %d %d", wallCount, eggCount, crowCount))
check("the three Ashen Stair guard posts are kept out (160 studs)", guardCount == 3, guardCount)
do -- the R&D slice's tongueless bell (QuestRules holds it as an engine Vector3)
	local x, _, z = string.match(read("src/shared/QuestRules.luau"), "Quest%.Bell = Vector3%.new%(([%-%d%.]+), ([%-%d%.]+), ([%-%d%.]+)%)")
	check("the quest bell's spot is read", x ~= nil and z ~= nil)
	keep(tonumber(x) :: number, tonumber(z) :: number, 120, "QuestBell")
end
local B = Overworld.Blockout
local segs: { any } = {}
for _, b in B.Bridges do table.insert(segs, { A = b.A, B = b.B, R = b.Width / 2 + 50, Why = b.Id }) end
for _, b in B.Ramps do table.insert(segs, { A = b.A, B = b.B, R = b.Width / 2 + 50, Why = b.Id }) end
for _, b in B.Lifts do table.insert(segs, { A = b.A, B = b.B, R = 60, Why = b.Id }) end
for _, s in B.Shelters do keep(s.X, s.Z, math.max(s.W, s.D) / 2 + 40, s.Id) end
for _, s in B.Portals do keep(s.X, s.Z, 80, s.Id) end
keep(B.ReturnGate.X, B.ReturnGate.Z, 80, "ReturnGate arch")
local boxes: { any } = {}
local function box(center: any, size: any, pad: number, why: string)
	table.insert(boxes, { X0 = center.X - size.X / 2 - pad, X1 = center.X + size.X / 2 + pad, Z0 = center.Z - size.Z / 2 - pad, Z1 = center.Z + size.Z / 2 + pad, Why = why })
end
for id, lm in Layout.Landmarks do
	local b = lm.TerrainBox
	if b then table.insert(boxes, { X0 = b.X0 - 60, X1 = b.X1 + 60, Z0 = b.Z0 - 60, Z1 = b.Z1 + 60, Why = id }) end
end
for id, ra in Overworld.ReservedArenas do box(ra.Arena.Center, ra.Arena.Size, 80, id) end
box(Overworld.Barrier.Arena.Center, Overworld.Barrier.Arena.Size, 500, "the summit barrier")
local shen = Overworld.shenLake()
box(shen.Arena.Center, shen.Arena.Size, 300, "Shen's lake arena")
check("every keep-out list is read", #points > 170 and #boxes >= 8 and #segs >= 10, string.format("%d %d %d", #points, #boxes, #segs))
local town: { any } = {}
for _, r in D.Roads do
	local street = Overworld.TerrainDef.Pad.Town
	if r.A == street.A and r.B == street.B then -- Qasr Melh's street, the whole of it
		for k = 2, #r.Points do table.insert(town, { r.Points[k - 1], r.Points[k] }) end
	end
end
check("Qasr Melh's street is found", #town > 0)
local function nearestRoad(x: number, z: number): (number, number, number, string)
	local best, bx, bz, key = math.huge, 0, 0, ""
	for _, r in D.Roads do
		for k = 2, #r.Points do
			local a, b = r.Points[k - 1], r.Points[k]
			local d, qx, qz = segDist(x, z, a[1], a[2], b[1], b[2])
			if d < best then best, bx, bz, key = d, qx, qz, r.A .. ">" .. r.B end
		end
	end
	return best, bx, bz, key
end
local dressing: { any } = {}
local function addPlacements(list: { any }, pieces: any)
	for _, q in list do
		local spec = pieces[q.Piece]
		local r = 12
		if spec and spec.Radius then
			r = spec.Radius * (q.Scale or 1)
		elseif spec and spec.Size then
			r = 0.5 * math.sqrt(spec.Size[1] ^ 2 + spec.Size[3] ^ 2) * (q.Scale or 1)
		end
		table.insert(dressing, { X = q.X, Z = q.Z, R = r, Id = q.Id })
	end
end
addPlacements(Slice.build().Placements, Slice.Pieces)
for _, id in Biome.Order do
	addPlacements(Biome.plan(id).Placements, Biome.Pieces)
end
check("every dressing plan is read", #dressing > 4000, #dressing)

for _, room in Kit.Rooms do
	local id, at = room.Id, room.Site
	local sx, sz = at.Foot[1], at.Foot[2]
	local reach = 0.5 * math.sqrt(sx * sx + sz * sz)
	local b = Overworld.Regions[room.Region].Bounds
	check(id .. ": inside its region's box, clear of the border bands", math.abs(at.X - b.Center.X) <= b.Size.X / 2 - 220
		and math.abs(at.Z - b.Center.Z) <= b.Size.Z / 2 - 220)
	check(id .. ": its region owns the spot", Overworld.regionAt(at.X, at.Y + 2, at.Z) == room.Region)
	check(id .. ": Y is heightAt", math.abs(Overworld.heightAt(at.X, at.Z) - at.Y) < 0.05, Overworld.heightAt(at.X, at.Z))
	check(id .. ": walkable, far from the world's edge", Overworld.edgeInset(at.X, at.Z) >= 80)
	local lo, hi, wet = math.huge, -math.huge, false
	for i = -3, 3 do
		for j = -3, 3 do
			local x, z = Kit.toWorld(at, i * sx / 6, j * sz / 6)
			local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet = wet or roadW > 0 or channelW > 0 or chasmW > 0
		end
	end
	check(id .. ": no road, channel or chasm under the room", not wet)
	check(id .. ": no road within 4 studs of its walls", (function()
		for i = -4, 4 do
			for _, j in { -1, 1 } do
				for _, pair in { { i * (sx / 2 + 4) / 4, j * (sz / 2 + 4) }, { j * (sx / 2 + 4), i * (sz / 2 + 4) / 4 } } do
					local x, z = Kit.toWorld(at, pair[1], pair[2])
					local _, roadW = Overworld.sampleAt(x, z)
					if roadW > 0 then return false end
				end
			end
		end
		return true
	end)())
	check(id .. ": the ground under it is level (1.2 studs at most)", hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check(id .. ": the floor stands just above the highest written ground", at.Floor - top >= Kit.FloorPad - 0.05 and at.Floor - top <= Kit.FloorPad + 0.3,
		at.Floor - top)
	check(id .. ": the footing sinks at least a stud into the lowest ground", at.Floor - room.Parts[1].Size[2] <= lo + Kit.FloorLift - 1)
	-- The floor is flush with the ground at the door: the step in from the threshold is a stride, never a jump.
	local worstStep, worstRise = -math.huge, -math.huge
	for _, lx in { -Kit.Door.Width / 2 + 0.5, 0, Kit.Door.Width / 2 - 0.5 } do
		for _, lz in { -sz / 2 - 1, -sz / 2 - 3 } do
			local x, z = Kit.toWorld(at, lx, lz)
			local ground = Overworld.heightAt(x, z) + Kit.FloorLift
			worstStep = math.max(worstStep, at.Floor - ground)
			worstRise = math.max(worstRise, ground - at.Floor)
		end
	end
	check(id .. ": a stride up through the door (at most " .. Kit.MaxStep .. " stud)", worstStep <= Kit.MaxStep, worstStep)
	check(id .. ": the ground at the door does not bank over the floor", worstRise <= 0.5, worstRise)
	local _, material = Overworld.surfaceAt(at.X, at.Z)
	check(id .. ": built ground, not water", material ~= "Water" and at.Y > Overworld.Frame.WaterY + 20, material)
	local d, rx, rz, key = nearestRoad(at.X, at.Z)
	check(id .. ": the named road is the nearest", key == at.Road, key)
	check(id .. ": off the road, within sight of it (40 to 80 studs)", d >= 40 and d <= 80, d)
	local fx, fz = Kit.toWorld(at, 0, -1)
	local ax, az = fx - at.X, fz - at.Z
	local tx, tz = (rx - at.X) / d, (rz - at.Z) / d
	check(id .. ": its door faces the road", ax * tx + az * tz >= math.cos(math.rad(10)), ax * tx + az * tz)
	local doorX, doorZ = Kit.toWorld(at, 0, -sz / 2 - 2)
	local dd = dist(rx, rz, doorX, doorZ)
	local steps, worst, prev = math.max(8, math.floor(dd / 4)), 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local t = i / steps
		local h = Overworld.heightAt(rx + (doorX - rx) * t, rz + (doorZ - rz) * t)
		worst = math.max(worst, math.abs(h - prev) / (dd / steps))
		prev = h
	end
	check(id .. ": a gentle walk from the road to the door (grade under 0.45)", worst <= 0.45, worst)
	for _, p in points do
		check(id .. ": clear of " .. p.Why, dist(at.X, at.Z, p.X, p.Z) >= p.R, dist(at.X, at.Z, p.X, p.Z))
	end
	for _, bx in boxes do
		check(id .. ": outside " .. bx.Why, not (at.X > bx.X0 and at.X < bx.X1 and at.Z > bx.Z0 and at.Z < bx.Z1))
	end
	for _, s in segs do
		check(id .. ": clear of " .. s.Why, (segDist(at.X, at.Z, s.A.X, s.A.Z, s.B.X, s.B.Z)) >= s.R)
	end
	for _, rv in Overworld.TerrainDef.Rivers do
		local near = math.huge
		for k = 2, #rv.Points do
			local a, c = rv.Points[k - 1], rv.Points[k]
			near = math.min(near, (segDist(at.X, at.Z, a[1], a[2], c[1], c[2])))
		end
		check(id .. ": clear of the " .. rv.Id .. " and its banks", near >= rv.Width / 2 + rv.Bank + 40, near)
	end
	for _, p in D.Pads do
		local padReach = p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + reach + 10
		check(id .. ": clear of pad " .. tostring(p.Id), dist(at.X, at.Z, p.X, p.Z) >= padReach)
	end
	for _, s in town do
		check(id .. ": clear of Qasr Melh", (segDist(at.X, at.Z, s[1][1], s[1][2], s[2][1], s[2][2])) >= 220)
	end
	local worstGap, by = math.huge, ""
	for _, q in dressing do
		local gap = dist(at.X, at.Z, q.X, q.Z) - q.R - reach
		if gap < worstGap then worstGap, by = gap, tostring(q.Id) end
	end
	check(id .. ": no dressing placement stands on it (4 studs clear)", worstGap >= 4, string.format("%.1f by %s", worstGap, by))
end
for i = 1, #Kit.Rooms do
	for j = i + 1, #Kit.Rooms do
		local a, c = Kit.Rooms[i].Site, Kit.Rooms[j].Site
		check(Kit.Rooms[i].Id .. " and " .. Kit.Rooms[j].Id .. " are far apart", dist(a.X, a.Z, c.X, c.Z) >= 600)
	end
end

-------------------------------------------------------------------------------------------------
-- 3. The real ReadFind (no `after`): saved once, set-only, pays nothing
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B2 = 4401, 4402
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "oddcorners", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
assert(store:Load(A))
assert(store:Load(B2))
local sessions: { [number]: any } = {}
local published: { [number]: string } = {}
local publishes = 0
local function publishDiscoveries(s: any)
	publishes += 1
	local ids = {}
	for id in s.Discoveries do table.insert(ids, id) end
	table.sort(ids)
	published[s.UserId] = table.concat(ids, ",")
end
local function join(userId: number)
	local record = store:Souls(userId)
	local s = { UserId = userId, Leaving = false, Unbanked = 0, Minibosses = table.clone(record.world.minibosses or {}),
		Discoveries = table.clone(record.world.discoveries or {}) }
	sessions[userId] = s
	publishDiscoveries(s)
	return s
end
local ReadFind
do
	local first = assert(string.find(world, "function WorldService.ReadFind(", 1, true))
	local after = assert(string.find(world, "\nend\n", first, true))
	local env = {
		WorldService = {}, sessions = sessions, publishDiscoveries = publishDiscoveries,
		enqueue = function(_s, _label, run)
			local ok = run({ RecordDiscovery = function(_, ...)
				local a, b, c = store:RecordDiscovery(...)
				if c then recorded += 1 end
				return a, b, c
			end })
			assert(ok)
		end,
	}
	ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local body = string.sub(world, first, after)
	check("ReadFind pays nothing", not has(body, "Unbanked") and not has(body, "Essence") and has(body, "RecordDiscovery"))
end

-------------------------------------------------------------------------------------------------
-- The real OddCornerService: streamed build, the prompts, the puzzle state, the flags, the chime
-------------------------------------------------------------------------------------------------
local task = require("@lune/task")
local I = roblox.Instance
local plays: { any } = {}
roblox.implementMethod("Sound", "Play", function(self) table.insert(plays, self); rawset(self, "IsPlaying", true) end)
roblox.implementMethod("Sound", "Stop", function(self) rawset(self, "IsPlaying", false) end)
local clock = 100
local map = I.new("Folder")
map.Name = Overworld.Root
local players: { any } = {}
local interactables: { any } = {}
local function newPlayer(userId: number)
	local character = I.new("Model")
	local root = I.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Parent = character
	local gui = I.new("PlayerGui")
	local player = { UserId = userId, Character = character, Parent = "Players", Gui = gui, Root = root,
		FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end }
	table.insert(players, player)
	return player
end
local pa, pb = newPlayer(A), newPlayer(B2)
local removing: { any } = {}
local playerLists = 0 -- each sweep asks for the players once
local Players = { GetPlayers = function() playerLists += 1; return players end,
	PlayerRemoving = { Connect = function(_, fn) table.insert(removing, fn); return { Disconnect = function() table.clear(removing) end } end } }

-- A ray against every queryable part raised under the map (oriented boxes), skipping the filtered instances.
local rays = 0
local function castRay(_self, origin, direction, params)
	rays += 1
	local skip = params and params.FilterDescendantsInstances or {}
	local best, bestPart = math.huge, nil
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.CanQuery ~= false then
			local excluded = false
			for _, s in skip do
				if d == s or d:IsDescendantOf(s) then excluded = true end
			end
			if not excluded then
				local o = d.CFrame:PointToObjectSpace(origin)
				local v = d.CFrame:VectorToObjectSpace(direction)
				local h = d.Size / 2
				local t0, t1 = 0, 1
				local ok = true
				for _, axis in { "X", "Y", "Z" } do
					local oa, va, ha = o[axis], v[axis], h[axis]
					if math.abs(va) < 1e-9 then
						if oa < -ha or oa > ha then ok = false end
					else
						local ta, tb = (-ha - oa) / va, (ha - oa) / va
						if ta > tb then ta, tb = tb, ta end
						t0, t1 = math.max(t0, ta), math.min(t1, tb)
						if t0 > t1 then ok = false end
					end
				end
				if ok and t0 < best then best, bestPart = t0, d end
			end
		end
	end
	if not bestPart then return nil end
	return { Instance = bestPart, Position = origin + direction * best, Distance = direction.Magnitude * best }
end
local WorldStub = {
	GetSession = function(userId) return sessions[userId] end,
	ReadFind = function(...) return ReadFind(...) end,
	RegisterInteractable = function(handler)
		table.insert(interactables, handler)
		return function() local at = table.find(interactables, handler); if at then table.remove(interactables, at) end end
	end,
}
local workspaceStub = { WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end, Raycast = castRay }
local services = { Players = Players, Workspace = workspaceStub, ReplicatedStorage = { WaitForChild = function() return { Shared = {} } end } }
local warnings = 0
local env: any = setmetatable({
	game = { GetService = function(_, name) return services[name] end },
	workspace = workspaceStub,
	script = { Parent = { WaitForChild = function(_, name) return name end } },
	require = function(target)
		if target == "WorldService" then return WorldStub end
		return nil
	end,
	Instance = I, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
	RaycastParams = roblox.RaycastParams, Enum = roblox.Enum, task = task, os = { clock = function() return clock end }, pcall = pcall,
	tostring = tostring, warn = function(...) warnings += 1; print("warn", ...) end,
}, { __index = _G })
local serviceSource = read("src/server/Services/OddCornerService.luau")
local source = serviceSource:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.OddCorners%)", "__Kit")
	:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
env.__Overworld, env.__Kit = Overworld, Kit
env.__InputMap = { applyPrompt = function() end }
env.__Assets = { Audio = { Bell = "rbxassetid://7" } }
local Service = luau.load(source, { environment = env })()

local function frameOf(at)
	return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
end
-- Stands a player at a point in a room's frame (the root 3 studs over the floor).
local function stand(player, at, lx: number, lz: number)
	player.Root.CFrame = frameOf(at) * CFrame.new(lx, 3, lz)
end
local function away(player, x: number, z: number)
	player.Root.CFrame = CFrame.new(x, 900, z)
end
local function promptOn(roomId: string, propName: string)
	local m = Service.Model(roomId)
	local part = m and m:FindFirstChild(propName)
	return part and part:FindFirstChildOfClass("ProximityPrompt")
end
-- A press through the prompt's own Triggered event, as a player's trigger arrives on the server; the clock moves on a
-- little first, past the repeat guard.
local function press(player, room, propName: string)
	clock += 1
	local prop = Kit.prop(room, propName)
	stand(player, room.Site, prop.Stand[1], prop.Stand[2])
	local p = promptOn(room.Id, propName)
	assert(p, "no prompt on " .. propName)
	p.Triggered:Fire(player)
end
local function noteOf(player)
	local note = player.Gui:FindFirstChild("OddCornerNote")
	local card = note and note:FindFirstChild("Card")
	return note, card and card:FindFirstChild("Line"), card and card:FindFirstChild("Title")
end


-- From any spot just outside a raised room's walls (1 to 3 studs out, standing on the floor's level or 1.5 higher), no
-- ray from the eyes reaches a prop within the server's reach unless it comes in through the open door: no prop can be
-- used through a wall or a window.
local function sealed(room): (boolean, string?)
	local m = Service.Model(room.Id)
	if not m then return false, "not raised" end
	local frame = frameOf(room.Site)
	local W, D = room.Site.Foot[1], room.Site.Foot[2]
	local spots = {}
	for _, out in { 1, 2, 3 } do
		for a = -(W / 2 + 3), W / 2 + 3, 0.5 do
			table.insert(spots, { a, D / 2 + out })
			table.insert(spots, { a, -D / 2 - out })
		end
		for a = -(D / 2 + 3), D / 2 + 3, 0.5 do
			table.insert(spots, { W / 2 + out, a })
			table.insert(spots, { -W / 2 - out, a })
		end
	end
	local tried = 0
	for _, spot in spots do
		for _, rootY in { 3, 4.5 } do
			local eyeLocal = Vector3.new(spot[1], rootY + 1.5, spot[2])
			for _, prop in room.Props do
				local row = rowsNamed(room, prop.Name)[1]
				local target = Vector3.new(row.At[1], row.At[2], row.At[3])
				if (Vector3.new(spot[1], rootY, spot[2]) - target).Magnitude <= Kit.TouchDistance + 2 then
					tried += 1
					local part = m:FindFirstChild(prop.Name)
					local eye = (frame * CFrame.new(eyeLocal.X, eyeLocal.Y, eyeLocal.Z)).Position
					local hit = castRay(nil, eye, part.Position - eye, { FilterDescendantsInstances = {} })
					if hit == nil or hit.Instance == part then
						local through = false
						if eyeLocal.Z < -D / 2 then -- in front: allowed only through the door gap
							local t = (-D / 2 - eyeLocal.Z) / (target.Z - eyeLocal.Z)
							local x, y = eyeLocal.X + t * (target.X - eyeLocal.X), eyeLocal.Y + t * (target.Y - eyeLocal.Y)
							through = math.abs(x) < Kit.Door.Width / 2 and y < Kit.Door.Height
						end
						if not through then
							return false, string.format("%s from %.1f, %.1f (root %.1f)", prop.Name, spot[1], spot[2], rootY)
						end
					end
				end
			end
		end
	end
	return tried > 0, string.format("%d rays", tried)
end

local far = Kit.Rooms[1].Site
away(pa, far.X + 5000, far.Z)
away(pb, far.X + 5000, far.Z)
Service.Start()
task.wait(0.1)
check("nothing is raised with no player near", Service.Model("GoatBellHut") == nil and Service.Model("BowlStore") == nil)

-- Waits for its region's terrain.
stand(pa, bells.Site, 0, -bells.Site.Foot[2] / 2 - 6)
task.wait(0.6)
check("a room waits for its region's ground", Service.Model("GoatBellHut") == nil)
map:SetAttribute("RegionReadySeconds_" .. bells.Region, 1)
task.wait(0.6)
local model = Service.Model("GoatBellHut")
check("the bell hut is raised for a player near it once its ground is written", model ~= nil and model.Parent == map)
local parts, sounds, prompts, lights, emitters = 0, 0, 0, 0, 0
for _, d in model:GetDescendants() do
	if d.ClassName == "Part" then parts += 1
	elseif d.ClassName == "Sound" then sounds += 1
	elseif d.ClassName == "ProximityPrompt" then prompts += 1
	elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" or d.ClassName == "SurfaceLight" then lights += 1
	elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" or d.ClassName == "Fire" then emitters += 1 end
end
check("the raised hut holds every row (150 at most), one sound and a prompt per bell, nothing that glows or emits",
	parts == #bells.Parts and parts <= Kit.MaxParts and sounds == 1 and prompts == 3 and lights == 0 and emitters == 0,
	string.format("%d %d %d %d %d", parts, sounds, prompts, lights, emitters))
check("the room streams atomically, tagged with its id", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic
	and model:HasTag(Kit.Tag) and model:GetAttribute(Kit.SiteAttribute) == "GoatBellHut")
check("the other rooms stay down", Service.Model("BowlStore") == nil and Service.Model("TileFloor") == nil)
check("each prompt reads its prop, in reach, needing line of sight", (function()
	for _, prop in bells.Props do
		local p = promptOn("GoatBellHut", prop.Name)
		if not p or p.ActionText ~= prop.Action or p.ObjectText ~= prop.Object or p.MaxActivationDistance ~= Kit.TouchDistance
			or p.HoldDuration ~= 0 or p.RequiresLineOfSight ~= true then return false end
	end
	return true
end)())
check("the footing's top is at the floor in the world", (function()
	local foot = model:FindFirstChild("Footing")
	return foot ~= nil and math.abs(foot.Position.Y + foot.Size.Y / 2 - bells.Site.Floor) < 1e-4
end)())
local chimeSound = model:FindFirstChild(bells.Sound.On):FindFirstChildOfClass("Sound")
check("the chime is silent until a bell is rung", chimeSound ~= nil and chimeSound.Volume == 0 and chimeSound.Looped == false
	and chimeSound.RollOffMaxDistance <= Kit.Chime.Reach and #plays == 0)
check("no bell can be rung from outside the hut except through its door", sealed(bells))

join(A)
join(B2)
local essenceA = store:Souls(A).essence
local order = bells.Puzzle.Order

-- Refusals first: nothing changes, nothing rings.
do
	local prop = Kit.prop(bells, order[1])
	local row = rowsNamed(bells, order[1])[1]
	stand(pa, bells.Site, prop.Stand[1], prop.Stand[2] - 12)
	clock += 1
	check("from too far a press does nothing", Service.Press(pa, "GoatBellHut", order[1]) == "TooFar" and #plays == 0
		and Service.Progress(pa, "GoatBellHut").Count == 0)
	-- Just behind the back wall, within reach of the bell but with the wall between.
	stand(pa, bells.Site, row.At[1], bells.Site.Foot[2] / 2 + 1.5)
	local reachOk = (pa.Root.Position - model:FindFirstChild(order[1]).Position).Magnitude <= Kit.TouchDistance + 2
	clock += 1
	check("through the back wall a press is blocked", reachOk and Service.Press(pa, "GoatBellHut", order[1]) == "Blocked" and #plays == 0
		and Service.Progress(pa, "GoatBellHut").Count == 0)
	-- Just outside the window, at its nearest spot to a bell: refused (out of reach or blocked), nothing rings.
	do
		local W = bells.Site.Foot[1]
		local best, bestName, bestZ = math.huge, nil, 0
		for _, prop in bells.Props do
			local r = rowsNamed(bells, prop.Name)[1]
			for z = -bells.Site.Foot[2] / 2, bells.Site.Foot[2] / 2, 0.5 do
				local d = (Vector3.new(W / 2 + 1, 3, z) - Vector3.new(r.At[1], r.At[2], r.At[3])).Magnitude
				if d < best then best, bestName, bestZ = d, prop.Name, z end
			end
		end
		local windowZ = (function()
			for _, row in bells.Parts do
				if row.Name == "SideWallJamb" and row.At[1] > 0 and row.At[3] < 0 then return row.At[3] + row.Size[3] / 2 + 1.5 end
			end
			return nil
		end)()
		check("the bell hut's window is found", windowZ ~= nil)
		for _, z in { windowZ or 0, bestZ } do
			stand(pa, bells.Site, W / 2 + 1, z)
			clock += 1
			local result = Service.Press(pa, "GoatBellHut", bestName)
			check("a press from outside the window is refused (" .. tostring(z) .. ")", (result == "TooFar" or result == "Blocked") and #plays == 0
				and Service.Progress(pa, "GoatBellHut").Count == 0, result)
		end
	end
	clock += 1
	check("an unknown room or prop does nothing", Service.Press(pa, "NoSuchRoom", order[1]) == "NoSite"
		and Service.Press(pa, "GoatBellHut", "Footing") == "NoProp")
end

-- Ring the bells: a wrong step resets quietly, the right order solves once.
local before = publishes
press(pa, bells, order[1])
check("the first right bell counts and rings", Service.Progress(pa, "GoatBellHut").Count == 1 and #plays == 1 and recorded == 0
	and noteOf(pa) == nil)
check("the bell rings at its own pitch", math.abs(chimeSound.PlaybackSpeed - Kit.prop(bells, order[1]).Pitch) < 1e-6)
press(pa, bells, order[3])
check("a wrong bell resets quietly: no note, nothing saved", Service.Progress(pa, "GoatBellHut").Count == 0 and recorded == 0
	and noteOf(pa) == nil and publishes == before)
check("the wrong bell still rings like a bell", #plays == 2)
check("another player's progress is their own", Service.Progress(pb, "GoatBellHut").Count == 0)
press(pa, bells, order[1])
press(pa, bells, order[2])
check("two right bells stand at two", Service.Progress(pa, "GoatBellHut").Count == 2 and recorded == 0)
local volumes: { number } = {}
press(pa, bells, order[3])
check("the third right bell solves: the flag saves once", store:Souls(A).world.discoveries.GoatBellHut == true and recorded == 1
	and sessions[A].Discoveries.GoatBellHut == true)
check("the flag is published to the player", publishes == before + 1 and has("," .. published[A] .. ",", ",GoatBellHut,"))
check("the line shows to the solver only", (function()
	local note, line, title = noteOf(pa)
	return note ~= nil and note.ClassName == "BillboardGui" and line ~= nil and line.Text == bells.Line and title.Text == bells.Name
		and noteOf(pb) == nil
end)())
check("solving resets the state for a fresh go", Service.Progress(pa, "GoatBellHut").Count == 0)
check("solving pays no Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
-- The chime: from silence, eased up, never a sudden loud start, settling at the quiet peak.
table.insert(volumes, chimeSound.Volume)
for _ = 1, math.ceil((Kit.Chime.Ramp + 0.4) / Kit.Chime.Step) do
	task.wait(Kit.Chime.Step)
	table.insert(volumes, chimeSound.Volume)
end
check("the chime starts silent", volumes[1] == 0, volumes[1])
local rising, jump = true, 0
for k = 2, #volumes do
	if volumes[k] < volumes[k - 1] - 1e-9 then rising = false end
	jump = math.max(jump, volumes[k] - volumes[k - 1])
end
check("the chime eases up and never drops back", rising)
check("no step is a sudden loud start (a fifth of the peak at most)", jump <= Kit.Chime.Peak / 5 + 1e-9, jump)
check("the chime settles at the quiet peak", math.abs(chimeSound.Volume - Kit.Chime.Peak) < 1e-6, chimeSound.Volume)
-- A restart while easing in starts again from silence rather than jumping.
press(pa, bells, order[1])
check("a new ring restarts from silence", chimeSound.Volume == 0)
task.wait(Kit.Chime.Ramp + 0.2)
check("and settles again", math.abs(chimeSound.Volume - Kit.Chime.Peak) < 1e-6)
-- Repeats save nothing new.
press(pa, bells, order[2])
press(pa, bells, order[3])
check("solving again is Known and saves nothing new", recorded == 1 and store:Souls(A).world.discoveries.GoatBellHut == true)
check("a double trigger within the guard is refused", (function()
	press(pa, bells, order[1])
	local count, rung, cast = Service.Progress(pa, "GoatBellHut").Count, #plays, rays
	return count == 1 and Service.Press(pa, "GoatBellHut", order[1]) == "Busy" and Service.Progress(pa, "GoatBellHut").Count == count
		and #plays == rung and rays == cast -- refused before any ray is cast
end)())
check("the Interact key beside a bell is acknowledged", (function()
	local part = model:FindFirstChild(order[1])
	return interactables[1](A, part.Position) == true and interactables[1](A, part.Position + Vector3.new(0, 0, 60)) == nil
end)())
-- Walking off resets the half-done puzzle.
press(pa, bells, order[1])
check("half-done before walking off", Service.Progress(pa, "GoatBellHut").Count == 1)
stand(pa, bells.Site, 0, -bells.Site.Foot[2] / 2 - Kit.LeaveReset - 10)
task.wait(0.6)
check("walking off resets the puzzle and closes the note", Service.Progress(pa, "GoatBellHut").Count == 0 and noteOf(pa) == nil)

-- A player whose session is still loading: nothing changes and nothing saves.
do
	local pc = newPlayer(4403)
	assert(store:Load(4403))
	clock += 1
	local prop = Kit.prop(bells, order[1])
	stand(pc, bells.Site, prop.Stand[1], prop.Stand[2])
	check("without a session a press does nothing", Service.Press(pc, "GoatBellHut", order[1]) == "NoSession"
		and Service.Progress(pc, "GoatBellHut").Count == 0 and recorded == 1)
	away(pc, 0, 0)
end

-- The bowl store: take a bowl, set it on the stand; only the matching bowl solves.
map:SetAttribute("RegionReadySeconds_" .. bowls.Region, 1)
stand(pb, bowls.Site, 0, -bowls.Site.Foot[2] / 2 - 6)
task.wait(0.6)
check("the bowl store is raised near its player", Service.Model("BowlStore") ~= nil)
check("no bowl or stand can be used from outside the store except through its door", sealed(bowls))
check("the bowl store makes no sound", (function()
	for _, d in Service.Model("BowlStore"):GetDescendants() do
		if d.ClassName == "Sound" or d.ClassName == "PointLight" or d.ClassName == "ParticleEmitter" then return false end
	end
	return true
end)())
do
	local m = bowls.Puzzle
	local wrong = if m.Take[1] ~= m.Match then m.Take[1] else m.Take[2]
	local pub, plays0 = publishes, #plays
	press(pb, bowls, m.Into)
	check("setting with empty hands does nothing", Service.Progress(pb, "BowlStore").Held == nil and recorded == 1)
	check("empty hands show no note", noteOf(pb) == nil)
	press(pb, bowls, wrong)
	check("a bowl is taken", Service.Progress(pb, "BowlStore").Held == wrong)
	check("taking it says which bowl is carried, to the taker only", (function()
		local note, line, title = noteOf(pb)
		return note ~= nil and line.Text == Kit.prop(bowls, wrong).Carry and title.Text == bowls.Name and noteOf(pa) == nil
	end)())
	press(pb, bowls, m.Into)
	check("the wrong bowl on the stand resets: the hands are empty, nothing saved", Service.Progress(pb, "BowlStore").Held == nil
		and recorded == 1 and publishes == pub)
	check("and the note says it does not sit right", (function()
		local _, line = noteOf(pb)
		return line ~= nil and line.Text == m.Wrong
	end)())
	press(pb, bowls, m.Into)
	check("after the wrong bowl, setting down again holds nothing", Service.Progress(pb, "BowlStore").Held == nil and recorded == 1)
	press(pb, bowls, m.Match)
	check("taking the matching bowl says so", (function()
		local _, line = noteOf(pb)
		return line ~= nil and line.Text == Kit.prop(bowls, m.Match).Carry
	end)())
	press(pb, bowls, m.Into)
	check("the matching bowl solves: its flag saves once", store:Souls(B2).world.discoveries.BowlStore == true and recorded == 2)
	local note, line = noteOf(pb)
	check("its line shows", note ~= nil and line.Text == bowls.Line)
	check("the bowls rang nothing", #plays == plays0)
	press(pb, bowls, m.Match)
	press(pb, bowls, m.Into)
	check("solving it again saves nothing", recorded == 2)
	check("the store pays no Essence", store:Souls(B2).essence == essenceA and sessions[B2].Unbanked == 0)
end

-- The tile floor: three tiles in the strip's order.
map:SetAttribute("RegionReadySeconds_" .. tiles.Region, 1)
stand(pa, tiles.Site, 0, -tiles.Site.Foot[2] / 2 - 6)
task.wait(0.6)
check("the tile floor is raised near its player", Service.Model("TileFloor") ~= nil)
check("no tile can be pressed from outside the hut except through its door", sealed(tiles))
do
	local o = tiles.Puzzle.Order
	press(pa, tiles, o[2])
	check("a wrong first tile resets", Service.Progress(pa, "TileFloor").Count == 0)
	press(pa, tiles, o[1])
	press(pa, tiles, o[2])
	press(pa, tiles, o[1])
	check("going back to the first tile starts over at one", Service.Progress(pa, "TileFloor").Count == 1 and recorded == 2)
	press(pa, tiles, o[2])
	press(pa, tiles, o[3])
	check("the tiles in order solve: the flag saves once", store:Souls(A).world.discoveries.TileFloor == true and recorded == 3)
	local note, line = noteOf(pa)
	check("its line shows", note ~= nil and line.Text == tiles.Line)
	check("the tiles pay no Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
end
check("each solver has only their own flags", (function()
	local a, b = store:Souls(A).world.discoveries, store:Souls(B2).world.discoveries
	return a.GoatBellHut and a.TileFloor and not a.BowlStore and b.BowlStore and not b.GoatBellHut and not b.TileFloor
end)())

-- A rejoin keeps every flag (set-only, from the profile); the half-done state of the session does not survive.
press(pa, tiles, tiles.Puzzle.Order[1])
check("half-done before leaving", Service.Progress(pa, "TileFloor").Count == 1)
for _, fn in removing do fn(pa) end
check("leaving drops the session's puzzle state", Service.Progress(pa, "TileFloor").Count == 0)
sessions[A] = nil
join(A)
check("after a rejoin the flags stand", sessions[A].Discoveries.GoatBellHut == true and sessions[A].Discoveries.TileFloor == true)
press(pa, tiles, tiles.Puzzle.Order[1])
press(pa, tiles, tiles.Puzzle.Order[2])
press(pa, tiles, tiles.Puzzle.Order[3])
check("solving again after a rejoin saves nothing new", recorded == 3)

-- Streaming: taken down a minute after the last player leaves, notes closed, state cleared.
away(pa, 0, 0)
away(pb, 0, 0)
task.wait(0.6)
check("walking off closes the notes", noteOf(pa) == nil and noteOf(pb) == nil)
check("rooms stay up while their idle time runs", Service.Model("GoatBellHut") ~= nil)
clock += Kit.UnloadAfter + 1
task.wait(0.6)
check("every room is taken down a minute after the last player leaves", (function()
	for _, room in Kit.Rooms do
		if Service.Model(room.Id) ~= nil then return false end
	end
	return model.Parent == nil
end)())
Service.Destroy()
check("stopping releases the Interact handler", #interactables == 0)
-- A quick Destroy then Start (as on a hot restart) leaves one sweep loop: one sweep per tick.
Service.Start()
task.wait(0.1)
Service.Destroy()
Service.Start()
task.wait(0.05)
for tick = 1, 3 do
	local beforeTick = playerLists
	task.wait(0.5)
	check("one sweep on restart tick " .. tick, playerLists - beforeTick == 1, playerLists - beforeTick)
end
Service.Destroy()
check("stopping again releases the Interact handler", #interactables == 0)
check("the server cast rays for line of sight", rays > 0)
check("no sweep warned", warnings == 0, warnings)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps OddCorners", has(project, '"OddCorners": {\n            "$path": "src/shared/OddCorners.luau"'))
check("default.project.json maps OddCornerService", has(project, '"OddCornerService": {\n            "$path": "src/server/Services/OddCornerService.luau"'))
local boot = read("src/server/Bootstrap.server.luau")
check("the server starts the rooms in a pcall and stops them on shutdown", has(boot, "Services:WaitForChild(\"OddCornerService\", 10)")
	and has(boot, "table.insert(disconnectors, corners.Destroy)") and has(boot, "local cornersStarted, cornersError = pcall(function()"))
check("each room saves through ReadFind with no flag before it", has(serviceSource, "WorldService.ReadFind(player.UserId, room.Id)"))
check("the server checks the session before a step", has(serviceSource, "WorldService.GetSession(player.UserId)"))
check("the server checks line of sight with a raycast", has(serviceSource, "Workspace:Raycast(") and has(serviceSource, "RaycastParams.new()"))
check("no new remote, no Essence, no combat rule", not has(serviceSource, "RemoteEvent") and not has(serviceSource, "RemoteFunction")
	and not has(serviceSource, "Essence") and not has(serviceSource, "Unbanked") and not has(serviceSource, "CombatRules"))
check("the service makes nothing that flashes (no tweens, Neon, lights, particles, random)", not has(serviceSource, "TweenService")
	and not has(serviceSource, "Neon") and not has(serviceSource, "PointLight") and not has(serviceSource, "ParticleEmitter")
	and not has(serviceSource, "math.random") and not has(serviceSource, "Flicker"))
check("modern Luau: the task library, no deprecated calls", not string.find(serviceSource, "[^%.%w]wait%(") and not string.find(serviceSource, "[^%.%w]spawn%(")
	and not string.find(serviceSource, "[^%.%w]delay%(") and not has(serviceSource, "FindPartOnRay"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
check("no DataStore is opened", not has(serviceSource, "DataStoreService") and not has(read("src/shared/OddCorners.luau"), "DataStore"))
local probe = read("tools/probes/m3_04_corners.luau")
check("the Play probe reports through Log and Done", has(probe, "script:SetAttribute(\"Log\"") and has(probe, "script:SetAttribute(\"Done\", true)"))
check("the Play probe releases what it anchors, even on error", has(probe, "local ok, err = pcall(function()")
	and has(probe, "held.Root.Anchored = false"))
check("the Play probe skips a room already solved this session", has(probe, "SKIP"))

do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the odd-corner note must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Kit.TouchDistance + NOTE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/OddCornerService.luau")
	local cam = read("src/client/Controllers/CameraController.luau")
	local ox, oy = string.match(cam, "local BASE_OFFSET = Vector3%.new%(([%d%.]+), ([%d%.]+), [%d%.]+%)")
	local maxBoom = tonumber(string.match(cam, "local MIN_DISTANCE, MAX_DISTANCE = [%d%.]+, ([%d%.]+)"))
	local leave = tonumber(string.match(src, "local NOTE_LEAVE = ([%d%.]+)"))
	local boom = if ox and oy and maxBoom then math.sqrt(tonumber(ox) ^ 2 + tonumber(oy) ^ 2 + maxBoom ^ 2) else nil
	local need = if boom and leave then Kit.TouchDistance + leave + boom else nil
	local expr = string.match(src, "gui%.MaxDistance = ([^\r\n]+)")
	local okSet, set = pcall(function()
		return luau.load("return " .. (expr :: string), { environment = { math = math, Kit = Kit, NOTE_LEAVE = leave } })()
	end)
	local closes = has(src, "> Kit.TouchDistance + NOTE_LEAVE then") and has(src, "os.clock() >= entry.Until")
	check("the odd-corner note is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

print(string.format("odd corners: %d rooms, %d parts in all, %d sound; %d passed, %d failed", #Kit.Rooms, totalParts, totalSounds, passed, failed))
if failed > 0 then
	process.exit(1)
end
