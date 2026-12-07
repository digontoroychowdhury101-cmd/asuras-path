--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local Overworld = require("../src/shared/Overworld")
local Birds = require("../src/shared/WitnessBirds")
local Biome = require("../src/shared/BiomeDressing")
local Slice = require("../src/shared/SliceDressing")
local Layout = require("../src/shared/LandmarkLayout")
local Walls = require("../src/shared/HiddenWalls")
local Eggs = require("../src/shared/EasterEggs")
local Bowls = require("../src/shared/BowlMemories")
local Corners = require("../src/shared/OddCorners")
local Cleared = require("../src/shared/ClearedGround")
local Guards = require("../src/shared/GuardRoster")
local Tomb = require("../src/shared/GraveRobberCamp")
local Toll = require("../src/shared/SaltRoadCamp")
local Crews = require("../src/shared/RobberCrews")
local Catalog = require("../src/shared/NarrativeCatalog")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end
local function finish()
	print(string.format("witness birds second: %d passed, %d failed", passed, failed))
	if failed > 0 then process.exit(1) end
end
local function read(path)
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx)^2 + (az - bz)^2)
end
local function segment(x, z, ax, az, bx, bz)
	local dx, dz = bx - ax, bz - az
	local length2 = dx^2 + dz^2
	local t = if length2 > 0 then math.clamp(((x - ax)*dx + (z - az)*dz)/length2, 0, 1) else 0
	local rx, rz = ax + t*dx, az + t*dz
	return dist(x, z, rx, rz), rx, rz
end

local storyId = "TheSameQuestion"
local story = Birds.story(storyId)
local salt, frost = Birds.byId("CrowCountSalt"), Birds.byId("CrowCountFrost")
check("four stories and eight crows in the fixed kit", #Birds.Stories == 4 and #Birds.Crows == 8)
check("TheSameQuestion exists", story ~= nil)
check("CrowCountSalt exists", salt ~= nil)
check("CrowCountFrost exists", frost ~= nil)
if not (story and salt and frost) then
	finish()
	return
end
local ids = {}
for _, rows in { Birds.Stories, Birds.Crows } do
	for _, row in rows do
		check(row.Id .. " is unique in the kit", not ids[row.Id])
		ids[row.Id] = true
	end
end
check("The same question links Saltreach first and Frostmere second", story.Name == "The same question"
	and #story.Halves == 2 and story.Halves[1] == salt.Id and story.Halves[2] == frost.Id
	and salt.Story == storyId and frost.Story == storyId and salt.Half == 1 and frost.Half == 2
	and Birds.partner(salt) == frost and Birds.partner(frost) == salt)
check("the halves are in AridBasin and Snowfields", salt.Region == "AridBasin" and frost.Region == "Snowfields")
local separation = dist(salt.Site.X, salt.Site.Z, frost.Site.X, frost.Site.Z)
check("the halves are a walk of at least 1900 studs apart", separation >= 1900, separation)

local original = read("tools/test_witness_birds.luau")
local function plain(crow)
	local line = crow.Line
	local lower = " " .. line:lower() .. " "
	local _, words = line:gsub("%S+", "")
	check(crow.Id .. " says one sentence of at most 16 words", line:match("^%u[^.!?]*%.$") ~= nil and words <= 16, words)
	for _, list in { "BANNED", "GORE", "EXPLAINS" } do
		local terms = assert(original:match("local " .. list .. " = %b{}"))
		for word in terms:gmatch('"([^"]+)"') do
			if word == "\\n" then word = "\n" end
			local found = if list ~= "BANNED" and #word <= 5
				then lower:match("[^%a]" .. word .. "s?[^%a]") else lower:find(word, 1, true)
			check(crow.Id .. " avoids " .. word, not found)
		end
	end
end
plain(salt)
plain(frost)
check("the lines keep the card's count and hat, with no sovereign named", salt.Line ==
	"The salt buyer asked what six chains weigh, and I told him I only count them."
	and frost.Line == "The grave-digger asked too, and when I told him the same, he took off his hat.")

local terrain = Overworld.terrainData()
local points, boxes, spans, dressing = {}, {}, {}, {}
local function keep(at, radius, name)
	table.insert(points, { X = at.X, Z = at.Z, Radius = radius, Name = name })
end
local function box(bounds, pad, name)
	local c, s = bounds.Center, bounds.Size
	table.insert(boxes, { X0 = c.X - s.X/2 - pad, X1 = c.X + s.X/2 + pad,
		Z0 = c.Z - s.Z/2 - pad, Z1 = c.Z + s.Z/2 + pad, Name = name })
end
local function span(ax, az, bx, bz, radius, name)
	table.insert(spans, { ax, az, bx, bz, radius, name })
end
for id, a in Overworld.Altars do keep(a.Placement, 150, id) end
for id, node in Overworld.Nodes do keep(node.Position, 90, id) end
for _, poi in Overworld.POIs do keep(poi.Position, 100, poi.Id) end
for id, l in Overworld.Landmarks do keep(l.Position, 250, id) end
for id, mob in Overworld.Minibosses do
	keep(mob.Placement, 160, id)
	for _, member in mob.Crew or {} do keep(member.Placement, 160, member.Spawn) end
end
for _, encounter in Overworld.EncounterSpots do keep(encounter.Placement, 140, encounter.Spawn) end
for _, sites in { Overworld.Caches, Overworld.Lore } do
	for id, site in sites do keep(site.Position, 90, id) end
end
for id, ring in Overworld.Rings do keep(ring, 100, id) end
keep(Overworld.Training.Placement, 250, "Training")
keep(Overworld.Vesperhold, 650, "Vesperhold")
local lake = Overworld.TerrainDef.FrozenLake
keep(lake, lake.R + 80, "FrozenLake")
keep(Tomb.Frame, 300, "Canyon Tomb camp")
keep(Toll.Frame, 300, "M1-04 salt-road fight")
for _, region in Crews.Regions do
	for _, site in region.Sites do
		keep(site, 300, "M2-06 " .. site.Id)
		for _, home in Crews.homes(site) do keep(home, 300, site.Id .. "/" .. home.Mob) end
	end
end
for _, wall in Walls.Walls do keep(wall, 120, wall.Id) end
for _, site in Eggs.sites() do keep(site.Site, 100, site.Id) end
for _, bowl in Bowls.Bowls do keep(bowl.Site, 100, bowl.Id) end
for _, room in Corners.Rooms do
	keep(room.Site, 100, room.Id)
	if room.Notice then keep(room.Notice, 100, room.Id .. "Notice") end -- M3-05's roadside clues
end
for _, scene in Cleared.Scenes do
	keep(scene.Site, 100, scene.Id)
	for _, group in scene.Groups do
		local x, z = Cleared.groupAt(scene, group)
		keep({ X = x, Z = z }, 100, scene.Id .. "/" .. group.Name)
	end
end
local bellX, bellZ = read("src/shared/QuestRules.luau"):match("Quest%.Bell = Vector3%.new%(([%-%d%.]+), [%-%d%.]+, ([%-%d%.]+)%)")
keep({ X = assert(tonumber(bellX)), Z = assert(tonumber(bellZ)) }, 120, "QuestBell")

local blockout = Overworld.Blockout
for _, items in { blockout.Bridges, blockout.Ramps, blockout.Lifts } do
	for _, b in items do span(b.A.X, b.A.Z, b.B.X, b.B.Z, if b.Width then b.Width/2 + 50 else 60, b.Id) end
end
for _, s in blockout.Shelters do keep(s, math.max(s.W, s.D)/2 + 40, s.Id) end
for _, s in blockout.Portals do keep(s, 80, s.Id) end
keep(blockout.ReturnGate, 80, "ReturnGate")
for id, landmark in Layout.Landmarks do
	local b = landmark.TerrainBox
	if b then table.insert(boxes, { X0 = b.X0 - 60, X1 = b.X1 + 60, Z0 = b.Z0 - 60, Z1 = b.Z1 + 60, Name = id }) end
end
for id, arena in Overworld.ReservedArenas do box(arena.Arena, 80, id) end
box(Overworld.Barrier.Arena, 500, "SummitBarrier")
box(Overworld.shenLake().Arena, 300, "Shen")
for _, river in Overworld.TerrainDef.Rivers do
	for i = 2, #river.Points do
		local a, b = river.Points[i - 1], river.Points[i]
		span(a[1], a[2], b[1], b[2], river.Width/2 + river.Bank + 40, river.Id)
	end
end

local function addDressing(placements, pieces)
	for _, p in placements do
		local spec = pieces[p.Piece]
		local radius = if spec and spec.Radius then spec.Radius
			elseif spec and spec.Size then math.sqrt(spec.Size[1]^2 + spec.Size[3]^2)/2 else 12
		table.insert(dressing, { X = p.X, Z = p.Z, Radius = radius*(p.Scale or 1), Name = p.Id, Piece = p.Piece })
	end
end
addDressing(Slice.build().Placements, Slice.Pieces)
for _, region in Biome.Order do addDressing(Biome.plan(region).Placements, Biome.Pieces) end
for _, p in dressing do
	if tostring(p.Name):find("^Climb_GuardPost_") then keep(p, 300, p.Name) end
end
check("terrain and dressing keep-outs were read", #points > 170 and #boxes >= 8 and #spans >= 10 and #dressing > 4000)

local town = Overworld.TerrainDef.Pad.Town
local roadDef = Overworld.TerrainDef.Road
local townRoad = assert(Biome.pathOf(town.A .. ">" .. town.B))
for i = 2, #townRoad.Points do
	if townRoad.Arc[i] >= roadDef.TownPaintFrom - roadDef.TownPaintEndBlend
		and townRoad.Arc[i - 1] <= roadDef.TownPaintTo + roadDef.TownPaintEndBlend then
		local a, b = townRoad.Points[i - 1], townRoad.Points[i]
		span(a[1], a[2], b[1], b[2], 220, "Qasr Melh streets")
	end
end

-- Planned guards have a named area in the roster. Use the area's existing anchors, and its road or bridge where specified.
local nodes = Overworld.Nodes
local forecourt = Catalog.NPCs.Gravedigger -- M1-06 places the gravedigger on the ossuary forecourt.
local planned = {
	CrackedBellCaptain = { nodes.Altar_BellTerrace.Position },
	SwornGatekeeper = { nodes.Altar_MonasteryGate.Position, Layout.Landmarks.Bellwood.Origin },
	BridgeSentinel = { nodes.G3_Crossing.Position, Layout.Landmarks.AmberfallBridge.Origin },
	CliffBellRinger = { nodes.G5_MonasteryRim.Position },
	CisternThiefMaster = { Overworld.TerrainDef.Pad.Cistern },
	OssuaryWarden = { forecourt, Catalog.NPCs.ChapterDigger },
	FrozenFisher = { nodes.S4_LakeMargin.Position, lake },
	GraveRobberDigBoss = { forecourt, Overworld.Vesperhold },
	CharnelKeeper = { Overworld.Vesperhold },
	ChapterExile = { Overworld.Vesperhold },
	GraveRobberCrew = { Overworld.Vesperhold },
	ChainedRockBrute = { nodes.M4_ThousandSteps.Position },
}
local plannedPieces = {
	Frost_Fishing_Hut = "FrozenFisher", Vesper_Charnel_House = "CharnelKeeper", Vesper_Grave_Slab = "GraveRobberCrew",
	Vesper_Ossuary_Wall = "ChapterExile", Ash_Chained_Rock_A = "ChainedRockBrute", Ash_Chained_Rock_B = "ChainedRockBrute",
}
for _, p in dressing do
	local id = plannedPieces[p.Piece]
	if id then table.insert(planned[id], p) end
end
for _, guard in Guards.Guards do
	local mob = Overworld.Minibosses[guard.Id]
	local anchors = if mob then { mob.Placement } else planned[guard.Id]
	check("guard keep-out anchors: " .. guard.Id, anchors and #anchors > 0)
	for _, at in anchors or {} do keep(at, 300, guard.Id) end
	if mob then
		for _, member in mob.Crew or {} do keep(member.Placement, 300, member.Spawn) end
	end
end
for _, road in terrain.Roads do
	if road.A == "Altar_BellTerrace" or road.B == "Altar_BellTerrace" then
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			span(a[1], a[2], b[1], b[2], 300, "planned Bell Terrace road guard")
		end
	end
end

local function nearestRoad(x, z)
	local d, rx, rz, key = math.huge, 0, 0, ""
	for _, road in terrain.Roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			local gap, qx, qz = segment(x, z, a[1], a[2], b[1], b[2])
			if gap < d then d, rx, rz, key = gap, qx, qz, road.A .. ">" .. road.B end
		end
	end
	return d, rx, rz, key
end
local function clearOf(x, z, reach)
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
	for _, p in dressing do
		if dist(x, z, p.X, p.Z) < p.Radius + reach + 4 then return p.Name end
	end
end
local function footprint(at)
	local lo, hi, wet, road = math.huge, -math.huge, false, 0
	for i = -3, 3 do
		for j = -3, 3 do
			local x, z = Birds.toWorld(at, i*at.Foot[1]/6, j*at.Foot[2]/6)
			local h, roadW, water, chasm = Overworld.sampleAt(x, z)
			lo, hi = math.min(lo, h), math.max(hi, h)
			wet, road = wet or water > 0 or chasm > 0, math.max(road, roadW)
		end
	end
	return lo, hi, wet, road
end
local function approachGrade(x, z, d, rx, rz)
	local steps = math.max(8, math.floor(d/4))
	local worst, last = 0, Overworld.heightAt(rx, rz)
	for i = 1, steps do
		local h = Overworld.heightAt(rx + (x - rx)*i/steps, rz + (z - rz)*i/steps)
		worst, last = math.max(worst, math.abs(h - last)/(d/steps)), h
	end
	return worst
end
for _, crow in { salt, frost } do
	local id, at = crow.Id, crow.Site
	local x, z = at.X, at.Z
	local b = Overworld.Regions[crow.Region].Bounds
	check(id .. " is inside its region away from the border", math.abs(x - b.Center.X) <= b.Size.X/2 - 220
		and math.abs(z - b.Center.Z) <= b.Size.Z/2 - 220 and Overworld.regionAt(x, at.Y + 2, z) == crow.Region
		and Overworld.edgeInset(x, z) >= 80)
	local _, material = Overworld.surfaceAt(x, z)
	check(id .. " sits on real ground", math.abs(Overworld.heightAt(x, z) - at.Y) < 0.05
		and material ~= "Water" and at.Y > Overworld.Frame.WaterY + 20)
	local d, rx, rz, key = nearestRoad(x, z)
	check(id .. " is 2 to 30 studs from its named road", key == at.Road and d >= 2 and d <= 30, d)
	local fx, fz = Birds.toWorld(at, 0, -1)
	check(id .. " faces a walkable approach from the road", ((fx - x)*(rx - x) + (fz - z)*(rz - z))/d >= math.cos(math.rad(10))
		and approachGrade(x, z, d, rx, rz) <= 0.45)
	local rows = Birds.postRows(crow)
	local footing = rows[1]
	check(id .. " uses the five-part post and its footing", #rows == 5 and footing.Role == "Footing"
		and footing.Size[1] == at.Foot[1] and footing.Size[3] == at.Foot[2])
	local lo, hi, wet, road = footprint(at)
	local pad = at.Floor - hi - Birds.FloorLift
	check(id .. " footing is level, clear of road, channel and chasm", not wet and road <= 0.5 and hi - lo <= 1.2, hi - lo)
	check(id .. " footing is seated in the written ground", pad >= Birds.FloorPad - 0.05 and pad <= Birds.FloorPad + 0.3
		and at.Floor - footing.Size[2] <= lo + Birds.FloorLift - 1, pad)
	local collision = clearOf(x, z, 0.5*math.sqrt(at.Foot[1]^2 + at.Foot[2]^2))
	check(id .. " clears world sites and fight zones", collision == nil, collision)
	for _, other in Birds.Crows do
		if other ~= crow then check(id .. " clears " .. other.Id, dist(x, z, other.Site.X, other.Site.Z) >= 100) end
	end
end

-- Load the real ReadFind with an immediate save queue and a ProfileStore backed by an in-memory DataStore.
local worldSource = read("src/server/Services/WorldService.luau")
local serviceSource = read("src/server/Services/WitnessBirdService.luau")
local clientSource = read("src/client/Controllers/WitnessBirds.client.luau")
local function loadFunction(source, declaration, name, env)
	local first = assert(source:find(declaration, 1, true))
	local last = assert(source:find("\nend\n", first, true))
	return luau.load(source:sub(first, last + 4) .. "\nreturn " .. name, { environment = env })()
end
local records, sessions = {}, {}
local queued, written = 0, 0
local db = { UpdateAsync = function(_, key, transform)
	local value = transform(Store.Copy(records[key]))
	if value then records[key] = Store.Copy(value) end
	return Store.Copy(value)
end }
local store = Store.new(db, Profiles, { owner = "second-crows", now = function() return 1000 end,
	wait = function() end, attempts = 1, leaseSeconds = 180 })
local readFind = loadFunction(worldSource, "function WorldService.ReadFind(", "WorldService.ReadFind", {
	WorldService = {}, sessions = sessions,
	publishDiscoveries = function(s)
		local keys = {}
		for id in s.Discoveries do table.insert(keys, id) end
		table.sort(keys)
		s.Player:SetAttribute("AsuraDiscoveries", table.concat(keys, ","))
	end,
	enqueue = function(_, label, run)
		assert(label == "Discovery")
		queued += 1
		assert(run({ RecordDiscovery = function(_, ...)
			local ok, err, changed = store:RecordDiscovery(...)
			if changed then written += 1 end
			return ok, err
		end }))
	end,
})

local clock = 100
local map = Instance.new("Folder")
map.Name = Overworld.Root
local players = {}
local removing = {}
local playerRemoving = { Connect = function(_, listener)
	table.insert(removing, listener)
	return { Disconnect = function() table.remove(removing, assert(table.find(removing, listener))) end }
end }
local function join(userId)
	assert(store:Load(userId))
	local record = store:Souls(userId)
	local character = Instance.new("Model")
	local root = Instance.new("Part")
	root.Name, root.Parent = "HumanoidRootPart", character
	local attributes = Instance.new("Folder")
	local player = { UserId = userId, Character = character, Root = root }
	function player:SetAttribute(key, value) attributes:SetAttribute(key, value) end
	function player:GetAttribute(key) return attributes:GetAttribute(key) end
	local found = table.clone(record.world.discoveries or {})
	sessions[userId] = { UserId = userId, Player = player, Discoveries = found, Unbanked = 27 }
	table.insert(players, player)
	return player
end
local function leave(player)
	for _, listener in removing do listener(player) end
	table.remove(players, assert(table.find(players, player)))
	sessions[player.UserId] = nil
	assert(store:Release(player.UserId))
end
local services = {
	Players = { GetPlayers = function() return players end, PlayerRemoving = playerRemoving },
	Workspace = { WaitForChild = function(_, name) return if name == Overworld.Root then map else nil end },
	ReplicatedStorage = { WaitForChild = function() return { Shared = { Overworld = Overworld, WitnessBirds = Birds, InputMap = {} } } end },
}
local service = luau.load(serviceSource, { environment = {
	game = { GetService = function(_, name) return assert(services[name]) end },
	script = { Parent = { WaitForChild = function() return "WorldService" end } },
	require = function(target)
		if target == "WorldService" then return { ReadFind = readFind, RegisterInteractable = function() return function() end end } end
		if target == Overworld or target == Birds then return target end
		return { applyPrompt = function() end }
	end,
	Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
	task = task, os = { clock = function() return clock end }, warn = function(...) error(table.concat({ ... }, " ")) end,
} })()
local function stand(player, crow, offset)
	local s = crow.Site
	player.Root.CFrame = CFrame.new(s.X, s.Floor, s.Z)*CFrame.Angles(0, math.rad(s.Yaw), 0)*CFrame.new(0, 3, -offset)
end
local function visit(player, crow)
	stand(player, crow, 3)
	task.wait(0.6)
end
local userId = 4606
local player, other = join(userId), join(4607)
assert(store:RecordDiscovery(userId, "TheShortRope", 37))
sessions[userId].Discoveries.TheShortRope = true
local essence = store:Souls(userId).essence
for _, crow in { frost, salt } do map:SetAttribute("RegionReadySeconds_" .. crow.Region, 1) end
service.Start()
check("ready regions do not raise either post while both players are far away", service.Model(frost.Id) == nil and service.Model(salt.Id) == nil)
for _, crow in { frost, salt } do map:SetAttribute("RegionReadySeconds_" .. crow.Region, nil) end
for _, crow in { frost, salt } do
	visit(player, crow)
	check(crow.Id .. " waits for its region's terrain", service.Model(crow.Id) == nil)
	map:SetAttribute("RegionReadySeconds_" .. crow.Region, 1)
	task.wait(0.6)
	local model = assert(service.Model(crow.Id), crow.Id .. " did not stream in")
	local post = model:FindFirstChild(Birds.Prop)
	local prompt = post and post:FindFirstChildOfClass("ProximityPrompt")
	check(crow.Id .. " raises an atomic post with the existing Listen prompt", model.Parent == map
		and model.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic and model:HasTag(Birds.Tag)
		and prompt and prompt.ActionText == "Listen" and prompt.MaxActivationDistance == Birds.ListenDistance
		and prompt.RequiresLineOfSight and prompt.HoldDuration == 0)
	check(crow.Id .. " has five server parts and no crow, light, Neon, sound or bubble", #model:GetChildren() == 5
		and #model:GetDescendants() == 6 and not model:FindFirstChild("Head") and (function()
			for _, part in model:GetChildren() do
				if not part:IsA("BasePart") or part.Material == roblox.Enum.Material.Neon then return false end
			end
			return true
		end)())
end
check("the service and client start no tweens", not serviceSource:find("TweenService", 1, true) and not clientSource:find("TweenService", 1, true))
stand(player, frost, Birds.ListenDistance + 10)
check("a Listen outside the prompt's reach hears nothing", service.Listen(player, frost.Id) == "TooFar" and not service.Heard(player, frost.Id))
visit(player, frost)
local prompt = service.Model(frost.Id):FindFirstChild(Birds.Prop):FindFirstChildOfClass("ProximityPrompt")
prompt.Triggered:Fire(player)
check("the Frostmere prompt hears one half for this player", service.Heard(player, frost.Id)
	and Birds.parseHeard(player:GetAttribute(Birds.HeardAttribute)) == frost.Id and not service.Heard(other, frost.Id)
	and other:GetAttribute(Birds.HeardAttribute) == nil)
check("one half does not publish the story or queue a save", queued == 0 and written == 0
	and not sessions[userId].Discoveries[storyId] and not store:Souls(userId).world.discoveries[storyId])
leave(player)
check("the leave event clears the half from the departed player", not service.Heard(player, frost.Id))
player = join(userId)
check("reloading the profile keeps its earlier discovery and Essence", sessions[userId].Discoveries.TheShortRope
	and store:Souls(userId).essence == essence and not sessions[userId].Discoveries[storyId])
visit(player, salt)
check("after rejoining, the other half alone saves nothing", service.Listen(player, salt.Id) == "Half" and queued == 0)
visit(player, frost)
check("both halves call ReadFind and save only the story", service.Listen(player, frost.Id) == "Read" and queued == 1 and written == 1
	and store:Souls(userId).world.discoveries[storyId] and not store:Souls(userId).world.discoveries[frost.Id]
	and not store:Souls(userId).world.discoveries[salt.Id] and Birds.parseFound(player:GetAttribute("AsuraDiscoveries"))[storyId])
clock += 1
check("a second hearing returns Known and queues no save", service.Listen(player, frost.Id) == "Known" and queued == 1 and written == 1)
check("neither banked nor unbanked Essence moves", store:Souls(userId).essence == essence and sessions[userId].Unbanked == 27)
leave(player)
player = join(userId)
check("the story flag survives release and reload", sessions[userId].Discoveries[storyId] == true)

local plays = 0
roblox.implementMethod("Sound", "Play", function() plays += 1 end)
local audio = "rbxassetid://9"
local newClient = loadFunction(clientSource, "local function newClient(", "newClient", {
	Kit = Birds, Assets = { Audio = { VesperRaven = audio } }, Instance = Instance, Vector3 = Vector3, CFrame = CFrame,
	Color3 = roblox.Color3, UDim2 = roblox.UDim2, UDim = roblox.UDim, Enum = roblox.Enum,
})
check("the caw uses the original VesperRaven slot", Birds.Caw.Key == "VesperRaven"
	and read("src/shared/PresentationAssets.luau"):find('VesperRaven = "rbxassetid://', 1, true))
local folder, otherFolder = Instance.new("Folder"), Instance.new("Folder")
local client, otherClient = newClient(folder), newClient(otherFolder)
for _, crow in { frost, salt } do
	visit(player, crow)
	local at = player.Root.Position
	local post = service.Model(crow.Id):Clone()
	client.step(at, 50)
	check(crow.Id .. " has no client model before its post streams in", client.model(crow.Id) == nil)
	client.track(post)
	otherClient.track(post:Clone())
	local far = at + Vector3.new(Birds.Drop + 20, 0, 0)
	client.step(far, 50)
	otherClient.step(far, 50)
	check(crow.Id .. " has no client model at distance", client.model(crow.Id) == nil and otherClient.model(crow.Id) == nil)
	client.step(at, 50)
	local model = assert(client.model(crow.Id))
	local sound = model:FindFirstChildWhichIsA("Sound", true)
	check(crow.Id .. " raises the original crow and silent caw on the near client", model.Parent == folder
		and #model:GetChildren() == #Birds.CrowRows and sound and sound.SoundId == audio and sound.Volume == 0
		and #otherFolder:GetChildren() == 0)
	local heard = crow.Id .. "#1"
	local before = plays
	check(crow.Id .. " shows a half and starts a caw on the listener", client.heard(heard, {}, 50)
		and client.lineText(crow.Id) == crow.Line and plays == before + 1 and sound.Volume == 0
		and not otherClient.heard(heard, {}, 50))
	local bubble = model:FindFirstChildWhichIsA("BillboardGui", true)
	check(crow.Id .. " puts the speech bubble over its head", bubble and bubble.Adornee == model:FindFirstChild("Head")
		and bubble:FindFirstChildWhichIsA("TextLabel", true).Text == crow.Line)
	client.step(at, 50 + Birds.Caw.Ramp)
	check(crow.Id .. " eases the caw to the kit's quiet peak", math.abs(sound.Volume - Birds.Caw.Peak) < 1e-6)
	check(crow.Id .. " reads both halves after discovery", client.heard(crow.Id .. "#2", { [storyId] = true }, 51)
		and client.lineText(crow.Id) == salt.Line .. " " .. frost.Line)
	client.step(far, 52)
	check(crow.Id .. " drops beyond the client range", client.model(crow.Id) == nil and model.Parent == nil)
	client.step(at, 53)
	client.untrack(post)
	check(crow.Id .. " drops with its streamed-out post", client.model(crow.Id) == nil and #folder:GetChildren() == 0)
end
leave(player)
leave(other)
task.wait(0.6)
clock += Birds.UnloadAfter + 1
task.wait(0.6)
check("the server unloads both posts after the last player leaves", service.Model(frost.Id) == nil and service.Model(salt.Id) == nil)
service.Destroy()
finish()
