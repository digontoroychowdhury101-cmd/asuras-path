--!nonstrict
-- Expansion card M5-03, "Bowl Memories: three cracked bowls" (DESIGN.md EX-32, held to template T1 "Lore prop"). The
-- offline half of its acceptance:
--   1. one data row per bowl with a unique id, each on built ground in its own region, off the fights planned for M1-04
--      (salt-road bandits) and M2-06 (crew camps) in the Saltreach, and clear of every keep-out list: Overworld's, the
--      landmarks, the dressing plans, the M3-01 walls, the M3-02 eggs and notices, the M3-03 crow posts, the M3-04 odd
--      corners, the M5-01 cleared ground, the grave-robber camp, the Ashen Stair guard posts and the Twins' court;
--   2. touching a bowl saves its discovery once through the real WorldService.ReadFind against the real ProfileStore
--      ("Read", then "Known") and pays 60 Essence on the first touch (M5-05);
--   3. each line is fixed and plain, names one person and one thing they did, has no gore and explains nothing about
--      the seventh vow;
--   4. no played memory: one line on a note card, no sound, no light, no tween;
--   5. this suite covers the three ids and flags; the Play probe is tools/probes/m5_03_bowls.luau.
-- The press is checked on the server as the M3 cards check theirs: a loaded session, the prompt's reach, a repeat guard
-- and a clear line of sight. The service starts from its own Script (ServerScriptService/AsurasPath/BowlMemories) once
-- the server is ready, so Bootstrap is not touched.
-- Run from the project root: python3 tools/lune_compat.py tools/test_bowl_memories.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/BowlMemories")
local Walls = require("../src/shared/HiddenWalls")
local Eggs = require("../src/shared/EasterEggs")
local Birds = require("../src/shared/WitnessBirds")
local Corners = require("../src/shared/OddCorners")
local Cleared = require("../src/shared/ClearedGround")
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
local function exists(path: string): boolean
	return fs.isFile(path)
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
local function rowsNamed(bowl, name: string): { any }
	local out = {}
	for _, row in bowl.Parts do
		if row.Name == name then table.insert(out, row) end
	end
	return out
end

-------------------------------------------------------------------------------------------------
-- 1. Three bowls, three regions, unique ids
-------------------------------------------------------------------------------------------------
local EXPECTED = { BowlMemoryRen = true, BowlMemoryYun = true, BowlMemoryDeng = true }
check("three bowls", #Kit.Bowls == 3, #Kit.Bowls)
local seenIds, seenRegions = {}, {}
local otherIds: { [string]: boolean } = { GraveRobberLedger = true, ByTheFire = true }
for _, poi in Overworld.POIs do otherIds[poi.Id] = true end
for id in Overworld.Landmarks do otherIds[id] = true end
for id in Overworld.Caches do otherIds[id] = true end
for id in Overworld.Lore do otherIds[id] = true end
for _, wall in Walls.Walls do otherIds[wall.Id] = true end
for _, egg in Eggs.Eggs do otherIds[egg.Id] = true end
for _, crow in Birds.Crows do otherIds[crow.Id] = true; otherIds[crow.Story] = true end
for _, room in Corners.Rooms do otherIds[room.Id] = true end
for _, scene in Cleared.Scenes do otherIds[scene.Id] = true end
for _, bowl in Kit.Bowls do
	check(bowl.Id .. ": one of the card's three", EXPECTED[bowl.Id] == true and not seenIds[bowl.Id])
	seenIds[bowl.Id] = true
	check(bowl.Id .. ": the id is a save identifier", string.match(bowl.Id, "^[%w_]+$") ~= nil and #bowl.Id <= 64)
	check(bowl.Id .. ": byId finds it", Kit.byId(bowl.Id) == bowl)
	check(bowl.Id .. ": not another find's id", not otherIds[bowl.Id])
	check(bowl.Id .. ": a region of its own", Overworld.Regions[bowl.Region] ~= nil and not seenRegions[bowl.Region], bowl.Region)
	seenRegions[bowl.Region] = true
	check(bowl.Id .. ": a built overworld region, not the sealed sanctum", bowl.Region ~= "AshColosseum"
		and table.find(Overworld.RetiredRegions, bowl.Region) == nil)
	check(bowl.Id .. ": off the Saltreach, where M1-04 and M2-06 plan their fights", bowl.Region ~= "AridBasin")
	check(bowl.Id .. ": a spot note and a title", #bowl.Site.Why > 20 and #bowl.Name > 0 and #bowl.Name <= 32)
end
check("Kit.byId refuses an unknown id", Kit.byId("NoSuchBowl") == nil)
check("the prompt says what it is", Kit.Action == "Touch" and Kit.Object == "Cracked bowl" and Kit.Prop == "Bowl")

-------------------------------------------------------------------------------------------------
-- 3. The lines: one person, one fact, plain, no gore, nothing about the seventh vow
-------------------------------------------------------------------------------------------------
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secret", "beckon", "memory", "memories", "soul", "!", "—", "–", ";", "...", ":", "blood", "corpse", "gore", "bone",
	"flesh", "skull", "rot", "wound", "dead", "death", "kill", "slain" }
local EXPLAINS = { "vow", "seven", "oath", "because", "why", "reason", "fail", "broke", "betray", "so that", "since", "cause",
	"curse", "punish", "sin", "shame", "fault", "blame", "chain", "swallow", "shen" }
local seenLines = {}
for _, bowl in Kit.Bowls do
	local line = bowl.Line
	local words = select(2, string.gsub(line, "%S+", ""))
	check(bowl.Id .. ": one short sentence: " .. line, #line > 0 and #line <= 110 and words <= 22 and not has(line, "\n")
		and select(2, string.gsub(line, "%.", "")) == 1 and string.sub(line, -1) == ".", words)
	check(bowl.Id .. ": a line of its own", not seenLines[line])
	seenLines[line] = true
	local lower = " " .. string.lower(line) .. " "
	for _, word in BANNED do
		-- whole words only for the short ones ("rot" inside "brother" is fine)
		local found = if #word <= 4 and string.match(word, "^%a+$") then string.find(lower, "[^%a]" .. word .. "[^%a]") ~= nil else has(lower, word)
		check(bowl.Id .. ": plain, no gore (" .. word .. ")", not found)
	end
	for _, word in EXPLAINS do
		local found = if #word <= 4 then string.find(lower, "[^%a]" .. word .. "[^%a]") ~= nil else has(lower, word)
		check(bowl.Id .. ": explains nothing (" .. word .. ")", not found)
	end
	check(bowl.Id .. ": names its one person first", string.sub(line, 1, #bowl.Person) == bowl.Person and #bowl.Person >= 3)
	check(bowl.Id .. ": about this bowl", has(lower, " this bowl"))
	check(bowl.Id .. ": names the thing left in the bowl (" .. bowl.Keeps .. ")", has(lower, string.lower(bowl.Keeps)))
	check(bowl.Id .. ": no triad for rhythm (two commas at most, no list)", select(2, string.gsub(line, ",", "")) <= 2
		and not string.find(line, ", and "))
	check(bowl.Id .. ": the title does not give the line away", not has(bowl.Name, bowl.Person))
end
local people = {}
for _, bowl in Kit.Bowls do
	check(bowl.Id .. ": a different person from the other bowls", not people[bowl.Person])
	people[bowl.Person] = true
end
-- Canon: the people belong to groups the lore already has (the Bell Wardens' Cliff Monastery in Amberfall, the Ossuary
-- Chapter of Frostmere, the Salt Compact), each in its own country.
check("Ren is a brother of the Amberfall Cliff Monastery", Kit.byId("BowlMemoryRen").Region == "GoldenRavine"
	and has(Kit.byId("BowlMemoryRen").Line, "Cliff Monastery") and has(Kit.byId("BowlMemoryRen").Line, "bell"))
check("Yun is a sister of the Ossuary Chapter, in Frostmere", Kit.byId("BowlMemoryYun").Region == "Snowfields"
	and has(Kit.byId("BowlMemoryYun").Line, "Ossuary Chapter"))
check("Deng is a Compact porter on the Ashen Stair", Kit.byId("BowlMemoryDeng").Region == "MountainAscent"
	and has(Kit.byId("BowlMemoryDeng").Line, "Compact porter") and has(Kit.byId("BowlMemoryDeng").Line, "stair"))
local story = read("src/shared/NarrativeCatalog.luau")
for _, bowl in Kit.Bowls do
	local name = string.match(bowl.Person, "(%u%l+)$")
	check(bowl.Id .. ": the name " .. tostring(name) .. " is not already a lore character", name ~= nil and not has(story, name))
end

-------------------------------------------------------------------------------------------------
-- 4. The kit's rows: a cracked bowl on a post, the card's budget, nothing that glows or sounds
-------------------------------------------------------------------------------------------------
local MATERIALS = { Slate = true, Sandstone = true, Salt = true, Basalt = true, Fabric = true, Pebble = true, Rock = true }
local totalParts = 0
for _, bowl in Kit.Bowls do
	local id = bowl.Id
	totalParts += #bowl.Parts
	check(id .. ": within " .. Kit.MaxParts .. " parts", #bowl.Parts <= Kit.MaxParts and Kit.MaxParts <= 12, #bowl.Parts)
	check(id .. ": no sound row, no played memory", bowl.Sound == nil and bowl.Memory == nil and bowl.Clip == nil)
	local props = 0
	for _, row in bowl.Parts do
		check(id .. "/" .. row.Name .. ": colour and material are known", Kit.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true,
			tostring(row.Color) .. " " .. tostring(row.Material))
		check(id .. "/" .. row.Name .. ": not Neon or glass", row.Material ~= "Neon" and row.Material ~= "Glass" and row.Material ~= "ForceField")
		check(id .. "/" .. row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		check(id .. "/" .. row.Name .. ": a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
		if row.Shape == "Ball" then
			check(id .. "/" .. row.Name .. ": a ball is round", row.Size[1] == row.Size[2] and row.Size[2] == row.Size[3])
		end
		if row.Role == "Prop" then props += 1 end
	end
	check(id .. ": exactly one touchable prop, the bowl", props == 1 and rowsNamed(bowl, Kit.Prop)[1] ~= nil
		and rowsNamed(bowl, Kit.Prop)[1].Role == "Prop")
	local b = rowsNamed(bowl, "Bowl")[1]
	local cap = rowsNamed(bowl, "Cap")[1]
	check(id .. ": the bowl sits on the cap stone", b ~= nil and cap ~= nil and math.abs((b.At[2] - b.Size[1] / 2) - (cap.At[2] + cap.Size[2] / 2)) < 1e-6)
	local crack, well = rowsNamed(bowl, "Crack")[1], rowsNamed(bowl, "Well")[1]
	check(id .. ": the crack runs through both walls, dark", crack ~= nil and crack.Color == "Shade" and b ~= nil
		and crack.Size[3] > 2 * math.sqrt((b.Size[2] / 2) ^ 2 - crack.At[1] ^ 2) and math.abs(crack.At[1]) < b.Size[2] / 2
		and crack.Size[2] >= b.Size[1])
	check(id .. ": the well shows dark at the rim", well ~= nil and well.Color == "Shade" and b ~= nil
		and math.abs((well.At[2] + well.Size[1] / 2) - (b.At[2] + b.Size[1] / 2)) <= 0.02 and well.Size[2] < b.Size[2])
	check(id .. ": a shard lies on the cap beside it", (function()
		local shard = rowsNamed(bowl, "Shard")[1]
		return shard ~= nil and cap ~= nil and math.abs((shard.At[2] - shard.Size[2] / 2) - (cap.At[2] + cap.Size[2] / 2)) < 1e-6
			and math.abs(shard.At[1] - cap.At[1]) + 0.25 <= cap.Size[1] / 2 and math.abs(shard.At[3] - cap.At[3]) + 0.25 <= cap.Size[3] / 2
	end)())
	local keeps = rowsNamed(bowl, bowl.Keeps)
	check(id .. ": the bowl holds what the line names", #keeps >= 1, bowl.Keeps)
	for _, row in keeps do
		check(id .. "/" .. row.Name .. ": inside the rim, resting on the well", b ~= nil and dist(row.At[1], row.At[3], b.At[1], b.At[3]) <= b.Size[2] / 2 - 0.1
			and row.At[2] > b.At[2] and row.At[2] < b.At[2] + b.Size[1] / 2 + 0.2)
		check(id .. "/" .. row.Name .. ": not solid, not touchable", row.Solid ~= true and row.Role == "Dress")
	end
end

-------------------------------------------------------------------------------------------------
-- 1. Placement: every bowl against every keep-out list
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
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
keep(Camp.Frame.X, Camp.Frame.Z, 160, "the grave-robber camp (M1-03; the M2-06 crews start from camps like it)")
local wallCount, eggCount, crowCount, cornerCount, clearedCount, guardCount = 0, 0, 0, 0, 0, 0
for _, wall in Walls.Walls do keep(wall.X, wall.Z, 120, wall.Id); wallCount += 1 end -- the M3-01 hidden walls
for _, site in Eggs.sites() do keep(site.Site.X, site.Site.Z, 100, site.Id); eggCount += 1 end -- the M3-02 eggs and notices
for _, crow in Birds.Crows do keep(crow.Site.X, crow.Site.Z, 100, crow.Id); crowCount += 1 end -- the M3-03 crow posts
for _, room in Corners.Rooms do keep(room.Site.X, room.Site.Z, 150, room.Id); cornerCount += 1 end -- the M3-04 odd corners
for _, scene in Cleared.Scenes do keep(scene.Site.X, scene.Site.Z, 120, scene.Id); clearedCount += 1 end -- M5-01
local Biome = require("../src/shared/BiomeDressing")
for _, q in Biome.plan("MountainAscent").Placements do -- the Ashen Stair guard posts (card M1-05 sets a fight at one)
	if string.sub(tostring(q.Id), 1, 16) == "Climb_GuardPost_" then keep(q.X, q.Z, 160, q.Id); guardCount += 1 end
end
check("the M3-01 walls, M3-02 sites, M3-03 posts, M3-04 and M3-05 rooms and M5-01 and M5-07 scenes are kept out", wallCount == 3 and eggCount == 10
	and crowCount == 8 and cornerCount == 6 and clearedCount == 3,
	string.format("%d %d %d %d %d", wallCount, eggCount, crowCount, cornerCount, clearedCount))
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
for id, ra in Overworld.ReservedArenas do box(ra.Arena.Center, ra.Arena.Size, 80, id) end -- the Twins' court among them
check("the Twins' court is kept out", Overworld.ReservedArenas.TwinSentinels ~= nil)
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
local function nearestRoad(x: number, z: number): (number, number, number, string, any)
	local best, bx, bz, key, road = math.huge, 0, 0, "", nil
	for _, r in D.Roads do
		for k = 2, #r.Points do
			local a, b = r.Points[k - 1], r.Points[k]
			local d, qx, qz = segDist(x, z, a[1], a[2], b[1], b[2])
			if d < best then best, bx, bz, key, road = d, qx, qz, r.A .. ">" .. r.B, r end
		end
	end
	return best, bx, bz, key, road
end
-- Every dressing plan: the Bellwood slice and each biome region's plan.
local Slice = require("../src/shared/SliceDressing")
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
-- The Saltreach's roads (any road with an end in the AridBasin): M1-04 sets its bandits on one of them.
local function regionOfNode(id: string): string?
	local node = Overworld.Nodes[id] or Overworld.Altars[id]
	local pos = if node then (node.Position or node.Placement) else nil
	return if pos then Overworld.regionAt(pos.X, pos.Y, pos.Z) else nil
end
local storeRoom = Corners.byId and Corners.byId("BowlStore") or nil
if not storeRoom then
	for _, room in Corners.Rooms do
		if room.Region == "AridBasin" then storeRoom = room end
	end
end
check("the M3-04 bowl store is found", storeRoom ~= nil)

for _, bowl in Kit.Bowls do
	local id, at = bowl.Id, bowl.Site
	local footing = bowl.Parts[1]
	check(id .. ": the first row is the footing", footing.Name == "Footing" and footing.Role == "Footing" and footing.Solid == true)
	local sx, sz = footing.Size[1], footing.Size[3]
	check(id .. ": the footing is the site's footprint", math.abs(sx - at.Foot[1]) < 1e-6 and math.abs(sz - at.Foot[2]) < 1e-6)
	check(id .. ": the footing's top is the floor", math.abs(footing.At[2] + footing.Size[2] / 2) < 1e-6)
	local reach = 0.5 * math.sqrt(sx * sx + sz * sz)
	local b = Overworld.Regions[bowl.Region].Bounds
	check(id .. ": inside its region's box, clear of the border bands", math.abs(at.X - b.Center.X) <= b.Size.X / 2 - 220
		and math.abs(at.Z - b.Center.Z) <= b.Size.Z / 2 - 220)
	check(id .. ": its region owns the spot", Overworld.regionAt(at.X, at.Y + 2, at.Z) == bowl.Region)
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
	check(id .. ": no road, channel or chasm under the footing", not wet)
	check(id .. ": the ground under it is level (1.2 studs at most)", hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check(id .. ": the floor stands just above the highest written ground", at.Floor - top >= Kit.FloorPad - 0.05 and at.Floor - top <= Kit.FloorPad + 0.3,
		at.Floor - top)
	check(id .. ": the footing sinks at least a stud into the lowest ground", at.Floor - footing.Size[2] <= lo + Kit.FloorLift - 1)
	local _, material = Overworld.surfaceAt(at.X, at.Z)
	check(id .. ": built ground, not water", material ~= "Water" and at.Y > Overworld.Frame.WaterY + 20, material)
	local d, rx, rz, key, road = nearestRoad(at.X, at.Z)
	check(id .. ": the named road is the nearest", key == at.Road, key)
	check(id .. ": beside the road, in sight of it (30 to 60 studs)", d >= 30 and d <= 60, d)
	check(id .. ": its road is not a Saltreach road (M1-04's bandits)", road ~= nil and regionOfNode(road.A) ~= "AridBasin"
		and regionOfNode(road.B) ~= "AridBasin", key)
	if storeRoom then
		check(id .. ": far from the bowl store and the fights planned around it", dist(at.X, at.Z, storeRoom.Site.X, storeRoom.Site.Z) >= 400)
	end
	local fx, fz = Kit.toWorld(at, 0, -1)
	local ax, az = fx - at.X, fz - at.Z
	local tx, tz = (rx - at.X) / d, (rz - at.Z) / d
	check(id .. ": its front faces the road", ax * tx + az * tz >= math.cos(math.rad(10)), ax * tx + az * tz)
	local steps, worst, prev = math.max(8, math.floor(d / 4)), 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local t = i / steps
		local h = Overworld.heightAt(rx + (at.X - rx) * t, rz + (at.Z - rz) * t)
		worst = math.max(worst, math.abs(h - prev) / (d / steps))
		prev = h
	end
	check(id .. ": a gentle walk from the road (grade under 0.45)", worst <= 0.45, worst)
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
	for _, row in bowl.Parts do
		if row.Role ~= "Footing" then
			check(id .. "/" .. row.Name .. ": over the footing", math.abs(row.At[1]) <= sx / 2 + 0.05 and math.abs(row.At[3]) <= sz / 2 + 0.05
				and row.At[2] >= 0)
		end
	end
end
for i = 1, #Kit.Bowls do
	for j = i + 1, #Kit.Bowls do
		local a, c = Kit.Bowls[i].Site, Kit.Bowls[j].Site
		check(Kit.Bowls[i].Id .. " and " .. Kit.Bowls[j].Id .. " are far apart (1000 studs)", dist(a.X, a.Z, c.X, c.Z) >= 1000)
	end
end

-------------------------------------------------------------------------------------------------
-- 2. The real ReadPaidFind (M5-05): saved once, set-only, 60 Essence with the first reading; ReadFind still pays nothing
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B2 = 5301, 5302
local data: { [string]: any } = {}
local recorded = 0
local refuseSave = false
local saveOk: boolean?
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key]))
	if updated then
		if refuseSave then error("Test save refused") end
		data[key] = Store.Copy(updated)
	end
	return Store.Copy(updated)
end }
local function newStore(owner: string)
	return Store.new(db, Profiles, { owner = owner, now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
end
local store = newStore("bowlmemories")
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
		-- The full publish also mirrors the banked Essence; here it records the discovery list the same way.
		publish = publishDiscoveries,
		enqueue = function(_s, _label, run)
			saveOk = run({
				RecordDiscovery = function(_, ...)
					local ok, err, first = store:RecordDiscovery(...)
					if first then recorded += 1 end
					return ok, err, first
				end,
				Souls = function(_, userId) return store:Souls(userId) end,
			})
		end,
	}
	ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local body = string.sub(world, first, after)
	check("ReadFind pays nothing", not has(body, "Unbanked") and not has(body, "Essence") and has(body, "RecordDiscovery"))
	local paidFirst = assert(string.find(world, "function WorldService.ReadPaidFind(", 1, true))
	local paidAfter = assert(string.find(world, "\nend\n", paidFirst, true))
	local ReadPaid = luau.load(string.sub(world, paidFirst, paidAfter + 4) .. "\nreturn WorldService.ReadPaidFind", { environment = env })()
	-- The bowls' service calls ReadPaidFind; this harness name keeps the touch cases below unchanged.
	ReadFind = function(userId, id, _after, reward) return ReadPaid(userId, id, reward) end
end

-------------------------------------------------------------------------------------------------
-- The real BowlMemoryService: streamed build, the prompt, the server's checks, the flags
-------------------------------------------------------------------------------------------------
local servicePath = "src/server/Services/BowlMemoryService.luau"
local starterPath = "src/server/BowlMemories.server.luau"
check("the service exists", exists(servicePath))
check("its starter Script exists", exists(starterPath))
if not exists(servicePath) or not exists(starterPath) then
	print(string.format("bowl memories: %d passed, %d failed (no service yet)", passed, failed))
	process.exit(1)
end
local task = require("@lune/task")
local I = roblox.Instance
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
		FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end,
		Attrs = {}, SetAttribute = function(self, k, v) self.Attrs[k] = v end, GetAttribute = function(self, k) return self.Attrs[k] end } -- M5-08 sets one
	table.insert(players, player)
	return player
end
local pa, pb = newPlayer(A), newPlayer(B2)
local removing: { any } = {}
local Players = { GetPlayers = function() return players end,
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
	ReadPaidFind = function(userId, id, reward) return ReadFind(userId, id, nil, reward) end,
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
local serviceSource = read(servicePath)
local source = serviceSource:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.BowlMemories%)", "__Kit")
	:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.BowlMemoryScenes%)", "__Scenes") -- M5-08
env.__Overworld, env.__Kit = Overworld, Kit
env.__InputMap = { applyPrompt = function() end }
env.__Scenes = require("../src/shared/BowlMemoryScenes")
local Service = luau.load(source, { environment = env })()

local function frameOf(at)
	return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
end
-- Stands a player at a point in a bowl's frame (the root 3 studs over the floor).
local function stand(player, at, lx: number, lz: number)
	player.Root.CFrame = frameOf(at) * CFrame.new(lx, 3, lz)
end
local function away(player, x: number, z: number)
	player.Root.CFrame = CFrame.new(x, 1500, z)
end
local function promptOf(id: string)
	local m = Service.Model(id)
	if not m then return nil end
	for _, d in m:GetDescendants() do
		if d.ClassName == "ProximityPrompt" then return d end
	end
	return nil
end
local function noteOf(player)
	local note = player.Gui:FindFirstChild("BowlMemoryNote")
	local card = note and note:FindFirstChild("Card")
	return note, card and card:FindFirstChild("Title"), card and card:FindFirstChild("Line")
end
local far = Kit.Bowls[1].Site
away(pa, far.X + 5000, far.Z)
away(pb, far.X + 5000, far.Z)
Service.Start()
Service.Start() -- a second Start does not run a second sweep loop
task.wait(0.1)
check("nothing is raised with no player near", Service.Model("BowlMemoryRen") == nil and Service.Model("BowlMemoryYun") == nil)

join(A)
join(B2)
local essenceA, essenceB = store:Souls(A).essence, store:Souls(B2).essence
for n, bowl in Kit.Bowls do
	local id = bowl.Id
	stand(pa, bowl.Site, 0, -9)
	task.wait(0.6)
	check(id .. ": waits for its region's ground", Service.Model(id) == nil)
	map:SetAttribute("RegionReadySeconds_" .. bowl.Region, n)
	task.wait(0.6)
	local model = Service.Model(id)
	check(id .. ": raised near the player once its ground is written", model ~= nil and model.Parent == map)
	if not model then continue end
	local parts, sounds, prompts, glow, solidKeeps = 0, 0, 0, 0, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d.Material == roblox.Enum.Material.Neon then glow += 1 end
			if d.Name == bowl.Keeps and (d.CanCollide or d.CanQuery) then solidKeeps += 1 end
		elseif d.ClassName == "Sound" then sounds += 1
		elseif d.ClassName == "ProximityPrompt" then prompts += 1
		elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" or d.ClassName == "SurfaceLight" or d.ClassName == "ParticleEmitter"
			or d.ClassName == "Beam" or d.ClassName == "Fire" or d.ClassName == "Smoke" then glow += 1 end
	end
	check(id .. ": every row, one prompt, no sound, nothing that glows", parts == #bowl.Parts and prompts == 1 and sounds == 0 and glow == 0,
		string.format("%d %d %d %d", parts, prompts, sounds, glow))
	check(id .. ": what the bowl holds is not solid", solidKeeps == 0)
	check(id .. ": streams atomically, tagged with its id", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic
		and model:HasTag(Kit.Tag) and model:GetAttribute(Kit.SiteAttribute) == id)
	local prompt = promptOf(id)
	check(id .. ": the prompt sits on the bowl", prompt ~= nil and prompt.Parent.Name == Kit.Prop and prompt.ActionText == Kit.Action
		and prompt.ObjectText == Kit.Object and prompt.MaxActivationDistance == Kit.TouchDistance and prompt.HoldDuration == 0)
	local bowlPart = model:FindFirstChild(Kit.Prop)

	-- Refusals change nothing.
	local before, pubBefore = recorded, publishes
	stand(pa, bowl.Site, 0, -(Kit.TouchDistance + 8))
	check(id .. ": from too far a touch does nothing", Service.Touch(pa, id) == "TooFar" and recorded == before and publishes == pubBefore
		and (noteOf(pa)) == nil)
	stand(pa, bowl.Site, 0, -4)
	check(id .. ": the bowl is in reach from the front", (pa.Root.Position - bowlPart.Position).Magnitude <= Kit.TouchDistance)
	local screen = I.new("Part")
	screen.Name = "TestScreen"
	screen.Size = Vector3.new(6, 8, 0.5)
	screen.CFrame = frameOf(bowl.Site) * CFrame.new(0, 3, -2.6)
	screen.Anchored = true
	screen.Parent = map
	check(id .. ": through a wall a touch is refused", Service.Touch(pa, id) == "Blocked" and recorded == before and (noteOf(pa)) == nil)
	screen:Destroy()
	clock += 1
	check(id .. ": the ray is cast for the check", rays > 0)

	-- The first touch, as a player's own trigger arrives.
	local savedBefore = data["Player_" .. A]
	prompt.Triggered:Fire(pa)
	local savedAfter = data["Player_" .. A]
	check(id .. ": the first touch saves the flag once", store:Souls(A).world.discoveries[id] == true and recorded == before + 1
		and sessions[A].Discoveries[id] == true)
	check(id .. ": the first touch saves the flag and 60 Essence in one revision", savedAfter.revision == savedBefore.revision + 1
		and savedAfter.profile.souls.world.discoveries[id] == true and savedAfter.profile.qiEssence == savedBefore.profile.qiEssence + 60)
	check(id .. ": the flag is published to the player", publishes == pubBefore + 1 and has("," .. published[A] .. ",", "," .. id .. ","))
	local note, title, line = noteOf(pa)
	check(id .. ": the line shows on a card to that player only", note ~= nil and note.ClassName == "BillboardGui" and line ~= nil
		and line.Text == bowl.Line and title ~= nil and title.Text == bowl.Name and (noteOf(pb)) == nil)
	check(id .. ": a press at once again is refused by the repeat guard", Service.Touch(pa, id) == "Busy" and recorded == before + 1)
	clock += 1
	check(id .. ": a later touch is Known and saves nothing", Service.Touch(pa, id) == "Known" and recorded == before + 1
		and publishes == pubBefore + 1)
	check(id .. ": the line shows again on a later touch", (select(3, noteOf(pa))) ~= nil and (select(3, noteOf(pa))).Text == bowl.Line)
	check(id .. ": a repeat adds no Essence or revision", store:Souls(A).essence == essenceA + n * 60
		and sessions[A].Unbanked == 0 and data["Player_" .. A].revision == savedAfter.revision)
	clock += 1
end
check("three flags saved for the toucher", (function()
	local found = store:Souls(A).world.discoveries
	for id in EXPECTED do
		if found[id] ~= true then return false end
	end
	return recorded == 3
end)())
check("the other player has none", (function()
	local found = store:Souls(B2).world.discoveries or {}
	for id in EXPECTED do
		if found[id] then return false end
	end
	return store:Souls(B2).essence == essenceB
end)())
check("the Interact key beside a bowl is acknowledged", (function()
	local part = Service.Model(Kit.Bowls[3].Id):FindFirstChild(Kit.Prop)
	return #interactables == 1 and interactables[1](A, part.Position) == true and interactables[1](A, part.Position + Vector3.new(0, 0, 60)) == nil
end)())
check("an unknown bowl is refused", Service.Touch(pa, "NoSuchBowl") == "NoSite")

-- The second player reads the same bowl for their own flag.
do
	local bowl = Kit.Bowls[3]
	stand(pb, bowl.Site, 0, -4)
	local n = recorded
	check("a second player's touch saves their own flag and 60 Essence", Service.Touch(pb, bowl.Id) == "Read" and recorded == n + 1
		and store:Souls(B2).world.discoveries[bowl.Id] == true and store:Souls(B2).essence == essenceB + 60)
	away(pb, 0, 0)
end

-- A player whose session is still loading: nothing is saved, nothing shows.
do
	local pc = newPlayer(5303)
	assert(store:Load(5303))
	local bowl = Kit.byId("BowlMemoryYun")
	stand(pc, bowl.Site, 0, -4)
	clock += 1
	local n = recorded
	check("without a session a touch saves nothing", Service.Touch(pc, bowl.Id) == "NoSession" and recorded == n
		and not (store:Souls(5303).world.discoveries or {})[bowl.Id] and (noteOf(pc)) == nil)
	away(pc, 0, 0)
end
-- M5-05 persistence across a refused save, a legacy discovery and a fresh store load.
do
	local bowl = Kit.Bowls[1]
	stand(pb, bowl.Site, 0, -4)
	local before = data["Player_" .. B2]
	local pubBefore = publishes
	refuseSave = true
	Service.Touch(pb, bowl.Id)
	refuseSave = false
	check("a refused discovery save leaves the persisted flag and balance untouched", saveOk == false and data["Player_" .. B2] == before
		and not before.profile.souls.world.discoveries[bowl.Id] and before.profile.qiEssence == essenceB + 60)
	check("a refused discovery save leaves the cached and published state untouched", not store:Souls(B2).world.discoveries[bowl.Id]
		and store:Souls(B2).essence == before.profile.qiEssence and not sessions[B2].Discoveries[bowl.Id] and publishes == pubBefore)
	clock += 1
	check("a later touch after refusal saves both together", Service.Touch(pb, bowl.Id) == "Read"
		and store:Souls(B2).world.discoveries[bowl.Id] == true and store:Souls(B2).essence == before.profile.qiEssence + 60)
	away(pb, 0, 0)
end
do
	local legacy = newPlayer(5304)
	local bowl = Kit.Bowls[1]
	assert(store:Load(legacy.UserId))
	assert(store:RecordDiscovery(legacy.UserId, bowl.Id))
	join(legacy.UserId)
	stand(legacy, bowl.Site, 0, -4)
	local before = data["Player_" .. legacy.UserId]
	check("a legacy discovery reads as Known without back pay", Service.Touch(legacy, bowl.Id) == "Known"
		and data["Player_" .. legacy.UserId] == before)
	away(legacy, 0, 0)
end
assert(store:Release(A))
store = newStore("bowlmemories-rejoin")
assert(store:Load(A))
sessions[A] = nil
join(A)
check("after a rejoin the three flags stand", (function()
	local found = sessions[A].Discoveries
	for id in EXPECTED do
		if not found[id] then return false end
	end
	return true
end)())
local savedOnRejoin = data["Player_" .. A]
for _, bowl in Kit.Bowls do
	stand(pa, bowl.Site, 0, -4)
	clock += 1
	check(bowl.Id .. ": a rejoin reads as Known with the original payment", Service.Touch(pa, bowl.Id) == "Known"
		and store:Souls(A).essence == essenceA + 180 and data["Player_" .. A] == savedOnRejoin)
end

-- Streaming: taken down a minute after the last player leaves, notes closed.
local lastModel = Service.Model(Kit.Bowls[3].Id)
away(pa, 0, 0)
task.wait(0.6)
check("walking off closes the note", (noteOf(pa)) == nil)
check("bowls stay up while their idle time runs", Service.Model(Kit.Bowls[3].Id) ~= nil)
clock += Kit.UnloadAfter + 1
task.wait(0.6)
check("every bowl is taken down a minute after the last player leaves", (function()
	for _, bowl in Kit.Bowls do
		if Service.Model(bowl.Id) ~= nil then return false end
	end
	return lastModel.Parent == nil
end)())
check("a player who leaves the game is forgotten", (function()
	for _, fn in removing do fn(pa) end
	return true
end)())
Service.Destroy()
check("stopping releases the Interact handler and the leave hook", #interactables == 0 and #removing == 0)
-- A restart runs one sweep loop, not two: one stand-in player near a bowl raises it once.
Service.Start()
stand(pa, Kit.Bowls[1].Site, 0, -9)
task.wait(0.6)
check("a restarted service raises the bowl again", Service.Model(Kit.Bowls[1].Id) ~= nil)
Service.Destroy()
check("stopping takes every bowl down", Service.Model(Kit.Bowls[1].Id) == nil)
check("no sweep warned", warnings == 0, warnings)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps BowlMemories", has(project, '"BowlMemories": {\n            "$path": "src/shared/BowlMemories.luau"'))
check("default.project.json maps BowlMemoryService", has(project, '"BowlMemoryService": {\n            "$path": "src/server/Services/BowlMemoryService.luau"'))
check("default.project.json maps the starter Script", has(project, '"BowlMemories": {\n          "$path": "src/server/BowlMemories.server.luau"'))
local starter = read(starterPath)
check("the starter waits for the server to be ready, then starts the service in a pcall", has(starter, "Config.Names.ReadyAttribute")
	and has(starter, "GetAttributeChangedSignal") and has(starter, "WaitForChild(\"BowlMemoryService\"") and has(starter, "pcall(function()") and has(starter, "Service.Start()"))
check("the starter stops the service on shutdown", has(starter, "BindToClose") and has(starter, "Service.Destroy"))
check("Bootstrap is not touched for the bowls", not has(read("src/server/Bootstrap.server.luau"), "BowlMemory"))
check("each bowl saves its reward through ReadPaidFind without a gate", has(serviceSource, "WorldService.ReadPaidFind(player.UserId, bowl.Id, Kit.Essence)"))
check("the server checks line of sight with a raycast", has(serviceSource, "Workspace:Raycast(") and has(serviceSource, "RaycastParams.new()"))
check("no new remote, separate grant or combat rule", not has(serviceSource, "RemoteEvent") and not has(serviceSource, "RemoteFunction")
	and not has(serviceSource, "GrantEssence") and not has(serviceSource, "Unbanked") and not has(serviceSource, "CombatRules"))
check("the service makes nothing that flashes or sounds (no tweens, Neon, lights, particles, sounds, random)",
	not has(serviceSource, "TweenService") and not has(serviceSource, "Neon") and not has(serviceSource, "Light")
	and not has(serviceSource, "ParticleEmitter") and not has(serviceSource, "Sound") and not has(serviceSource, "math.random")
	and not has(serviceSource, "Flicker"))
check("modern Luau: the task library only", not string.find(serviceSource, "[^%.%w]wait%(") and not string.find(serviceSource, "[^%.%w]spawn%(")
	and not string.find(starter, "[^%.%w]wait%(") and not string.find(starter, "[^%.%w]spawn%("))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
check("no DataStore is opened", not has(serviceSource, "DataStoreService") and not has(read("src/shared/BowlMemories.luau"), "DataStore")
	and not has(starter, "DataStore"))
check("the Play probe exists", exists("tools/probes/m5_03_bowls.luau"))

do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the bowl note must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Kit.TouchDistance + NOTE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/BowlMemoryService.luau")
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
	check("the bowl note is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

print(string.format("bowl memories: %d bowls, %d parts in all, 0 sounds; %d passed, %d failed", #Kit.Bowls, totalParts, passed, failed))
if failed > 0 then
	process.exit(1)
end
