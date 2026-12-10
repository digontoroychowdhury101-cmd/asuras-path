--!nonstrict
-- Expansion card M3-01, "Walls that remember" (DESIGN.md EX-12). The offline half of its acceptance:
--   1. the kit builds each wall, its crack and its room from one data row per wall, on real built ground (the rows
--      are re-checked against the terrain, the roads, every keep-out and the dressing);
--   2. the server counts hits (the real HiddenWallService on its CharacterService whiff path, with the distance,
--      facing, reach and rate checks), the third hit saves a discovery once (the real WorldService.ReadFind against
--      the real ProfileStore), the opened wall stays open after a rejoin, and another player's wall stays shut
--      (server seals stay solid; the real client code opens only the opener's copy);
--   3. each room holds exactly one T1 find, readable only by a player the wall opened for, paying nothing;
--   4. this suite covers the hit count and the saved flag. The Play probe is tools/probes/m3_01_walls.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_walls_that_remember.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/HiddenWalls")
local Layout = require("../src/shared/LandmarkLayout")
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
-- 1. One row per wall, on built ground in its region, clear of everything else
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local REGIONS = { Forest = "BellwoodHiddenRoom", AridBasin = "SaltreachHiddenRoom", Snowfields = "FrostmereHiddenRoom", GoldenRavine = "AmberfallHiddenRoom" }
check("four walls", #Kit.Walls == 4, #Kit.Walls)
local seen: { [string]: boolean } = {}
for _, wall in Kit.Walls do
	check(wall.Id .. ": one wall per region (Bellwood, Saltreach, Frostmere)", REGIONS[wall.Region] == wall.Id and not seen[wall.Region])
	seen[wall.Region] = true
	check(wall.Id .. ": the id is a save identifier", string.match(wall.Id, "^[%w_]+$") ~= nil and #wall.Id <= 64)
	check(wall.Id .. ": byId finds it", Kit.byId(wall.Id) == wall)
	check(wall.Id .. ": not a walk-up discovery or another find", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == wall.Id then return false end
		end
		return Overworld.Landmarks[wall.Id] == nil and Overworld.Caches[wall.Id] == nil and Overworld.Lore[wall.Id] == nil
	end)())
	check(wall.Id .. ": a spot note", #wall.Why > 20 and #wall.Name > 0)
end
check("Kit.byId refuses an unknown id", Kit.byId("NoSuchWall") == nil)

-- Keep-outs: arrival points, landmarks, arenas, the Shen barrier and lake, fights, finds, water, the town.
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
local town: { any } = {}
for _, r in D.Roads do
	local street = Overworld.TerrainDef.Pad.Town
	if r.A == street.A and r.B == street.B then -- Qasr Melh's street (TerrainDef.Road.TownPaint*), with its paving's fade
		local run, road = 0, Overworld.TerrainDef.Road
		for k = 2, #r.Points do
			local a, b = r.Points[k - 1], r.Points[k]
			local seg = dist(a[1], a[2], b[1], b[2])
			if run + seg >= road.TownPaintFrom - road.TownPaintEndBlend and run <= road.TownPaintTo + road.TownPaintEndBlend then
				table.insert(town, { a, b })
			end
			run += seg
		end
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

-- Dressing that could stand on a spot: the Bellwood slice and the Saltreach and Frostmere biome plans.
local Slice = require("../src/shared/SliceDressing")
local Biome = require("../src/shared/BiomeDressing")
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
addPlacements(Biome.plan("AridBasin").Placements, Biome.Pieces)
addPlacements(Biome.plan("Snowfields").Placements, Biome.Pieces)
check("the dressing plans are read", #dressing > 1000, #dressing)

local REACH = Kit.PlinthHalf * math.sqrt(2) -- the plinth's half-diagonal
for _, wall in Kit.Walls do
	local id = wall.Id
	local b = Overworld.Regions[wall.Region].Bounds
	check(id .. ": inside its region's box, clear of the border bands", math.abs(wall.X - b.Center.X) <= b.Size.X / 2 - 220
		and math.abs(wall.Z - b.Center.Z) <= b.Size.Z / 2 - 220)
	check(id .. ": its region owns the spot", Overworld.regionAt(wall.X, wall.Y + 2, wall.Z) == wall.Region)
	check(id .. ": Y is heightAt", math.abs(Overworld.heightAt(wall.X, wall.Z) - wall.Y) < 0.05, Overworld.heightAt(wall.X, wall.Z))
	check(id .. ": walkable, far from the world's edge", Overworld.edgeInset(wall.X, wall.Z) >= 80)
	-- The ground under the plinth: level, dry, off the road, and the plinth sits on it.
	local lo, hi, wet = math.huge, -math.huge, false
	for i = -3, 3 do
		for j = -3, 3 do
			local lx, lz = i * Kit.PlinthHalf / 3, j * Kit.PlinthHalf / 3
			local x, z = Kit.toWorld(wall, lx, lz)
			local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet = wet or roadW > 0 or channelW > 0 or chasmW > 0
		end
	end
	check(id .. ": no road, channel or chasm under the plinth", not wet)
	check(id .. ": the ground under the plinth is level (1.2 studs at most)", hi - lo <= 1.2, hi - lo)
	local top = hi + Kit.FloorLift
	check(id .. ": the floor stands just above the highest written ground", wall.Floor - top >= Kit.FloorPad - 0.05 and wall.Floor - top <= Kit.FloorPad + 0.3,
		wall.Floor - top)
	check(id .. ": the plinth sinks at least a stud into the lowest ground", (wall.Floor - 4) <= lo + Kit.FloorLift - 1)
	local _, material = Overworld.surfaceAt(wall.X, wall.Z)
	check(id .. ": built ground, not water", material ~= "Water" and wall.Y > Overworld.Frame.WaterY + 20, material)
	-- The road: the named one is the nearest, close enough to see, and the front faces it.
	local d, rx, rz, key = nearestRoad(wall.X, wall.Z)
	check(id .. ": the named road is the nearest", key == wall.Road, key)
	check(id .. ": off the road, within reach of it (36 to 80 studs)", d >= 36 and d <= 80, d)
	local fx, fz = Kit.toWorld(wall, 0, -1)
	local ax, az = (fx - wall.X), (fz - wall.Z)
	local tx, tz = (rx - wall.X) / d, (rz - wall.Z) / d
	check(id .. ": the cracked front faces the road", ax * tx + az * tz >= math.cos(math.rad(10)), ax * tx + az * tz)
	local steps, worst, prev = math.max(8, math.floor(d / 4)), 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local t = i / steps
		local h = Overworld.heightAt(rx + (wall.X - rx) * t, rz + (wall.Z - rz) * t)
		worst = math.max(worst, math.abs(h - prev) / (d / steps))
		prev = h
	end
	check(id .. ": a gentle walk from the road (grade under 0.45)", worst <= 0.45, worst)
	-- Keep-outs.
	for _, p in points do
		check(id .. ": clear of " .. p.Why, dist(wall.X, wall.Z, p.X, p.Z) >= p.R, dist(wall.X, wall.Z, p.X, p.Z))
	end
	for _, bx in boxes do
		check(id .. ": outside " .. bx.Why, not (wall.X > bx.X0 and wall.X < bx.X1 and wall.Z > bx.Z0 and wall.Z < bx.Z1))
	end
	for _, rv in Overworld.TerrainDef.Rivers do
		local near = math.huge
		for k = 2, #rv.Points do
			local a, c = rv.Points[k - 1], rv.Points[k]
			near = math.min(near, (segDist(wall.X, wall.Z, a[1], a[2], c[1], c[2])))
		end
		check(id .. ": clear of the " .. rv.Id .. " and its banks", near >= rv.Width / 2 + rv.Bank + 40, near)
	end
	for _, p in D.Pads do
		local reach = p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + REACH + 10
		check(id .. ": clear of pad " .. tostring(p.Id), dist(wall.X, wall.Z, p.X, p.Z) >= reach)
	end
	for _, s in town do
		check(id .. ": clear of Qasr Melh", (segDist(wall.X, wall.Z, s[1][1], s[1][2], s[2][1], s[2][2])) >= 220)
	end
	local worstGap, by = math.huge, ""
	for _, q in dressing do
		local gap = dist(wall.X, wall.Z, q.X, q.Z) - q.R - REACH
		if gap < worstGap then worstGap, by = gap, tostring(q.Id) end
	end
	check(id .. ": no dressing placement stands on it", worstGap >= 2, string.format("%.1f by %s", worstGap, by))
end
for i = 1, #Kit.Walls do
	for j = i + 1, #Kit.Walls do
		local a, c = Kit.Walls[i], Kit.Walls[j]
		check(a.Id .. " and " .. c.Id .. " are far apart (one streams at a time)", dist(a.X, a.Z, c.X, c.Z) > 2 * Kit.Activate)
	end
end

-------------------------------------------------------------------------------------------------
-- 1, 3. The kit: shell, seal, crack, room and one find per wall, within the card's budget
-------------------------------------------------------------------------------------------------
local MATERIALS = { Slate = true, Grass = true, Sandstone = true, Salt = true, Basalt = true, Snow = true, Wood = true, Metal = true,
	Fabric = true, SmoothPlastic = true }
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secrets", "beckon", "!", "—", "–", ";" }
local audio = read("src/shared/PresentationAssets.luau")
local rolesOf: { [string]: number } = {}
for _, row in Kit.Shell do rolesOf[row.Role] = (rolesOf[row.Role] or 0) + 1 end
check("the seal is two stone halves", rolesOf.Seal == 2)
check("the crack is three thin slabs", rolesOf.Crack == 3)
check("rubble waits for the opening, chips lie under the crack", (rolesOf.Rubble or 0) >= 2 and (rolesOf.Chip or 0) >= 1)
local shellBy: { [string]: any } = {}
for _, row in Kit.Shell do shellBy[row.Name] = shellBy[row.Name] or row end
do
	local L, R = shellBy.SealLeft, shellBy.SealRight
	local leftX0, rightX1 = L.At[1] - L.Size[1] / 2, R.At[1] + R.Size[1] / 2
	check("the seal fills the opening", math.abs(leftX0 + Kit.SealHalf) < 1e-6 and math.abs(rightX1 - Kit.SealHalf) < 1e-6
		and math.abs(L.Size[2] - Kit.SealHeight) < 1e-6 and math.abs(R.Size[2] - Kit.SealHeight) < 1e-6)
	check("the left half's face is the front plane", math.abs(L.At[3] - L.Size[3] / 2 - Kit.Front) < 1e-6)
	local proud = Kit.Front - (R.At[3] - R.Size[3] / 2)
	check("the right half stands proud of the front", proud >= 0.4 and proud <= 0.8, proud)
	local edge = R.At[1] - R.Size[1] / 2
	for _, row in Kit.Shell do
		if row.Role == "Crack" then
			check(row.Name .. ": thin (a seam, not a stripe)", row.Size[1] <= 0.08)
			check(row.Name .. ": on the proud half's left-facing side", math.abs(row.At[1] + row.Size[1] / 2 - edge) < 0.02
				and row.At[3] + row.Size[3] / 2 <= Kit.Front + 1e-6 and row.At[3] - row.Size[3] / 2 >= R.At[3] - R.Size[3] / 2 - 1e-6)
			check(row.Name .. ": set back from the proud face (edge-on from the front)", row.At[3] - row.Size[3] / 2 > R.At[3] - R.Size[3] / 2)
		end
	end
	check("the opening lets a body through (4 wide, 6 high)", 2 * Kit.SealHalf >= 3.5 and Kit.SealHeight >= 5.5)
	check("the lintel sits on the opening", math.abs(shellBy.Lintel.At[2] - shellBy.Lintel.Size[2] / 2 - Kit.SealHeight) < 1e-6)
	check("the plinth top is the floor", math.abs(shellBy.Plinth.At[2] + shellBy.Plinth.Size[2] / 2) < 1e-6
		and math.abs(shellBy.Plinth.Size[1] / 2 - Kit.PlinthHalf) < 1e-6)
end
for _, wall in Kit.Walls do
	local id = wall.Id
	local rows = Kit.partsOf(wall)
	check(id .. ": within 60 parts", #rows <= Kit.MaxParts and Kit.MaxParts == 60 and #rows == #Kit.Shell + #wall.Room, #rows)
	check(id .. ": one sound at most", Kit.MaxSounds == 1 and wall.Sound ~= nil)
	local names: { [string]: any } = {}
	local props = 0
	for _, row in rows do
		names[row.Name] = names[row.Name] or row
		local colorKey, material = Kit.look(wall, row)
		check(id .. "/" .. row.Name .. ": colour and material are known", Kit.Colors[colorKey] ~= nil and MATERIALS[material] == true, material)
		check(id .. "/" .. row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		check(id .. "/" .. row.Name .. ": a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
		if row.Role == "Prop" then props += 1 end
	end
	check(id .. ": exactly one find in the room", props == 1, props)
	local find = names[wall.Prop.Part]
	check(id .. ": the find's row is the prop", find ~= nil and find.Role == "Prop")
	for _, row in wall.Room do
		check(id .. "/" .. row.Name .. ": inside the room", math.abs(row.At[1]) <= 3.95 and math.abs(row.At[3]) <= 3.95
			and row.At[2] >= 0 and row.At[2] <= 7)
	end
	if find then
		check(id .. ": the find is at the back of the room", find.At[3] >= 1.5)
		-- From anywhere in front of the closed seal the prompt is out of reach.
		local frontGap = find.At[3] - (Kit.Front - 1)
		check(id .. ": the prompt cannot be reached from the front", frontGap > Kit.ReadDistance + 2, frontGap)
	end
	check(id .. ": the light sits on a room part and is steady and dim", names[wall.Light.On] ~= nil and wall.Light.Brightness <= 1
		and wall.Light.Range <= 12)
	check(id .. ": the draught sits on the crack", names[wall.Sound.On] ~= nil and names[wall.Sound.On].Role == "Crack")
	check(id .. ": the draught is a project audio slot", has(audio, wall.Sound.Key .. " = \"rbxassetid://"))
	check(id .. ": the draught is quiet and short", wall.Sound.Volume <= 0.2 and wall.Sound.Reach <= 20)
	-- The reading (T1, antislop): a title and two or three short plain lines.
	local lines = wall.Prop.Lines
	check(id .. ": a title and two or three lines", #wall.Prop.Title > 0 and #lines >= 2 and #lines <= 3 and #wall.Prop.Object > 0)
	for _, line in lines do
		check(id .. ": a short line: " .. line, #line <= 90 and not has(line, "\n"))
		local lower = string.lower(line)
		for _, word in BANNED do
			check(id .. ": plain (" .. word .. ")", not has(lower, word))
		end
	end
	check(id .. ": the text is the lines", Kit.textOf(wall) == table.concat(lines, "\n"))
end
check("the Bellwood find ties to the seventh bell", has(Kit.textOf(Kit.byId("BellwoodHiddenRoom")), "seventh"))
check("the Saltreach find ties to the Compact's weighing", has(string.lower(Kit.textOf(Kit.byId("SaltreachHiddenRoom"))), "weights")
	or has(string.lower(Kit.textOf(Kit.byId("SaltreachHiddenRoom"))), "heavy set"))
check("the Frostmere find ties to the Chapter's burials", has(string.lower(Kit.textOf(Kit.byId("FrostmereHiddenRoom"))), "buried"))
check("the Bellwood tally has seven cuts, the seventh struck", (function()
	local cuts, strike = 0, 0
	for _, row in Kit.byId("BellwoodHiddenRoom").Room do
		if row.Name == "TallyCut" then cuts += 1 elseif row.Name == "TallyStrike" then strike += 1 end
	end
	return cuts == 7 and strike == 1
end)())
check("parseFound reads the discoveries attribute", (function()
	local f = Kit.parseFound("A,BellwoodHiddenRoom,C")
	return f.BellwoodHiddenRoom == true and f.A == true and next(Kit.parseFound(nil)) == nil and next(Kit.parseFound("")) == nil
end)())

-------------------------------------------------------------------------------------------------
-- 2. The real ReadFind (no `after`): saved once, set-only, pays nothing; the ledger's lock is unchanged
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B = 3101, 3102
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "hiddenwalls", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
assert(store:Load(A))
assert(store:Load(B))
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
-- A session as WorldService builds it on join: the saved discoveries cloned from the profile.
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
		enqueue = function(s, _label, run)
			local ok, _err, fresh = run({ RecordDiscovery = function(_, ...)
				local a, b, c = store:RecordDiscovery(...)
				if c then recorded += 1 end
				return a, b, c
			end })
			assert(ok)
		end,
	}
	ReadFind = luau.load(string.sub(world, first, after + 4) .. "\nreturn WorldService.ReadFind", { environment = env })()
	local body = string.sub(world, first, after)
	check("ReadFind without `after` needs no flag", has(body, "if after and not s.Minibosses[after] then"))
	check("ReadFind pays nothing", not has(body, "Unbanked") and not has(body, "Essence") and not has(body, "essence") and has(body, "RecordDiscovery"))
	join(B)
	check("the M1-03 ledger still waits on its flag", ReadFind(B, "GraveRobberLedger", "GraveRobberCaptain") == "Locked")
	sessions[B] = nil
end

-------------------------------------------------------------------------------------------------
-- 2, 3. The real HiddenWallService: streamed build, the whiff path, the third hit, the find, a rejoin
-------------------------------------------------------------------------------------------------
local task = require("@lune/task")
local I = roblox.Instance
local clock = 100
local map = I.new("Folder")
map.Name = Overworld.Root
map:SetAttribute("RegionReadySeconds_Forest", 1)
map:SetAttribute("RegionReadySeconds_AridBasin", 1)
local players: { any } = {}
local entities: { [number]: any } = {}
local listeners: { any } = {}
local interactables: { any } = {}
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
local pa, pb = newPlayer(A), newPlayer(B)
local sweeps = 0
local Players = {
	GetPlayers = function()
		sweeps += 1
		return players
	end,
	PlayerRemoving = { Connect = function() return { Disconnect = function() end } end },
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

local bell = Kit.byId("BellwoodHiddenRoom")
local salt = Kit.byId("SaltreachHiddenRoom")
local frost = Kit.byId("FrostmereHiddenRoom")
local function frameOf(wall)
	return CFrame.new(wall.X, wall.Floor, wall.Z) * CFrame.Angles(0, math.rad(wall.Yaw), 0)
end
-- Stands a player in a wall's frame (y 3 over the floor), facing into the wall (+Z) or out of it.
local function stand(player, wall, lx: number, lz: number, inward: boolean?)
	local frame = frameOf(wall)
	local at = (frame * CFrame.new(lx, 3, lz)).Position
	local toward = (frame * CFrame.new(lx, 3, lz + (if inward == false then -1 else 1))).Position
	player.Root.CFrame = CFrame.lookAt(at, toward)
end
local function away(player, x: number, z: number)
	player.Root.CFrame = CFrame.new(x, 200, z)
end
-- A swing that touched no foe, as CharacterService emits it, with its blade tip in the wall frame.
local function whiff(userId: number, wall, tipZ: number, kind: string?, tipX: number?, tipY: number?)
	local tip = (frameOf(wall) * CFrame.new(tipX or 0, tipY or 3, tipZ)).Position
	for _, listener in listeners do
		listener({ Kind = kind or "Whiff", Source = userId, Target = 0, Value = 0 }, tip)
	end
end
local GOOD = Kit.Front - 2.5 -- root 2.5 studs out from the face
local TIP = Kit.Front + 0.5 -- the blade reached the face

away(pa, bell.X + 300, bell.Z)
away(pb, bell.X - 200, bell.Z + 100)
Service.Start()
task.wait(0.1)
check("the service listens to combat events", #listeners == 1)
local model = Service.Model(bell.Id)
check("the Bellwood wall is raised for players within range once its ground is written", model ~= nil and model.Parent == map)
check("walls far from every player are not raised", Service.Model(salt.Id) == nil and Service.Model(frost.Id) == nil)
local parts, sounds, prompts, lights, roles = 0, 0, 0, 0, {}
for _, d in model:GetDescendants() do
	if d.ClassName == "Part" then
		parts += 1
		local role = d:GetAttribute(Kit.RoleAttribute)
		roles[role] = (roles[role] or 0) + 1
	elseif d.ClassName == "Sound" then sounds += 1
	elseif d.ClassName == "ProximityPrompt" then prompts += 1
	elseif d.ClassName == "PointLight" then lights += 1 end
end
check("the raised wall holds every row, one sound, one prompt, one light", parts == #Kit.partsOf(bell) and sounds == 1 and prompts == 1 and lights == 1,
	string.format("%d %d %d %d", parts, sounds, prompts, lights))
check("every part carries its role", roles.Seal == 2 and roles.Crack == 3 and roles.Prop == 1)
check("the wall streams atomically, tagged with its id", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic
	and model:HasTag(Kit.Tag) and model:GetAttribute(Kit.WallAttribute) == bell.Id)
local function seals(m)
	local list = {}
	for _, d in m:GetDescendants() do
		if d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute) == "Seal" then table.insert(list, d) end
	end
	return list
end
for _, s in seals(model) do
	check("server seal " .. s.Name .. " is solid and shown", s.CanCollide == true and s.Transparency == 0 and s.CanQuery == true)
end
local prop = model:FindFirstChild(bell.Prop.Part)
local promptPart = prop and prop:FindFirstChildOfClass("ProximityPrompt")
check("the find carries the read prompt, short-reaching", promptPart ~= nil and promptPart.MaxActivationDistance == Kit.ReadDistance)
do -- the crack in the world: on the left of the proud half, as the road sees it
	local crack, right = model:FindFirstChild("CrackMid"), model:FindFirstChild("SealRight")
	local frame = frameOf(bell)
	local c, r = frame:PointToObjectSpace(crack.Position), frame:PointToObjectSpace(right.Position)
	check("the built crack is left of the proud half and in front of the face", c.X < r.X and c.Z < Kit.Front)
end

-- Players join (their sessions are built from the saved profile).
join(A)
join(B)
local essenceA, essenceB = store:Souls(A).essence, store:Souls(B).essence

-- Hits that do not count.
stand(pa, bell, 0, GOOD)
whiff(A, bell, TIP, "Hit")
check("a swing that hit a foe is not a hit on the wall", Service.Hits(A, bell.Id) == 0)
whiff(-77, bell, TIP)
check("a foe's whiff is not a hit", Service.Hits(A, bell.Id) == 0)
stand(pa, bell, 0, GOOD, false)
whiff(A, bell, TIP)
check("facing away does not count", Service.Hits(A, bell.Id) == 0)
stand(pa, bell, 0, Kit.Front - Kit.Hit.Reach - 3)
whiff(A, bell, Kit.Front - Kit.Hit.Reach + 3)
check("too far from the seal does not count", Service.Hits(A, bell.Id) == 0)
stand(pa, bell, Kit.SealHalf + Kit.Hit.Side + 2, GOOD)
whiff(A, bell, TIP)
check("beside the seal (in front of the pier) does not count", Service.Hits(A, bell.Id) == 0)
stand(pa, bell, 0, Kit.Front + 3)
whiff(A, bell, Kit.Front + 5)
check("from inside the wall line does not count", Service.Hits(A, bell.Id) == 0)
stand(pa, bell, 0, GOOD)
whiff(A, bell, Kit.Front - Kit.Hit.Short - 1)
check("a blade that stops short of the face does not count", Service.Hits(A, bell.Id) == 0)

-- Counted hits, the rate limit and the third hit.
whiff(A, bell, TIP)
check("a swing into the crack counts", Service.Hits(A, bell.Id) == 1)
clock += Kit.Hit.MinGap / 2
whiff(A, bell, TIP)
check("a second hit inside the rate limit does not count", Service.Hits(A, bell.Id) == 1)
clock += 1
stand(pb, bell, 0.8, GOOD)
whiff(B, bell, TIP)
clock += 1
whiff(B, bell, TIP)
check("another player's hits are counted for that player", Service.Hits(B, bell.Id) == 2 and Service.Hits(A, bell.Id) == 1)
clock += 1
whiff(A, bell, TIP)
check("the second hit counts", Service.Hits(A, bell.Id) == 2 and not Service.IsOpen(A, bell.Id))
check("nothing is saved before the third hit", recorded == 0 and not (store:Souls(A).world.discoveries or {})[bell.Id])
clock += 1
local before = publishes
whiff(A, bell, TIP)
check("the third hit opens the wall for that player", Service.IsOpen(A, bell.Id) and Service.Hits(A, bell.Id) == 0)
check("opening saves the discovery flag", store:Souls(A).world.discoveries[bell.Id] == true and recorded == 1)
check("opening publishes the discovery to that player", publishes == before + 1 and Kit.parseFound(published[A])[bell.Id] == true)
check("opening pays no Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
clock += 1
whiff(A, bell, TIP)
clock += 1
whiff(A, bell, TIP)
check("hits on an opened wall save nothing more", recorded == 1 and publishes == before + 1 and Service.Hits(A, bell.Id) == 0)
check("the other player's wall stays shut", not Service.IsOpen(B, bell.Id) and Service.Hits(B, bell.Id) == 2
	and not (store:Souls(B).world.discoveries or {})[bell.Id] and not Kit.parseFound(published[B])[bell.Id])
for _, s in seals(model) do
	check("after the opening the server seal " .. s.Name .. " stays solid for everyone", s.CanCollide == true and s.Transparency == 0)
end

-- The find.
check("the find is out of reach from outside", Service.Read(pa, bell.Id) == "TooFar" and pa.Gui:FindFirstChild("HiddenWallNote") == nil)
stand(pb, bell, 0, 1.5)
check("a player the wall has not opened for reads nothing, even inside", Service.Read(pb, bell.Id) == "Closed"
	and pb.Gui:FindFirstChild("HiddenWallNote") == nil)
stand(pa, bell, 0, 1.5)
check("the opener reads the find", Service.Read(pa, bell.Id) == "Read")
local note = pa.Gui:FindFirstChild("HiddenWallNote")
local card = note and note:FindFirstChild("Card")
check("the note opens in the reader's own PlayerGui only", note ~= nil and note.ClassName == "BillboardGui" and note.Adornee == prop
	and pb.Gui:FindFirstChild("HiddenWallNote") == nil)
do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the note must stay drawn from the
	-- farthest spot where the server still keeps it open (ReadDistance + NOTE_LEAVE) plus that boom.
	local cam = read("src/client/Controllers/CameraController.luau")
	local ox, oy = string.match(cam, "local BASE_OFFSET = Vector3%.new%(([%d%.]+), ([%d%.]+), [%d%.]+%)")
	local maxBoom = tonumber(string.match(cam, "local MIN_DISTANCE, MAX_DISTANCE = [%d%.]+, ([%d%.]+)"))
	local leave = tonumber(string.match(serviceSource, "local NOTE_LEAVE = ([%d%.]+)"))
	local boom = if ox and oy and maxBoom then math.sqrt(tonumber(ox) ^ 2 + tonumber(oy) ^ 2 + maxBoom ^ 2) else nil
	local need = if boom and leave then Kit.ReadDistance + leave + boom else nil
	check("the note is still drawn with the camera behind a reader at the walk-off edge",
		need ~= nil and note ~= nil and note.MaxDistance >= need,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(note and note.MaxDistance), tostring(need)))
end
check("the note shows the title and the lines", card ~= nil and card:FindFirstChild("Title").Text == bell.Prop.Title
	and card:FindFirstChild("Lines").Text == Kit.textOf(bell))
local limit = card and card:FindFirstChild("Lines"):FindFirstChildOfClass("UITextSizeConstraint")
check("the lines scale to fit, never below 14", limit ~= nil and limit.MinTextSize >= 14)
do -- Garamond's widest average glyph is about 0.5 em and its line about 1.25 em: an overestimate of the rows
	local L = Kit.Page
	local perRow = math.floor((L.Width - 2 * L.Pad) / (0.5 * L.Body))
	local rows = 0
	for _, line in bell.Prop.Lines do rows += math.ceil(#line / perRow) end
	for _, wall in Kit.Walls do
		local n = 0
		for _, line in wall.Prop.Lines do n += math.ceil(#line / perRow) end
		check(wall.Id .. ": the lines fit the card at full size", n * 1.25 * L.Body <= L.Height - 2 * L.Pad - L.TitleHeight - L.Gap)
	end
end
check("reading pays no Essence and saves nothing new", store:Souls(A).essence == essenceA and recorded == 1)
check("a second reading shows one note", Service.Read(pa, bell.Id) == "Read" and #pa.Gui:GetChildren() == 1)
check("the Interact key beside the opened find is acknowledged", (function()
	local handled = interactables[1](A, prop.Position)
	return handled == true and interactables[1](B, prop.Position) == nil
end)())
stand(pa, bell, 0, Kit.Front - 30)
task.wait(0.6)
check("walking off closes the note", pa.Gui:FindFirstChild("HiddenWallNote") == nil)

-- A rejoin: the session is rebuilt from the saved profile; the wall is open again, with no new save.
sessions[A] = nil
check("between visits the wall is not open in memory", not Service.IsOpen(A, bell.Id))
join(A)
check("after a rejoin the wall is open for that player", Service.IsOpen(A, bell.Id) and Kit.parseFound(published[A])[bell.Id] == true)
stand(pa, bell, 0, GOOD)
clock += 1
whiff(A, bell, TIP)
check("after a rejoin hits count nothing and save nothing", Service.Hits(A, bell.Id) == 0 and recorded == 1)
stand(pa, bell, 0, 1.5)
check("after a rejoin the find reads", Service.Read(pa, bell.Id) == "Read")
check("the other player's third hit opens it for them alone", (function()
	stand(pb, bell, 0, GOOD)
	clock += 1
	whiff(B, bell, TIP)
	return Service.IsOpen(B, bell.Id) and recorded == 2 and store:Souls(B).essence == essenceB
end)())
-- A hit with no session (still loading) keeps its count for the next one.
do
	local salted = 3103
	local pc = newPlayer(salted)
	assert(store:Load(salted))
	stand(pc, bell, -0.8, GOOD)
	for _ = 1, 3 do
		clock += 1
		whiff(salted, bell, TIP)
	end
	check("without a session the third hit saves nothing and keeps the count", Service.Hits(salted, bell.Id) == 3 and recorded == 2)
	join(salted)
	clock += 1
	whiff(salted, bell, TIP)
	check("once the session is up the next hit opens it", Service.IsOpen(salted, bell.Id) and recorded == 3)
	away(pc, bell.X - 900, bell.Z - 900)
end

-------------------------------------------------------------------------------------------------
-- 2. Per player on the client: the real HiddenWalls LocalScript code opens only the opener's copy
-------------------------------------------------------------------------------------------------
local clientSource = read("src/client/Controllers/HiddenWalls.client.luau")
do
	local first = assert(string.find(clientSource, "local function applyOne", 1, true))
	local after = assert(string.find(clientSource, "\nlocal function openFor", first, true))
	local apply = luau.load(string.sub(clientSource, first, after) .. "\nreturn apply", { environment = { Kit = Kit } })()
	local mineA, mineB = model:Clone(), model:Clone() -- each client holds its own replica
	local foundA, foundB = Kit.parseFound(published[A]), Kit.parseFound("SomethingElse")
	apply(mineA, foundA[mineA:GetAttribute(Kit.WallAttribute)] == true)
	apply(mineB, foundB[mineB:GetAttribute(Kit.WallAttribute)] == true)
	for _, d in mineA:GetDescendants() do
		local role = d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute)
		if role == "Seal" or role == "Crack" then
			check("opener's client: " .. d.Name .. " hidden and walk-through", d.Transparency == 1 and d.CanCollide == false and d.CanQuery == false)
		elseif role == "Rubble" then
			check("opener's client: rubble shown", d.Transparency == 0 and d.CanCollide == false)
		elseif role == "Shell" then
			check("opener's client: shell " .. d.Name .. " unchanged", d.Transparency == 0 and d.CanCollide == true)
		end
	end
	check("opener's client: the find's prompt is on", mineA:FindFirstChild(bell.Prop.Part):FindFirstChildOfClass("ProximityPrompt").Enabled == true)
	for _, d in mineB:GetDescendants() do
		local role = d.ClassName == "Part" and d:GetAttribute(Kit.RoleAttribute)
		if role == "Seal" then
			check("other client: " .. d.Name .. " solid and shown", d.Transparency == 0 and d.CanCollide == true)
		elseif role == "Crack" then
			check("other client: the crack still shows", d.Transparency == 0)
		elseif role == "Rubble" then
			check("other client: no rubble", d.Transparency == 1)
		end
	end
	check("other client: the find's prompt is off", mineB:FindFirstChild(bell.Prop.Part):FindFirstChildOfClass("ProximityPrompt").Enabled == false)
	check("the client follows the discoveries attribute and the tag", has(clientSource, "player:GetAttributeChangedSignal(\"AsuraDiscoveries\"):Connect(onDiscoveries)")
		and has(clientSource, "CollectionService:GetInstanceAddedSignal(Kit.Tag):Connect(track)")
		and has(clientSource, "found = Kit.parseFound(player:GetAttribute(\"AsuraDiscoveries\"))"))
	check("the client re-applies parts that stream in late", has(clientSource, "model.DescendantAdded:Connect("))
end

-------------------------------------------------------------------------------------------------
-- Streaming: raised near players once the region's ground is written, taken down after
-------------------------------------------------------------------------------------------------
stand(pb, salt, 0, -30)
task.wait(0.6)
check("the Saltreach wall rises when a player comes near", Service.Model(salt.Id) ~= nil)
stand(pa, frost, 0, -30)
task.wait(0.6)
check("the Frostmere wall waits for its region's ground", Service.Model(frost.Id) == nil)
map:SetAttribute("RegionReadySeconds_Snowfields", 2)
task.wait(0.6)
check("then rises", Service.Model(frost.Id) ~= nil)
check("the Bellwood wall stays up while its idle time runs", Service.Model(bell.Id) ~= nil)
clock += Kit.UnloadAfter + 1
task.wait(0.6)
check("the Bellwood wall is taken down a minute after the last player leaves", Service.Model(bell.Id) == nil and model.Parent == nil)
check("walls with players near stay up", Service.Model(salt.Id) ~= nil and Service.Model(frost.Id) ~= nil)
Service.Destroy()
check("stopping takes every wall down and stops listening", Service.Model(salt.Id) == nil and Service.Model(frost.Id) == nil
	and #listeners == 0 and #interactables == 0)
Service.Start()
for tick = 1, 2 do
	local beforeTick = sweeps
	task.wait(0.5)
	local ran = sweeps - beforeTick
	check("one sweep on restart tick " .. tick, ran == 1, ran)
end
Service.Destroy()
check("no sweep warned", warnings == 0, warnings)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps HiddenWalls", has(project, '"HiddenWalls": {\n            "$path": "src/shared/HiddenWalls.luau"'))
check("default.project.json maps HiddenWallService", has(project, '"HiddenWallService": {\n            "$path": "src/server/Services/HiddenWallService.luau"'))
check("default.project.json maps the HiddenWalls LocalScript", has(project, '"HiddenWalls": {\n          "$path": "src/client/Controllers/HiddenWalls.client.luau"'))
local boot = read("src/server/Bootstrap.server.luau")
check("the server starts the walls in a pcall and stops them on shutdown", has(boot, "Services:WaitForChild(\"HiddenWallService\", 10)")
	and has(boot, "table.insert(disconnectors, walls.Destroy)") and has(boot, "local wallsStarted, wallsError = pcall(function()"))
check("hits come from the combat whiff path, not a new remote", has(serviceSource, "Characters.Subscribe(function(event: any, point: Vector3?)")
	and has(serviceSource, "if event.Kind ~= \"Whiff\" then") and not has(serviceSource, "RemoteEvent") and not has(serviceSource, "RemoteFunction"))
check("the wall opens through ReadFind with no flag before it", has(serviceSource, "WorldService.ReadFind(userId, wall.Id)"))
for name, text in { service = serviceSource, client = clientSource } do
	check("the " .. name .. " makes nothing that flashes (no tweens, Neon, particles, random)", not has(text, "TweenService")
		and not has(text, "Neon") and not has(text, "ParticleEmitter") and not has(text, "math.random") and not has(text, "Flicker"))
end
check("the service changes no combat rule", not has(serviceSource, "CombatRules") and not has(serviceSource, "Characters.Apply")
	and not has(serviceSource, "PushIntent"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))


do -- M3-01 art (orchestrator, 8 Dec 19:32): the left face shows ONE fracture, not three cuts. Each slab leans only about
	-- local X (in the face's own plane; a Z lean sinks an end into the stone and leaves a gap), and each slab's top meets
	-- the next one's foot.
	local rows = {}
	for _, row in Kit.Shell do
		if row.Role == "Crack" then
			table.insert(rows, row)
		end
	end
	table.sort(rows, function(a, b) return a.At[2] < b.At[2] end)
	local function ends(row)
		local t = math.rad(row.Turn and row.Turn[1] or 0)
		local h = row.Size[2] / 2
		return { row.At[2] - h * math.cos(t), row.At[3] - h * math.sin(t) }, { row.At[2] + h * math.cos(t), row.At[3] + h * math.sin(t) }
	end
	local inPlane, joined, worst = true, #rows == 3, 0
	for i, row in rows do
		if row.Turn and (row.Turn[2] ~= 0 or row.Turn[3] ~= 0) then
			inPlane = false
		end
		if i > 1 then
			local _, top = ends(rows[i - 1])
			local foot = ends(row)
			local gap = math.sqrt((top[1] - foot[1]) ^ 2 + (top[2] - foot[2]) ^ 2)
			worst = math.max(worst, gap)
			joined = joined and gap <= 0.1
		end
	end
	check("the crack's slabs lean in the face's plane only", inPlane)
	check("the crack's slabs join end to end into one seam", joined, worst)
end

print(string.format("walls that remember: %d walls, %d to %d parts each, %d sound each; %d passed, %d failed", #Kit.Walls,
	(function() local m = math.huge; for _, w in Kit.Walls do m = math.min(m, #Kit.partsOf(w)) end; return m end)(),
	(function() local m = 0; for _, w in Kit.Walls do m = math.max(m, #Kit.partsOf(w)) end; return m end)(), Kit.MaxSounds, passed, failed))
if failed > 0 then
	process.exit(1)
end
