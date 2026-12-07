--!nonstrict
-- Run from the project root: python3 tools/lune_compat.py tools/test_cleared_ground_tomb.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
-- BiomeDressing is read-only here: only its Hero() piece list and Pieces sizes feed the Tomb clearance check below.
local Dressing = require("../src/shared/BiomeDressing")
local Camp = require("../src/shared/GraveRobberCamp")
local Kit = require("../src/shared/ClearedGround")
local Overworld = require("../src/shared/Overworld")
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
	local text = string.sub(source, first, last + 3)
	return luau.load(text .. "\nreturn " .. name, { environment = setmetatable(environment, { __index = _G }) })()
end

local scene = Kit.byId("TombCamp")
local flag = "GraveRobberCaptain"
local captain = Overworld.Minibosses[flag]
local fight = World.Mobs[flag].AI.LeashRange
check("TombCamp scene exists", scene ~= nil)
check("the scene costs 35 parts, one light and no sound (card budget 60 parts, 1 light)", scene ~= nil and Kit.partCount(scene) == 35 and Kit.MaxParts == 60 and Kit.MaxLights == 1, scene and Kit.partCount(scene))

local publishCleared = loadFunction("src/server/Services/WorldService.luau", "publishCleared", {})
local newClient = loadFunction("src/client/Controllers/ClearedGround.client.luau", "newClient", {
	Kit = Kit, Instance = roblox.Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
})
local function makePlayer()
	local attributes = {}
	return {
		SetAttribute = function(_, key, value) attributes[key] = value end,
		GetAttribute = function(_, key) return attributes[key] end,
	}
end

local holder, visitor = makePlayer(), makePlayer()
local holderSession = { Player = holder, Minibosses = {} }
local visitorSession = { Player = visitor, Minibosses = { HollowBellWarden = true, [flag] = false } }
local function flags(session)
	publishCleared(session)
	return Kit.parseCleared(session.Player:GetAttribute(Kit.Attribute))
end

local function checkClient()
	local folder, visitorFolder = roblox.Instance.new("Folder"), roblox.Instance.new("Folder")
	local said = {}
	local client = newClient(folder, function(line) table.insert(said, line) end)
	local other = newClient(visitorFolder, function() end)
	local near = if scene then Vector3.new(scene.Site.X, scene.Groups[1].Floor + 3, scene.Site.Z)
		else Vector3.new(Camp.Frame.X, Camp.Frame.Y + 3, Camp.Frame.Z)
	local function ready(region)
		return region == "AridBasin"
	end

	client.step(near, flags(holderSession), ready, 0)
	check("an empty session builds nothing by the camp", #folder:GetChildren() == 0)
	holderSession.Minibosses[flag] = true
	local cleared = flags(holderSession)
	check("the real mirror sends the captain flag to its holder", holder:GetAttribute(Kit.Attribute) == flag)
	client.step(near, cleared, function(region) return region == "Forest" end, 1)
	check("the scene waits for AridBasin ground", #folder:GetChildren() == 0)
	client.step(near + Vector3.new(Kit.Raise + 1, 0, 0), cleared, ready, 2)
	check("the scene stays down outside the raise distance", #folder:GetChildren() == 0)
	client.step(near, cleared, ready, 3)
	other.step(near, flags(visitorSession), ready, 3)
	local model = client.model("TombCamp")
	check("the real controller builds TombCamp for the nearby flag holder", model ~= nil and model.Parent == folder)
	check("a nearby client with only another guard cleared sees nothing", #visitorFolder:GetChildren() == 0)
	check("the controller logs one show for the captain", #said == 1 and said[1] == Kit.LogTag .. " shown " .. flag)

	if model then
		local poses, parts, light = {}, 0, nil
		local lights, otherInstances = 0, 0
		for _, instance in model:GetDescendants() do
			if instance.ClassName == "Part" then
				parts += 1
				poses[instance] = { instance.CFrame, instance.Color, instance.Transparency }
				check(instance.Name .. " is anchored, non-solid, and ignored by rays and touches",
					instance.Anchored and not instance.CanCollide and not instance.CanQuery and not instance.CanTouch)
			elseif instance.ClassName == "PointLight" then
				lights += 1
				light = instance
			else
				otherInstances += 1
			end
		end
		check("the built scene matches its part rows within budget", parts == Kit.partCount(scene) and parts <= Kit.MaxParts, parts)
		check("only one steady ember light, with no sound or moving effects", lights == 1 and lights <= Kit.MaxLights
			and otherInstances == 0 and light.Parent.Name == "CenserEmber", lights)
		client.step(near, cleared, ready, 8)
		for part, pose in poses do
			check(part.Name .. " stays fixed", part.CFrame == pose[1] and part.Color == pose[2] and part.Transparency == pose[3])
		end
		check("the lit scene stays up without rebuilding", client.model("TombCamp") == model and #said == 1
			and light ~= nil and light.Enabled and light.Brightness == Kit.Light.Brightness and light.Range == Kit.Light.Range)
		client.step(near + Vector3.new(Kit.Drop + 1, 0, 0), cleared, ready, 9)
		check("the scene drops when the holder leaves", client.model("TombCamp") == nil and model.Parent == nil)
		client.step(near, cleared, ready, 10)
		check("the scene rebuilds when the holder returns", client.model("TombCamp") ~= nil)
	end
	holderSession.Minibosses[flag] = nil
	client.step(near, flags(holderSession), ready, 11)
	check("removing the live flag removes TombCamp", client.model("TombCamp") == nil and #folder:GetChildren() == 0)
end
checkClient()

local function frame(x, y, z, yaw)
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
end

-- Bound the full rotated part, including sections displaced by pitch or roll.
local function bounds(base, row)
	local turn = row.Turn or { 0, 0, 0 }
	local cf = base * CFrame.new(table.unpack(row.At)) * CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
	local hx, hy, hz = row.Size[1] / 2, row.Size[2] / 2, row.Size[3] / 2
	local center = cf.Position
	local right, up, back = cf.RightVector, cf.UpVector, -cf.LookVector
	local dx = math.abs(right.X) * hx + math.abs(up.X) * hy + math.abs(back.X) * hz
	local dy = math.abs(right.Y) * hx + math.abs(up.Y) * hy + math.abs(back.Y) * hz
	local dz = math.abs(right.Z) * hx + math.abs(up.Z) * hy + math.abs(back.Z) * hz
	return { X = center.X, Z = center.Z, DX = dx, DZ = dz, Bottom = center.Y - dy }
end

local function gap(box, x, z)
	return math.sqrt(math.max(math.abs(box.X - x) - box.DX, 0) ^ 2 + math.max(math.abs(box.Z - z) - box.DZ, 0) ^ 2)
end

if scene then
	check("the scene uses the captain's existing reward flag and region", scene.Flag == World.Mobs[flag].Reward.Flag
		and scene.Flag == Camp.Flag and scene.Guard == captain.Id and scene.Region == captain.Region and scene.Region == "AridBasin")
	check("the scene honors the captain's full held ground", scene.Fight == fight)
	local pad
	for _, candidate in Overworld.terrainData().Pads do
		if candidate.Id == "CanyonTomb" then pad = candidate end
	end
	check("the forecourt pad is in the terrain data", pad ~= nil)
	local campFrame = frame(Camp.Frame.X, Camp.Frame.Y + Camp.FloorLift, Camp.Frame.Z, Camp.Frame.Yaw)
	local campProps = {}
	for _, row in Camp.Props do
		table.insert(campProps, { Row = row, Box = bounds(campFrame, row) })
	end
	local tombPieces = {}
	for _, piece in Dressing.Defs.AridBasin.Hero() do
		if string.sub(piece.Id, 1, #"CanyonTomb") == "CanyonTomb" then
			local size = Dressing.Pieces[piece.Piece].Size
			local inverse = frame(piece.X, 0, piece.Z, piece.Yaw):Inverse()
			table.insert(tombPieces, { Id = piece.Id, Inverse = inverse, HalfX = size[1] * piece.Scale / 2, HalfZ = size[3] * piece.Scale / 2 })
		end
	end
	check("the Tomb facade, steps and two cliffs are checked", #tombPieces == 4)
	local named = {}
	for _, group in scene.Groups do
		local x, z, yaw = Kit.groupAt(scene, group)
		local groupFrame = frame(x, group.Floor, z, yaw)
		local lowest = math.huge
		check(group.Name .. " is on the written AridBasin floor", Overworld.regionAt(x, group.Floor, z) == scene.Region
			and math.abs(group.Floor - Overworld.heightAt(x, z) - Kit.FloorLift) <= 0.05)
		for _, row in group.Rows do
			local box = bounds(groupFrame, row)
			lowest = math.min(lowest, box.Bottom)
			check(row.Name .. " has a unique name", not named[row.Name])
			named[row.Name] = true
			check(row.Name .. " clears the fight by at least 2 studs", gap(box, captain.Placement.X, captain.Placement.Z) >= fight + 2)
			check(row.Name .. " clears the forecourt", gap(box, pad.X, pad.Z) > pad.R)
			for _, piece in tombPieces do
				local localBox = bounds(piece.Inverse * groupFrame, row)
				check(row.Name .. " clears " .. piece.Id, math.abs(localBox.X) > localBox.DX + piece.HalfX
					or math.abs(localBox.Z) > localBox.DZ + piece.HalfZ)
			end
			for _, home in Camp.Homes do
				local hx, hz = Camp.toWorld(table.unpack(home.At))
				check(row.Name .. " clears " .. home.Spawn, gap(box, hx, hz) > home.Radius + 2)
			end
			for _, prop in campProps do
				local p = prop.Box
				check(row.Name .. " clears camp prop " .. prop.Row.Name, gap(box, p.X, p.Z) > math.sqrt(p.DX ^ 2 + p.DZ ^ 2))
				if prop.Row.Name == Camp.LedgerPart or prop.Row.Name == Camp.BowlPart then
					local reach = if prop.Row.Name == Camp.LedgerPart then Camp.ReadDistance + 2 else Camp.BowlDistance
					check(row.Name .. " clears prompt reach at " .. prop.Row.Name, gap(box, p.X, p.Z) > reach)
				end
			end
			local floorGap, road = 0, 0
			for i = -2, 2 do
				for j = -2, 2 do
					local h, roadWeight = Overworld.sampleAt(box.X + i * box.DX / 2, box.Z + j * box.DZ / 2)
					floorGap = math.max(floorGap, math.abs(h + Kit.FloorLift - group.Floor))
					road = math.max(road, roadWeight)
				end
			end
			check(row.Name .. " has ground within 1.5 studs across its footprint", floorGap <= 1.5, floorGap)
			check(row.Name .. " is off the road", road < 0.01, road)
		end
		-- Never floats (the lowest part is at or below the written floor) and never buried deeper than the sink plus a hair.
		check(group.Name .. " has a grounded base", lowest - group.Floor <= 1e-6 and lowest - group.Floor >= -(Kit.Sink + 0.25),
			lowest - group.Floor)
		local groundSpread = 0
		for i = -3, 3 do
			for j = -3, 3 do
				local h = Overworld.sampleAt(x + i * 0.5, z + j * 0.5)
				groundSpread = math.max(groundSpread, math.abs(h + Kit.FloorLift - group.Floor))
			end
		end
		check(group.Name .. " stands on ground level to within the sink", groundSpread <= Kit.Sink, groundSpread)
		if group.Name == "Gravedigger" then
			local byName = {}
			for _, row in group.Rows do byName[row.Name] = row end
			for _, side in { "L", "R" } do
				for _, part in { "Knee", "Shin", "Boot", "Thigh" } do
					local row = byName["Digger" .. part .. side]
					check(row.Name .. " rests on the ground (bottom at the sink depth, not above or below)",
						math.abs(bounds(CFrame.new(), row).Bottom + Kit.Sink) <= 0.03, bounds(CFrame.new(), row).Bottom)
				end
			end
			-- Joint chain: every limb is turned about X only, its two ends sit on its joints, and the next limb starts there.
			local function end2(row, sign)
				local turn = row.Turn or { 0, 0, 0 }
				local cf = CFrame.new(table.unpack(row.At)) * CFrame.Angles(math.rad(turn[1]), 0, 0)
				return (cf * CFrame.new(0, sign * row.Size[2] / 2, 0)).Position
			end
			local function near(a, b, tol, name)
				check(name, (a - b).Magnitude <= tol, (a - b).Magnitude)
			end
			for _, side in { "L", "R" } do
				local sx = if side == "L" then -1 else 1
				local thigh, knee, shin = byName["DiggerThigh" .. side], byName["DiggerKnee" .. side], byName["DiggerShin" .. side]
				local boot, sleeve, fore, hand = byName["DiggerBoot" .. side], byName["DiggerSleeve" .. side],
					byName["DiggerForearm" .. side], byName["DiggerHand" .. side]
				local kneeAt = Vector3.new(table.unpack(knee.At))
				near(end2(thigh, 1), Vector3.new(sx * 0.38, 0.45, 0.3), 0.06, "thigh " .. side .. " starts at the hip")
				near(end2(thigh, -1), kneeAt, 0.06, "thigh " .. side .. " ends on the knee")
				near(Vector3.new(shin.At[1], shin.At[2], shin.At[3] - shin.Size[3] / 2), kneeAt, 0.06, "shin " .. side .. " starts on the knee")
				check("shin " .. side .. " lies along the ground with no turn", shin.Turn == nil)
				near(Vector3.new(boot.At[1], shin.At[2], boot.At[3] - boot.Size[3] / 2),
					Vector3.new(shin.At[1], shin.At[2], shin.At[3] + shin.Size[3] / 2), 0.06, "boot " .. side .. " starts at the ankle")
				near(end2(sleeve, -1), end2(fore, 1), 0.06, "forearm " .. side .. " starts at the elbow")
				near(end2(fore, -1), end2(hand, 1), 0.06, "hand " .. side .. " starts at the wrist")
				near(end2(sleeve, 1), Vector3.new(sx * 0.72, 2, 0.05), 0.06, "sleeve " .. side .. " starts at the shoulder")
				for _, limb in { thigh, shin, sleeve, fore, hand, boot, knee } do
					local turn = limb.Turn or { 0, 0, 0 }
					check(limb.Name .. " turns about X only", turn[2] == 0 and turn[3] == 0)
				end
			end
			for _, part in { "Thigh", "Knee", "Shin", "Boot", "Sleeve", "Forearm", "Hand" } do
				local l, r = byName["Digger" .. part .. "L"], byName["Digger" .. part .. "R"]
				check(part .. " left and right are the same size and angle (nothing stretched)",
					l.Size[1] == r.Size[1] and l.Size[2] == r.Size[2] and l.Size[3] == r.Size[3]
					and (l.Turn or { 0 })[1] == (r.Turn or { 0 })[1] and l.At[1] == -r.At[1] and l.At[2] == r.At[2] and l.At[3] == r.At[3])
			end
		end
	end
	check("the censer, kneeling gravedigger, folded cloth and leaning spade are present", named.CenserStone and named.CenserEmber
		and named.DiggerKneeL and named.DiggerKneeR and named.FoldedCloth and named.SpadePost and named.SpadeBlade)
end

print(string.format("cleared ground tomb: %d passed, %d failed", passed, failed))
if failed > 0 then process.exit(1) end
