--!nonstrict
-- Expansion card M3-02, "Five easter eggs from the lore's props" (DESIGN.md section 3, template T2). The offline half
-- of its acceptance:
--   1. each egg (the cold seventh censer stand, seven hooks with six cords, the flat bell, the empty seventh bowl and
--      the seventh seat) sets its discovery flag once through the real WorldService.ReadFind against the real
--      ProfileStore, and pays no Essence; schema 4 and the DataStore keys are unchanged;
--   2. each egg has a fair clue elsewhere: a roadside notice in the same region, at least 300 studs away, whose line
--      names the egg's prop;
--   3. no line explains why the seventh vow failed (no line mentions a vow, a cause or a failure);
--   4. the flat bell's ring starts silent and eases up (no sudden loud start), and nothing flashes;
--   5. this suite covers the five flags; the Play probe is tools/probes/m3_02_eggs.luau.
-- Every egg and notice also sits on real built ground, off the road, reachable on foot and clear of every keep-out
-- list in Overworld, the landmarks, the dressing plans, the hidden walls and the quest bell.
-- Run from the project root: python3 tools/lune_compat.py tools/test_easter_eggs.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/EasterEggs")
local Walls = require("../src/shared/HiddenWalls")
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
-- 1, 2, 3. Five eggs from the lore's props, each with a clue and a plain line
-------------------------------------------------------------------------------------------------
local EXPECTED = { SeventhCenser = true, SeventhHook = true, FlatBell = true, SeventhBowl = true, SeventhSeat = true }
check("five eggs", #Kit.Eggs == 5, #Kit.Eggs)
local seenIds: { [string]: boolean } = {}
for _, egg in Kit.Eggs do
	check(egg.Id .. ": one of the card's five", EXPECTED[egg.Id] == true and not seenIds[egg.Id])
	seenIds[egg.Id] = true
	check(egg.Id .. ": the id is a save identifier", string.match(egg.Id, "^[%w_]+$") ~= nil and #egg.Id <= 64)
	check(egg.Id .. ": byId finds it", Kit.byId(egg.Id) == egg)
	check(egg.Id .. ": not another find's id", (function()
		for _, poi in Overworld.POIs do
			if poi.Id == egg.Id then return false end
		end
		for _, wall in Walls.Walls do
			if wall.Id == egg.Id then return false end
		end
		return Overworld.Landmarks[egg.Id] == nil and Overworld.Caches[egg.Id] == nil and Overworld.Lore[egg.Id] == nil
			and egg.Id ~= "GraveRobberLedger"
	end)())
	check(egg.Id .. ": a spot note for the egg and its notice", #egg.Site.Why > 20 and #egg.Clue.Site.Why > 20 and #egg.Name > 0)
end
check("Kit.byId refuses an unknown id", Kit.byId("NoSuchEgg") == nil)

-- The props say what the card says: seven of a thing, six marked, the seventh bare.
local function rowsNamed(egg, name: string): { any }
	local out = {}
	for _, row in egg.Parts do
		if row.Name == name then table.insert(out, row) end
	end
	return out
end
for _, egg in Kit.Eggs do
	local seven = egg.Seven
	if seven then
		local items, marks, last = rowsNamed(egg, seven.Item), rowsNamed(egg, seven.Mark), rowsNamed(egg, egg.Prop)
		check(egg.Id .. ": seven " .. seven.Item .. "s (six and the seventh)", #items == 6 and #last == 1, #items)
		check(egg.Id .. ": six " .. seven.Mark .. "s", #marks == 6, #marks)
		local claimed: { [any]: boolean } = {}
		for _, mark in marks do
			local best, bestRow = math.huge, nil
			for _, row in items do
				local d = dist(mark.At[1], mark.At[3], row.At[1], row.At[3])
				if d < best then best, bestRow = d, row end
			end
			local toSeventh = dist(mark.At[1], mark.At[3], last[1].At[1], last[1].At[3])
			check(egg.Id .. ": each " .. seven.Mark .. " belongs to one of the six, not the seventh", bestRow ~= nil and not claimed[bestRow]
				and best < toSeventh and best <= 1.2, best)
			if bestRow then claimed[bestRow] = true end
		end
	end
end
check("the censer row: seven stands, the seventh stick dry", #rowsNamed(Kit.byId("SeventhCenser"), "Stand") == 7
	and #rowsNamed(Kit.byId("SeventhCenser"), "DryStick") == 1)
check("the bell egg has a bell and one sound", rowsNamed(Kit.byId("FlatBell"), "Bell")[1] ~= nil and Kit.byId("FlatBell").Sound ~= nil)
for _, egg in Kit.Eggs do
	check(egg.Id .. ": only the bell makes a sound", (egg.Sound ~= nil) == (egg.Id == "FlatBell"))
end

-- The writing: short, plain and in-world; no line explains the seventh vow.
local BANNED = { "ancient", "whisper", "echo", "tapestry", "testament", "delve", "realm", "eldritch", "forgotten", "destiny",
	"mysterious", "secret", "beckon", "!", "—", "–", ";", "...", "blood", "corpse", "gore" }
local EXPLAINS = { "vow", "because", "why", "reason", "fail", "broke", "betray", "so that", "since", "cause", "curse", "punish",
	"sin", "shame", "fault", "blame" }
local function plain(owner: string, line: string, limit: number)
	check(owner .. ": a short line: " .. line, #line > 0 and #line <= limit and not has(line, "\n"))
	local lower = " " .. string.lower(line) .. " "
	for _, word in BANNED do
		check(owner .. ": plain (" .. word .. ")", not has(lower, word))
	end
	for _, word in EXPLAINS do
		-- whole words only for the short ones ("sin" inside "single" is fine)
		local found = if #word <= 4 then string.find(lower, "[^%a]" .. word .. "[^%a]") ~= nil else has(lower, word)
		check(owner .. ": explains nothing (" .. word .. ")", not found)
	end
end
local CLUE_WORD = { SeventhCenser = "stand", SeventhHook = "hook", FlatBell = "bell", SeventhBowl = "bowl", SeventhSeat = "table" }
for _, egg in Kit.Eggs do
	plain(egg.Id, egg.Line, 80)
	check(egg.Id .. ": a prompt verb and object", #egg.Action > 0 and #egg.Action <= 8 and #egg.Object > 0 and #egg.Object <= 28)
	plain(egg.Id .. " clue", egg.Clue.Line, 90)
	check(egg.Id .. ": the clue has a title and an object", #egg.Clue.Title > 0 and #egg.Clue.Object > 0)
	check(egg.Id .. ": the clue names the prop (" .. CLUE_WORD[egg.Id] .. ")", has(string.lower(egg.Clue.Line), CLUE_WORD[egg.Id]))
	check(egg.Id .. ": the clue does not repeat the egg's own line", egg.Clue.Line ~= egg.Line)
end

-------------------------------------------------------------------------------------------------
-- Placement: every egg and every notice, against every keep-out list
-------------------------------------------------------------------------------------------------
local D = Overworld.terrainData()
local points: { any } = {}
local function keep(x: number, z: number, r: number, why: string) table.insert(points, { X = x, Z = z, R = r, Why = why }) end
for id, a in Overworld.Altars do keep(a.Placement.X, a.Placement.Z, 150, id) end
for id, n in Overworld.Nodes do keep(n.Position.X, n.Position.Z, 90, id) end
for _, p in Overworld.POIs do keep(p.Position.X, p.Position.Z, 100, p.Id) end
for id, l in Overworld.Landmarks do if not l.Kit then keep(l.Position.X, l.Position.Z, 250, id) end end -- a Kit entry keeps out by its layout box below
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
for _, wall in Walls.Walls do keep(wall.X, wall.Z, 120, wall.Id) end -- the M3-01 hidden walls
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
local town: { any } = {}
for _, r in D.Roads do
	local street = Overworld.TerrainDef.Pad.Town
	if r.A == street.A and r.B == street.B then -- Qasr Melh's street, with its paving's fade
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
check("every keep-out list is read", #points > 150 and #boxes >= 8 and #segs >= 10, string.format("%d %d %d", #points, #boxes, #segs))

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

-- Every dressing plan: the Bellwood slice and each biome region's plan.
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
for _, id in Biome.Order do
	addPlacements(Biome.plan(id).Placements, Biome.Pieces)
end
check("every dressing plan is read", #dressing > 4000, #dressing)

local sites = Kit.sites()
check("ten sites: five eggs and five notices", #sites == 10, #sites)
for _, site in sites do
	local id, at = site.Id, site.Site
	local footing = site.Parts[1]
	check(id .. ": the first row is the footing", footing.Name == "Footing" and footing.Role == "Footing")
	local sx, sz = footing.Size[1], footing.Size[3]
	check(id .. ": the footing is the site's footprint", math.abs(sx - at.Foot[1]) < 1e-6 and math.abs(sz - at.Foot[2]) < 1e-6)
	check(id .. ": the footing's top is the floor", math.abs(footing.At[2] + footing.Size[2] / 2) < 1e-6)
	local reach = 0.5 * math.sqrt(sx * sx + sz * sz)
	local b = Overworld.Regions[site.Region].Bounds
	check(id .. ": inside its region's box, clear of the border bands", math.abs(at.X - b.Center.X) <= b.Size.X / 2 - 220
		and math.abs(at.Z - b.Center.Z) <= b.Size.Z / 2 - 220)
	check(id .. ": its region owns the spot", Overworld.regionAt(at.X, at.Y + 2, at.Z) == site.Region)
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
	local d, rx, rz, key = nearestRoad(at.X, at.Z)
	check(id .. ": the named road is the nearest", key == at.Road, key)
	if site.Kind == "Egg" then
		check(id .. ": off the main path, within reach of it (36 to 80 studs)", d >= 36 and d <= 80, d)
	else
		check(id .. ": the notice stands beside the road (30 to 45 studs, off its edge)", d >= 30 and d <= 45, d)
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
	check(id .. ": no dressing placement stands on it", worstGap >= 2, string.format("%.1f by %s", worstGap, by))
	-- Every row stands on or above the footing's top and inside its footprint (the bell's pull and the hooks' cords hang).
	for _, row in site.Parts do
		if row.Role ~= "Footing" then
			check(id .. "/" .. row.Name .. ": over the footing", math.abs(row.At[1]) <= sx / 2 + 0.05 and math.abs(row.At[3]) <= sz / 2 + 0.05
				and row.At[2] - 0.05 >= 0 - (if row.Shape == "Cylinder" then math.max(row.Size[1], row.Size[2]) else row.Size[2]) / 2 - 0.3)
		end
	end
end
for i = 1, #sites do
	for j = i + 1, #sites do
		local a, c = sites[i], sites[j]
		local d = dist(a.Site.X, a.Site.Z, c.Site.X, c.Site.Z)
		if a.Kind == "Egg" and c.Kind == "Egg" then
			check(a.Id .. " and " .. c.Id .. " are apart (300 studs)", d >= 300, d)
		elseif a.Egg == c.Egg then
			check(c.Id .. " is elsewhere: 300 studs or more from its egg", d >= 300, d)
		else
			check(a.Id .. " and " .. c.Id .. " do not crowd", d >= 60, d)
		end
	end
end

-------------------------------------------------------------------------------------------------
-- The kit's rows: known looks, the card's budget, one prop per site
-------------------------------------------------------------------------------------------------
local MATERIALS = { Slate = true, Grass = true, Sandstone = true, Salt = true, Basalt = true, Snow = true, Wood = true, Metal = true,
	Fabric = true, SmoothPlastic = true, Cobblestone = true, Rock = true, WoodPlanks = true, Limestone = true }
local audio = read("src/shared/PresentationAssets.luau")
local totalParts = 0
for _, site in sites do
	local id = site.Id
	totalParts += #site.Parts
	check(id .. ": within " .. Kit.MaxParts .. " parts", #site.Parts <= Kit.MaxParts and Kit.MaxParts <= 40, #site.Parts)
	local props = 0
	for _, row in site.Parts do
		check(id .. "/" .. row.Name .. ": colour and material are known", Kit.Colors[row.Color] ~= nil and MATERIALS[row.Material] == true,
			tostring(row.Color) .. " " .. tostring(row.Material))
		check(id .. "/" .. row.Name .. ": not Neon or glass", row.Material ~= "Neon" and row.Material ~= "Glass" and row.Material ~= "ForceField")
		check(id .. "/" .. row.Name .. ": sized", #row.Size == 3 and #row.At == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
		check(id .. "/" .. row.Name .. ": a block, cylinder or ball", row.Shape == nil or row.Shape == "Cylinder" or row.Shape == "Ball")
		if row.Role == "Prop" then props += 1 end
	end
	check(id .. ": exactly one touchable prop", props == 1, props)
	local prop = rowsNamed(site, site.Prop)[1]
	check(id .. ": the prompt's part is the prop", prop ~= nil and prop.Role == "Prop")
end
for _, egg in Kit.Eggs do
	if egg.Sound then
		local s = egg.Sound
		check(egg.Id .. ": the ring sits on the bell", s.On == egg.Prop)
		check(egg.Id .. ": the ring is a project audio slot", string.find(audio, "%f[%w]" .. s.Key .. " = \"rbxassetid://") ~= nil)
	end
end
local bellSpec = Kit.Bell
check("the bell rings a half-tone flat", math.abs(bellSpec.Pitch - 2 ^ (-1 / 12)) < 0.002, bellSpec.Pitch)
check("the bell is quiet and near", bellSpec.Peak <= 0.35 and bellSpec.Reach <= 80)
check("the bell eases in over half a second or more, in small steps", bellSpec.Ramp >= 0.5 and bellSpec.Step <= 0.05)

-------------------------------------------------------------------------------------------------
-- The real ReadFind (no `after`): saved once, set-only, pays nothing
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local A, B2 = 4201, 4202
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "eastereggs", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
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
-- The real EasterEggService: streamed build, the prompts, the flags, the bell
-------------------------------------------------------------------------------------------------
local task = require("@lune/task")
local I = roblox.Instance
local plays: { any } = {}
roblox.implementMethod("Sound", "Play", function(self) table.insert(plays, self); rawset(self, "IsPlaying", true) end)
roblox.implementMethod("Sound", "Stop", function(self) rawset(self, "IsPlaying", false) end)
local clock = 100
local map = I.new("Folder")
map.Name = Overworld.Root
for _, region in { "Forest", "GoldenRavine", "AridBasin" } do
	map:SetAttribute("RegionReadySeconds_" .. region, 1)
end
local players: { any } = {}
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
	return player
end
local pa, pb = newPlayer(A), newPlayer(B2)
local Players = { GetPlayers = function() return players end, PlayerRemoving = { Connect = function() return { Disconnect = function() end } end } }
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
local serviceSource = read("src/server/Services/EasterEggService.luau")
local source = serviceSource:gsub("require%(Shared%.Shared%.Overworld%)", "__Overworld"):gsub("require%(Shared%.Shared%.EasterEggs%)", "__Kit")
	:gsub("require%(Shared%.Shared%.InputMap%)", "__InputMap"):gsub("require%(Shared%.Shared%.PresentationAssets%)", "__Assets")
env.__Overworld, env.__Kit = Overworld, Kit
env.__InputMap = { applyPrompt = function() end }
env.__Assets = { Audio = { Bell = "rbxassetid://7" } }
local Service = luau.load(source, { environment = env })()

local function frameOf(at)
	return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
end
-- Stands a player at a point in a site's frame (y 3 over the floor).
local function stand(player, at, lx: number, lz: number)
	player.Root.CFrame = (frameOf(at) * CFrame.new(lx, 3, lz))
end
local function away(player, x: number, z: number)
	player.Root.CFrame = CFrame.new(x, 900, z)
end
local function promptOf(siteId: string)
	local m = Service.Model(siteId)
	if not m then return nil end
	for _, d in m:GetDescendants() do
		if d.ClassName == "ProximityPrompt" then return d end
	end
	return nil
end
local far = Kit.Eggs[1].Site
away(pa, far.X + 5000, far.Z)
away(pb, far.X + 5000, far.Z)
Service.Start()
task.wait(0.1)
check("nothing is raised with no player near", Service.Model("FlatBell") == nil and Service.Model("SeventhBowl") == nil)

join(A)
join(B2)
local essenceA = store:Souls(A).essence
local bell = Kit.byId("FlatBell")
stand(pa, bell.Site, 0, -9)
task.wait(0.6)
local model = Service.Model("FlatBell")
check("the bell is raised for a player near it once its ground is written", model ~= nil and model.Parent == map)
local parts, sounds, prompts, lights, emitters = 0, 0, 0, 0, 0
for _, d in model:GetDescendants() do
	if d.ClassName == "Part" then parts += 1
	elseif d.ClassName == "Sound" then sounds += 1
	elseif d.ClassName == "ProximityPrompt" then prompts += 1
	elseif d.ClassName == "PointLight" or d.ClassName == "SpotLight" then lights += 1
	elseif d.ClassName == "ParticleEmitter" or d.ClassName == "Beam" or d.ClassName == "Fire" then emitters += 1 end
end
check("the raised bell holds every row, one sound and one prompt, nothing that glows or emits", parts == #bell.Parts and sounds == 1 and prompts == 1
	and lights == 0 and emitters == 0, string.format("%d %d %d %d %d", parts, sounds, prompts, lights, emitters))
check("the site streams atomically, tagged with its id", model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic
	and model:HasTag(Kit.Tag) and model:GetAttribute(Kit.SiteAttribute) == "FlatBell")
check("the bell's notice is raised only when a player nears it", Service.Model(Kit.clueId(bell)) == nil)
local ring = model:FindFirstChild("Bell"):FindFirstChildOfClass("Sound")
check("the ring is set flat, quiet and silent until struck", ring ~= nil and math.abs(ring.PlaybackSpeed - Kit.Bell.Pitch) < 1e-6
	and ring.Volume == 0 and ring.Looped == false and ring.RollOffMaxDistance <= Kit.Bell.Reach and #plays == 0)
local prompt = promptOf("FlatBell")
check("the bell's prompt rings it", prompt ~= nil and prompt.ActionText == bell.Action and prompt.ObjectText == bell.Object
	and prompt.MaxActivationDistance == Kit.TouchDistance and prompt.HoldDuration == 0)

-- Too far: nothing is saved, nothing rings.
local before = publishes
stand(pa, bell.Site, 0, -(Kit.TouchDistance + 8))
check("from too far a touch does nothing", Service.Touch(pa, "FlatBell") == "TooFar" and recorded == 0 and #plays == 0
	and pa.Gui:FindFirstChild("EasterEggNote") == nil and publishes == before)

-- The bell: struck through its prompt, as a player's own trigger arrives.
-- The shim fires a property signal only on a field's first write, so the ring is sampled once a step on the clock.
local volumes: { number } = {}
local function listen(seconds: number)
	table.insert(volumes, ring.Volume)
	for _ = 1, math.ceil(seconds / Kit.Bell.Step) do
		task.wait(Kit.Bell.Step)
		table.insert(volumes, ring.Volume)
	end
end
stand(pa, bell.Site, 0, -3)
prompt.Triggered:Fire(pa)
check("the first touch saves the bell's flag once", store:Souls(A).world.discoveries.FlatBell == true and recorded == 1
	and sessions[A].Discoveries.FlatBell == true)
check("the flag is published to the player", publishes == before + 1 and has("," .. published[A] .. ",", ",FlatBell,"))
check("the touch shows the line to that player only", (function()
	local note = pa.Gui:FindFirstChild("EasterEggNote")
	local card = note and note:FindFirstChild("Card")
	return note ~= nil and note.ClassName == "BillboardGui" and card ~= nil and card:FindFirstChild("Line").Text == bell.Line
		and card:FindFirstChild("Title").Text == bell.Name and pb.Gui:FindFirstChild("EasterEggNote") == nil
end)())
check("the bell rings once", #plays == 1 and plays[1] == ring)
listen(Kit.Bell.Ramp + 0.5)
check("the ring starts silent", #volumes >= 3 and volumes[1] == 0, volumes[1])
local rising, jump = true, 0
for k = 2, #volumes do
	if volumes[k] < volumes[k - 1] - 1e-9 then rising = false end
	jump = math.max(jump, volumes[k] - volumes[k - 1])
end
check("the ring eases up and never drops back", rising)
check("no step is a sudden loud start (a fifth of the peak at most)", jump <= Kit.Bell.Peak / 5 + 1e-9, jump)
check("the first audible step is soft", (volumes[2] or 1) <= Kit.Bell.Peak * 0.1, volumes[2])
check("the ring settles at the quiet peak", math.abs(ring.Volume - Kit.Bell.Peak) < 1e-6, ring.Volume)
check("the ease takes the ramp's length", (function()
	for k, v in volumes do
		if v >= Kit.Bell.Peak - 1e-6 then return (k - 1) * Kit.Bell.Step >= Kit.Bell.Ramp - 2 * Kit.Bell.Step end
	end
	return false
end)())
check("touching pays no Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
-- Struck again at once: the flag stays, the ring is not restarted over itself.
prompt.Triggered:Fire(pa)
check("a second touch saves nothing new and does not restart the ring", recorded == 1 and #plays == 1)
clock += Kit.Bell.Cooldown + 0.1
table.clear(volumes)
check("after the cooldown the bell rings again, from silence", Service.Touch(pa, "FlatBell") == "Known" and #plays == 2)
listen(Kit.Bell.Ramp + 0.5)
check("the second ring eases in as the first did", volumes[1] == 0 and math.abs(ring.Volume - Kit.Bell.Peak) < 1e-6)
check("the Interact key beside an egg is acknowledged", (function()
	local part = model:FindFirstChild("Bell")
	return interactables[1](A, part.Position) == true and interactables[1](A, part.Position + Vector3.new(0, 0, 60)) == nil
end)())

-- The other four, each through its own prompt.
for _, egg in Kit.Eggs do
	if egg.Id ~= "FlatBell" then
		local region = egg.Region
		if not map:GetAttribute("RegionReadySeconds_" .. region) then
			stand(pa, egg.Site, 0, -9)
			task.wait(0.6)
			check(egg.Id .. ": waits for its region's ground", Service.Model(egg.Id) == nil)
			map:SetAttribute("RegionReadySeconds_" .. region, 2)
		end
		stand(pa, egg.Site, 0, -9)
		task.wait(0.6)
		local p = promptOf(egg.Id)
		check(egg.Id .. ": raised near the player, with its prompt", p ~= nil and p.ActionText == egg.Action and p.ObjectText == egg.Object)
		check(egg.Id .. ": nothing sounds", (function()
			for _, d in Service.Model(egg.Id):GetDescendants() do
				if d.ClassName == "Sound" or d.ClassName == "PointLight" or d.ClassName == "ParticleEmitter" then return false end
			end
			return true
		end)())
		local n = recorded
		local propPart = p.Parent
		check(egg.Id .. ": the prompt is on the prop", propPart.Name == egg.Prop)
		local propRow = rowsNamed(egg, egg.Prop)[1]
		stand(pa, egg.Site, propRow.At[1], -3) -- in front of the prop, at the footing's road edge or just off it
		check(egg.Id .. ": the prop is in reach from the front", (pa.Root.Position - propPart.Position).Magnitude <= Kit.TouchDistance)
		p.Triggered:Fire(pa)
		check(egg.Id .. ": the touch saves its flag once", store:Souls(A).world.discoveries[egg.Id] == true and recorded == n + 1)
		local note = pa.Gui:FindFirstChild("EasterEggNote")
		check(egg.Id .. ": the touch shows its line", note ~= nil and note:FindFirstChild("Card"):FindFirstChild("Line").Text == egg.Line)
		check(egg.Id .. ": a second touch is Known and saves nothing", Service.Touch(pa, egg.Id) == "Known" and recorded == n + 1)
		check(egg.Id .. ": pays no Essence", store:Souls(A).essence == essenceA and sessions[A].Unbanked == 0)
	end
end
check("five flags saved for the toucher", (function()
	local found = store:Souls(A).world.discoveries
	for id in EXPECTED do
		if found[id] ~= true then return false end
	end
	return recorded == 5
end)())
check("the other player has none", (function()
	local found = store:Souls(B2).world.discoveries or {}
	for id in EXPECTED do
		if found[id] then return false end
	end
	return true
end)())
check("one ring sound in the whole kit", #plays == 2)

-- The notices: each reads its line, saves nothing and pays nothing.
for _, egg in Kit.Eggs do
	local clue = Kit.clueId(egg)
	stand(pb, egg.Clue.Site, 0, -9)
	task.wait(0.6)
	local p = promptOf(clue)
	check(clue .. ": raised, with a Read prompt", p ~= nil and p.ActionText == "Read" and p.ObjectText == egg.Clue.Object)
	local n, pub = recorded, publishes
	stand(pb, egg.Clue.Site, 0, -3)
	p.Triggered:Fire(pb)
	local note = pb.Gui:FindFirstChild("EasterEggNote")
	check(clue .. ": reads its line", note ~= nil and note:FindFirstChild("Card"):FindFirstChild("Line").Text == egg.Clue.Line
		and note:FindFirstChild("Card"):FindFirstChild("Title").Text == egg.Clue.Title)
	check(clue .. ": saves nothing and pays nothing", recorded == n and publishes == pub and store:Souls(B2).essence == essenceA)
end
check("reading a notice from too far does nothing", (function()
	away(pb, Kit.Eggs[1].Clue.Site.X + 30, Kit.Eggs[1].Clue.Site.Z)
	return Service.Read(pb, Kit.Eggs[1].Id) == "TooFar"
end)())

-- A player whose session is still loading: nothing is saved.
do
	local pc = newPlayer(4203)
	assert(store:Load(4203))
	local egg = Kit.byId("SeventhBowl")
	stand(pc, egg.Site, 0, -3)
	task.wait(0.6)
	check("without a session a touch saves nothing", Service.Touch(pc, egg.Id) == "NoSession" and recorded == 5
		and not (store:Souls(4203).world.discoveries or {})[egg.Id])
	away(pc, 0, 0)
end
-- A rejoin keeps every flag (set-only, from the profile).
sessions[A] = nil
join(A)
check("after a rejoin the five flags stand", (function()
	local found = sessions[A].Discoveries
	for id in EXPECTED do
		if not found[id] then return false end
	end
	return true
end)())

-- Streaming: taken down a minute after the last player leaves, notes closed.
away(pa, 0, 0)
away(pb, 0, 0)
task.wait(0.6)
check("walking off closes the notes", pa.Gui:FindFirstChild("EasterEggNote") == nil and pb.Gui:FindFirstChild("EasterEggNote") == nil)
check("sites stay up while their idle time runs", Service.Model("FlatBell") ~= nil)
clock += Kit.UnloadAfter + 1
task.wait(0.6)
check("every site is taken down a minute after the last player leaves", (function()
	for _, site in Kit.sites() do
		if Service.Model(site.Id) ~= nil then return false end
	end
	return model.Parent == nil
end)())
Service.Destroy()
check("stopping releases the Interact handler", #interactables == 0)
check("no sweep warned", warnings == 0, warnings)

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps EasterEggs", has(project, '"EasterEggs": {\n            "$path": "src/shared/EasterEggs.luau"'))
check("default.project.json maps EasterEggService", has(project, '"EasterEggService": {\n            "$path": "src/server/Services/EasterEggService.luau"'))
local boot = read("src/server/Bootstrap.server.luau")
check("the server starts the eggs in a pcall and stops them on shutdown", has(boot, "Services:WaitForChild(\"EasterEggService\", 10)")
	and has(boot, "table.insert(disconnectors, eggs.Destroy)") and has(boot, "local eggsStarted, eggsError = pcall(function()"))
check("each egg saves through ReadFind with no flag before it", has(serviceSource, "WorldService.ReadFind(player.UserId, egg.Id)"))
check("no new remote, no Essence, no combat rule", not has(serviceSource, "RemoteEvent") and not has(serviceSource, "RemoteFunction")
	and not has(serviceSource, "Essence") and not has(serviceSource, "Unbanked") and not has(serviceSource, "CombatRules"))
check("the service makes nothing that flashes (no tweens, Neon, lights, particles, random)", not has(serviceSource, "TweenService")
	and not has(serviceSource, "Neon") and not has(serviceSource, "PointLight") and not has(serviceSource, "ParticleEmitter")
	and not has(serviceSource, "math.random") and not has(serviceSource, "Flicker"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
check("no DataStore is opened", not has(serviceSource, "DataStoreService") and not has(read("src/shared/EasterEggs.luau"), "DataStore"))

do -- Roblox culls a BillboardGui by the CAMERA's distance to its adornee, not the reader's. The camera trails the
	-- reader by its boom (CameraController BASE_OFFSET, up to MAX_DISTANCE), so the egg note must stay drawn from the farthest
	-- spot where the server's sweep still keeps it open (Kit.TouchDistance + NOTE_LEAVE) plus that boom. The note is closed by the
	-- time this runs, so the check evaluates the service's own MaxDistance line.
	local src = read("src/server/Services/EasterEggService.luau")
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
	check("the egg note is still drawn with the camera behind a reader at the walk-off edge, and the sweep closes it",
		need ~= nil and okSet and type(set) == "number" and set >= need and closes,
		string.format("MaxDistance %s, camera can be %s studs off", tostring(set), tostring(need)))
end

print(string.format("easter eggs: %d eggs, %d notices, %d parts in all, 1 sound; %d passed, %d failed", #Kit.Eggs, #Kit.Eggs, totalParts,
	passed, failed))
if failed > 0 then
	process.exit(1)
end
