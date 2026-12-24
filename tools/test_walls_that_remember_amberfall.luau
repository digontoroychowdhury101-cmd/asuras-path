--!nonstrict
-- Expansion card M3-07, "Walls that remember: the Wardens' cord store in Amberfall Ravine" (template T2 on the M3-01 kit).
-- The offline half of its acceptance, on the real kit, HiddenWallService, WorldService.ReadFind and ProfileStore:
--   1. one new row AmberfallHiddenRoom in the GoldenRavine region, its id unique, at most 60 parts, one steady light (the
--      candle), the kit's draught, nothing Neon, no particles or tweens; M3-01's three rows are unchanged;
--   2. the site: level ground 45 to 60 studs off an Amberfall road, the front facing it, 290 studs from every altar, 120
--      from every landmark, POI, arena, river, egg, notice, crow post, bowl memory, odd corner, cleared-ground scene and
--      other wall, 300 from the Wardens' cliff monastery footprint, the guards in GuardRoster and the robber-crew camps.
--      Dressing: every spot beside an Amberfall road has grass, ferns or trees within 120 studs, so this checks what
--      M3-01 checks (no placement stands on the plinth), with a wider gap. A ray from every spot outside the shell to
--      the find is blocked;
--   3. hits come from the Whiff event only; three open the wall for the striker, it stays open, and others see the seal;
--   4. opening saves the id once through ReadFind and pays nothing; a second opening saves nothing;
--   5. the reading: the title and three one-sentence lines, plain, none explaining the seventh vow or naming a sovereign;
--   6. the fair clue: the row's optional Clue, a roadside notice beside a G4 road 300 or more studs from the wall, on
--      level ground clear of the same keep-outs at notice distances, with one plain line that hints and does not tell;
--      HiddenWallService builds it from the row with the wall, and M3-01's three walls (no Clue) build exactly as before;
--   7. a log-off after two hits loses nothing already saved, and hits do not carry across a rejoin.
-- The Play probe is tools/probes/m3_07_wall.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_walls_that_remember_amberfall.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/HiddenWalls")
local Layout = require("../src/shared/LandmarkLayout")
local Eggs = require("../src/shared/EasterEggs")
local Birds = require("../src/shared/WitnessBirds")
local Bowls = require("../src/shared/BowlMemories")
local Corners = require("../src/shared/OddCorners")
local Cleared = require("../src/shared/ClearedGround")
local Guards = require("../src/shared/GuardRoster")
local Crews = require("../src/shared/RobberCrews")
local Tomb = require("../src/shared/GraveRobberCamp")
local Toll = require("../src/shared/SaltRoadCamp")
local Catalog = require("../src/shared/NarrativeCatalog")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local ID = "AmberfallHiddenRoom"
local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function finish()
	print(string.format("walls that remember, Amberfall: %d passed, %d failed", passed, failed))
	if failed > 0 then
		process.exit(1)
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
local function boxDist(x: number, z: number, x0: number, x1: number, z0: number, z1: number): number
	local dx = math.max(x0 - x, 0, x - x1)
	local dz = math.max(z0 - z, 0, z - z1)
	return math.sqrt(dx * dx + dz * dz)
end

-------------------------------------------------------------------------------------------------
-- 1. The row, on the M3-01 kit; M3-01's own rows unchanged
-------------------------------------------------------------------------------------------------
local wall = Kit.byId(ID)
check("the kit holds four walls", #Kit.Walls == 4, #Kit.Walls)
check("the AmberfallHiddenRoom row exists", wall ~= nil)
if not wall then
	finish()
	return
end
check("it is the last row (the M3-01 rows keep their places)", Kit.Walls[4] == wall)
check("its region is GoldenRavine", wall.Region == "GoldenRavine" and Overworld.Regions.GoldenRavine ~= nil)
check("the id is a save identifier", string.match(wall.Id, "^[%w_]+$") ~= nil and #wall.Id <= 64)
do -- the id doubles as its discovery: no other find, flag or row uses it
	local others: { [string]: string } = {}
	local function reserve(id: any, owner: string)
		if type(id) == "string" then others[id] = owner end
	end
	for _, poi in Overworld.POIs do reserve(poi.Id, "POI") end
	for _, set in { Overworld.Landmarks, Overworld.Caches, Overworld.Lore, Overworld.Minibosses } do
		for id in set do reserve(id, "Overworld") end
	end
	for id in Catalog.Lore do reserve(id, "tablet") end
	for _, egg in Eggs.Eggs do reserve(egg.Id, "EasterEggs") end
	for _, crow in Birds.Crows do reserve(crow.Id, "WitnessBirds"); reserve(crow.Story, "WitnessBirds") end
	for _, story in Birds.Stories do reserve(story.Id, "WitnessBirds") end
	for _, bowl in Bowls.Bowls do reserve(bowl.Id, "BowlMemories") end
	for _, room in Corners.Rooms do reserve(room.Id, "OddCorners") end
	for _, scene in Cleared.Scenes do reserve(scene.Id, "ClearedGround"); reserve(scene.Flag, "ClearedGround") end
	for _, region in Crews.Regions do reserve(region.Discovery, "RobberCrews") end
	for _, camp in { Tomb, Toll } do reserve(camp.Discovery, camp.Id) end
	local count = 0
	for _, other in Kit.Walls do
		if other.Id == wall.Id then count += 1 end
	end
	check("the id is unique among the walls", count == 1 and Kit.byId(ID) == wall)
	check("the id is not another find's id or flag", others[ID] == nil, others[ID])
end
check("the display text says Amberfall Ravine, never the region id", (function()
	local all = { wall.Name, wall.Why, wall.Prop.Title, wall.Prop.Object }
	for _, line in wall.Prop.Lines do table.insert(all, line) end
	for _, text in all do
		if has(text, "GoldenRavine") or has(string.lower(text), "golden ravine") then return false end
	end
	return has(wall.Why, "Amberfall Ravine")
end)())
-- M3-01's walls: ids, sites, titles and lines exactly as M3-01 left them.
local M301 = {
	{ "BellwoodHiddenRoom", "Forest", -2790.6, -2204.2, 142.96, 51.91, "Founders' tally", 3 },
	{ "SaltreachHiddenRoom", "AridBasin", -8626.2, -1915.8, 151.6, -100.05, "Weigher's slate", 2 },
	{ "FrostmereHiddenRoom", "Snowfields", -3748.6, -6042.2, 581, 51.04, "Chapter roll, lake post", 2 },
}
for i, row in M301 do
	local w = Kit.Walls[i]
	check("M3-01 wall " .. row[1] .. " is unchanged", w ~= nil and w.Id == row[1] and w.Region == row[2] and w.X == row[3]
		and w.Z == row[4] and w.Floor == row[5] and w.Yaw == row[6] and w.Prop.Title == row[7] and #w.Prop.Lines == row[8])
end
check("M3-01's first lines are unchanged", Kit.Walls[1].Prop.Lines[3] == "Its mould stays in here. Do not recast it."
	and Kit.Walls[2].Prop.Lines[1] == "Light set for selling to the caravans. Heavy set for buying from the diggers."
	and Kit.Walls[3].Prop.Lines[2] == "The fourth wore no cord. Buried with the others all the same.")

-- Budget, light, sound, look.
local rows = Kit.partsOf(wall)
check("shell and room together within 60 parts", #rows <= 60 and Kit.MaxParts == 60 and #rows == #Kit.Shell + #wall.Room, #rows)
local MATERIALS = { Slate = true, Grass = true, Sandstone = true, Salt = true, Basalt = true, Snow = true, Wood = true, Metal = true,
	Fabric = true, SmoothPlastic = true }
local names: { [string]: any } = {}
local props, candles = 0, 0
for _, row in rows do
	names[row.Name] = names[row.Name] or row
	local colorKey, material = Kit.look(wall, row)
	check(row.Name .. ": colour and material are known, nothing Neon", Kit.Colors[colorKey] ~= nil and MATERIALS[material] == true
		and material ~= "Neon", material)
	check(row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
	check(row.Name .. ": a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
	if row.Role == "Prop" then props += 1 end
	if row.Name == "Candle" then candles += 1 end
end
for _, row in wall.Room do
	check(row.Name .. ": inside the room", math.abs(row.At[1]) <= 3.95 and math.abs(row.At[3]) <= 3.95 and row.At[2] >= 0 and row.At[2] <= 7)
	check(row.Name .. ": a room row (dress or the find), never shell, seal or crack", row.Role == "Dress" or row.Role == "Prop")
end
check("exactly one find in the room", props == 1, props)
local find = names[wall.Prop.Part]
check("the find's row is the prop, at the back of the room", find ~= nil and find.Role == "Prop" and find.At[3] >= 1.5)
check("the prompt cannot be reached from the front", find ~= nil and find.At[3] - (Kit.Front - 1) > Kit.ReadDistance + 2)
check("one steady light, on the one candle, dim", candles == 1 and wall.Light.On == "Candle" and wall.Light.Brightness <= 1
	and wall.Light.Range <= 12 and names.Candle.Color == "Wax")
check("one sound: the kit's draught on the low crack", wall.Sound.Name == "Draught" and wall.Sound.Key == "Wind"
	and wall.Sound.On == "CrackLow" and wall.Sound.Volume == 0.085 and wall.Sound.Reach == 16 and Kit.MaxSounds == 1)
do -- the row's source: no particles, tweens, Neon or flicker
	local source = read("src/shared/HiddenWalls.luau")
	local first = string.find(source, "Id = \"" .. ID .. "\"", 1, true)
	local block = if first then string.sub(source, first, (string.find(source, "\n\t},\n", first, true) or #source)) else ""
	check("the row's source is found", #block > 200)
	for _, word in { "Neon", "Particle", "Tween", "Flicker", "math.random", "Beam", "Fire", "Sparkles" } do
		check("the row makes nothing that flashes (" .. word .. ")", not has(block, word))
	end
end
-- The paints match the ground it stands on (Amberfall's sandstone).
check("the shell is Amberfall sandstone", wall.Paints.Stone.Material == "Sandstone" and wall.Paints.Base.Material == "Sandstone"
	and wall.Paints.Dark.Color == "Seam")

-------------------------------------------------------------------------------------------------
-- 2. The site against the real data
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local x, z = wall.X, wall.Z
local b = Overworld.Regions.GoldenRavine.Bounds
check("inside Amberfall Ravine's box, clear of the border bands", math.abs(x - b.Center.X) <= b.Size.X / 2 - 220
	and math.abs(z - b.Center.Z) <= b.Size.Z / 2 - 220)
check("Amberfall Ravine owns the spot", Overworld.regionAt(x, wall.Y + 2, z) == "GoldenRavine")
check("Y is heightAt", math.abs(Overworld.heightAt(x, z) - wall.Y) < 0.05, Overworld.heightAt(x, z))
check("walkable, far from the world's edge", Overworld.edgeInset(x, z) >= 80)
local _, material = Overworld.surfaceAt(x, z)
check("built ground, not water", material ~= "Water" and wall.Y > Overworld.Frame.WaterY + 20, material)
do -- level ground under the plinth; the plinth is seated in it
	local lo, hi, wet = math.huge, -math.huge, false
	for i = -3, 3 do
		for j = -3, 3 do
			local wx, wz = Kit.toWorld(wall, i * Kit.PlinthHalf / 3, j * Kit.PlinthHalf / 3)
			local h, roadW, channelW, chasmW = Overworld.sampleAt(wx, wz)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet = wet or roadW > 0 or channelW > 0 or chasmW > 0
		end
	end
	check("no road, channel or chasm under the plinth", not wet)
	check("the ground under the plinth is level (1.2 studs at most)", hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check("the floor stands just above the highest written ground", wall.Floor - top >= Kit.FloorPad - 0.05
		and wall.Floor - top <= Kit.FloorPad + 0.3, wall.Floor - top)
	check("the plinth sinks at least a stud into the lowest ground", wall.Floor - 4 <= lo + Kit.FloorLift - 1)
end
local function nearestRoad(px: number, pz: number): (number, number, number, string)
	local best, bx, bz, key = math.huge, 0, 0, ""
	for _, r in D.Roads do
		for k = 2, #r.Points do
			local a, c = r.Points[k - 1], r.Points[k]
			local d, qx, qz = segDist(px, pz, a[1], a[2], c[1], c[2])
			if d < best then best, bx, bz, key = d, qx, qz, r.A .. ">" .. r.B end
		end
	end
	return best, bx, bz, key
end
local roadGap, rx, rz, roadKey = nearestRoad(x, z)
check("the named road is the nearest", roadKey == wall.Road, roadKey)
check("the road is an Amberfall road", (function()
	for _, r in D.Roads do
		if r.A .. ">" .. r.B == wall.Road then
			local mid = r.Points[math.floor(#r.Points / 2) + 1]
			return Overworld.regionAt(mid[1], Overworld.heightAt(mid[1], mid[2]) + 2, mid[2]) == "GoldenRavine"
		end
	end
	return false
end)())
check("45 to 60 studs off the road", roadGap >= 45 and roadGap <= 60, roadGap)
do
	local fx, fz = Kit.toWorld(wall, 0, -1)
	local facing = ((fx - x) * (rx - x) + (fz - z) * (rz - z)) / roadGap
	check("the cracked front faces the road", facing >= math.cos(math.rad(10)), facing)
	local steps, worst, prev = math.max(8, math.floor(roadGap / 4)), 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local t = i / steps
		local h = Overworld.heightAt(rx + (x - rx) * t, rz + (z - rz) * t)
		worst = math.max(worst, math.abs(h - prev) / (roadGap / steps))
		prev = h
	end
	check("a gentle walk from the road (grade under 0.45)", worst <= 0.45, worst)
end

-- Keep-outs, each with the card's distance.
local REACH = Kit.PlinthHalf * math.sqrt(2)
local function far(name: string, px: number, pz: number, need: number)
	local d = dist(x, z, px, pz)
	check(string.format("%s: %d studs or more", name, need), d >= need, string.format("%.1f", d))
end
for id, a in Overworld.Altars do far("altar " .. id, a.Placement.X, a.Placement.Z, 290) end
for id, l in Overworld.Landmarks do far("landmark " .. id, l.Position.X, l.Position.Z, 250) end -- M3-01's own 250 is wider
for id, lm in Layout.Landmarks do
	local t = lm.TerrainBox
	if t then
		check("landmark build " .. id .. ": 120 studs or more", boxDist(x, z, t.X0, t.X1, t.Z0, t.Z1) >= 120,
			string.format("%.1f", boxDist(x, z, t.X0, t.X1, t.Z0, t.Z1)))
	end
end
for _, p in Overworld.POIs do far("POI " .. p.Id, p.Position.X, p.Position.Z, 120) end
for id, n in Overworld.Nodes do far("node " .. id, n.Position.X, n.Position.Z, 90) end
for _, s in Overworld.EncounterSpots do far("encounter " .. s.Spawn, s.Placement.X, s.Placement.Z, 140) end
for _, set in { Overworld.Caches, Overworld.Lore } do
	for id, c in set do far("find " .. id, c.Position.X, c.Position.Z, 90) end
end
for id, c in Overworld.Rings do far("ring " .. id, c.X, c.Z, 100) end
local function arena(name: string, center: any, size: any, pad: number)
	local d = boxDist(x, z, center.X - size.X / 2, center.X + size.X / 2, center.Z - size.Z / 2, center.Z + size.Z / 2)
	check(string.format("arena %s: %d studs or more", name, pad), d >= pad, string.format("%.1f", d))
end
for id, ra in Overworld.ReservedArenas do arena(id, ra.Arena.Center, ra.Arena.Size, 120) end
arena("the summit barrier", Overworld.Barrier.Arena.Center, Overworld.Barrier.Arena.Size, 500)
local shen = Overworld.shenLake()
arena("Shen's lake", shen.Arena.Center, shen.Arena.Size, 300)
far("Training", Overworld.Training.Placement.X, Overworld.Training.Placement.Z, 250)
far("Vesperhold", Overworld.Vesperhold.X, Overworld.Vesperhold.Z, 650)
for _, rv in Overworld.TerrainDef.Rivers do
	local near = math.huge
	for k = 2, #rv.Points do
		local a, c = rv.Points[k - 1], rv.Points[k]
		near = math.min(near, (segDist(x, z, a[1], a[2], c[1], c[2])))
	end
	local need = math.max(rv.Width / 2 + 120, rv.Width / 2 + rv.Bank + 40)
	check("river " .. rv.Id .. ": 120 studs or more from its water and clear of its banks", near >= need, string.format("%.1f", near))
end
for _, p in D.Pads do
	check("clear of pad " .. tostring(p.Id), dist(x, z, p.X, p.Z) >= p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + REACH + 10)
end
local B = Overworld.Blockout
for _, items in { B.Bridges, B.Ramps, B.Lifts } do
	for _, s in items do
		local d = segDist(x, z, s.A.X, s.A.Z, s.B.X, s.B.Z)
		check("clear of " .. tostring(s.Id), d >= (if s.Width then s.Width / 2 + 50 else 60), d)
	end
end
for _, s in B.Shelters do far("shelter " .. tostring(s.Id), s.X, s.Z, math.max(s.W, s.D) / 2 + 40) end
for _, s in B.Portals do far("portal " .. tostring(s.Id), s.X, s.Z, 80) end
-- The expansion's sites.
local counts = { eggs = 0, crows = 0, bowls = 0, corners = 0, notices = 0, scenes = 0, walls = 0 }
for _, s in Eggs.sites() do far("egg or notice " .. s.Id, s.Site.X, s.Site.Z, 120); counts.eggs += 1 end
for _, c in Birds.Crows do far("crow post " .. c.Id, c.Site.X, c.Site.Z, 120); counts.crows += 1 end
for _, bw in Bowls.Bowls do far("bowl memory " .. bw.Id, bw.Site.X, bw.Site.Z, 120); counts.bowls += 1 end
for _, room in Corners.Rooms do
	far("odd corner " .. room.Id, room.Site.X, room.Site.Z, 120)
	counts.corners += 1
	if room.Notice then
		far("notice " .. room.Id, room.Notice.X, room.Notice.Z, 120)
		counts.notices += 1
	end
end
for _, scene in Cleared.Scenes do
	far("cleared-ground scene " .. scene.Id, scene.Site.X, scene.Site.Z, 120)
	for _, g in scene.Groups do
		local gx, gz = Cleared.groupAt(scene, g)
		far("cleared-ground group " .. scene.Id .. "/" .. g.Name, gx, gz, 120)
	end
	counts.scenes += 1
end
for _, other in Kit.Walls do
	if other ~= wall then
		far("hidden wall " .. other.Id .. " (and one streams at a time)", other.X, other.Z, math.max(120, 2 * Kit.Activate + 1))
		counts.walls += 1
	end
end
check("every expansion site list was read", counts.eggs >= 10 and counts.crows >= 8 and counts.bowls >= 3 and counts.corners >= 6
	and counts.notices >= 3 and counts.scenes >= 3 and counts.walls == 3,
	string.format("%d %d %d %d %d %d %d", counts.eggs, counts.crows, counts.bowls, counts.corners, counts.notices, counts.scenes, counts.walls))
do -- the quest bell
	local qx, qz = read("src/shared/QuestRules.luau"):match("Quest%.Bell = Vector3%.new%(([%-%d%.]+), [%-%d%.]+, ([%-%d%.]+)%)")
	check("the quest bell's spot is read", qx ~= nil and qz ~= nil)
	far("the quest bell", tonumber(qx) :: number, tonumber(qz) :: number, 120)
end
-- The Wardens' cliff monastery: 300 studs from its landmark footprint (its terrain box and its landmark circle).
do
	local mon = Layout.Landmarks.AmberfallMonastery
	check("the Wardens' cliff monastery is in the layout", mon ~= nil and mon.Region == "GoldenRavine" and mon.TerrainBox ~= nil)
	local t = mon.TerrainBox
	local d = boxDist(x, z, t.X0, t.X1, t.Z0, t.Z1)
	check("the Wardens' cliff monastery footprint: 300 studs or more", d >= 300, string.format("%.1f", d))
	local o = mon.Origin
	check("the monastery's landmark circle: 300 studs or more past its radius", dist(x, z, o.X, o.Z) - mon.FootprintRadius >= 300,
		string.format("%.1f", dist(x, z, o.X, o.Z) - mon.FootprintRadius))
	local cliff = Overworld.Landmarks.CliffMonastery
	far("the CliffMonastery landmark", cliff.Position.X, cliff.Position.Z, 300)
end
-- GuardRoster: every guard, built (its placement and crew) or planned (its named area's anchors, as test_witness_birds_second).
local guardAnchors: { any } = {} -- reused by the notice's checks
do
	local nodes = Overworld.Nodes
	local lake = Overworld.TerrainDef.FrozenLake
	local forecourt = Catalog.NPCs.Gravedigger
	local planned = {
		CrackedBellCaptain = { nodes.Altar_BellTerrace.Position },
		SwornGatekeeper = { nodes.Altar_MonasteryGate.Position, Layout.Landmarks.Bellwood.Origin },
		BridgeSentinel = { nodes.G3_Crossing.Position, Layout.Landmarks.AmberfallBridge.Origin },
		CliffBellRinger = { nodes.G5_MonasteryRim.Position, Layout.Landmarks.AmberfallMonastery.Origin },
		CisternThiefMaster = { Overworld.TerrainDef.Pad.Cistern },
		OssuaryWarden = { forecourt, Catalog.NPCs.ChapterDigger },
		FrozenFisher = { nodes.S4_LakeMargin.Position, lake },
		GraveRobberDigBoss = { forecourt, Overworld.Vesperhold },
		CharnelKeeper = { Overworld.Vesperhold },
		ChapterExile = { Overworld.Vesperhold },
		GraveRobberCrew = { Overworld.Vesperhold },
		ChainedRockBrute = { nodes.M4_ThousandSteps.Position },
	}
	local seen = 0
	for _, g in Guards.Guards do
		local mob = Overworld.Minibosses[g.Id]
		local anchors = if mob then { mob.Placement } else planned[g.Id]
		check("guard " .. g.Id .. " has keep-out anchors", anchors ~= nil and #anchors > 0)
		for _, at in anchors or {} do
			far("guard " .. g.Id, at.X, at.Z, 300)
			table.insert(guardAnchors, { Name = g.Id, X = at.X, Z = at.Z })
		end
		if mob then
			for _, member in mob.Crew or {} do
				far("guard crew " .. member.Spawn, member.Placement.X, member.Placement.Z, 300)
				table.insert(guardAnchors, { Name = member.Spawn, X = member.Placement.X, Z = member.Placement.Z })
			end
		end
		seen += 1
	end
	for id, mob in Overworld.Minibosses do
		far("miniboss " .. id, mob.Placement.X, mob.Placement.Z, 300)
		table.insert(guardAnchors, { Name = id, X = mob.Placement.X, Z = mob.Placement.Z })
	end
	check("the roster was read, with its two Amberfall guards", seen >= 12 and planned.BridgeSentinel ~= nil and planned.CliffBellRinger ~= nil)
end
-- RobberCrews: every crew camp site and its homes, and the two fixed camps.
do
	local sites = 0
	for _, region in Crews.Regions do
		for _, site in region.Sites do
			far("crew camp " .. site.Id, site.X, site.Z, 300)
			for _, home in Crews.homes(site) do far("crew home " .. site.Id .. "/" .. home.Mob, home.X, home.Z, 300) end
			sites += 1
		end
	end
	check("the crew camp sites were read", sites >= 4, sites)
	far("the grave-robber camp", Tomb.Frame.X, Tomb.Frame.Z, 300)
	far("the salt-road camp", Toll.Frame.X, Toll.Frame.Z, 300)
end
-- Dressing: nothing stands on the plinth or crowds its front.
local dressingAll: { any } = {} -- reused by the notice's checks
do
	local plans = 0
	local worst, by = math.huge, ""
	local function scan(list: { any }, pieces: any)
		plans += 1
		for _, q in list do
			local spec = pieces[q.Piece]
			local r = 12
			if spec and spec.Radius then
				r = spec.Radius * (q.Scale or 1)
			elseif spec and spec.Size then
				r = 0.5 * math.sqrt(spec.Size[1] ^ 2 + spec.Size[3] ^ 2) * (q.Scale or 1)
			end
			table.insert(dressingAll, { X = q.X, Z = q.Z, R = r, Id = tostring(q.Id) })
			local gap = dist(x, z, q.X, q.Z) - r - REACH
			if gap < worst then worst, by = gap, tostring(q.Id) end
		end
	end
	scan(Slice.build().Placements, Slice.Pieces)
	for _, region in Biome.Order do scan(Biome.plan(region).Placements, Biome.Pieces) end
	check("every dressing plan was read, Amberfall's among them", plans >= 5 and table.find(Biome.Order, "GoldenRavine") ~= nil, plans)
	check("no dressing placement stands on the wall (4 studs clear)", worst >= 4, string.format("%.1f by %s", worst, by))
end

-- A ray from every spot outside the shell to the find is blocked (the seal closed, as every other player sees it).
do
	local solids = {}
	local turned = false
	for _, row in Kit.Shell do
		if row.Solid and (row.Role == "Shell" or row.Role == "Seal") then
			turned = turned or row.Turn ~= nil
			table.insert(solids, {
				Lo = { row.At[1] - row.Size[1] / 2, row.At[2] - row.Size[2] / 2, row.At[3] - row.Size[3] / 2 },
				Hi = { row.At[1] + row.Size[1] / 2, row.At[2] + row.Size[2] / 2, row.At[3] + row.Size[3] / 2 },
			})
		end
	end
	check("the solid shell and seal are axis-aligned blocks", not turned and #solids >= 15)
	local function inside(p: { number }): boolean
		for _, s in solids do
			if p[1] > s.Lo[1] and p[1] < s.Hi[1] and p[2] > s.Lo[2] and p[2] < s.Hi[2] and p[3] > s.Lo[3] and p[3] < s.Hi[3] then
				return true
			end
		end
		return math.abs(p[1]) < 4 and math.abs(p[3]) < 4 and p[2] > 0 and p[2] < 7 -- the room itself
	end
	local function hits(p: { number }, q: { number }): boolean
		for _, s in solids do
			local t0, t1 = 0, 1
			local ok = true
			for k = 1, 3 do
				local d = q[k] - p[k]
				if math.abs(d) < 1e-9 then
					if p[k] < s.Lo[k] or p[k] > s.Hi[k] then ok = false; break end
				else
					local a, c = (s.Lo[k] - p[k]) / d, (s.Hi[k] - p[k]) / d
					if a > c then a, c = c, a end
					t0, t1 = math.max(t0, a), math.min(t1, c)
					if t0 > t1 then ok = false; break end
				end
			end
			if ok then return true end
		end
		return false
	end
	local targets = {}
	if find then
		check("the find is an unturned block, so its corners are its own", find.Turn == nil)
		table.insert(targets, find.At)
		for _, sx in { -0.45, 0.45 } do
			for _, sy in { -0.45, 0.45 } do
				for _, sz in { -0.45, 0.45 } do
					table.insert(targets, { find.At[1] + sx * find.Size[1], find.At[2] + sy * find.Size[2], find.At[3] + sz * find.Size[3] })
				end
			end
		end
	end
	local spots, open, example = 0, 0, ""
	local function try(p: { number })
		if p[2] < 0.05 or inside(p) then return end
		spots += 1
		for _, t in targets do
			if not hits(p, t) then
				open += 1
				example = string.format("(%.1f, %.1f, %.1f)", p[1], p[2], p[3])
			end
		end
	end
	for _, r in { 6.8, 7.5, 9, 12, 18, 30, 50 } do
		for deg = 0, 355, 5 do
			for _, y in { 0.3, 1, 2, 3, 4, 5, 6, 6.5, 7, 7.6, 8.2, 9, 11, 14, 20, 30 } do
				try({ r * math.sin(math.rad(deg)), y, -r * math.cos(math.rad(deg)) })
			end
		end
	end
	for gx = -8, 8, 0.5 do -- a dense sheet in front of the seal and the crack, and one over the roof
		for gy = 0.3, 9.3, 0.5 do
			try({ gx, gy, Kit.Front - 0.05 })
			try({ gx, gy, Kit.Front - 0.65 })
			try({ gx, gy, Kit.Front - 2.5 })
		end
		for gz = -8, 8, 0.5 do
			try({ gx, 8.9, gz })
			try({ gx, 12, gz })
		end
	end
	check("rays from every spot outside the shell to the find are blocked", spots > 3000 and open == 0,
		string.format("%d spots, %d open, e.g. %s", spots, open, example))
end

-------------------------------------------------------------------------------------------------
-- 5. The reading
-------------------------------------------------------------------------------------------------
local TITLE = "Wardens' cord rack"
local LINES = {
	"Six bell cords hang oiled and coiled, rung each dawn by the sister house.",
	"The seventh peg holds a loop of grey twine, never oiled.",
	"A margin note reads: ring the six, since a quiet bell is not a bell at rest.",
}
check("the title is the card's", wall.Prop.Title == TITLE, wall.Prop.Title)
check("three lines", #wall.Prop.Lines == 3, #wall.Prop.Lines)
for i, line in LINES do
	check("line " .. i .. " is as written", wall.Prop.Lines[i] == line, wall.Prop.Lines[i])
end
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secrets", "beckon", "!", "—", "–", ";" } -- test_walls_that_remember's list
local CARD = { "why", "because", "fail", "vow", "broke", "curse", "sovereign", "shen", " wu", "baize", "zhao", "iron ox", "twin sentinel",
	"blood", "gore", "corpse", "flesh", "rested", "resting", "may rest", "safe to", "if the six", "then the", "will " }
for _, line in wall.Prop.Lines do
	local lower = string.lower(line)
	check("one sentence: " .. line, string.sub(line, -1) == "." and not has(string.sub(line, 1, -2), ". ")
		and not has(line, "?") and not has(line, "\n"))
	check("a short line: " .. line, #line <= 90)
	for _, word in BANNED do check("plain (" .. word .. "): " .. line, not has(lower, word)) end
	for _, word in CARD do check("explains nothing (" .. word .. "): " .. line, not has(lower, word)) end
end
check("the object names the prop", #wall.Prop.Object > 0 and wall.Prop.Object == "Cord rack")
check("the text is the lines", Kit.textOf(wall) == table.concat(wall.Prop.Lines, "\n"))
check("the reading ties to the seventh peg and the six cords", has(Kit.textOf(wall), "seventh peg") and has(Kit.textOf(wall), "Six bell cords"))
do -- the room shows what the lines say: seven pegs, six oiled cords, one grey twine loop on the seventh
	local pegs, cords, twine = {}, 0, nil
	for _, row in wall.Room do
		if row.Name == "Peg" then table.insert(pegs, row.At[1]) end
		if row.Name == "CordCoil" then cords += 1 end
		if row.Name == "TwineLoop" then twine = row end
	end
	table.sort(pegs)
	check("seven pegs, six cords and one twine loop", #pegs == 7 and cords == 6 and twine ~= nil, string.format("%d %d", #pegs, cords))
	check("the twine is grey and hangs on the seventh peg, at the end of the row", twine ~= nil and twine.Color == "FrostStone"
		and math.abs(twine.At[1] - pegs[7]) < 0.05)
end
do -- the lines fit the card at full size (as test_walls_that_remember)
	local L = Kit.Page
	local perRow = math.floor((L.Width - 2 * L.Pad) / (0.5 * L.Body))
	local n = 0
	for _, line in wall.Prop.Lines do n += math.ceil(#line / perRow) end
	check("the lines fit the card at full size", n * 1.25 * L.Body <= L.Height - 2 * L.Pad - L.TitleHeight - L.Gap, n)
end

-------------------------------------------------------------------------------------------------
-- 6. The fair clue
-------------------------------------------------------------------------------------------------
local clue = wall.Clue
check("the row carries a Clue", clue ~= nil)
for i = 1, 3 do
	check("M3-01 wall " .. Kit.Walls[i].Id .. " has no clue", Kit.Walls[i].Clue == nil)
end
check("the kit has a notice", Kit.Notice ~= nil)
if not clue or not Kit.Notice then
	finish()
	return
end
check("the notice kit is four parts: footing, post, cap and a board", #Kit.Notice == 4 and Kit.Notice[4].Role == "Clue"
	and Kit.Notice[1].Name == "Footing")
for _, row in Kit.Notice do
	local colorKey, mat = Kit.look(wall, row)
	check("notice " .. row.Name .. ": colour and material are known, nothing Neon", Kit.Colors[colorKey] ~= nil and MATERIALS[mat] == true)
	check("notice " .. row.Name .. ": an unturned block", row.Shape == nil and row.Turn == nil)
end
if clue then
	local cx, cz = clue.X, clue.Z
	local cd = dist(cx, cz, x, z)
	check("the notice stands 300 studs or more from the wall", cd >= 300, string.format("%.1f", cd))
	check("the notice is raised with the wall (a reader there is within the wall's range)", cd + Kit.ReadDistance + 30 <= Kit.Activate, cd)
	check("Amberfall Ravine owns the notice's spot", Overworld.regionAt(cx, clue.Y + 2, cz) == "GoldenRavine")
	check("the notice's Y is heightAt", math.abs(Overworld.heightAt(cx, cz) - clue.Y) < 0.05, Overworld.heightAt(cx, cz))
	local _, cmat = Overworld.surfaceAt(cx, cz)
	check("the notice stands on built ground", cmat ~= "Water" and clue.Y > Overworld.Frame.WaterY + 20 and Overworld.edgeInset(cx, cz) >= 80)
	local foot = Kit.Notice[1]
	local lo, hi, wet = math.huge, -math.huge, false
	for i = -3, 3 do
		for j = -3, 3 do
			local wx, wz = Kit.toWorld(clue, i * foot.Size[1] / 6, j * foot.Size[1] / 6)
			local h, roadW, channelW, chasmW = Overworld.sampleAt(wx, wz)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet = wet or roadW > 0 or channelW > 0 or chasmW > 0
		end
	end
	check("the notice's footing is off the road and level", not wet and hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check("the notice's footing is seated in the written ground", clue.Floor - top >= Kit.FloorPad - 0.05 and clue.Floor - top <= Kit.FloorPad + 0.3
		and clue.Floor - foot.Size[2] <= lo + Kit.FloorLift - 1, clue.Floor - top)
	local gap, nx, nz, key = nearestRoad(cx, cz)
	check("the notice's named road is the nearest, and it is a G4 road", key == clue.Road and string.find(key, "G4_", 1, true) ~= nil, key)
	check("the notice stands beside the road (30 to 45 studs, off its edge)", gap >= 30 and gap <= 45, gap)
	local fx, fz = Kit.toWorld(clue, 0, -1)
	check("the board faces the road", ((fx - cx) * (nx - cx) + (fz - cz) * (nz - cz)) / gap >= math.cos(math.rad(10)))
	local steps, worst, prev = math.max(8, math.floor(gap / 4)), 0, Overworld.heightAt(nx, nz)
	for i = 1, steps do
		local h = Overworld.heightAt(nx + (cx - nx) * i / steps, nz + (cz - nz) * i / steps)
		worst = math.max(worst, math.abs(h - prev) / (gap / steps))
		prev = h
	end
	check("a gentle walk from the road to the notice", worst <= 0.45, worst)
	-- Keep-outs at notice distances (as the M3-02 and M3-05 notices), and the wall's own 300 for guards and crews.
	local function clear(name: string, px: number, pz: number, need: number)
		local d = dist(cx, cz, px, pz)
		check(string.format("notice clear of %s (%d)", name, need), d >= need, string.format("%.1f", d))
	end
	for id, a in Overworld.Altars do clear("altar " .. id, a.Placement.X, a.Placement.Z, 150) end
	for id, l in Overworld.Landmarks do clear("landmark " .. id, l.Position.X, l.Position.Z, 250) end
	for id, lm in Layout.Landmarks do
		local t = lm.TerrainBox
		if t then check("notice clear of landmark build " .. id, boxDist(cx, cz, t.X0, t.X1, t.Z0, t.Z1) >= 120) end
	end
	local mon = Layout.Landmarks.AmberfallMonastery.TerrainBox
	check("notice 300 or more from the Wardens' cliff monastery footprint", boxDist(cx, cz, mon.X0, mon.X1, mon.Z0, mon.Z1) >= 300,
		boxDist(cx, cz, mon.X0, mon.X1, mon.Z0, mon.Z1))
	for _, p in Overworld.POIs do clear("POI " .. p.Id, p.Position.X, p.Position.Z, 100) end
	for id, n in Overworld.Nodes do clear("node " .. id, n.Position.X, n.Position.Z, 90) end
	for _, s in Overworld.EncounterSpots do clear("encounter " .. s.Spawn, s.Placement.X, s.Placement.Z, 140) end
	for _, set in { Overworld.Caches, Overworld.Lore } do
		for id, c in set do clear("find " .. id, c.Position.X, c.Position.Z, 90) end
	end
	for id, ra in Overworld.ReservedArenas do
		local c, sz = ra.Arena.Center, ra.Arena.Size
		check("notice clear of arena " .. id, boxDist(cx, cz, c.X - sz.X / 2, c.X + sz.X / 2, c.Z - sz.Z / 2, c.Z + sz.Z / 2) >= 120)
	end
	for _, rv in Overworld.TerrainDef.Rivers do
		local near = math.huge
		for k = 2, #rv.Points do
			local a, c = rv.Points[k - 1], rv.Points[k]
			near = math.min(near, (segDist(cx, cz, a[1], a[2], c[1], c[2])))
		end
		check("notice clear of the " .. rv.Id, near >= rv.Width / 2 + rv.Bank + 40, near)
	end
	for _, p in D.Pads do
		check("notice clear of pad " .. tostring(p.Id), dist(cx, cz, p.X, p.Z) >= p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + 3 + 10)
	end
	for _, items in { B.Bridges, B.Ramps, B.Lifts } do
		for _, sp in items do
			check("notice clear of " .. tostring(sp.Id), segDist(cx, cz, sp.A.X, sp.A.Z, sp.B.X, sp.B.Z) >= (if sp.Width then sp.Width / 2 + 50 else 60))
		end
	end
	for _, s in Eggs.sites() do clear("egg or notice " .. s.Id, s.Site.X, s.Site.Z, 100) end
	for _, c in Birds.Crows do clear("crow post " .. c.Id, c.Site.X, c.Site.Z, 100) end
	for _, bw in Bowls.Bowls do clear("bowl memory " .. bw.Id, bw.Site.X, bw.Site.Z, 100) end
	for _, room in Corners.Rooms do
		clear("odd corner " .. room.Id, room.Site.X, room.Site.Z, 100)
		if room.Notice then clear("notice " .. room.Id, room.Notice.X, room.Notice.Z, 100) end
	end
	for _, scene in Cleared.Scenes do
		clear("cleared-ground scene " .. scene.Id, scene.Site.X, scene.Site.Z, 100)
		for _, g in scene.Groups do
			local gx, gz = Cleared.groupAt(scene, g)
			clear("cleared-ground group " .. g.Name, gx, gz, 100)
		end
	end
	for _, other in Kit.Walls do
		if other ~= wall then clear("hidden wall " .. other.Id, other.X, other.Z, 120) end
	end
	for _, at in guardAnchors do clear("guard " .. at.Name, at.X, at.Z, 300) end
	for _, region in Crews.Regions do
		for _, site in region.Sites do
			clear("crew camp " .. site.Id, site.X, site.Z, 300)
			for _, home in Crews.homes(site) do clear("crew home " .. site.Id, home.X, home.Z, 300) end
		end
	end
	clear("the grave-robber camp", Tomb.Frame.X, Tomb.Frame.Z, 300)
	clear("the salt-road camp", Toll.Frame.X, Toll.Frame.Z, 300)
	do
		local worstGap, by = math.huge, ""
		local footReach = 0.5 * math.sqrt(foot.Size[1] ^ 2 + foot.Size[3] ^ 2)
		for _, q in dressingAll do
			local g = dist(cx, cz, q.X, q.Z) - q.R - footReach
			if g < worstGap then worstGap, by = g, q.Id end
		end
		check("no dressing placement stands on the notice (4 studs clear)", worstGap >= 4, string.format("%.1f by %s", worstGap, by))
	end
	-- The line: world voice, a hint and not an instruction.
	check("the notice reads as a notice", clue.Object == "Notice board" and #clue.Title > 0 and clue.Title ~= wall.Prop.Title)
	check("the notice's line is as written", clue.Line == "Spare cords for the Wardens' bells are kept up this road, where the stone breathes cold.",
		clue.Line)
	local lower = string.lower(clue.Line)
	check("the notice's line is one short sentence", #clue.Line <= 90 and string.sub(clue.Line, -1) == "."
		and not has(string.sub(clue.Line, 1, -2), ". ") and not has(clue.Line, "?") and not has(clue.Line, "\n"))
	for _, word in BANNED do check("the notice is plain (" .. word .. ")", not has(lower, word)) end
	for _, word in CARD do check("the notice explains nothing (" .. word .. ")", not has(lower, word)) end
	for _, word in { "hidden", "secret", "room", "wall", "hit", "strike", "break", "smash", "three", "crack", "open" } do
		check("the notice hints and does not tell (" .. word .. ")", not has(lower, word))
	end
	check("the notice points at the cords and the cold stone", has(lower, "cords") and has(lower, "stone"))
	check("the notice says Amberfall's text, never the region id", not has(clue.Why, "GoldenRavine") and has(clue.Why, "Amberfall Ravine"))
	do
		local L = Kit.Page
		local perRow = math.floor((L.Width - 2 * L.Pad) / (0.5 * L.Body))
		check("the notice's line fits the card", math.ceil(#clue.Line / perRow) * 1.25 * L.Body <= L.Height - 2 * L.Pad - L.TitleHeight - L.Gap)
	end
end

-------------------------------------------------------------------------------------------------
-- 4. The real ReadFind against the real ProfileStore
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, Bu, C = 3201, 3202, 3203
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "hiddenwalls_amberfall", now = function() return 1000 end, wait = function() end,
	attempts = 1, leaseSeconds = 180 })
for _, id in { A, Bu, C } do assert(store:Load(id)) end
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
				local a, b2, c = store:RecordDiscovery(...)
				if c then recorded += 1 end
				return a, b2, c
			end })
			assert(ok)
		end,
	}
	ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local body = string.sub(world, first, after)
	check("ReadFind pays nothing", not has(body, "Unbanked") and not has(body, "Essence") and not has(body, "essence") and has(body, "RecordDiscovery"))
end

-------------------------------------------------------------------------------------------------
-- 3, 4, 7. The real HiddenWallService on the whiff path
-------------------------------------------------------------------------------------------------
local I = roblox.Instance
local clock = 100
local map = I.new("Folder")
map.Name = Overworld.Root
local players: { any } = {}
local entities: { [number]: any } = {}
local listeners: { any } = {}
local interactables: { any } = {}
local removing: { (any) -> () } = {}
local function newPlayer(userId: number)
	local character = I.new("Model")
	local root = I.new("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = character
	local gui = I.new("PlayerGui")
	local player = { UserId = userId, Character = character, Parent = "Players", Gui = gui, Root = root,
		FindFirstChildOfClass = function(_, class) return if class == "PlayerGui" then gui else nil end }
	table.insert(players, player)
	entities[userId] = { Kind = "Player", Player = player, Root = root }
	return player
end
local pa, pb, pc = newPlayer(A), newPlayer(Bu), newPlayer(C)
local Players = {
	GetPlayers = function() return players end,
	PlayerRemoving = { Connect = function(_, fn)
		table.insert(removing, fn)
		return { Disconnect = function() local at = table.find(removing, fn); if at then table.remove(removing, at) end end }
	end },
}
local Characters = {
	GetEntity = function(id) return entities[id] end,
	Subscribe = function(listener)
		table.insert(listeners, listener)
		return function() local at = table.find(listeners, listener); if at then table.remove(listeners, at) end end
	end,
}
local WorldStub = {
	GetSession = function(userId) return sessions[userId] end,
	ReadFind = function(...) return ReadFind(...) end,
	RegisterInteractable = function(handler)
		table.insert(interactables, handler)
		return function() local at = table.find(interactables, handler); if at then table.remove(interactables, at) end end
	end,
}
local services = { Players = Players, Workspace = { WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end },
	ReplicatedStorage = { WaitForChild = function() return { Shared = {} } end } }
local warnings = 0
local env: any = setmetatable({
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { WaitForChild = function(_, name) return name end } },
	require = function(target)
		if target == "WorldService" then return WorldStub end
		if target == "CharacterService" then return Characters end
		return nil
	end,
	Instance = I, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
	Enum = roblox.Enum, task = task, os = { clock = function() return clock end }, pcall = pcall, tostring = tostring,
	warn = function(...) warnings += 1; print("warn", ...) end,
}, { __index = _G })
local serviceSource = read("src/server/Services/HiddenWallService.luau")
local source = serviceSource:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.HiddenWalls%)", "__Kit")
	:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
env.__Overworld, env.__Kit = Overworld, Kit
env.__InputMap = { applyPrompt = function() end }
env.__Assets = { Audio = { Wind = "rbxassetid://2" } }
local Service = luau.load(source, { environment = env })()

local function frameOf(w)
	return CFrame.new(w.X, w.Floor, w.Z) * CFrame.Angles(0, math.rad(w.Yaw), 0)
end
local function stand(player, lx: number, lz: number, inward: boolean?)
	local frame = frameOf(wall)
	local at = (frame * CFrame.new(lx, 3, lz)).Position
	local toward = (frame * CFrame.new(lx, 3, lz + (if inward == false then -1 else 1))).Position
	player.Root.CFrame = CFrame.lookAt(at, toward)
end
local function whiff(userId: number, tipZ: number, kind: string?)
	local tip = (frameOf(wall) * CFrame.new(0, 3, tipZ)).Position
	for _, listener in listeners do
		listener({ Kind = kind or "Whiff", Source = userId, Target = 0, Value = 0 }, tip)
	end
end
local function swing(userId: number, kind: string?)
	clock += 1
	whiff(userId, Kit.Front + 0.5, kind)
end
local GOOD = Kit.Front - 2.5
for _, p in players do p.Root.CFrame = CFrame.new(wall.X + 300, 400, wall.Z) end
Service.Start()
task.wait(0.1)
check("the wall waits for Amberfall's ground to be written", Service.Model(ID) == nil)
map:SetAttribute("RegionReadySeconds_GoldenRavine", 1)
task.wait(0.6)
local model = Service.Model(ID)
check("the Amberfall wall rises for a player in range once its ground is written", model ~= nil and model.Parent == map)
for _, other in Kit.Walls do
	if other ~= wall then check("the far wall " .. other.Id .. " stays down", Service.Model(other.Id) == nil) end
end
if not model then
	Service.Destroy()
	finish()
	return
end
local parts, sounds, promptCount, lights, neon = 0, 0, 0, 0, false
for _, d in model:GetDescendants() do
	if d.ClassName == "Part" then
		parts += 1
		neon = neon or d.Material == roblox.Enum.Material.Neon
	elseif d.ClassName == "Sound" then sounds += 1
	elseif d.ClassName == "ProximityPrompt" then promptCount += 1
	elseif d.ClassName == "PointLight" then lights += 1
	elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Fire" or d.ClassName == "Smoke" then neon = true end
end
check("the built wall: every row, one sound, one prompt, one light, nothing Neon or emitting", parts == #rows and parts <= 60
	and sounds == 1 and promptCount == 1 and lights == 1 and not neon, string.format("%d %d %d %d", parts, sounds, promptCount, lights))
check("the light hangs on the candle", model:FindFirstChild("Candle") ~= nil and model:FindFirstChild("Candle"):FindFirstChildOfClass("PointLight") ~= nil)
check("the draught plays on the low crack", model:FindFirstChild("CrackLow") ~= nil and model:FindFirstChild("CrackLow"):FindFirstChildOfClass("Sound") ~= nil)
local function seals(m)
	local list = {}
	for _, d in m:GetDescendants() do
		if d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute) == "Seal" then table.insert(list, d) end
	end
	return list
end
local function sealsSolid(): boolean
	local list = seals(model)
	for _, s in list do
		if not (s.CanCollide and s.Transparency == 0 and s.CanQuery) then return false end
	end
	return #list == 2
end
check("the server seal stands solid", sealsSolid())
-- 6. The notice, built from the row with the wall.
local clueModel = Service.Clue(ID)
check("the notice is raised with the wall", clueModel ~= nil and clueModel.Parent == map and clueModel ~= model)
if clueModel then
	local n, prompts2, extra = 0, 0, false
	for _, d in clueModel:GetDescendants() do
		if d.ClassName == "Part" then
			n += 1
			extra = extra or d.Material == roblox.Enum.Material.Neon
		elseif d.ClassName == "ProximityPrompt" then prompts2 += 1
		elseif d.ClassName ~= "Attachment" then extra = true end
	end
	check("the notice is the four notice parts and one prompt, nothing Neon, lit or sounding", n == #Kit.Notice and prompts2 == 1 and not extra,
		string.format("%d parts, %d prompts", n, prompts2))
	check("the notice is not a wall (no tag, so the walls' client leaves its prompt alone)", not clueModel:HasTag(Kit.Tag)
		and clueModel.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)
	local board = clueModel:FindFirstChild("Board")
	local frame = CFrame.new(wall.Clue.X, wall.Clue.Floor, wall.Clue.Z) * CFrame.Angles(0, math.rad(wall.Clue.Yaw), 0)
	check("the board stands where the row puts it", board ~= nil and (board.Position - (frame * CFrame.new(
		Kit.Notice[4].At[1], Kit.Notice[4].At[2], Kit.Notice[4].At[3])).Position).Magnitude < 0.01)
	local bp = board and board:FindFirstChildOfClass("ProximityPrompt")
	check("the board carries a short read prompt", bp ~= nil and bp.MaxActivationDistance == Kit.ReadDistance and bp.ObjectText == wall.Clue.Object
		and bp.Enabled ~= false, bp and string.format("%s %s %s", tostring(bp.MaxActivationDistance), tostring(bp.ObjectText), tostring(bp.Enabled)))
end

join(A)
join(Bu)
join(C)
do -- anyone reads the notice, through the kit's note; it saves nothing
	local cframe = CFrame.new(wall.Clue.X, wall.Clue.Floor, wall.Clue.Z) * CFrame.Angles(0, math.rad(wall.Clue.Yaw), 0)
	pc.Root.CFrame = cframe * CFrame.new(0, 3, -4)
	check("the notice is out of reach from afar", Service.ReadClue(pa, ID) == "TooFar")
	check("a player who never struck the wall reads the notice", Service.ReadClue(pc, ID) == "Read")
	local cnote = pc.Gui:FindFirstChild("HiddenWallNote")
	local ccard = cnote and cnote:FindFirstChild("Card")
	check("the note shows the notice's title and its line", ccard ~= nil and ccard:FindFirstChild("Title").Text == wall.Clue.Title
		and ccard:FindFirstChild("Lines").Text == wall.Clue.Line)
	check("reading the notice saves nothing and opens nothing", recorded == 0 and not Service.IsOpen(C, ID)
		and next(store:Souls(C).world.discoveries or {}) == nil)
	check("the Interact key beside the notice is acknowledged", interactables[1](C, cframe.Position + Vector3.new(0, 3, 0)) == true)
	pc.Root.CFrame = cframe * CFrame.new(0, 3, -40)
	task.wait(0.6)
	check("walking off closes the notice's note", pc.Gui:FindFirstChild("HiddenWallNote") == nil)
	check("an unknown wall has no notice to read", Service.ReadClue(pc, "NoSuchWall") == "NoWall" and Service.Clue("NoSuchWall") == nil)
end
local essence = { [A] = store:Souls(A).essence, [Bu] = store:Souls(Bu).essence, [C] = store:Souls(C).essence }
-- Not counted: other events, foes, the wrong side, too far, short.
stand(pa, 0, GOOD)
swing(A, "Hit")
check("a swing that hit a foe is not a hit on the wall", Service.Hits(A, ID) == 0)
swing(-55)
check("a foe's whiff is not a hit", Service.Hits(A, ID) == 0)
stand(pa, 0, GOOD, false)
swing(A)
check("facing away does not count", Service.Hits(A, ID) == 0)
stand(pa, Kit.SealHalf + Kit.Hit.Side + 2, GOOD)
swing(A)
check("beside the seal does not count", Service.Hits(A, ID) == 0)
stand(pa, 0, GOOD)
clock += 1
whiff(A, Kit.Front - Kit.Hit.Short - 1)
check("a blade that stops short of the face does not count", Service.Hits(A, ID) == 0)
-- Three hits open it for the striker.
swing(A)
check("the first hit counts", Service.Hits(A, ID) == 1)
clock += Kit.Hit.MinGap / 2
whiff(A, Kit.Front + 0.5)
check("a hit inside the rate limit does not count", Service.Hits(A, ID) == 1)
swing(A)
check("the second hit counts, nothing saved yet", Service.Hits(A, ID) == 2 and not Service.IsOpen(A, ID) and recorded == 0
	and not (store:Souls(A).world.discoveries or {})[ID])
local before = publishes
swing(A)
check("the third hit opens the wall for the striker", Service.IsOpen(A, ID) and Service.Hits(A, ID) == 0)
check("opening saves the id once through ReadFind", store:Souls(A).world.discoveries[ID] == true and recorded == 1
	and publishes == before + 1 and Kit.parseFound(published[A])[ID] == true)
check("opening pays no Essence", store:Souls(A).essence == essence[A] and sessions[A].Unbanked == 0)
swing(A)
swing(A)
swing(A)
check("a second opening saves nothing", recorded == 1 and publishes == before + 1 and Service.Hits(A, ID) == 0)
check("another player's wall stays shut", not Service.IsOpen(Bu, ID) and not Kit.parseFound(published[Bu])[ID])
check("the server seal stays solid for everyone after the opening", sealsSolid())
-- The find reads only for the opener, from inside.
check("the find is out of reach from outside", Service.Read(pa, ID) == "TooFar")
stand(pb, 0, 1.5)
check("a player the wall has not opened for reads nothing, even inside", Service.Read(pb, ID) == "Closed")
stand(pa, 0, 1.5)
check("the opener reads the find", Service.Read(pa, ID) == "Read")
local note = pa.Gui:FindFirstChild("HiddenWallNote")
local card = note and note:FindFirstChild("Card")
check("the note shows the title and the lines", card ~= nil and card:FindFirstChild("Title").Text == TITLE
	and card:FindFirstChild("Lines").Text == table.concat(LINES, "\n"))
check("reading pays nothing and saves nothing new", store:Souls(A).essence == essence[A] and recorded == 1)

-- 7. A log-off after two hits: nothing already saved is lost, and the hits do not carry across the rejoin.
local function logOff(player)
	for _, fn in removing do fn(player) end
	sessions[player.UserId] = nil
	assert(store:Release(player.UserId))
	assert(store:Load(player.UserId))
end
stand(pb, 0.8, GOOD)
assert(ReadFind(Bu, "AmberfallTestEarlierFind") == "Read") -- something B saved earlier this visit
local savedB = recorded
swing(Bu)
swing(Bu)
check("B lands two hits", Service.Hits(Bu, ID) == 2 and not Service.IsOpen(Bu, ID))
logOff(pb)
check("after B logs off its hits are gone", Service.Hits(Bu, ID) == 0)
join(Bu)
check("B's earlier save survives the log-off", store:Souls(Bu).world.discoveries.AmberfallTestEarlierFind == true
	and sessions[Bu].Discoveries.AmberfallTestEarlierFind == true and recorded == savedB)
check("B's wall is still shut after the rejoin", not Service.IsOpen(Bu, ID) and not (store:Souls(Bu).world.discoveries or {})[ID])
swing(Bu)
check("the first hit after the rejoin counts one, not three", Service.Hits(Bu, ID) == 1 and not Service.IsOpen(Bu, ID))
swing(Bu)
swing(Bu)
check("B's own third hit opens it for B alone", Service.IsOpen(Bu, ID) and recorded == savedB + 1 and store:Souls(Bu).essence == essence[Bu])
-- The opener logs off and back on: the wall is open again and nothing new is saved.
logOff(pa)
check("between visits the wall is not open in memory", not Service.IsOpen(A, ID))
join(A)
stand(pa, 0, GOOD)
swing(A)
check("after a rejoin the wall is open for its opener, with no new save", Service.IsOpen(A, ID) and Service.Hits(A, ID) == 0
	and recorded == savedB + 1 and Kit.parseFound(published[A])[ID] == true)
check("C never struck and stays shut", not Service.IsOpen(C, ID) and Service.Hits(C, ID) == 0 and store:Souls(C).essence == essence[C])

-- Per player on the client: the real HiddenWalls LocalScript opens only the opener's copy.
do
	local clientSource = read("src/client/Controllers/HiddenWalls.client.luau")
	local first = assert(string.find(clientSource, "local function applyOne", 1, true))
	local after = assert(string.find(clientSource, "\nlocal function openFor", first, true))
	local apply = luau.load(string.sub(clientSource, first, after) .. "\nreturn apply", { environment = { Kit = Kit } })()
	local mine, theirs = model:Clone(), model:Clone()
	apply(mine, Kit.parseFound(published[A])[ID] == true)
	apply(theirs, Kit.parseFound(published[C])[ID] == true)
	local open, shut = true, true
	for _, d in mine:GetDescendants() do
		local role = d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute)
		if role == "Seal" then open = open and d.Transparency == 1 and d.CanCollide == false end
	end
	for _, d in theirs:GetDescendants() do
		local role = d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute)
		if role == "Seal" then shut = shut and d.Transparency == 0 and d.CanCollide == true end
	end
	check("the opener's client hides the seal", open)
	check("another player's client keeps the seal", shut)
	check("the find's prompt is off for the other player", theirs:FindFirstChild(wall.Prop.Part):FindFirstChildOfClass("ProximityPrompt").Enabled == false)
end
-- M3-01's walls build exactly as before: no notice, the same parts and one prompt.
do
	local bell = Kit.byId("BellwoodHiddenRoom")
	map:SetAttribute("RegionReadySeconds_Forest", 1)
	pc.Root.CFrame = CFrame.new(bell.X, bell.Floor + 3, bell.Z - 40)
	task.wait(0.6)
	local bm = Service.Model(bell.Id)
	local n, prompts3 = 0, 0
	for _, d in (if bm then bm:GetDescendants() else {}) do
		if d.ClassName == "Part" then n += 1 elseif d.ClassName == "ProximityPrompt" then prompts3 += 1 end
	end
	check("an M3-01 wall still builds its own parts and one prompt", bm ~= nil and n == #Kit.partsOf(bell) and prompts3 == 1, n)
	for i = 1, 3 do
		check("no notice is built for " .. Kit.Walls[i].Id, Service.Clue(Kit.Walls[i].Id) == nil)
	end
	local models = 0
	for _, child in map:GetChildren() do
		if child.ClassName == "Model" then models += 1 end
	end
	check("the map holds the two walls and the one notice, nothing else", models == 3, models)
end
Service.Destroy()
check("stopping takes the wall down", Service.Model(ID) == nil and #listeners == 0)
check("stopping takes the notice down", Service.Clue(ID) == nil)
check("no sweep warned", warnings == 0, warnings)
check("the service still counts only Whiff events and adds no remote", has(serviceSource, "if event.Kind ~= \"Whiff\" then")
	and not has(serviceSource, "RemoteEvent") and has(serviceSource, "WorldService.ReadFind(userId, wall.Id)"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

finish()
