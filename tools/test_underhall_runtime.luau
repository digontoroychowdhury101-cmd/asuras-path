--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local layout = require("../src/shared/UnderhallLayout")
local overworld = require("../src/shared/Overworld")
local Vector3, CFrame, Enum, Instance = roblox.Vector3, roblox.CFrame, roblox.Enum, roblox.Instance

local passed, failed = 0, 0
local function check(label, ok)
	if ok then passed += 1 else failed += 1; print("FAIL " .. label) end
end

local shellPath = "outputs/boss-integration-2026-12-03/titan-underhall/shell_layout.json"
local feetPath = "work/titan_underhall_upload/foot_offsets.json"
local function sameNumbers(a, b)
	if #a ~= #b then return false end
	for i, value in a do
		if value ~= b[i] then return false end
	end
	return true
end

local function matchesSource()
	if fs.isFile(shellPath) and fs.isFile(feetPath) then
		local serde = require("@lune/serde")
		local source = serde.decode("json", fs.readFile(shellPath)).instances
		local feet = serde.decode("json", fs.readFile(feetPath))
		if #source ~= #layout.Rows then return false end
		for i, row in layout.Rows do
			local expected = source[i]
			if row.Piece ~= expected.variant or not sameNumbers(row.Frame, expected.roblox.cframe)
				or not sameNumbers(row.Foot, feet[expected.variant]) then return false end
		end
		return true
	end
	-- lune_compat snapshots source and tools only. This fingerprint pins the ordered JSON rows and measured feet.
	local fingerprint = 0
	local function readBytes(bytes)
		for i = 1, #bytes do
			fingerprint = (31 * fingerprint + string.byte(bytes, i)) % 2^32
		end
	end
	local number = buffer.create(8)
	for _, row in layout.Rows do
		if #row.Frame ~= 12 or #row.Foot ~= 3 then return false end
		readBytes(row.Piece .. "\0")
		for _, values in { row.Frame, row.Foot } do
			for _, value in values do
				buffer.writef64(number, 0, if value == 0 then 0 else value)
				readBytes(buffer.tostring(number))
			end
		end
	end
	return #layout.Rows == 76 and fingerprint == 4160782525
end
check("every variant, CFrame component and foot offset matches the authored rows", matchesSource())

local hall, rock, shaft = layout.Hall, layout.Rock, layout.Shaft
local function inside(x, z, halfX, halfZ)
	return math.abs(x) + halfX <= rock.Size[1] / 2 and math.abs(z) + halfZ <= rock.Size[3] / 2
end
check("hall carve fits inside the site footprint", inside(hall.Center[1], hall.Center[3], hall.Size[1] / 2, hall.Size[3] / 2))
check("shaft fits inside the site footprint", inside(layout.Oculus[1], layout.Oculus[3], shaft.Radius, shaft.Radius))
local surface = overworld.heightAt(layout.Origin[1] + layout.Oculus[1], layout.Origin[3] + layout.Oculus[3]) + 2
check("shaft overlaps the hall and reaches the surveyed surface near Y 243",
	math.abs(surface - 243) < 4 and layout.Origin[2] + shaft.CenterY + shaft.Height / 2 >= surface
	and shaft.CenterY - shaft.Height / 2 < hall.Center[2] + hall.Size[2] / 2)
check("floor surface aligns with the hall origin", layout.Floor.Center[2] + layout.Floor.Size[2] / 2 == 0)
local drawnFloor = layout.Origin[2] + layout.FloorTop
check("the walkable floor is the slate as drawn, Y 154 (terrain-only rays in Play, 5 Dec)", layout.FloorTop == 2 and drawnFloor == 154)
local rockBottom = rock.Center[2] - rock.Size[2] / 2
check("rock packs at least 18 studs under the slate, so the floor is not one slab over the crust's void",
	rockBottom <= layout.Floor.Center[2] - layout.Floor.Size[2] / 2 - 14 and rockBottom == -18)
check("the rock pack's top stays under the ground across its footprint", (function()
	local top = layout.Origin[2] + rock.Center[2] + rock.Size[2] / 2
	for x = -rock.Size[1] / 2, rock.Size[1] / 2, 4 do
		for z = -rock.Size[3] / 2, rock.Size[3] / 2, 4 do
			if top > overworld.heightAt(layout.Origin[1] + x, layout.Origin[3] + z) then return false end
		end
	end
	return true
end)())

local off = overworld.getSlumberingTitanCenter(false)
check("with the flag off the Titan's centre stays on the shelf", off.X == -3950 and off.Y == 246 and off.Z == -3500)
local on = overworld.getSlumberingTitanCenter(true)
check("enabled centre stands on the drawn hall floor (floor + 4.5, rounded up)",
	on.X == layout.Origin[1] and on.Y == math.ceil(drawnFloor + 4.5) and on.Y == 159 and on.Z == layout.Origin[3])
local reserved = overworld.ReservedArenas.SlumberingTitan.Arena.Center
check("the Underhall is on and the Titan's reserved centre is the hall's",
	overworld.UnderhallEnabled == true and reserved.X == on.X and reserved.Y == on.Y and reserved.Z == on.Z)

local parent = Instance.new("Folder")
parent.Parent = Instance.new("Folder")
local fills, placed, warnings = {}, {}, {}
local terrain = {
	FillBlock = function(_, cf, size, material) table.insert(fills, { cf, size, material }) end,
	FillCylinder = function(_, cf, height, radius, material) table.insert(fills, { cf, height, radius, material }) end,
}
local services = {
	Workspace = parent.Parent,
	ReplicatedStorage = { WaitForChild = function()
		return { Shared = { Overworld = overworld, WorldDefinitions = {}, InputMap = {}, BiomeDressing = {} } }
	end },
}
local elapsed = 0
local env = {
	game = { GetService = function(_, name) return services[name] end },
	script = { Parent = { WaitForChild = function() return {} end } },
	require = function(module) return module end,
	Enum = Enum, Instance = Instance, Vector3 = Vector3, CFrame = CFrame,
	Color3 = roblox.Color3, RaycastParams = roblox.RaycastParams,
	os = { clock = function() return elapsed end },
	task = { wait = function(seconds) elapsed += seconds; task.wait(seconds) end },
	warn = function(message) table.insert(warnings, message) end,
}
local service = luau.load(fs.readFile("src/server/Services/OverworldService.luau"), { environment = env })()
local build = service.Build.Underhall
local probes, readyChecks = 0, 0
local function ready()
	readyChecks += 1
	return readyChecks > 1
end
local function raycast(at, direction, params)
	probes += 1
	assert(at.X == -3958 and at.Z == -3428 and direction.Y < 0)
	assert(params.FilterType == Enum.RaycastFilterType.Include and params.FilterDescendantsInstances[1] == terrain)
	if probes > 1 then return { Instance = terrain, Position = Vector3.new(at.X, surface, at.Z) } end
	return nil
end
local function place(piece, frame, _, options)
	assert(#fills == 0, "terrain changed before art was staged")
	table.insert(placed, { piece, frame, options.Fidelity })
	local model = Instance.new("Model")
	model.Name = piece
	return model
end
check("build succeeds after terrain becomes ready", build(layout, terrain, parent, raycast, place, ready))
check("builder waits for tile readiness and retries the terrain-only raycast", probes == 2 and readyChecks == 3 and elapsed == 0.5)
local container = parent:FindFirstChild("TitanUnderhall")
check("build publishes one completed container", #parent:GetChildren() == 1 and container and container:GetAttribute("UnderhallBuilt") == true)

local expectedOrigin = CFrame.new(table.unpack(layout.Origin)) * CFrame.new(0, layout.FloorTop, 0)
local transformsMatch = #placed == #layout.Rows + 13
for i, row in layout.Rows do
	local expected = expectedOrigin * CFrame.new(table.unpack(row.Frame)) * CFrame.new(table.unpack(row.Foot))
	local actual = placed[i]
	if not actual or actual[1] ~= row.Piece or not sameNumbers({ actual[2]:GetComponents() }, { expected:GetComponents() })
		or next(actual[3]) ~= nil then transformsMatch = false end
end
check("shell uses origin raised to the drawn floor × frame × foot, with decorative mesh collision disabled", transformsMatch)
local kitOnFloor = true
for i = #layout.Rows + 1, #placed do
	if math.abs(placed[i][2].Position.Y - drawnFloor) > 1e-6 then kitOnFloor = false end
end
check("every kit piece (pillars, dais, sealing pillar) stands on the drawn floor", kitOnFloor and #placed == #layout.Rows + 13)
check("terrain packs rock, cuts both air volumes and installs slate",
	#fills == 4 and fills[1][3] == Enum.Material.Rock and fills[2][3] == Enum.Material.Air
	and fills[3][4] == Enum.Material.Air and fills[3][2] == shaft.Height and fills[3][3] == shaft.Radius
	and fills[4][3] == Enum.Material.Slate and fills[4][1].Position.Y + fills[4][2].Y / 2 == layout.Origin[2])
check("the rock fill runs from 18 under the slate to the pack top",
	math.abs(fills[1][1].Position.Y - fills[1][2].Y / 2 - (layout.Origin[2] - 18)) < 1e-6)
local collider = container and container:FindFirstChild("OculusBarrier")
check("oculus keeps a collidable, queryable barrier at the terrain surface", collider and collider.CanCollide
	and collider.CanQuery and not collider.CanTouch and collider.Position.Y + collider.Size.X / 2 == surface)

local function unexpected() error("second build attempted more work") end
check("second build leaves all pieces and terrain writes alone",
	build(layout, terrain, parent, unexpected, unexpected, unexpected) and #parent:GetChildren() == 1
	and #placed == #layout.Rows + 13 and #fills == 4 and #warnings == 0)

local otherParent = Instance.new("Folder")
otherParent.Parent = parent.Parent
check("unwritten terrain times out without touching the site",
	not build(layout, terrain, otherParent, unexpected, unexpected, function() return false end)
	and #otherParent:GetChildren() == 0 and #fills == 4 and #warnings == 1 and elapsed == 120.5)
check("failed kit placement leaves the terrain and container untouched",
	not build(layout, terrain, otherParent, raycast, function() return nil end, ready)
	and #otherParent:GetChildren() == 0 and #fills == 4 and #warnings == 2)

-- Fall guard (placement audit B2): a player standing in the built hall is 85 studs under the shelf's written crust, which
-- Verdict alone calls a fall. The hall's floor (Build.UnderhallFloorAt) clears it; a body that drops past it is still caught.
local floorAt = service.Build.UnderhallFloorAt
local spot = Vector3.new(layout.Origin[1] + 30, on.Y, layout.Origin[3] - 40)
check("the built hall reports its drawn floor under a player", floorAt(layout, container, spot) == drawnFloor)
check("outside the hall's footprint there is no hall floor",
	floorAt(layout, container, Vector3.new(layout.Origin[1] + layout.Hall.Size[1], on.Y, layout.Origin[3])) == nil)
local unbuilt = Instance.new("Folder")
check("an unbuilt hall gives no floor, so nothing is excused before the carve", floorAt(layout, unbuilt, spot) == nil and floorAt(layout, nil, spot) == nil)
local terrainEnv = {
	game = { GetService = function(_, name)
		if name == "ReplicatedStorage" then return { AsurasPath = { Shared = { Overworld = overworld } } } end
		return {}
	end },
	script = { Parent = { WaitForChild = function() return {} end } },
	require = function(module) return module end,
	Vector3 = Vector3, CFrame = CFrame, Enum = Enum, Instance = Instance, Region3 = roblox.Region3,
	os = os, task = task, warn = function() end,
}
local okTerrain, Terrain = pcall(function()
	return luau.load(fs.readFile("src/server/Services/OverworldTerrain.luau"), { environment = terrainEnv })()
end)
check("OverworldTerrain loads offline for the fall verdict", okTerrain and type(Terrain) == "table" and Terrain.Verdict ~= nil)
if okTerrain then
	local F = overworld.Frame
	local key = math.floor((spot.X - F.MinX) / 128) .. "," .. math.floor((spot.Z - F.MinZ) / 128)
	Terrain.Manifest[key] = { Floor = math.floor(overworld.heightAt(spot.X, spot.Z)) - 8 }
	check("on the hall floor, the shelf's crust alone would call it a fall", Terrain.Verdict(spot.X, spot.Y, spot.Z) == "Fell")
	check("with the hall's floor the player stands", Terrain.Verdict(spot.X, spot.Y, spot.Z, drawnFloor) == nil)
	check("a body more than 24 studs under the hall floor is still rescued", Terrain.Verdict(spot.X, drawnFloor - 25, spot.Z, drawnFloor) == "Fell")
end
-- Placement audit B4: a landmark with no Tunnel (a hall) never reaches route(), so lowerFloorAt cannot error on it.
local landmarkSource = fs.readFile("src/server/Services/LandmarkWorld.luau"):gsub("\r\n", "\n")
check("boreFloorAt returns nil for a landmark without a Tunnel before reading its path",
	string.find(landmarkSource, "local function boreFloorAt(lm: any, position: Vector3): number?\n\tif not (lm.Tunnel and lm.Tunnel.Path) then return nil end", 1, true) ~= nil)

print(string.format("%d passed, %d failed", passed, failed))
assert(failed == 0)
