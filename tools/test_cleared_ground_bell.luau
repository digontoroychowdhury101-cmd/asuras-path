--!nonstrict
-- Run from the project root: python3 tools/lune_compat.py tools/test_cleared_ground_bell.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Bowls = require("../src/shared/BowlMemories")
local Corners = require("../src/shared/OddCorners")
local Dressing = require("../src/shared/SliceDressing")
local Eggs = require("../src/shared/EasterEggs")
local Kit = require("../src/shared/ClearedGround")
local Overworld = require("../src/shared/Overworld")
local Profiles = require("../src/shared/ProfileSchema")
local Roster = require("../src/shared/GuardRoster")
local Walls = require("../src/shared/HiddenWalls")
local Witnesses = require("../src/shared/WitnessBirds")
local World = require("../src/shared/WorldDefinitions")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
end

local function loadFunction(path, name, environment)
	local source = fs.readFile(path):gsub("\r\n", "\n")
	local first = assert(string.find(source, "local function " .. name .. "(", 1, true), name)
	local last = assert(string.find(source, "\nend\n", first, true), name)
	return luau.load(string.sub(source, first, last + 3) .. "\nreturn " .. name,
		{ environment = setmetatable(environment, { __index = _G }) })()
end

local id, flag = "TerraceBell", "HollowBellWarden"
local scene = Kit.byId(id)
local guard = Overworld.Minibosses[flag]
local altar = Overworld.Altars.Altar_BellTerrace
check("TerraceBell scene exists", scene ~= nil)
check("TerraceBell uses the existing Warden flag in Forest", scene and scene.Flag == flag and scene.Flag == World.Mobs[flag].Reward.Flag
	and scene.Guard == guard.Id and scene.Region == guard.Region and scene.Region == "Forest")
check("TerraceBell is within 45 parts", scene and Kit.partCount(scene) > 0 and Kit.partCount(scene) <= math.min(45, Kit.MaxParts))
check("the profile still uses schema 4", Profiles.Default(17).schemaVersion == 4)

local publishCleared = loadFunction("src/server/Services/WorldService.luau", "publishCleared", {})
local newClient = loadFunction("src/client/Controllers/ClearedGround.client.luau", "newClient", {
	Kit = Kit, Instance = roblox.Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
})
local function session(minibosses)
	local attributes = {}
	return {
		Player = {
			SetAttribute = function(_, key, value) attributes[key] = value end,
			GetAttribute = function(_, key) return attributes[key] end,
		},
		Minibosses = minibosses,
	}
end

local function flags(current)
	publishCleared(current)
	return Kit.parseCleared(current.Player:GetAttribute(Kit.Attribute))
end

local function checkClient()
	local folder, visitorFolder = roblox.Instance.new("Folder"), roblox.Instance.new("Folder")
	local client = newClient(folder, function() end)
	local visitor = newClient(visitorFolder, function() end)
	local holder = session({})
	local other = session({ GraveRobberCaptain = true, [flag] = false })
	local near = if scene then Vector3.new(scene.Site.X, scene.Groups[1].Floor + 3, scene.Site.Z)
		else Vector3.new(altar.Placement.X, altar.Placement.Y + 3, altar.Placement.Z)
	local function ready(region)
		return region == "Forest"
	end

	client.step(near, flags(holder), ready, 0)
	check("an empty session builds nothing beside the bell", #folder:GetChildren() == 0)
	holder.Minibosses[flag] = true
	local cleared = flags(holder)
	check("the real mirror sends the existing Warden flag", holder.Player:GetAttribute(Kit.Attribute) == flag)
	client.step(near, cleared, function(region) return region == "AridBasin" end, 1)
	check("the bell waits for the Forest ground", #folder:GetChildren() == 0)
	client.step(near + Vector3.new(Kit.Raise + 1, 0, 0), cleared, ready, 2)
	check("the bell is absent outside the raise distance", client.model(id) == nil)
	client.step(near, cleared, ready, 3)
	visitor.step(near, flags(other), ready, 3)
	local model = client.model(id)
	check("the real controller builds the bell in the holder's local folder", model and model.Parent == folder)
	check("a second client near the same site without the flag sees nothing", #visitorFolder:GetChildren() == 0)

	if model then
		local poses, otherInstances = {}, 0
		for _, instance in model:GetDescendants() do
			if instance.ClassName == "Part" then
				table.insert(poses, { Part = instance, Frame = instance.CFrame, Size = instance.Size,
					Color = instance.Color, Transparency = instance.Transparency })
				check(instance.Name .. " is anchored and clears collision, rays and touches",
					instance.Anchored and not instance.CanCollide and not instance.CanQuery and not instance.CanTouch)
				check(instance.Name .. " is opaque and uses no glowing material",
					instance.Transparency == 0 and instance.Material ~= roblox.Enum.Material.Neon
					and instance.Material ~= roblox.Enum.Material.ForceField)
			else
				otherInstances += 1
			end
		end
		check("the built parts match the kit within budget", #poses == Kit.partCount(scene) and #poses <= 45, #poses)
		check("no lights, sounds, smoke, emitters, text, prompts, or motion controllers", otherInstances == 0, otherInstances)
		client.step(near, cleared, ready, 13)
		check("the model stays up without rebuilding", client.model(id) == model)
		for _, pose in poses do
			local part = pose.Part
			check(part.Name .. " keeps its pose and appearance", part.Parent == model and part.CFrame == pose.Frame
				and part.Size == pose.Size and part.Color == pose.Color and part.Transparency == pose.Transparency)
		end
		client.step(near + Vector3.new(Kit.Drop + 1, 0, 0), cleared, ready, 14)
		check("the bell drops when the holder leaves", client.model(id) == nil and model.Parent == nil)
		client.step(near, cleared, ready, 15)
		check("the bell rebuilds when the holder returns", client.model(id) ~= nil)
	end
	holder.Minibosses[flag] = nil
	client.step(near, flags(holder), ready, 16)
	check("losing the flag removes the bell and its parts", client.model(id) == nil and #folder:GetChildren() == 0)
end
checkClient()

local function dist(x, z, ax, az)
	return math.sqrt((x - ax) ^ 2 + (z - az) ^ 2)
end

local function roadGap(road, x, z)
	local nearest = math.huge
	for i = 2, #road do
		local a, b = road[i - 1], road[i]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local lengthSquared = dx ^ 2 + dz ^ 2
		local t = if lengthSquared > 0 then math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / lengthSquared, 0, 1) else 0
		nearest = math.min(nearest, dist(x, z, a[1] + dx * t, a[2] + dz * t))
	end
	return nearest
end

local function frame(x, y, z, yaw)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

local function bounds(base, row)
	local rx, ry, rz = table.unpack(row.Turn or { 0, 0, 0 })
	local cf = base * CFrame.new(table.unpack(row.At)) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
	local hx, hy, hz = row.Size[1] / 2, row.Size[2] / 2, row.Size[3] / 2
	local p, right, up, back = cf.Position, cf.RightVector, cf.UpVector, -cf.LookVector
	local dx = math.abs(right.X) * hx + math.abs(up.X) * hy + math.abs(back.X) * hz
	local dy = math.abs(right.Y) * hx + math.abs(up.Y) * hy + math.abs(back.Y) * hz
	local dz = math.abs(right.Z) * hx + math.abs(up.Z) * hy + math.abs(back.Z) * hz
	return { X = p.X, Z = p.Z, DX = dx, DZ = dz, Bottom = p.Y - dy }
end

local function gap(box, x, z)
	return math.sqrt(math.max(math.abs(box.X - x) - box.DX, 0) ^ 2 + math.max(math.abs(box.Z - z) - box.DZ, 0) ^ 2)
end

if scene then
	local terrain = Overworld.terrainData()
	local site = scene.Site
	local at = altar.Placement
	local altarDistance = dist(site.X, site.Z, at.X, at.Z)
	check("the site is 40 to 140 studs from the Terrace altar", altarDistance >= 40 and altarDistance <= 140, altarDistance)
	local graves = assert(Kit.byId("WardenGraves"))
	local worldSource = fs.readFile("src/shared/Overworld.luau")
	local held = tonumber(worldSource:match("hold%(Overworld%.Minibosses%.HollowBellWarden%.Placement, (%d+), %d+%)"))
	check("the bell uses the Warden's existing held-ground radius", held and scene.Fight == graves.Fight and scene.Fight >= held)

	local captain
	for _, entry in Roster.Guards do
		if entry.Id == "CrackedBellCaptain" then captain = entry end
	end
	check("the captain's ground is identified by the roster", captain and captain.Site == "The Bell Terrace road" and captain.Region == scene.Region)
	local captainRoad, hermitRoad
	for _, road in terrain.Roads do
		if road.A == Dressing.Route.From and road.B == Dressing.Route.To then captainRoad = road.Points end
		if road.A == altar.Id and road.B == "F2_HermitHut" then hermitRoad = road.Points end
	end
	local roadHalf = Overworld.TerrainDef.Road.Half
	local fromRoad = roadGap(assert(captainRoad), site.X, site.Z)
	check("the site is within 45 studs of the Terrace approach", fromRoad > roadHalf and fromRoad <= 45, fromRoad)
	assert(hermitRoad, "missing Hermit road")

	local circles = {}
	local function keep(name, x, z, radius)
		table.insert(circles, { Name = name, X = x, Z = z, R = radius })
	end
	local function keepSite(name, place, reach)
		local foot = place.Foot
		keep(name, place.X, place.Z, dist(0, 0, foot[1], foot[2]) / 2 + reach)
	end
	keep("the Warden's fight", guard.Placement.X, guard.Placement.Z, scene.Fight + 2)
	for _, other in Kit.Scenes do
		if other ~= scene then
			keep(other.Id, other.Site.X, other.Site.Z, 20)
			for _, group in other.Groups do
				local x, z, yaw = Kit.groupAt(other, group)
				for _, row in group.Rows do
					local box = bounds(frame(x, group.Floor, z, yaw), row)
					keep(other.Id .. "/" .. row.Name, box.X, box.Z, dist(0, 0, box.DX, box.DZ))
				end
			end
		end
	end
	keep("the Terrace altar and its pad", at.X, at.Z, Overworld.TerrainDef.Pad.AltarRadius)
	local hut
	for _, shelter in Overworld.Blockout.Shelters do
		if shelter.Id == "HermitHut" then hut = shelter end
		if shelter.Id == "HermitHut" or shelter.Id == "BellTerraceShed" then
			keep(shelter.Id, shelter.X, shelter.Z, dist(0, 0, shelter.W, shelter.D) / 2 + 2)
		end
	end
	check("the Hermit hut footprint is loaded", hut ~= nil)
	local flatBell
	for _, egg in Eggs.sites() do
		keepSite(egg.Id, egg.Site, Eggs.TouchDistance + 2)
		if egg.Id == "FlatBell" then flatBell = egg end
	end
	check("the flat-bell egg is in the keep-out list", flatBell ~= nil)
	for _, crow in Witnesses.Crows do keepSite(crow.Id, crow.Site, Witnesses.ListenDistance + 2) end
	for _, wall in Walls.Walls do keep(wall.Id, wall.X, wall.Z, Walls.PlinthHalf * math.sqrt(2) + Walls.Hit.Reach) end
	for _, bowl in Bowls.Bowls do keepSite(bowl.Id, bowl.Site, Bowls.TouchDistance + 2) end
	for _, room in Corners.Rooms do
		keepSite(room.Id, room.Site, Corners.TouchDistance + 2)
		if room.Notice then keep(room.Id .. " notice", room.Notice.X, room.Notice.Z, Corners.TouchDistance + 4) end
	end
	local qx, qz = fs.readFile("src/shared/QuestRules.luau"):match("Quest%.Bell = Vector3%.new%(([%-%d%.]+), [%-%d%.]+, ([%-%d%.]+)%)")
	check("the existing quest bell placement is read", qx and qz)
	if qx and qz then keep("the tongueless quest bell", tonumber(qx), tonumber(qz), 24) end

	-- The planned row names a road and has no fight coordinates. Reserve the road width plus the Warden's held radius
	-- for a roadside fight until the captain has a placement of his own.
	local captainPlace = Overworld.Minibosses.CrackedBellCaptain
	if captainPlace then
		keep(captain.Id, captainPlace.Placement.X, captainPlace.Placement.Z, World.Mobs[captain.Id].AI.LeashRange + 2)
	end
	local pavilion, dressing = nil, {}
	for _, piece in Dressing.build().Placements do
		local size = Dressing.Pieces[piece.Piece].Size
		local halfX, halfZ = size[1] * piece.Scale / 2, size[3] * piece.Scale / 2
		if piece.Id == "Pavilion" or dist(site.X, site.Z, piece.X, piece.Z) <= dist(0, 0, halfX, halfZ) + 30 then
			table.insert(dressing, { Name = piece.Id, Inverse = frame(piece.X, 0, piece.Z, piece.Yaw):Inverse(), X = halfX, Z = halfZ })
		end
		if piece.Id == "Pavilion" then pavilion = piece end
	end
	check("the existing Terrace pavilion is in the dressing plan", pavilion and pavilion.Piece == "Bell_Terrace_Pavilion")

	local named = {}
	for _, group in scene.Groups do
		local x, z, yaw = Kit.groupAt(scene, group)
		local base = frame(x, group.Floor, z, yaw)
		check(group.Name .. " stands on written Forest ground", Overworld.regionAt(x, group.Floor, z) == scene.Region
			and math.abs(group.Floor - Overworld.heightAt(x, z) - Kit.FloorLift) <= 0.05)
		for _, row in group.Rows do
			check(row.Name .. " has a unique name", not named[row.Name])
			named[row.Name] = row
			local box = bounds(base, row)
			local dressingOverlap
			for _, piece in dressing do
				local localBox = bounds(piece.Inverse * base, row)
				if math.abs(localBox.X) <= localBox.DX + piece.X and math.abs(localBox.Z) <= localBox.DZ + piece.Z then
					dressingOverlap = piece.Name
					break
				end
			end
			check(row.Name .. " clears the existing Terrace dressing", dressingOverlap == nil, dressingOverlap)
			local radius = dist(0, 0, box.DX, box.DZ)
			check(row.Name .. " clears the Hermit's road", roadGap(hermitRoad, box.X, box.Z) - radius > roadHalf + 2)
			check(row.Name .. " leaves the captain's Terrace road ground open",
				roadGap(captainRoad, box.X, box.Z) - radius >= roadHalf + graves.Fight + 2)
			local overlap
			for _, point in circles do
				if gap(box, point.X, point.Z) <= point.R then overlap = point.Name break end
			end
			check(row.Name .. " clears the other sites and held ground", overlap == nil, overlap)
			local spread, footingGap, road = 0, 0, 0
			for i = -2, 2 do
				for j = -2, 2 do
					local h, roadWeight = Overworld.sampleAt(box.X + i * box.DX / 2, box.Z + j * box.DZ / 2)
					h += Kit.FloorLift
					spread = math.max(spread, math.abs(h - group.Floor))
					footingGap = math.max(footingGap, math.abs(h - box.Bottom))
					road = math.max(road, roadWeight)
				end
			end
			check(row.Name .. " is off the road on level ground", spread <= Kit.Sink and road < 0.5, spread)
			if string.sub(row.Name, 1, 7) == "Footing" then
				check(row.Name .. " is seated within 1.5 studs of the written ground",
					footingGap <= 1.5 and box.Bottom <= group.Floor, footingGap)
			end
			if string.sub(row.Name, 1, 4) == "Bell" then
				local rgb = Kit.Colors[row.Color]
				check(row.Name .. " is dark bronze without green patina", row.Material == "Metal" and rgb
					and rgb[1] >= 70 and rgb[1] <= 105 and rgb[1] - rgb[2] >= 15 and rgb[2] - rgb[3] >= 12)
				local turn = row.Turn or { 0, 0, 0 }
				check(row.Name .. " is upright", turn[1] == 0 and turn[3] == (if row.Shape == "Cylinder" then 90 else 0))
			end
		end
	end
	check("two footings support the timber frame", named.FootingL and named.FootingR and named.PostL and named.PostR and named.Beam
		and named.PostL.Material == "Wood" and named.PostR.Material == "Wood" and named.Beam.Material == "Wood")
	local hanger, body, clapper = named.BellHanger, named.BellBody, named.BellClapper
	check("the bell and clapper hang vertically beneath the beam", hanger and body and clapper and named.Beam
		and hanger.At[1] == body.At[1] and body.At[1] == clapper.At[1]
		and hanger.At[3] == body.At[3] and body.At[3] == clapper.At[3]
		and named.Beam.At[2] > hanger.At[2] and hanger.At[2] > body.At[2] and body.At[2] > clapper.At[2])
	check("the rope is bound against the timber post", named.RopeWrap and named.RopeKnot and named.PostR
		and named.RopeWrap.At[1] == named.PostR.At[1] and named.RopeKnot.At[2] == named.RopeWrap.At[2])
	local function ropeEnd(row, sign)
		local rx, ry, rz = table.unpack(row.Turn or { 0, 0, 0 })
		local cord = CFrame.new(table.unpack(row.At)) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
		return (cord * CFrame.new(sign * row.Size[1] / 2, 0, 0)).Position
	end
	local fromHanger, acrossBeam, lead = named.RopeFromHanger, named.RopeAcrossBeam, named.RopeLead
	local start = fromHanger and ropeEnd(fromHanger, -1)
	check("the tied rope runs continuously from the hanger to the post", fromHanger and acrossBeam and lead and hanger
		and dist(start.X, start.Z, hanger.At[1], hanger.At[3]) <= hanger.Size[2] / 2 + 0.03
		and math.abs(start.Y - hanger.At[2]) <= hanger.Size[1] / 2
		and (ropeEnd(fromHanger, 1) - ropeEnd(acrossBeam, -1)).Magnitude < 0.06
		and (ropeEnd(acrossBeam, 1) - Vector3.new(lead.At[1], lead.At[2] + lead.Size[2] / 2, lead.At[3])).Magnitude < 0.06)
end

print(string.format("cleared ground bell: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
