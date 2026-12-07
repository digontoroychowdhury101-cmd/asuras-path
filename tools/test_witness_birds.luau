--!nonstrict
-- Expansion card M3-03, "Witness birds" (DESIGN.md EX-31, template T5). The offline half of its acceptance:
--   1. the crows' lines come from a fixed list (three stories, two halves each, six crows), plain and with no gore, and
--      no line explains why the seventh vow failed;
--   2. hearing both halves of a story sets its discovery flag: the real WitnessBirdService decides what was heard (the
--      Listen prompt's server path, checked by distance), one half sets nothing, the second half saves the story once
--      through the real WorldService.ReadFind against the real ProfileStore, a repeat saves nothing, the flags survive
--      a rejoin, and nothing pays Essence (schema 4, no new DataStore key);
--   3. the crows run on the client and stream with their region: the server raises only a light post near players;
--      the real WitnessBirds LocalScript code builds the crow near the local player only, moves it with a steady idle
--      pose, shows the heard line in a bubble and eases a quiet caw in, and nothing flashes;
--   4. the Play probe is tools/probes/m3_03_crows.luau.
-- Every post also sits on real ground a few studs off its road (in Qasr Melh, beside the street between its
-- buildings), clear of every keep-out list, the M3-01 walls and the M3-02 egg and notice sites.
-- Run from the project root: python3 tools/lune_compat.py tools/test_witness_birds.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/WitnessBirds")
local Walls = require("../src/shared/HiddenWalls")
local Eggs = require("../src/shared/EasterEggs")
local Layout = require("../src/shared/LandmarkLayout")
local Townsfolk = require("../src/shared/TownsfolkData")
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

-------------------------------------------------------------------------------------------------
-- 1. The fixed list: four stories, two halves each, eight crows in five places (M3-06 adds two)
-------------------------------------------------------------------------------------------------
check("four stories", #Kit.Stories == 4, #Kit.Stories)
check("eight crows", #Kit.Crows == 8, #Kit.Crows)
check("the list is fixed (frozen)", table.isfrozen(Kit.Stories) and table.isfrozen(Kit.Crows) and table.isfrozen(Kit))
local PLACES = { BellTerraceRoad = "Forest", QasrMelh = "AridBasin", AshenStair = "MountainAscent", SaltreachRoad = "AridBasin", FrostmereRoad = "Snowfields" }
local CROWS_AT = { BellTerraceRoad = 2, QasrMelh = 2, AshenStair = 2, SaltreachRoad = 1, FrostmereRoad = 1 }
local perPlace: { [string]: number } = {}
local seen: { [string]: boolean } = {}
local function foreignId(id: string): boolean
	for _, poi in Overworld.POIs do
		if poi.Id == id then return true end
	end
	for _, wall in Walls.Walls do
		if wall.Id == id then return true end
	end
	for _, egg in Eggs.Eggs do
		if egg.Id == id then return true end
	end
	return Overworld.Landmarks[id] ~= nil or Overworld.Caches[id] ~= nil or Overworld.Lore[id] ~= nil or id == "GraveRobberLedger"
end
for _, crow in Kit.Crows do
	check(crow.Id .. ": a unique id", not seen[crow.Id] and string.match(crow.Id, "^[%w_]+$") ~= nil)
	seen[crow.Id] = true
	check(crow.Id .. ": byId finds it", Kit.byId(crow.Id) == crow)
	check(crow.Id .. ": one of the known places, in its region", PLACES[crow.Place] == crow.Region, crow.Place)
	perPlace[crow.Place] = (perPlace[crow.Place] or 0) + 1
	local story = Kit.story(crow.Story)
	check(crow.Id .. ": belongs to a story as its stated half", story ~= nil and (crow.Half == 1 or crow.Half == 2) and story.Halves[crow.Half] == crow.Id)
	check(crow.Id .. ": a spot note", #crow.Site.Why > 20)
	check(crow.Id .. ": its footing colour and stone are known", Kit.Colors[crow.Stone] ~= nil and #crow.StoneMaterial > 0)
end
for place in PLACES do
	check(place .. ": " .. CROWS_AT[place] .. " crow(s)", perPlace[place] == CROWS_AT[place], perPlace[place])
end
check("Kit.byId refuses an unknown id", Kit.byId("NoSuchCrow") == nil and Kit.story("NoSuchStory") == nil)
for _, story in Kit.Stories do
	check(story.Id .. ": the story id is a save identifier", string.match(story.Id, "^[%w_]+$") ~= nil and #story.Id <= 64)
	check(story.Id .. ": not another find's id, nor a crow's", not foreignId(story.Id) and Kit.byId(story.Id) == nil)
	check(story.Id .. ": two halves", #story.Halves == 2 and story.Halves[1] ~= story.Halves[2])
	local a, b = Kit.byId(story.Halves[1]), Kit.byId(story.Halves[2])
	check(story.Id .. ": its halves sit in different places, so the listener travels", a ~= nil and b ~= nil and a.Place ~= b.Place)
	check(story.Id .. ": partner links both ways", a ~= nil and b ~= nil and Kit.partner(a) == b and Kit.partner(b) == a)
	check(story.Id .. ": the whole story reads both halves in order", a ~= nil and b ~= nil and Kit.whole(story) == a.Line .. " " .. b.Line)
	check(story.Id .. ": a name", #story.Name > 0)
end

-- The writing: short, plain, in-world; no gore; nothing explains the seventh vow.
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secret", "beckon", "!", "—", "–", ";", "...", "\n" }
local GORE = { "blood", "bled", "bleed", "corpse", "gore", "flesh", "bone", "skull", "gut", "kill", "slain", "slay", "murder",
	"dead", "death", "die", "wound", "devour", "eat", "torn", "rot" }
local EXPLAINS = { "vow", "because", "why", "reason", "fail", "broke", "betray", "so that", "since", "cause", "curse", "punish",
	"sin", "shame", "fault", "blame" }
local function plain(owner: string, line: string, limit: number)
	check(owner .. ": a short line: " .. line, #line > 0 and #line <= limit)
	local lower = " " .. string.lower(line) .. " "
	for _, word in BANNED do
		check(owner .. ": plain (" .. word .. ")", not has(lower, word))
	end
	-- whole words for the short ones ("sin" in "single", "eat" in "seat" and "rot" in "throat" are fine)
	local function found(word: string): boolean
		return if #word <= 5 then string.find(lower, "[^%a]" .. word .. "[^%a]") ~= nil or string.find(lower, "[^%a]" .. word .. "s[^%a]") ~= nil
			else has(lower, word)
	end
	for _, word in GORE do
		check(owner .. ": no gore (" .. word .. ")", not found(word))
	end
	for _, word in EXPLAINS do
		check(owner .. ": explains nothing (" .. word .. ")", not found(word))
	end
	check(owner .. ": a spoken sentence, ending in a full stop", string.match(line, "^%u") ~= nil and string.sub(line, -1) == ".")
end
for _, crow in Kit.Crows do
	plain(crow.Id, crow.Line, 80)
end
for _, story in Kit.Stories do
	plain(story.Id .. " whole", Kit.whole(story), 160)
end
-- Each story names where it happened, and each half belongs to its story (a word shared across the halves).
check("the short rope: a rope taken up to the summit bell", has(Kit.byId("CrowRopeTerrace").Line, "rope") and has(Kit.byId("CrowRopeStair").Line, "rang"))
check("the seven bowls: seven bought in Qasr Melh, all seven set out, six filled", has(Kit.byId("CrowBowlsMarket").Line, "Seven bowls")
	and has(Kit.byId("CrowBowlsTerrace").Line, "all seven") and has(Kit.byId("CrowBowlsTerrace").Line, "filled six"))
check("the Stair roll: seven names at the post, six given in Qasr Melh", has(Kit.byId("CrowRollStair").Line, "Seven names")
	and has(Kit.byId("CrowRollMarket").Line, "six names"))
check("Kit.parseHeard reads the server's heard value", Kit.parseHeard("CrowRopeStair#3") == "CrowRopeStair" and Kit.parseHeard("x") == nil
	and Kit.parseHeard(nil) == nil and Kit.parseHeard("Crow Rope#1") == nil)
check("Kit.parseFound reads the discoveries list", Kit.parseFound("A,TheShortRope").TheShortRope == true and next(Kit.parseFound(nil)) == nil)

-------------------------------------------------------------------------------------------------
-- Placement: every post, against every keep-out list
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
local wallCount, eggCount = 0, 0
for _, wall in Walls.Walls do keep(wall.X, wall.Z, 120, wall.Id); wallCount += 1 end -- the M3-01 hidden walls
for _, site in Eggs.sites() do keep(site.Site.X, site.Site.Z, 100, site.Id); eggCount += 1 end -- the M3-02 eggs and notices
check("the M3-01 walls and the M3-02 sites are kept out", wallCount == 3 and eggCount == 10, string.format("%d %d", wallCount, eggCount))
local guardCount = 0
for _, q in Biome.plan("MountainAscent").Placements do -- the Ashen Stair guard posts (card M1-05 sets its deserters' fight at one)
	if string.sub(tostring(q.Id), 1, 16) == "Climb_GuardPost_" then keep(q.X, q.Z, 160, q.Id); guardCount += 1 end
end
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
check("every keep-out list is read", #points > 160 and #boxes >= 8 and #segs >= 10, string.format("%d %d %d", #points, #boxes, #segs))

-- Qasr Melh's street: its segments with distances along it, and the residents' walking routes in world space.
local streetDef = Overworld.TerrainDef.Pad.Town
local streetKey = streetDef.A .. ">" .. streetDef.B
check("the town's street is the townsfolk road", streetKey == Townsfolk.ROAD)
local street = Biome.pathOf(streetKey)
local town: { any } = {}
do
	local road = Overworld.TerrainDef.Road
	for k = 2, #street.Points do
		local a, b = street.Points[k - 1], street.Points[k]
		if street.Arc[k] >= road.TownPaintFrom - road.TownPaintEndBlend and street.Arc[k - 1] <= road.TownPaintTo + road.TownPaintEndBlend then
			table.insert(town, { a, b })
		end
	end
end
check("Qasr Melh's street is found", #town > 0)
-- Distance along the street and signed offset (+ = right going A to B, as BiomeDressing and TownsfolkData).
local function along(x: number, z: number): (number, number)
	local best, bestD, bestOff = math.huge, 0, 0
	for k = 2, #street.Points do
		local a, b = street.Points[k - 1], street.Points[k]
		local d, qx, qz = segDist(x, z, a[1], a[2], b[1], b[2])
		if d < best then
			local dx, dz = b[1] - a[1], b[2] - a[2]
			local l = math.sqrt(dx * dx + dz * dz)
			local tx, tz = dx / l, dz / l
			best, bestD = d, street.Arc[k - 1] + dist(a[1], a[2], qx, qz)
			bestOff = (x - qx) * -tz + (z - qz) * tx
		end
	end
	return bestD, bestOff
end
local routes: { any } = {}
for _, spec in Townsfolk.Roles do
	local list = spec.waypoints
	for i = 2, #list do -- a resident walks its waypoints in order, back and forth (TownsfolkService)
		local ax, az = Townsfolk.toPosition(street.Points, list[i - 1].d, list[i - 1].offset)
		local bx, bz = Townsfolk.toPosition(street.Points, list[i].d, list[i].offset)
		table.insert(routes, { ax, az, bx, bz, spec.role })
	end
end
check("the residents' routes are read", #routes >= 18, #routes)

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

-- Every dressing plan: the Bellwood slice and each biome region's plan (Qasr Melh's houses, stalls and lanterns among them).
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

local roadDef = Overworld.TerrainDef.Road
for _, crow in Kit.Crows do
	local id, at = crow.Id, crow.Site
	local rows = Kit.postRows(crow)
	local footing = rows[1]
	check(id .. ": the first post row is the footing", footing.Name == "Footing" and footing.Role == "Footing")
	local sx, sz = footing.Size[1], footing.Size[3]
	check(id .. ": the footing is the site's footprint", math.abs(sx - at.Foot[1]) < 1e-6 and math.abs(sz - at.Foot[2]) < 1e-6)
	check(id .. ": the footing's top is the floor", math.abs(footing.At[2] + footing.Size[2] / 2) < 1e-6)
	local reach = 0.5 * math.sqrt(sx * sx + sz * sz)
	local b = Overworld.Regions[crow.Region].Bounds
	check(id .. ": inside its region's box, clear of the border bands", math.abs(at.X - b.Center.X) <= b.Size.X / 2 - 220
		and math.abs(at.Z - b.Center.Z) <= b.Size.Z / 2 - 220)
	check(id .. ": its region owns the spot", Overworld.regionAt(at.X, at.Y + 2, at.Z) == crow.Region)
	check(id .. ": Y is heightAt", math.abs(Overworld.heightAt(at.X, at.Z) - at.Y) < 0.05, Overworld.heightAt(at.X, at.Z))
	check(id .. ": walkable, far from the world's edge", Overworld.edgeInset(at.X, at.Z) >= 80)
	local inTown = crow.Place == "QasrMelh"
	local lo, hi, wet, roadMax = math.huge, -math.huge, false, 0
	for i = -3, 3 do
		for j = -3, 3 do
			local x, z = Kit.toWorld(at, i * sx / 6, j * sz / 6)
			local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet = wet or channelW > 0 or chasmW > 0
			roadMax = math.max(roadMax, roadW)
		end
	end
	check(id .. ": no channel or chasm under the footing", not wet)
	check(id .. ": the ground under it is level (1.2 studs at most)", hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check(id .. ": the floor stands just above the highest written ground", at.Floor - top >= Kit.FloorPad - 0.05 and at.Floor - top <= Kit.FloorPad + 0.3,
		at.Floor - top)
	check(id .. ": the footing sinks at least a stud into the lowest ground", at.Floor - footing.Size[2] <= lo + Kit.FloorLift - 1)
	local _, material = Overworld.surfaceAt(at.X, at.Z)
	check(id .. ": built ground, not water", material ~= "Water" and at.Y > Overworld.Frame.WaterY + 20, material)
	local d, rx, rz, key = nearestRoad(at.X, at.Z)
	check(id .. ": the named road is the nearest", key == at.Road, key)
	if inTown then
		local s, off = along(at.X, at.Z)
		check(id .. ": on Qasr Melh's street, inside its gates", key == streetKey and s >= Townsfolk.EAST_GATE + 20 and s <= Townsfolk.WEST_GATE - 20, s)
		check(id .. ": beside the street, off its paved middle (13 to 18 studs out)", math.abs(off) >= roadDef.TownPaintCore + 4.5
			and math.abs(off) <= 18, off)
		local worst = math.huge
		for _, r in routes do
			worst = math.min(worst, (segDist(at.X, at.Z, r[1], r[2], r[3], r[4])) - reach)
		end
		check(id .. ": clear of every resident's walk (3 studs past the footing)", worst >= 3, worst)
	else
		check(id .. ": a few studs off the road's edge (20 to 40 studs from its middle)", d >= 20 and d <= 40, d)
		check(id .. ": not on the road's surface", roadMax <= 0.5, roadMax)
		for _, s in town do
			check(id .. ": clear of Qasr Melh", (segDist(at.X, at.Z, s[1][1], s[1][2], s[2][1], s[2][2])) >= 220)
		end
	end
	if crow.Place == "BellTerraceRoad" then
		check(id .. ": on a road out of the Bell Terrace", string.find(at.Road, "Altar_BellTerrace", 1, true) ~= nil, at.Road)
	end
	local fx, fz = Kit.toWorld(at, 0, -1)
	local ax, az = fx - at.X, fz - at.Z
	local tx, tz = (rx - at.X) / d, (rz - at.Z) / d
	check(id .. ": its front faces the road", ax * tx + az * tz >= math.cos(math.rad(10)), ax * tx + az * tz)
	local steps, worstGrade, prev = math.max(8, math.floor(d / 4)), 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local t = i / steps
		local h = Overworld.heightAt(rx + (at.X - rx) * t, rz + (at.Z - rz) * t)
		worstGrade = math.max(worstGrade, math.abs(h - prev) / (d / steps))
		prev = h
	end
	check(id .. ": a gentle walk from the road (grade under 0.45)", worstGrade <= 0.45, worstGrade)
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
		-- Qasr Melh's own street pads are the level ground its two posts stand on; every other pad is kept clear.
		if not (inTown and string.sub(tostring(p.Id), 1, 14) == "Town_QasrMelh_") then
			local padReach = p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + reach + 10
			check(id .. ": clear of pad " .. tostring(p.Id), dist(at.X, at.Z, p.X, p.Z) >= padReach)
		end
	end
	local worstGap, by = math.huge, ""
	for _, q in dressing do
		local gap = dist(at.X, at.Z, q.X, q.Z) - q.R - reach
		if gap < worstGap then worstGap, by = gap, tostring(q.Id) end
	end
	check(id .. ": no dressing placement stands on it (" .. (if inTown then "3" else "4") .. " studs clear)", worstGap >= (if inTown then 3 else 4),
		string.format("%.1f by %s", worstGap, by))
	for _, row in rows do
		if row.Role ~= "Footing" then
			check(id .. "/" .. row.Name .. ": over the footing", math.abs(row.At[1]) <= sx / 2 + 0.05 and math.abs(row.At[3]) <= sz / 2 + 0.05
				and row.At[2] - row.Size[2] / 2 >= -0.05 - 1e-9)
		end
	end
	check(id .. ": the perch is on the perch bar", (function()
		for _, row in rows do
			if row.Name == "Perch" then
				return math.abs(Kit.Perch[2] - (row.At[2] + row.Size[2] / 2)) < 1e-6 and math.abs(Kit.Perch[1]) <= row.Size[1] / 2
			end
		end
		return false
	end)())
end
for i = 1, #Kit.Crows do
	for j = i + 1, #Kit.Crows do
		local a, c = Kit.Crows[i], Kit.Crows[j]
		local d = dist(a.Site.X, a.Site.Z, c.Site.X, c.Site.Z)
		if a.Story == c.Story then
			check(a.Story .. ": its halves are a walk apart (300 studs or more)", d >= 300, d)
		end
		check(a.Id .. " and " .. c.Id .. " do not crowd (60 studs)", d >= 60, d)
	end
end

-------------------------------------------------------------------------------------------------
-- The rows: known looks, the card's budget, one prompt part per post, a crow made of parts
-------------------------------------------------------------------------------------------------
local MATERIALS = { Slate = true, Sandstone = true, Basalt = true, Wood = true, Fabric = true, SmoothPlastic = true }
local function rowsOk(owner: string, rows: { any })
	for _, row in rows do
		check(owner .. "/" .. row.Name .. ": colour and material are known", Kit.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true,
			tostring(row.Color) .. " " .. tostring(row.Material))
		check(owner .. "/" .. row.Name .. ": not Neon or glass", row.Material ~= "Neon" and row.Material ~= "Glass" and row.Material ~= "ForceField")
		check(owner .. "/" .. row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		check(owner .. "/" .. row.Name .. ": a block or a ball", row.Shape == nil or row.Shape == "Ball")
	end
end
local postParts = 0
for _, crow in Kit.Crows do
	local rows = Kit.postRows(crow)
	postParts += #rows
	rowsOk(crow.Id .. " post", rows)
	check(crow.Id .. ": the post is within " .. Kit.MaxPostParts .. " parts", #rows <= Kit.MaxPostParts and Kit.MaxPostParts <= 6, #rows)
	local props = 0
	for _, row in rows do
		if row.Role == "Prop" then props += 1 end
	end
	check(crow.Id .. ": exactly one prompt part, the Post", props == 1 and rows[2].Name == Kit.Prop and rows[2].Role == "Prop")
end
rowsOk("crow", Kit.CrowRows)
check("a crow is within " .. Kit.MaxCrowParts .. " parts", #Kit.CrowRows <= Kit.MaxCrowParts and Kit.MaxCrowParts <= 14, #Kit.CrowRows)
local roleCount: { [string]: number } = {}
for _, row in Kit.CrowRows do
	roleCount[row.Role] = (roleCount[row.Role] or 0) + 1
end
check("the crow has a body, a turning head (with beak and eyes) and two wings", (roleCount.Body or 0) >= 3 and (roleCount.Head or 0) >= 3
	and roleCount.WingL == 1 and roleCount.WingR == 1)
check("a big crow, readable on its post from the road, never a giant (under 2.6 studs long, 2 tall)", (function()
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, row in Kit.CrowRows do
		local at, h = Vector3.new(row.At[1], row.At[2], row.At[3]), Vector3.new(row.Size[1], row.Size[2], row.Size[3]) / 2
		lo, hi = lo:Min(at - h), hi:Max(at + h)
	end
	local size = hi - lo
	return size.Z <= 2.6 and size.Z >= 1.6 and size.Y <= 2 and lo.Y >= -1e-6
end)())
local audio = read("src/shared/PresentationAssets.luau")
check("the caw is an existing project audio slot", string.find(audio, "%f[%w]" .. Kit.Caw.Key .. " = \"rbxassetid://") ~= nil)
check("the caw is quiet and near", Kit.Caw.Peak <= 0.3 and Kit.Caw.Reach <= 60 and Kit.Caw.Ramp >= 0.4)
check("the client raises a crow inside its server post's range, and drops it past a wider ring", Kit.Raise < Kit.Drop and Kit.Drop < Kit.Activate
	and Kit.AnimateWithin <= Kit.Raise and Kit.ListenDistance < Kit.LineLeave)

-- The idle pose: steady, smooth and slow; no two crows move together.
do
	local P = Kit.Pose
	local maxYaw, maxBob, maxWing, minWing, jump = 0, 0, 0, math.huge, 0
	local dt = 1 / 60
	local py, pb, pw = Kit.pose(0)
	for k = 1, 60 * 40 do
		local y, b2, w = Kit.pose(k * dt)
		maxYaw, maxBob, maxWing, minWing = math.max(maxYaw, math.abs(y)), math.max(maxBob, math.abs(b2)), math.max(maxWing, w), math.min(minWing, w)
		jump = math.max(jump, math.abs(y - py) / dt, math.abs(b2 - pb) / dt, math.abs(w - pw) / dt)
		py, pb, pw = y, b2, w
	end
	check("the head looks side to side within its range", maxYaw <= P.YawDeg + 1e-9 and maxYaw >= P.YawDeg * 0.9, maxYaw)
	check("the head bob is small", maxBob <= P.BobDeg + 1e-9 and P.BobDeg <= 10, maxBob)
	check("the wing shuffle lifts a little and settles back", maxWing <= P.WingDeg + 1e-9 and maxWing >= P.WingDeg * 0.8 and minWing < 0.05)
	check("every motion is slower than once a second", P.YawHz < 1 and P.BobHz < 1 and P.WingHz < 1)
	check("no motion jumps (under 40 degrees a second)", jump <= 40, jump)
	local a1, a2, a3 = Kit.pose(7.25)
	local b1, b2, b3 = Kit.pose(7.25)
	check("the pose is the same at the same time (no random)", a1 == b1 and a2 == b2 and a3 == b3)
	local phases: { [number]: boolean } = {}
	for _, crow in Kit.Crows do
		check(crow.Id .. ": its own phase", not phases[crow.Phase])
		phases[crow.Phase] = true
	end
end

-------------------------------------------------------------------------------------------------
-- The real ReadFind (no `after`): saved once, set-only, pays nothing
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B2 = 4301, 4302
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "crows", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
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
-- 2. The real WitnessBirdService: streamed posts, the Listen prompt, the halves and the flags
-------------------------------------------------------------------------------------------------
local task = require("@lune/task")
local I = roblox.Instance
local clock = 100
local map = I.new("Folder")
map.Name = Overworld.Root
for _, region in { "Forest", "AridBasin" } do
	map:SetAttribute("RegionReadySeconds_" .. region, 1)
end
local players: { any } = {}
local interactables: { any } = {}
local removing: { any } = {}
local function newPlayer(userId: number)
	local character = I.new("Model")
	local root = I.new("Part")
	root.Name = "HumanoidRootPart"
	root.Parent = character
	local attributes: { [string]: any } = {}
	local player = { UserId = userId, Character = character, Parent = "Players", Root = root, Attributes = attributes,
		SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
	table.insert(players, player)
	return player
end
local pa, pb = newPlayer(A), newPlayer(B2)
local Players = { GetPlayers = function() return players end,
	PlayerRemoving = { Connect = function(_, fn) table.insert(removing, fn); return { Disconnect = function() local at = table.find(removing, fn); if at then table.remove(removing, at) end end } end } }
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
		return nil
	end,
	Instance = I, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim,
	Enum = roblox.Enum, task = task, os = { clock = function() return clock end }, pcall = pcall, tostring = tostring,
	warn = function(...) warnings += 1; print("warn", ...) end,
}, { __index = _G })
local serviceSource = read("src/server/Services/WitnessBirdService.luau")
local source = serviceSource:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.WitnessBirds%)", "__Kit")
	:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap")
env.__Overworld, env.__Kit = Overworld, Kit
env.__InputMap = { applyPrompt = function() end }
local Service = luau.load(source, { environment = env })()

local function frameOf(at)
	return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
end
local function stand(player, crow, lx: number, lz: number)
	player.Root.CFrame = frameOf(crow.Site) * CFrame.new(lx, 3, lz)
end
local function away(player, x: number, z: number)
	player.Root.CFrame = CFrame.new(x, 900, z)
end
local function promptOf(id: string)
	local m = Service.Model(id)
	if not m then return nil end
	for _, d in m:GetDescendants() do
		if d.ClassName == "ProximityPrompt" then return d end
	end
	return nil
end
local far = Kit.Crows[1].Site
away(pa, far.X + 5000, far.Z)
away(pb, far.X + 5000, far.Z)
Service.Start()
task.wait(0.1)
check("no post is raised with no player near", (function()
	for _, crow in Kit.Crows do
		if Service.Model(crow.Id) ~= nil then return false end
	end
	return true
end)())

join(A)
join(B2)
local essenceA = store:Souls(A).essence
local market, terrace = Kit.byId("CrowBowlsMarket"), Kit.byId("CrowBowlsTerrace")
stand(pa, market, 0, -6)
task.wait(0.6)
local post = Service.Model(market.Id)
check("the post rises for a player near it once its ground is written", post ~= nil and post.Parent == map)
check("only the posts in range rise (not the Bell Terrace road's or the Stair's)", Service.Model(terrace.Id) == nil
	and Service.Model("CrowRollStair") == nil and Service.Model("CrowRopeTerrace") == nil)
local parts, sounds, prompts, lights, emitters = 0, 0, 0, 0, 0
for _, d in post:GetDescendants() do
	if d.ClassName == "Part" then parts += 1
	elseif d.ClassName == "Sound" then sounds += 1
	elseif d.ClassName == "ProximityPrompt" then prompts += 1
	elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" then lights += 1
	elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" or d.ClassName == "Fire" then emitters += 1 end
end
check("the server's post is light: its rows and one prompt, no crow, no sound, nothing that glows", parts == #Kit.postRows(market) and prompts == 1
	and sounds == 0 and lights == 0 and emitters == 0 and post:FindFirstChild("Head") == nil, string.format("%d %d %d", parts, prompts, sounds))
check("the post streams atomically, tagged with its crow", post.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic
	and post:HasTag(Kit.Tag) and post:GetAttribute(Kit.SiteAttribute) == market.Id)
local prompt = promptOf(market.Id)
check("the post's prompt is Listen, on the Post", prompt ~= nil and prompt.ActionText == "Listen" and prompt.ObjectText == "Crow"
	and prompt.Parent.Name == Kit.Prop and prompt.MaxActivationDistance == Kit.ListenDistance and prompt.HoldDuration == 0
	and prompt:GetAttribute(Kit.SiteAttribute) == market.Id)
check("the Listen prompt needs line of sight, and only the Post and its footing can block a ray", prompt ~= nil
	and prompt.RequiresLineOfSight == true and (function()
		for _, d in post:GetDescendants() do
			if d.ClassName == "Part" and d.CanQuery and d.Name ~= Kit.Prop and d.Name ~= "Footing" then return false end
		end
		return true
	end)())
check("the footing stands on the floor and the post is solid", (function()
	local foot, pole = post:FindFirstChild("Footing"), post:FindFirstChild("Post")
	return foot.Anchored and foot.CanCollide and pole.CanCollide and math.abs(foot.Position.Y - (market.Site.Floor - 1.5)) < 1e-3
		and post:FindFirstChild("Cord").CanCollide == false
end)())

-- Too far: nothing is heard.
local before = publishes
stand(pa, market, 0, -(Kit.ListenDistance + 8))
check("from too far a listen hears nothing", Service.Listen(pa, market.Id) == "TooFar" and pa:GetAttribute(Kit.HeardAttribute) == nil
	and publishes == before and Service.Heard(pa, market.Id) == false)
check("an unknown crow hears nothing", Service.Listen(pa, "NoSuchCrow") == "NoSite")

-- One half: heard, remembered for the session, nothing saved.
stand(pa, market, 0, -3)
prompt.Triggered:Fire(pa)
check("one half is heard and sets nothing", Service.Heard(pa, market.Id) == true and recorded == 0 and publishes == before
	and not (store:Souls(A).world.discoveries or {}).TheSevenBowls and not sessions[A].Discoveries.TheSevenBowls)
check("the server tells the listener's client which line was heard", Kit.parseHeard(pa:GetAttribute(Kit.HeardAttribute)) == market.Id
	and pb:GetAttribute(Kit.HeardAttribute) == nil)
local firstHeard = pa:GetAttribute(Kit.HeardAttribute)
check("a repeat at the same crow within half a second is ignored", Service.Listen(pa, market.Id) == "Busy"
	and pa:GetAttribute(Kit.HeardAttribute) == firstHeard)
clock += 1
check("the same half again is still a half and saves nothing", Service.Listen(pa, market.Id) == "Half" and recorded == 0)
check("each hearing changes the heard value, so the line shows again", pa:GetAttribute(Kit.HeardAttribute) ~= firstHeard
	and Kit.parseHeard(pa:GetAttribute(Kit.HeardAttribute)) == market.Id)
check("another story's half does not complete this one", (function()
	local roll = Kit.byId("CrowRollMarket")
	stand(pa, roll, 0, -6)
	task.wait(0.6)
	stand(pa, roll, 0, -3)
	return Service.Listen(pa, roll.Id) == "Half" and recorded == 0
end)())
check("the Interact key beside a post is acknowledged", (function()
	local part = post:FindFirstChild(Kit.Prop)
	return interactables[1](A, part.Position) == true and interactables[1](A, part.Position + Vector3.new(0, 0, 80)) == nil
end)())

-- The other half: the story's flag, once.
stand(pa, terrace, 0, -6)
task.wait(0.6)
local tprompt = promptOf(terrace.Id)
check("the other half's post rises when the listener reaches it", tprompt ~= nil)
stand(pa, terrace, 0, -3)
local pub = publishes
tprompt.Triggered:Fire(pa)
check("both halves heard: the story's flag is saved once", store:Souls(A).world.discoveries.TheSevenBowls == true and recorded == 1
	and sessions[A].Discoveries.TheSevenBowls == true)
check("the flag is published to the player", publishes == pub + 1 and has("," .. published[A] .. ",", ",TheSevenBowls,"))
check("the heard value names the second half", Kit.parseHeard(pa:GetAttribute(Kit.HeardAttribute)) == terrace.Id)
clock += 1
check("hearing either half again saves nothing new", Service.Listen(pa, terrace.Id) == "Known" and recorded == 1)
check("no crow pays Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
check("the other player heard nothing and has no flag", Service.Heard(pb, market.Id) == false
	and not (store:Souls(B2).world.discoveries or {}).TheSevenBowls)

-- The second player: halves are their own; the second half before the first works the same.
stand(pb, terrace, 0, -3)
check("the second player's first half (the story's second) sets nothing", Service.Listen(pb, terrace.Id) == "Half" and recorded == 1)
-- Leaving the server forgets the halves heard this session, never the saved flags.
for _, fn in removing do fn(pb) end
check("leaving forgets the session's halves", Service.Heard(pb, terrace.Id) == false)
stand(pb, terrace, 0, -3)
check("after a rejoin that half counts again from the start", Service.Listen(pb, terrace.Id) == "Half" and recorded == 1)
stand(pb, market, 0, -6)
task.wait(0.6)
stand(pb, market, 0, -3)
check("then the other half sets their flag once", Service.Listen(pb, market.Id) == "Read" and recorded == 2
	and store:Souls(B2).world.discoveries.TheSevenBowls == true)

-- A player whose session is still loading: the halves are remembered, nothing is saved yet.
do
	local pc = newPlayer(4303)
	assert(store:Load(4303))
	stand(pc, market, 0, -3)
	check("without a session a first half is still heard", Service.Listen(pc, market.Id) == "Half")
	stand(pc, terrace, 0, -3)
	check("without a session both halves save nothing", Service.Listen(pc, terrace.Id) == "NoSession" and recorded == 2
		and not (store:Souls(4303).world.discoveries or {}).TheSevenBowls)
	join(4303)
	clock += 1
	check("once the session is up, the next hearing saves the story", Service.Listen(pc, terrace.Id) == "Read" and recorded == 3)
	away(pc, 0, 0)
end

-- A rejoin keeps the flag (set-only, from the profile).
sessions[A] = nil
join(A)
check("after a rejoin the story's flag stands", sessions[A].Discoveries.TheSevenBowls == true and has("," .. published[A] .. ",", ",TheSevenBowls,"))
check("after a rejoin a heard half of a found story is Known, saving nothing", (function()
	for _, fn in removing do fn(pa) end
	stand(pa, terrace, 0, -3)
	local first = Service.Listen(pa, terrace.Id)
	stand(pa, market, 0, -3)
	return first == "Half" and Service.Listen(pa, market.Id) == "Known" and recorded == 3
end)())

-- The Ashen Stair waits for its ground.
do
	local stair = Kit.byId("CrowRollStair")
	stand(pb, stair, 0, -6)
	task.wait(0.6)
	check("the Ashen Stair post waits for its region's ground", Service.Model(stair.Id) == nil)
	map:SetAttribute("RegionReadySeconds_MountainAscent", 2)
	task.wait(0.6)
	check("then rises", Service.Model(stair.Id) ~= nil)
end

-------------------------------------------------------------------------------------------------
-- 3. The client: the real WitnessBirds LocalScript code builds, moves and voices the crow near the player
-------------------------------------------------------------------------------------------------
local clientSource = read("src/client/Controllers/WitnessBirds.client.luau")
local plays: { any } = {}
roblox.implementMethod("Sound", "Play", function(self) table.insert(plays, self); rawset(self, "IsPlaying", true) end)
roblox.implementMethod("Sound", "Stop", function(self) rawset(self, "IsPlaying", false) end)
local newClient
do
	local first = assert(string.find(clientSource, "local function newClient(", 1, true))
	local after = assert(string.find(clientSource, "\nend\n", first, true))
	local cenv = setmetatable({ Kit = Kit, Assets = { Audio = { VesperRaven = "rbxassetid://9" } }, Instance = I, Vector3 = Vector3, CFrame = CFrame,
		Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim, Enum = roblox.Enum }, { __index = _G })
	newClient = luau.load(string.sub(clientSource, first, after + 4) .. "\nreturn newClient", { environment = cenv })()
end
do
	local folder = I.new("Folder")
	local client = newClient(folder)
	local roll = Kit.byId("CrowRollMarket")
	local marketPost = Service.Model(market.Id)
	local rollPost = Service.Model(roll.Id)
	check("both town posts are up on the server", marketPost ~= nil and rollPost ~= nil)
	-- each client holds its own replica of a streamed post
	local mine = marketPost:Clone()
	local function atCrow(crow, lx: number, lz: number): any
		return (frameOf(crow.Site) * CFrame.new(lx, 3, lz)).Position
	end
	local now = 50
	client.step(atCrow(market, 0, -6), now)
	check("no crow before its post streams in", client.model(market.Id) == nil and #folder:GetChildren() == 0)
	client.track(mine)
	client.step(atCrow(market, 0, -Kit.Raise - 30), now)
	check("a streamed post far from the player raises no crow", client.model(market.Id) == nil)
	client.step(atCrow(market, 0, -(Kit.Raise - 10)), now)
	local crow = client.model(market.Id)
	check("the crow is built near the player, on this client only", crow ~= nil and crow.Parent == folder and marketPost:FindFirstChild("Head") == nil)
	local cparts, csounds, clights, cemit, cprompts = 0, 0, 0, 0, 0
	for _, d in crow:GetDescendants() do
		if d.ClassName == "Part" then
			cparts += 1
			check("crow/" .. d.Name .. ": anchored, not solid, not hit by rays or touches", d.Anchored == true and d.CanCollide == false
				and d.CanQuery == false and d.CanTouch == false)
		elseif d.ClassName == "Sound" then csounds += 1
		elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" then clights += 1
		elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" or d.ClassName == "Fire" then cemit += 1
		elseif d.ClassName == "ProximityPrompt" then cprompts += 1 end
	end
	check("the crow is its rows and one quiet sound, with nothing that glows", cparts == #Kit.CrowRows and csounds == 1 and clights == 0
		and cemit == 0 and cprompts == 0, string.format("%d %d", cparts, csounds))
	local head, body = crow:FindFirstChild("Head"), crow:FindFirstChild("Body")
	local perch = frameOf(market.Site) * CFrame.new(Kit.Perch[1], Kit.Perch[2], Kit.Perch[3])
	check("the crow sits on its post's perch", (function()
		local feet = perch:PointToObjectSpace(crow:FindFirstChild("LegL").Position)
		return math.abs(feet.Y - 0.175) < 0.05 and (body.Position - perch.Position).Magnitude < 1.2
	end)())
	-- Idle: the head and wings move by the kit's pose; nothing changes colour or transparency.
	local looks: { [any]: any } = {}
	for _, d in crow:GetDescendants() do
		if d.ClassName == "Part" then looks[d] = { d.Transparency, d.Color, d.Material } end
	end
	local headAt, bodyAt = head.CFrame, body.CFrame
	local moved, worstStep, prev = false, 0, head.Position
	for k = 1, 240 do
		now += 1 / 60
		client.step(atCrow(market, 0, -6), now)
		local p = head.Position
		worstStep = math.max(worstStep, (p - prev).Magnitude * 60)
		prev = p
		if (head.CFrame.Position - headAt.Position).Magnitude > 1e-3 or not head.CFrame.LookVector:FuzzyEq(headAt.LookVector, 1e-4) then moved = true end
	end
	check("near the player the head moves (look and bob)", moved)
	check("the head moves slowly (under 2 studs a second)", worstStep <= 2, worstStep)
	check("the body sits still", (body.CFrame.Position - bodyAt.Position).Magnitude < 1e-6)
	check("the pose follows the kit (the head turns about the neck by Kit.pose)", (function()
		local yaw, bob = Kit.pose(now + market.Phase)
		local frame = perch * CFrame.Angles(0, math.rad(market.Turn), 0)
		local neck = CFrame.new(Kit.Neck[1], Kit.Neck[2], Kit.Neck[3])
		local row = Kit.CrowRows[8]
		local want = frame * neck * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(bob), 0, 0) * neck:Inverse()
			* CFrame.new(row.At[1], row.At[2], row.At[3])
		return row.Name == "Head" and (head.Position - want.Position).Magnitude < 1e-3
	end)())
	check("nothing on the crow changes colour, material or transparency", (function()
		for part, look in looks do
			if part.Transparency ~= look[1] or part.Color ~= look[2] or part.Material ~= look[3] then return false end
		end
		return true
	end)())
	-- Far from the player it holds still.
	local still = head.CFrame
	now += 2
	client.step(atCrow(market, 0, -(Kit.AnimateWithin + 20)), now)
	check("beyond the animate ring the crow holds still", head.CFrame.Position:FuzzyEq(still.Position, 1e-6))

	-- The heard line: shown in a bubble over this crow, with a quiet caw eased in from silence.
	local sound = crow:FindFirstChildWhichIsA("Sound", true)
	check("the caw is set quiet and silent until heard", sound ~= nil and sound.Volume == 0 and sound.Looped == false
		and math.abs(sound.PlaybackSpeed - Kit.Caw.Pitch) < 1e-6 and sound.RollOffMaxDistance <= Kit.Caw.Reach and #plays == 0)
	client.step(atCrow(market, 0, -3), now)
	check("a line for a crow not raised shows nothing", client.heard("CrowRopeStair#1", {}, now) == false)
	check("the heard line shows over its crow", client.heard("CrowBowlsMarket#1", {}, now) == true and client.lineText(market.Id) == market.Line)
	check("the caw starts once, from silence", #plays == 1 and plays[1] == sound and sound.Volume == 0)
	local volumes, jump = { sound.Volume }, 0
	for _ = 1, 60 do
		now += 1 / 60
		client.step(atCrow(market, 0, -3), now)
		table.insert(volumes, sound.Volume)
		jump = math.max(jump, volumes[#volumes] - volumes[#volumes - 1])
	end
	local rising = true
	for k = 2, #volumes do
		if volumes[k] < volumes[k - 1] - 1e-9 then rising = false end
	end
	check("the caw eases up and never drops back", rising)
	check("no step of the caw is a sudden loud start (a fifth of the peak at most)", jump <= Kit.Caw.Peak / 5 + 1e-9, jump)
	check("the caw settles at its quiet peak", math.abs(sound.Volume - Kit.Caw.Peak) < 1e-6, sound.Volume)
	check("the bubble is a plain card that does not glow", (function()
		local gui = crow:FindFirstChildWhichIsA("BillboardGui", true)
		local label = gui and gui:FindFirstChildWhichIsA("TextLabel", true)
		return gui ~= nil and label ~= nil and label.Text == market.Line and gui.MaxDistance <= Kit.LineLeave + 12
	end)())
	-- Once the story is found, either half's crow says the whole story.
	check("once the story is found the crow says both halves", client.heard("CrowBowlsMarket#2", { TheSevenBowls = true }, now) == true
		and client.lineText(market.Id) == Kit.whole(Kit.story("TheSevenBowls") :: any))
	now += Kit.LineSeconds + 0.1
	client.step(atCrow(market, 0, -3), now)
	check("the line closes after its time", client.lineText(market.Id) == nil and crow:FindFirstChildWhichIsA("BillboardGui", true) == nil)
	client.heard("CrowBowlsMarket#3", {}, now)
	client.step(atCrow(market, 0, -(Kit.LineLeave + 6)), now + 0.1)
	check("walking off closes the line", client.lineText(market.Id) == nil)
	-- Streaming out: past the drop ring, or when the post streams out, the crow goes.
	client.step(atCrow(market, 0, -(Kit.Drop + 20)), now + 0.2)
	check("past the drop ring the crow is taken down", client.model(market.Id) == nil and crow.Parent == nil)
	client.step(atCrow(market, 0, -6), now + 0.3)
	check("walking back raises it again", client.model(market.Id) ~= nil)
	client.untrack(mine)
	client.step(atCrow(market, 0, -6), now + 0.4)
	check("when its post streams out the crow goes with it", client.model(market.Id) == nil and #folder:GetChildren() == 0)
	client.track(rollPost:Clone())
	client.step(nil, now + 0.5)
	check("with no character nothing is raised", client.model(roll.Id) == nil)
end

-- Streaming on the server: taken down a minute after the last player leaves.
away(pa, 0, 0)
away(pb, 0, 0)
task.wait(0.6)
check("posts stay up while their idle time runs", Service.Model(market.Id) ~= nil)
clock += Kit.UnloadAfter + 1
task.wait(0.6)
check("every post is taken down a minute after the last player leaves", (function()
	for _, crow in Kit.Crows do
		if Service.Model(crow.Id) ~= nil then return false end
	end
	return post.Parent == nil
end)())
Service.Destroy()
check("stopping releases the Interact handler and the leave hook", #interactables == 0 and #removing == 0)
check("no sweep warned", warnings == 0, warnings)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps WitnessBirds", has(project, '"WitnessBirds": {\n            "$path": "src/shared/WitnessBirds.luau"'))
check("default.project.json maps WitnessBirdService", has(project, '"WitnessBirdService": {\n            "$path": "src/server/Services/WitnessBirdService.luau"'))
check("default.project.json maps the WitnessBirds LocalScript", has(project, '"WitnessBirds": {\n          "$path": "src/client/Controllers/WitnessBirds.client.luau"'))
local boot = read("src/server/Bootstrap.server.luau")
check("the server starts the crows' posts in a pcall and stops them on shutdown", has(boot, "Services:WaitForChild(\"WitnessBirdService\", 10)")
	and has(boot, "table.insert(disconnectors, crows.Destroy)") and has(boot, "local crowsStarted, crowsError = pcall(function()"))
check("a story saves through ReadFind with no flag before it", has(serviceSource, "WorldService.ReadFind(player.UserId, story.Id)"))
check("no new remote, no Essence, no combat rule", not has(serviceSource, "RemoteEvent") and not has(serviceSource, "RemoteFunction")
	and not has(serviceSource, "Essence") and not has(serviceSource, "Unbanked") and not has(serviceSource, "CombatRules")
	and not has(clientSource, "RemoteEvent") and not has(clientSource, "RemoteFunction"))
for name, text in { service = serviceSource, client = clientSource } do
	check("the " .. name .. " makes nothing that flashes (no tweens, Neon, lights, particles, random)", not has(text, "TweenService")
		and not has(text, "Neon") and not has(text, "PointLight") and not has(text, "SpotLight") and not has(text, "ParticleEmitter")
		and not has(text, "math.random") and not has(text, "Flicker") and not has(text, ".Transparency ="))
end
check("the server builds no crow and plays no sound", not has(serviceSource, "CrowRows") and not has(serviceSource, "Instance.new(\"Sound\")"))
check("the client follows the server's heard value, the tag and the discoveries", has(clientSource, "player:GetAttributeChangedSignal(Kit.HeardAttribute)")
	and has(clientSource, "CollectionService:GetInstanceAddedSignal(Kit.Tag):Connect(client.track)")
	and has(clientSource, "CollectionService:GetInstanceRemovedSignal(Kit.Tag):Connect(client.untrack)")
	and has(clientSource, "Kit.parseFound(player:GetAttribute(\"AsuraDiscoveries\"))"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
check("no DataStore is opened", not has(serviceSource, "DataStoreService") and not has(clientSource, "DataStoreService")
	and not has(read("src/shared/WitnessBirds.luau"), "DataStore"))
check("the probe exists and reports through Log and Done", has(read("tools/probes/m3_03_crows.luau"), "script:SetAttribute(\"Done\"")
	and has(read("tools/probes/m3_03_crows.luau"), "script:SetAttribute(\"Log\""))

print(string.format("witness birds: %d stories, %d crows, %d post parts in all, %d parts a crow, 1 sound a crow; %d passed, %d failed", #Kit.Stories,
	#Kit.Crows, postParts, #Kit.CrowRows, passed, failed))
if failed > 0 then
	process.exit(1)
end
