--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Overworld = require("../src/shared/Overworld")
local Kit = require("../src/shared/OddCorners")
local Walls = require("../src/shared/HiddenWalls")
local Eggs = require("../src/shared/EasterEggs")
local Birds = require("../src/shared/WitnessBirds")
local Bowls = require("../src/shared/BowlMemories")
local Cleared = require("../src/shared/ClearedGround")
local Layout = require("../src/shared/LandmarkLayout")
local Camp = require("../src/shared/GraveRobberCamp")
local Crews = require("../src/shared/RobberCrews")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail then " (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path)
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source, value)
	return source:find(value, 1, true) ~= nil
end
local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx)^2 + (az - bz)^2)
end
local function segment(x, z, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local l2 = dx^2 + dz^2
	local t = if l2 > 0 then math.clamp(((x - ax)*dx + (z - az)*dz)/l2, 0, 1) else 0
	local qx, qz = ax + t*dx, az + t*dz
	return dist(x, z, qx, qz), qx, qz, dx, dz
end
local function rowsNamed(room, name)
	local rows = {}
	for _, row in room.Parts do
		if row.Name == name then table.insert(rows, row) end
	end
	return rows
end

local expected = {
	FisherFloats = { Region = "Snowfields", Kind = "Order", Name = "The fishers' floats", Clue = "notch" },
	PorterTally = { Region = "MountainAscent", Kind = "Match", Name = "The porter's tally", Clue = "knot" },
	SandalRack = { Region = "Forest", Kind = "Match", Name = "The sandal rack", Clue = "print" },
}
local seen = {}
check("six rooms in the real kit", #Kit.Rooms == 6, #Kit.Rooms)
for _, room in Kit.Rooms do
	check(room.Id .. " has a unique discovery id", not seen[room.Id] and Kit.byId(room.Id) == room)
	seen[room.Id] = true
end
for id in expected do check(id .. " exists", seen[id]) end

local function stepsOf(room)
	local p = room.Puzzle
	if p.Kind == "Order" then return p.Order, { p.Order[1], p.Order[3] } end
	local other = if p.Take[1] == p.Match then p.Take[2] else p.Take[1]
	return { p.Match, p.Into }, { other, p.Into }
end
for _, room in Kit.Rooms do
	local steps, wrong = stepsOf(room)
	check(room.Id .. " uses Order or Match", room.Puzzle.Kind == "Order" or room.Puzzle.Kind == "Match")
	local state = Kit.fresh()
	for i, name in steps do
		local previous = state
		local outcome
		state, outcome = Kit.step(room, state, name)
		check(room.Id .. " correct step " .. i, state ~= previous and outcome == (if i == #steps then "Solved" else "Step"))
	end
	check(room.Id .. " clears on solve", state.Count == 0 and state.Held == nil)
	state = Kit.step(room, Kit.fresh(), wrong[1])
	local outcome
	state, outcome = Kit.step(room, state, wrong[2])
	check(room.Id .. " clears on a wrong step", outcome == "Reset" and state.Count == 0 and state.Held == nil)
end

local terrain = Overworld.terrainData()
local function nearestRoad(x, z)
	local best, rx, rz, key, dx, dz = math.huge, 0, 0, "", 0, 0
	for _, road in terrain.Roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			local d, qx, qz, vx, vz = segment(x, z, a[1], a[2], b[1], b[2])
			if d < best then best, rx, rz, key, dx, dz = d, qx, qz, road.A .. ">" .. road.B, vx, vz end
		end
	end
	return best, rx, rz, key, dx, dz
end
local points, boxes, spans, plants = {}, {}, {}, {}
local function keep(x, z, radius, name)
	table.insert(points, { X = x, Z = z, Radius = radius, Name = name })
end
local function keepBox(x0, x1, z0, z1, name)
	table.insert(boxes, { X0 = x0, X1 = x1, Z0 = z0, Z1 = z1, Name = name })
end
local function arena(a, pad, name)
	local c, s = a.Center, a.Size
	keepBox(c.X - s.X/2 - pad, c.X + s.X/2 + pad, c.Z - s.Z/2 - pad, c.Z + s.Z/2 + pad, name)
end
for id, a in Overworld.Altars do keep(a.Placement.X, a.Placement.Z, 150, id) end
for id, n in Overworld.Nodes do keep(n.Position.X, n.Position.Z, 90, id) end
for _, p in Overworld.POIs do keep(p.Position.X, p.Position.Z, 100, p.Id) end
for id, l in Overworld.Landmarks do keep(l.Position.X, l.Position.Z, 250, id) end
for id, m in Overworld.Minibosses do
	keep(m.Placement.X, m.Placement.Z, 160, id)
	for _, c in m.Crew or {} do keep(c.Placement.X, c.Placement.Z, 160, c.Spawn) end
end
for _, s in Overworld.EncounterSpots do keep(s.Placement.X, s.Placement.Z, 140, s.Spawn) end
for _, sites in { Overworld.Caches, Overworld.Lore } do
	for id, c in sites do keep(c.Position.X, c.Position.Z, 90, id) end
end
for id, c in Overworld.Rings do keep(c.X, c.Z, 100, id) end
keep(Overworld.Training.Placement.X, Overworld.Training.Placement.Z, 250, "Training")
keep(Overworld.Vesperhold.X, Overworld.Vesperhold.Z, 650, "Vesperhold")
local lake = Overworld.TerrainDef.FrozenLake
keep(lake.X, lake.Z, lake.R + 80, "FrozenLake")
keep(Camp.Frame.X, Camp.Frame.Z, 160, "GraveRobberCamp")
for _, region in Crews.Regions do
	for _, site in region.Sites do keep(site.X, site.Z, 160, site.Id) end
end
for _, wall in Walls.Walls do keep(wall.X, wall.Z, 120, wall.Id) end
for _, site in Eggs.sites() do keep(site.Site.X, site.Site.Z, 100, site.Id) end
for _, crow in Birds.Crows do keep(crow.Site.X, crow.Site.Z, 100, crow.Id) end
for _, bowl in Bowls.Bowls do keep(bowl.Site.X, bowl.Site.Z, 100, bowl.Id) end
for _, scene in Cleared.Scenes do
	for _, group in scene.Groups do
		local x, z = Cleared.groupAt(scene, group)
		keep(x, z, 100, scene.Id .. "/" .. group.Name)
	end
end
local guards = 0
for _, p in Biome.plan("MountainAscent").Placements do
	if tostring(p.Id):find("^Climb_GuardPost_") then
		keep(p.X, p.Z, 300, p.Id)
		guards += 1
	end
end
check("all Ashen Stair guard posts are loaded", guards == 3, guards)
local bellX, bellZ = read("src/shared/QuestRules.luau"):match("Quest%.Bell = Vector3%.new%(([%-%d%.]+), [%-%d%.]+, ([%-%d%.]+)%)")
keep(assert(tonumber(bellX)), assert(tonumber(bellZ)), 120, "QuestBell")

local B = Overworld.Blockout
for _, items in { B.Bridges, B.Ramps, B.Lifts } do
	for _, b in items do table.insert(spans, { b.A.X, b.A.Z, b.B.X, b.B.Z, if b.Width then b.Width/2 + 50 else 60, b.Id }) end
end
for _, s in B.Shelters do keep(s.X, s.Z, math.max(s.W, s.D)/2 + 40, s.Id) end
for _, s in B.Portals do keep(s.X, s.Z, 80, s.Id) end
keep(B.ReturnGate.X, B.ReturnGate.Z, 80, "ReturnGate")
for id, landmark in Layout.Landmarks do
	local b = landmark.TerrainBox
	if b then keepBox(b.X0 - 60, b.X1 + 60, b.Z0 - 60, b.Z1 + 60, id) end
end
for id, a in Overworld.ReservedArenas do arena(a.Arena, 80, id) end
arena(Overworld.Barrier.Arena, 500, "SummitBarrier")
arena(Overworld.shenLake().Arena, 300, "Shen")
for _, river in Overworld.TerrainDef.Rivers do
	for i = 2, #river.Points do
		local a, b = river.Points[i - 1], river.Points[i]
		table.insert(spans, { a[1], a[2], b[1], b[2], river.Width/2 + river.Bank + 40, river.Id })
	end
end
for _, road in terrain.Roads do
	local town = Overworld.TerrainDef.Pad.Town
	if road.A == town.A and road.B == town.B then
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			table.insert(spans, { a[1], a[2], b[1], b[2], 220, "Qasr Melh" })
		end
	end
end
local function dressing(placements, pieces)
	for _, p in placements do
		local spec = pieces[p.Piece]
		local radius = if spec and spec.Radius then spec.Radius
			elseif spec and spec.Size then math.sqrt(spec.Size[1]^2 + spec.Size[3]^2)/2 else 12
		table.insert(plants, { X = p.X, Z = p.Z, Radius = radius*(p.Scale or 1), Name = p.Id })
	end
end
dressing(Slice.build().Placements, Slice.Pieces)
for _, region in Biome.Order do dressing(Biome.plan(region).Placements, Biome.Pieces) end
check("world keep-outs are loaded", #points > 170 and #boxes >= 8 and #spans >= 10 and #plants > 4000)

local function collision(x, z, reach)
	for _, p in points do
		if dist(x, z, p.X, p.Z) < p.Radius then return p.Name end
	end
	for _, b in boxes do
		if x > b.X0 and x < b.X1 and z > b.Z0 and z < b.Z1 then return b.Name end
	end
	for _, s in spans do
		if segment(x, z, s[1], s[2], s[3], s[4]) < s[5] then return s[6] end
	end
	for _, p in terrain.Pads do
		if dist(x, z, p.X, p.Z) < p.R + p.Blend + math.max(p.HX or 0, p.HZ or 0) + reach + 10 then return p.Id end
	end
	for _, p in plants do
		if dist(x, z, p.X, p.Z) < p.Radius + reach + 4 then return p.Name end
	end
	return nil
end

local function ground(site)
	local w, d = site.Foot[1], site.Foot[2]
	local lo, hi = math.huge, -math.huge
	for i = -3, 3 do
		for j = -3, 3 do
			local x, z = Kit.toWorld(site, i*w/6, j*d/6)
			local h, road, channel, chasm = Overworld.sampleAt(x, z)
			if road > 0 or channel > 0 or chasm > 0 then return nil, nil, "road, water or chasm" end
			lo, hi = math.min(lo, h), math.max(hi, h)
		end
	end
	return lo, hi
end
local function threshold(site)
	local lowest, highest = math.huge, -math.huge
	for _, x in { -Kit.Door.Width/2 + 0.5, 0, Kit.Door.Width/2 - 0.5 } do
		for _, z in { -site.Foot[2]/2 - 1, -site.Foot[2]/2 - 3 } do
			local wx, wz = Kit.toWorld(site, x, z)
			local h = Overworld.heightAt(wx, wz) + Kit.FloorLift
			lowest, highest = math.min(lowest, h), math.max(highest, h)
		end
	end
	return lowest, highest
end

local function plain(text)
	local lower = " " .. text:lower() .. " "
	for _, path in { "tools/test_odd_corners.luau", "tools/test_easter_eggs.luau" } do
		local list = assert(read(path):match("local BANNED = ({.-})"))
		for word in list:gmatch('"([^"]+)"') do
			if has(lower, word) then return false end
		end
	end
	for _, word in { "vow", "because", "why", "reason", "fail", "broke", "betray", "cause", "curse", "punish", "shame", "fault", "blame" } do
		if has(lower, word) then return false end
	end
	return #text > 0 and #text <= 100 and text:match("^[^.!?\r\n]+%.$") ~= nil
end

for _, room in Kit.Rooms do
	local spec = expected[room.Id]
	if not spec then continue end
	local id, s = room.Id, room.Site
	local y = Overworld.heightAt(s.X, s.Z)
	local bounds = Overworld.Regions[room.Region].Bounds
	check(id .. " has its specified name, region and puzzle", room.Name == spec.Name and room.Region == spec.Region and room.Puzzle.Kind == spec.Kind)
	check(id .. " is within built ground", Overworld.regionAt(s.X, y + Kit.FloorLift, s.Z) == spec.Region
		and math.abs(s.Y - y) < 0.05 and Overworld.edgeInset(s.X, s.Z) >= 80
		and math.abs(s.X - bounds.Center.X) <= bounds.Size.X/2 - 220 and math.abs(s.Z - bounds.Center.Z) <= bounds.Size.Z/2 - 220)
	local distance, rx, rz, road = nearestRoad(s.X, s.Z)
	local fx, fz = Kit.toWorld(s, 0, -1)
	check(id .. " is 40 to 80 studs off its named road with the door facing it", distance >= 40 and distance <= 80 and road == s.Road
		and ((fx - s.X)*(rx - s.X) + (fz - s.Z)*(rz - s.Z))/distance >= math.cos(math.rad(10)), road)
	check(id .. " is off the Hermit's road", not has(road, "F2_HermitHut"))
	local lo, hi, problem = ground(s)
	check(id .. " has level footing", lo and hi - lo <= 1.2 and s.Floor - hi - Kit.FloorLift >= Kit.FloorPad - 0.05
		and s.Floor - hi - Kit.FloorLift <= Kit.FloorPad + 0.3
		and s.Floor - room.Parts[1].Size[2] <= lo + Kit.FloorLift - 1, problem)
	local lowDoor, highDoor = threshold(s)
	check(id .. " is flush at the door", s.Floor - lowDoor <= Kit.MaxStep and highDoor - s.Floor <= 0.5)
	local obstacle = collision(s.X, s.Z, dist(0, 0, s.Foot[1], s.Foot[2])/2)
	check(id .. " clears world sites, fight grounds and dressing", obstacle == nil, obstacle)
	for _, other in Kit.Rooms do
		if other ~= room then
			check(id .. " is 600 studs from " .. other.Id, dist(s.X, s.Z, other.Site.X, other.Site.Z) >= 600)
		end
		if other.Notice then
			check(id .. " clears " .. other.Id .. "'s notice", dist(s.X, s.Z, other.Notice.X, other.Notice.Z) >= 100)
		end
	end
	check(id .. " has one plain sentence", plain(room.Line), room.Line)
	check(id .. " has a roadside clue", room.Notice ~= nil)
	if room.Notice then
		local n = room.Notice
		local near, _, _, noticeRoad = nearestRoad(n.X, n.Z)
		local blocked = collision(n.X, n.Z, 3)
		local h, roadWidth, channel, chasm = Overworld.sampleAt(n.X, n.Z)
		check(id .. " has a clue at least 300 studs away on its road", dist(s.X, s.Z, n.X, n.Z) >= 300
			and near <= 40 and noticeRoad == road
			and Overworld.regionAt(n.X, n.Y, n.Z) == spec.Region and roadWidth == 0 and channel == 0 and chasm == 0
			and math.abs(n.Y - h - Kit.FloorLift) <= 0.3 and blocked == nil, blocked)
		check(id .. " notice gives a plain clue", plain(n.Line) and has(n.Line:lower(), spec.Clue), n.Line)
		local nd, nrx, nrz = nearestRoad(n.X, n.Z)
		local frontX, frontZ = -math.sin(math.rad(n.Yaw)), -math.cos(math.rad(n.Yaw))
		local facing = (frontX*(nrx - n.X) + frontZ*(nrz - n.Z))/nd
		check(id .. " notice board faces its road", facing >= math.cos(math.rad(10)), facing)
		for _, other in Kit.Rooms do
			check(id .. " notice is 100 studs from " .. other.Id, dist(n.X, n.Z, other.Site.X, other.Site.Z) >= 100)
		end
	end
	check(id .. " uses at most 150 parts and has no sound", #room.Parts > 0 and #room.Parts <= 150 and room.Sound == nil)
	for _, row in room.Parts do
		check(id .. "/" .. row.Name .. " is not Neon", row.Material ~= "Neon")
	end
end

local floats, porter, sandals = Kit.byId("FisherFloats"), Kit.byId("PorterTally"), Kit.byId("SandalRack")
local function marksOn(room, markName, target)
	local count = 0
	for _, row in rowsNamed(room, markName) do
		if row.On == target then count += 1 end
	end
	return count
end
if floats then
	local painted = rowsNamed(floats, "FloatOrder")
	local seenCounts = {}
	for i, target in floats.Puzzle.Order do
		local count = marksOn(floats, "FloatNotch", target)
		local mark = painted[i]
		check("painted lintel group " .. i .. " matches its float", count > 0 and not seenCounts[count]
			and mark and mark.Mark == target and marksOn(floats, "PaintedNotch", target) == count)
		seenCounts[count] = true
	end
end
if porter then
	local tally = #rowsNamed(porter, "ChalkMark")
	local distinct = {}
	for _, target in porter.Puzzle.Take do
		local knots = marksOn(porter, "RopeKnot", target)
		check(target .. " has its own knot count and follows the chalk tally", knots > 0 and not distinct[knots]
			and (knots == tally) == (target == porter.Puzzle.Match))
		distinct[knots] = true
	end
end
if sandals then
	local printRow = rowsNamed(sandals, "DustPrint")[1]
	local fits = 0
	for _, target in sandals.Puzzle.Take do
		local sole = rowsNamed(sandals, target)[1]
		if sole and printRow and sole.Size[2] == printRow.Size[2] and sole.Size[3] == printRow.Size[3] then fits += 1 end
	end
	check("exactly one sandal matches the print by width and length", fits == 1, fits)
	for _, target in sandals.Puzzle.Take do
		local sole = rowsNamed(sandals, target)[1]
		check(target .. " follows the print size", sole and printRow
			and (sole.Size[2] == printRow.Size[2] and sole.Size[3] == printRow.Size[3]) == (target == sandals.Puzzle.Match))
	end
end

-- Run the real service and ReadFind with an in-memory DataStore, virtual clock and box raycasts.
local world = read("src/server/Services/WorldService.luau")
local A, B2 = 4401, 4402
local data: { [string]: any } = {}
local recorded = 0
local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
	local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
end }
local store = Store.new(db, Profiles, { owner = "oddcorners-second", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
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

local function sealed(room, model)
	local frame = frameOf(room.Site)
	local w, d = room.Site.Foot[1], room.Site.Foot[2]
	local spots = {}
	for _, out in { 0.05, 1, 2, 3 } do
		for x = -w/2 - 3, w/2 + 3, 0.5 do
			table.insert(spots, { x, -d/2 - out })
			table.insert(spots, { x, d/2 + out })
		end
		for z = -d/2 - 3, d/2 + 3, 0.5 do
			table.insert(spots, { -w/2 - out, z })
			table.insert(spots, { w/2 + out, z })
		end
	end
	for _, prop in room.Props do
		local target = model:FindFirstChild(prop.Name)
		for _, spot in spots do
			for _, y in { 4.5, 6 } do
				local origin = (frame * CFrame.new(spot[1], y, spot[2])).Position
				local hit = castRay(nil, origin, target.Position - origin)
				if not hit or hit.Instance == target then
					return false, string.format("%s seen from %.2f, %.2f, %.2f", prop.Name, spot[1], y, spot[2])
				end
			end
		end
		local inside = (frame * CFrame.new(prop.Stand[1], 4.5, prop.Stand[2])).Position
		local hit = castRay(nil, inside, target.Position - inside)
		if hit and hit.Instance ~= target then return false, prop.Name .. " blocked at its stand by " .. hit.Instance.Name end
	end
	return true
end

local function noProgress(player, room)
	local state = Service.Progress(player, room.Id)
	return state.Count == 0 and state.Held == nil
end
local function solve(player, room, steps)
	for _, step in steps do press(player, room, step) end
end

if floats or porter or sandals then
	away(pa, 0, 0)
	away(pb, 0, 0)
	join(A)
	join(B2)
	local essence = store:Souls(A).essence
	Service.Start()
	for _, room in Kit.Rooms do
		if not expected[room.Id] then continue end
		local id, at = room.Id, room.Site
		map:SetAttribute("RegionReadySeconds_" .. room.Region, nil)
		stand(pa, at, 0, -at.Foot[2]/2 - 2)
		task.wait(0.6)
		check(id .. " waits for region terrain", Service.Model(id) == nil)
		map:SetAttribute("RegionReadySeconds_" .. room.Region, 1)
		task.wait(0.6)
		local model = Service.Model(id)
		check(id .. " streams in atomically", model and model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic)
		if not model then continue end
		local parts, lights, sounds, prompts, emitters = 0, 0, 0, 0, 0
		for _, child in model:GetDescendants() do
			local class = child.ClassName
			if child:IsA("BasePart") then parts += 1
			elseif class == "ProximityPrompt" then prompts += 1
			elseif class == "PointLight" or class == "SurfaceLight" or class == "SpotLight" then lights += 1
			elseif class == "Sound" then sounds += 1
			elseif class == "ParticleEmitter" or class == "Smoke" or class == "Fire" or class == "Sparkles" or class == "Beam" then emitters += 1 end
		end
		print(string.format("%s: %d parts, %d lights, %d sounds", id, parts, lights, sounds))
		check(id .. " builds each row with no lights, sounds or emitters", parts == #room.Parts and lights == 0 and sounds == 0 and emitters == 0)
		check(id .. " has one prompt per prop", prompts == #room.Props)
		local blocked, where = sealed(room, model)
		check(id .. " blocks exterior rays including through the door, with usable inside stands", blocked, where)

		local steps, wrong = stepsOf(room)
		local before = recorded
		press(pa, room, wrong[1])
		check(id .. " partial progress belongs to its player", not noProgress(pa, room) and noProgress(pb, room))
		press(pa, room, wrong[2])
		check(id .. " wrong step resets quietly", noProgress(pa, room) and recorded == before and noteOf(pa) == nil)
		solve(pa, room, steps)
		local _, line = noteOf(pa)
		check(id .. " solves through the prompt and saves one flag", recorded == before + 1
			and sessions[A].Discoveries[id] and store:Souls(A).world.discoveries[id] and not sessions[B2].Discoveries[id]
			and line and line.Text == room.Line)
		solve(pa, room, steps)
		check(id .. " repeat solve queues no write", recorded == before + 1)
		check(id .. " pays neither banked nor unbanked Essence", store:Souls(A).essence == essence and sessions[A].Unbanked == 0)

		press(pa, room, steps[1])
		check(id .. " has progress before log-off", not noProgress(pa, room))
		for _, fn in removing do fn(pa) end
		sessions[A] = nil
		assert(store:Release(A))
		assert(store:Load(A))
		join(A)
		check(id .. " saved flag survives a profile reload but the pending step clears",
			noProgress(pa, room) and sessions[A].Discoveries[id] and recorded == before + 1)
		for otherId in expected do
			if store:Souls(A).world.discoveries[otherId] then
				check(id .. " reload retains " .. otherId, sessions[A].Discoveries[otherId])
			end
		end
		solve(pa, room, steps)
		check(id .. " repeat solve after reload still queues no write", recorded == before + 1)

		stand(pb, at, 0, -at.Foot[2]/2 - 2)
		away(pa, 0, 0)
		task.wait(0.6)
		clock += Kit.UnloadAfter + 1
		task.wait(0.6)
		check(id .. " stays raised while another player is nearby", Service.Model(id) == model)
		away(pb, 0, 0)
		task.wait(0.6)
		check(id .. " stays raised during its idle period", Service.Model(id) == model)
		clock += Kit.UnloadAfter + 1
		task.wait(0.6)
		check(id .. " is removed after the last player leaves", Service.Model(id) == nil and model.Parent == nil)

		if room.Notice then
			local n = room.Notice
			away(pa, n.X, n.Z)
			task.wait(0.6)
			local notice = map:FindFirstChild(id .. "Notice")
			local label = notice and notice:FindFirstChild("Line", true)
			check(id .. " builds its readable roadside notice", label and label.Text == n.Line)
			check(id .. " notice queues no write", recorded == before + 1)
			away(pa, 0, 0)
			task.wait(0.6)
			clock += Kit.UnloadAfter + 1
			task.wait(0.6)
			check(id .. " takes down its notice after idle", notice and notice.Parent == nil)
		end
	end
	Service.Destroy()
	check("the service did not warn during streaming", warnings == 0, warnings)
end

check("the room build uses no tweens", not has(serviceSource, "TweenService"))
check("the save schema remains at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))
print(string.format("odd corners second: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end

