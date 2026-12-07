--!nonstrict
-- Expansion card M5-01, "Cleared ground at the Warden's graves" (DESIGN.md section 10, template T5). The offline half of
-- its acceptance:
--   1. the scene shows only for a player whose session holds the Warden's defeat flag ("HollowBellWarden"): the real
--      WorldService publishes the session's cleared flags as a read-only player attribute (no save change, schema 4),
--      and the real ClearedGround LocalScript code builds the scene only when that attribute names the flag;
--   2. it is built on the client near the player only (raised and dropped by distance, waiting for the Forest's ground),
--      within 60 parts and one steady light, and nothing in it flashes, blinks or moves;
--   3. it never blocks the fight: every part is non-solid, unhit by rays and touches, and stands outside the Warden's
--      held fighting ground (Overworld's hold(...HollowBellWarden.Placement, 25, 70)), on the written ground, clear of
--      the grave field's set dressing and of every scatter piece;
--   4. the Play probe is tools/probes/m5_01_cleared.luau.
-- Run from the project root: python3 tools/lune_compat.py tools/test_cleared_ground.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Overworld = require("../src/shared/Overworld")
local World = require("../src/shared/WorldDefinitions")
local Kit = require("../src/shared/ClearedGround")
local Crows = require("../src/shared/WitnessBirds")
local Eggs = require("../src/shared/EasterEggs")
local Walls = require("../src/shared/HiddenWalls")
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

-------------------------------------------------------------------------------------------------
-- 1. The data: one scene, tied to the Warden's existing reward flag
-------------------------------------------------------------------------------------------------
local warden = World.Mobs.HollowBellWarden
local guard = Overworld.Minibosses.HollowBellWarden
check("three scenes so far", #Kit.Scenes == 3, #Kit.Scenes)
check("the kit is frozen", table.isfrozen(Kit) and table.isfrozen(Kit.Scenes) and table.isfrozen(Kit.Colors))
local scene = Kit.byId("WardenGraves")
check("the Warden's graves scene is found by id", scene ~= nil and scene == Kit.Scenes[1] and Kit.byId("NoSuchScene") == nil)
check("its flag is the Warden's existing reward flag", scene.Flag == warden.Reward.Flag and scene.Flag == "HollowBellWarden")
check("it stands at the Warden's own miniboss spot, in his region", scene.Guard == "HollowBellWarden" and Overworld.Minibosses[scene.Guard] == guard
	and scene.Region == guard.Region and scene.Region == "Forest")
check("the attribute is a new, read-only name", Kit.Attribute == "AsuraGuardsCleared")
check("the map root is Overworld's", Kit.MapRoot == Overworld.Root)
check("a spot note", type(scene.Site.Why) == "string" and #scene.Site.Why > 30)

-- The flag gate (the client's half).
check("parseCleared: nil and empty name nothing", next(Kit.parseCleared(nil)) == nil and next(Kit.parseCleared("")) == nil
	and next(Kit.parseCleared(42)) == nil)
check("parseCleared reads a comma list", (function()
	local set = Kit.parseCleared("GraveRobberCaptain,HollowBellWarden")
	return set.HollowBellWarden == true and set.GraveRobberCaptain == true
end)())
check("shown: only with the Warden's flag", Kit.shown(scene, Kit.parseCleared("HollowBellWarden")) == true
	and Kit.shown(scene, Kit.parseCleared("A,HollowBellWarden,B")) == true
	and Kit.shown(scene, Kit.parseCleared("GraveRobberCaptain")) == false
	and Kit.shown(scene, Kit.parseCleared("HollowBellWardenX")) == false
	and Kit.shown(scene, Kit.parseCleared("XHollowBellWarden")) == false
	and Kit.shown(scene, Kit.parseCleared(nil)) == false)

-------------------------------------------------------------------------------------------------
-- 2. The part cap, the one steady light, the looks
-------------------------------------------------------------------------------------------------
local count, lights, smokes = 0, 0, 0
local names: { [string]: boolean } = {}
local function rowsOk(owner: string, row: any)
	local id = owner .. "/" .. tostring(row.Name)
	check(id .. ": a unique name", type(row.Name) == "string" and not names[row.Name])
	names[row.Name] = true
	check(id .. ": a size", #row.Size == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
	check(id .. ": a placement", #row.At == 3 and (row.Turn == nil or #row.Turn == 3))
	check(id .. ": a known colour", Kit.Colors[row.Color] ~= nil, row.Color)
	check(id .. ": a real material, never Neon", pcall(function() return (roblox.Enum.Material :: any)[row.Material] end)
		and row.Material ~= "Neon" and row.Material ~= "ForceField" and row.Material ~= "Glass", row.Material)
	check(id .. ": a block, ball or cylinder", row.Shape == nil or row.Shape == "Ball" or row.Shape == "Cylinder")
	if row.Light then lights += 1 end
	if row.Smoke then smokes += 1 end
end
for _, group in scene.Groups do
	check(group.Name .. ": rows", #group.Rows > 0)
	for _, row in group.Rows do
		count += 1
		rowsOk(group.Name, row)
	end
end
check("the scene is within the 60-part cap", count <= Kit.MaxParts and Kit.MaxParts <= 60 and Kit.partCount(scene) == count, count)
check("at most one steady light", lights == 1 and Kit.MaxLights == 1, lights)
check("at most one thin smoke, on the same ember as the light", smokes <= 1 and (function()
	for _, group in scene.Groups do
		for _, row in group.Rows do
			if row.Smoke and not row.Light then return false end
		end
	end
	return true
end)())
check("the light is low and warm", Kit.Light.Range <= 12 and Kit.Light.Brightness <= 1.5 and Kit.Light.Shadows == false)
check("the smoke is the altar censer's kind, thinner", Kit.Smoke.Opacity <= 0.08 and Kit.Smoke.Size <= 0.4 and Kit.Smoke.RiseVelocity <= 2)
check("three things: the censer on its stone, the kneeling monk, the resting porter", (function()
	local seen = {}
	for _, group in scene.Groups do seen[group.Name] = true end
	return seen.Censer and seen.Monk and seen.Porter and #scene.Groups == 3
end)())

-------------------------------------------------------------------------------------------------
-- 3. Placement: the arena's edge, on the ground, clear of the fight and of the dressing
-------------------------------------------------------------------------------------------------
local P = guard.Placement
do -- the held fighting ground, read from Overworld (hold(Overworld.Minibosses.HollowBellWarden.Placement, inner, fade))
	local inner = string.match(read("src/shared/Overworld.luau"), "hold%(Overworld%.Minibosses%.HollowBellWarden%.Placement, (%d+), %d+%)")
	check("the Warden's held ground is read", inner ~= nil)
	check("the scene's fight radius covers the held fighting ground", scene.Fight >= tonumber(inner) :: number, inner)
	check("and the Hollow Toll with room to spare", scene.Fight >= warden.Signature.Shockwave.Radius + guard.Radius + 6)
end
local reachCount = 0
-- World corners (x, z) of every row's box, and the lowest point of every row.
local function groupFrame(group: any): any
	local x, z, yaw = Kit.groupAt(scene, group)
	return CFrame.new(x, group.Floor, z) * CFrame.Angles(0, math.rad(yaw), 0)
end
local function rowFrame(row: any): any
	local cf = CFrame.new(row.At[1], row.At[2], row.At[3])
	if row.Turn then
		cf *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
	end
	return cf
end
local function corners(frame: any, size: { number }): { any }
	local list = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(list, (frame * CFrame.new(sx * size[1] / 2, sy * size[2] / 2, sz * size[3] / 2)).Position)
			end
		end
	end
	return list
end
local footprints: { any } = {}
local nearest = math.huge
for _, group in scene.Groups do
	local frame = groupFrame(group)
	local lo, minX, maxX, minZ, maxZ = math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, row in group.Rows do
		for _, c in corners(frame * rowFrame(row), row.Size) do
			reachCount += 1
			nearest = math.min(nearest, dist(c.X, c.Z, P.X, P.Z))
			lo = math.min(lo, c.Y - group.Floor)
			minX, maxX, minZ, maxZ = math.min(minX, c.X), math.max(maxX, c.X), math.min(minZ, c.Z), math.max(maxZ, c.Z)
		end
	end
	local cx, cz = Kit.groupAt(scene, group)
	local d = dist(cx, cz, P.X, P.Z)
	check(group.Name .. ": at the arena's edge (outside the fight, within 14 studs of it)", d >= scene.Fight + 2 and d <= scene.Fight + 14, d)
	check(group.Name .. ": its lowest part sinks a little into the ground (never floats)", lo <= -Kit.Sink + 1e-6 and lo >= -Kit.Sink - 0.25, lo)
	-- The ground under the whole footprint: within Kit.Sink of the floor, so every base touches and nothing is buried.
	local h0 = Overworld.heightAt(cx, cz)
	check(group.Name .. ": the floor is the written ground at its centre", math.abs(group.Floor - (h0 + Kit.FloorLift)) < 0.05,
		string.format("floor %.3f, want %.3f", group.Floor, h0 + Kit.FloorLift))
	local worst, wet, road = 0, false, 0
	for i = 0, 6 do
		for j = 0, 6 do
			local x, z = minX + (maxX - minX) * i / 6, minZ + (maxZ - minZ) * j / 6
			local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
			worst = math.max(worst, math.abs(h + Kit.FloorLift - group.Floor))
			wet = wet or channelW > 0 or chasmW > 0
			road = math.max(road, roadW)
		end
	end
	check(group.Name .. ": level ground under it (within the sink)", worst <= Kit.Sink, worst)
	check(group.Name .. ": no water, channel or chasm under it", not wet)
	check(group.Name .. ": off the road", road < 0.01, road)
	check(group.Name .. ": its region owns the spot", Overworld.regionAt(cx, group.Floor + 2, cz) == scene.Region)
	table.insert(footprints, { Name = group.Name, X = (minX + maxX) / 2, Z = (minZ + maxZ) / 2, R = 0.5 * dist(minX, minZ, maxX, maxZ) })
end
check("every part's every corner stands outside the fight radius (2 studs spare)", nearest >= scene.Fight + 2, nearest)
check("the corners were all measured", reachCount == count * 8)

-- The set dressing (the grave field's graves, posts, lanterns, shrine and flags) and every scatter piece in the slice.
local Slice = require("../src/shared/SliceDressing")
local plan = Slice.build()
local near = 0
for _, q in plan.Placements do
	local spec = Slice.Pieces[q.Piece]
	local tall = string.sub(tostring(q.Id), 1, 5) == "Tree_" or string.sub(tostring(q.Id), 1, 8) == "Sapling_"
	local r = if tall then 3 * (q.Scale or 1) -- a tree's trunk; its crown stands overhead
		elseif spec and spec.Size then 0.5 * math.sqrt(spec.Size[1] ^ 2 + spec.Size[3] ^ 2) * (q.Scale or 1) else 6
	for _, f in footprints do
		local d = dist(f.X, f.Z, q.X, q.Z)
		if d < 80 then near += 1 end
		check(f.Name .. ": clear of " .. tostring(q.Id) .. " (" .. tostring(q.Piece) .. ")", d >= f.R + r + 1, string.format("%.1f < %.1f", d, f.R + r + 1))
	end
end
check("the dressing round the graves was read", near > 30, near)
-- The other expansion sites stay well away (none is near the grave field).
for _, crow in Crows.Crows do
	check("far from the crow " .. crow.Id, dist(crow.Site.X, crow.Site.Z, scene.Site.X, scene.Site.Z) >= 100)
end
for _, site in Eggs.sites() do
	check("far from " .. site.Id, dist(site.Site.X, site.Site.Z, scene.Site.X, scene.Site.Z) >= 100)
end
for _, wall in Walls.Walls do
	check("far from the wall " .. wall.Id, dist(wall.X, wall.Z, scene.Site.X, scene.Site.Z) >= 100)
end

-------------------------------------------------------------------------------------------------
-- 4. The server: the real WorldService publishes the session's cleared flags, and saves nothing new
-------------------------------------------------------------------------------------------------
local world = read("src/server/Services/WorldService.luau")
local function body(source: string, head: string): string
	local first = assert(string.find(source, head, 1, true), head)
	local after = assert(string.find(source, "\nend\n", first, true))
	return string.sub(source, first, after + 4)
end
local publishCleared
do
	local text = body(world, "local function publishCleared(")
	publishCleared = luau.load(text .. "\nreturn publishCleared", { environment = setmetatable({}, { __index = _G }) })()
	check("publishCleared saves nothing and opens no store", not has(text, "enqueue") and not has(text, "Record") and not has(text, "DataStore"))
end
local function fakePlayer()
	local attributes = {}
	return { Attributes = attributes, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end }
end
do
	local p = fakePlayer()
	publishCleared({ Player = p, Minibosses = {} })
	check("a session with no flag publishes an empty list", p.Attributes[Kit.Attribute] == "")
	check("so the scene is not shown", not Kit.shown(scene, Kit.parseCleared(p.Attributes[Kit.Attribute])))
	publishCleared({ Player = p, Minibosses = { HollowBellWarden = true } })
	check("a session holding the Warden's flag publishes it", p.Attributes[Kit.Attribute] == "HollowBellWarden")
	check("so the scene is shown", Kit.shown(scene, Kit.parseCleared(p.Attributes[Kit.Attribute])))
	publishCleared({ Player = p, Minibosses = { HollowBellWarden = true, GraveRobberCaptain = true } })
	check("several flags: sorted and comma-joined", p.Attributes[Kit.Attribute] == "GraveRobberCaptain,HollowBellWarden")
	publishCleared({ Player = p, Minibosses = { HollowBellWarden = false } })
	check("a false flag is left out", p.Attributes[Kit.Attribute] == "")
end
check("publish() mirrors the cleared flags beside the discoveries", has(body(world, "local function publish(s: Session)"), "publishCleared(s)"))
do
	local grant = body(world, "local function grantMinibossReward(")
	-- Each outcome of the reward's write (claimed, already claimed, failed and put back) publishes after the flag settles.
	local claimed = string.find(grant, "if ok and claimed then", 1, true)
	local already = string.find(grant, "s.Minibosses[reward.Flag] = true -- already claimed", 1, true)
	local reset = string.find(grant, "s.Minibosses[reward.Flag] = nil", 1, true)
	local function publishAfter(from: number?): boolean
		local at = if from then string.find(grant, "publish(s)", from, true) else nil
		return at ~= nil
	end
	check("a claimed reward publishes", claimed ~= nil and publishAfter(claimed) and (string.find(grant, "publish(s)", claimed, true) :: number) < (already :: number))
	check("an already-claimed flag publishes", already ~= nil and publishAfter(already) and (string.find(grant, "publish(s)", already, true) :: number) < (reset :: number))
	check("a failed write puts the flag back and publishes, so the scene goes", reset ~= nil and publishAfter(reset))
end
check("WorldService writes the attribute by the kit's name", has(world, "\"" .. Kit.Attribute .. "\""))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

-------------------------------------------------------------------------------------------------
-- 5. The client: the real ClearedGround LocalScript code builds the scene near the player, only with the flag
-------------------------------------------------------------------------------------------------
local I = roblox.Instance
local clientSource = read("src/client/Controllers/ClearedGround.client.luau")
local said: { string } = {}
local newClient
do
	local text = body(clientSource, "local function newClient(")
	local cenv = setmetatable({ Kit = Kit, Instance = I, Vector3 = Vector3, CFrame = CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
		NumberSequence = roblox.NumberSequence, ColorSequence = roblox.ColorSequence }, { __index = _G })
	newClient = luau.load(text .. "\nreturn newClient", { environment = cenv })()
end
do
	local folder = I.new("Folder")
	local client = newClient(folder, function(line) table.insert(said, line) end)
	local group = scene.Groups[1]
	local gx, gz = Kit.groupAt(scene, group)
	local function at(d: number): any -- a spot d studs from the scene, on the side away from the fight
		local ux, uz = scene.Site.X - P.X, scene.Site.Z - P.Z
		local l = math.sqrt(ux * ux + uz * uz)
		return Vector3.new(scene.Site.X + ux / l * d, group.Floor + 3, scene.Site.Z + uz / l * d)
	end
	local cleared = Kit.parseCleared("HollowBellWarden")
	local none = Kit.parseCleared("")
	local ready = function(region) return region == "Forest" end
	local notReady = function() return false end
	client.step(at(10), none, ready, 1)
	check("without the flag nothing is built, even beside it", client.model(scene.Id) == nil and #folder:GetChildren() == 0 and #said == 0)
	client.step(at(10), Kit.parseCleared("GraveRobberCaptain"), ready, 1.1)
	check("another guard's flag builds nothing here", client.model(scene.Id) == nil)
	client.step(at(10), cleared, notReady, 1.2)
	check("with the flag it waits for the Forest's ground", client.model(scene.Id) == nil)
	client.step(at(Kit.Raise + 30), cleared, ready, 1.3)
	check("with the flag, far off, nothing is built", client.model(scene.Id) == nil)
	client.step(at(Kit.Raise - 20), cleared, ready, 1.4)
	local m = client.model(scene.Id)
	check("with the flag, near, the scene is built on this client", m ~= nil and m.Parent == folder)
	check("it says one clear line when shown", #said == 1 and said[1] == Kit.LogTag .. " shown HollowBellWarden", said[1])
	local parts, lightList, smokeList, other = 0, {}, {}, 0
	for _, d in m:GetDescendants() do
		if d.ClassName == "Part" then
			parts += 1
			check("part " .. d.Name .. ": anchored, not solid, unhit by rays or touches", d.Anchored == true and d.CanCollide == false
				and d.CanQuery == false and d.CanTouch == false)
			check("part " .. d.Name .. ": never Neon", d.Material ~= roblox.Enum.Material.Neon)
		elseif d.ClassName == "PointLight" then table.insert(lightList, d)
		elseif d.ClassName == "Smoke" then table.insert(smokeList, d)
		else other += 1 end
	end
	check("the built scene is its rows (within 60)", parts == count and parts <= 60, parts)
	check("one light, at most one smoke, nothing else (no sound, script, emitter, prompt)", #lightList == 1 and #smokeList <= 1 and other == 0,
		string.format("%d %d %d", #lightList, #smokeList, other))
	local light = lightList[1]
	check("the light sits on the ember, steady and warm", light and light.Parent.Name == "Ember" and light.Range == Kit.Light.Range
		and light.Brightness == Kit.Light.Brightness and light.Shadows == false)
	-- The parts stand where the kit says.
	check("each part is placed by the kit", (function()
		for _, g in scene.Groups do
			local frame = groupFrame(g)
			for _, row in g.Rows do
				local part = m:FindFirstChild(row.Name, true)
				if not part or (part.Position - (frame * rowFrame(row)).Position).Magnitude > 1e-3 then return false end
			end
		end
		return true
	end)())
	-- Nothing changes while the player stays: no flicker, no motion, no rebuild.
	local looks = {}
	for _, d in m:GetDescendants() do
		if d.ClassName == "Part" then looks[d] = { d.CFrame, d.Color, d.Transparency, d.Material } end
	end
	local brightness, range = light.Brightness, light.Range
	for k = 1, 300 do
		client.step(at(Kit.Raise - 20 - k * 0.1), cleared, ready, 1.4 + k / 60)
	end
	check("the same scene stays up (no rebuild) and says nothing more", client.model(scene.Id) == m and #said == 1)
	check("nothing moves, changes colour or fades", (function()
		for part, look in looks do
			if part.CFrame ~= look[1] or part.Color ~= look[2] or part.Transparency ~= look[3] or part.Material ~= look[4] then return false end
		end
		return true
	end)())
	check("the light holds steady", light.Brightness == brightness and light.Range == range and light.Enabled == true)
	-- Taken down: past the drop ring, or the moment the flag leaves the attribute.
	client.step(at(Kit.Drop + 20), cleared, ready, 10)
	check("past the drop ring the scene is taken down", client.model(scene.Id) == nil and m.Parent == nil and #folder:GetChildren() == 0)
	client.step(at(Kit.Raise - 20), cleared, ready, 11)
	check("walking back builds it again", client.model(scene.Id) ~= nil and #said == 2)
	client.step(at(Kit.Raise - 20), none, ready, 12)
	check("if the flag leaves (a failed save put back), the scene goes", client.model(scene.Id) == nil and #folder:GetChildren() == 0)
	client.step(nil, cleared, ready, 13)
	check("with no character nothing is built", client.model(scene.Id) == nil)
	check("the raise and drop rings are wide and ordered", Kit.Raise >= 120 and Kit.Raise < Kit.Drop)
end

-------------------------------------------------------------------------------------------------
-- Wiring and guards
-------------------------------------------------------------------------------------------------
local project = read("default.project.json")
check("default.project.json maps the ClearedGround module", has(project, '"ClearedGround": {\n            "$path": "src/shared/ClearedGround.luau"'))
check("default.project.json maps the ClearedGround LocalScript", has(project, '"ClearedGround": {\n          "$path": "src/client/Controllers/ClearedGround.client.luau"'))
check("the client reads the server's attribute and the region's ground", has(clientSource, "player:GetAttribute(Kit.Attribute)")
	and has(clientSource, "\"RegionReadySeconds_\" .. region") and has(clientSource, "Kit.MapRoot"))
check("the client makes nothing that flashes (no tweens, Neon, random, sine, emitters, sounds)", not has(clientSource, "TweenService")
	and not has(clientSource, "Neon") and not has(clientSource, "math.random") and not has(clientSource, "math.sin")
	and not has(clientSource, "ParticleEmitter") and not has(clientSource, "Sparkles") and not has(clientSource, "Instance.new(\"Sound\")")
	and not has(clientSource, "Instance.new(\"Fire\")") and not has(clientSource, ".Transparency ="))
check("no remote, no store", not has(clientSource, "RemoteEvent") and not has(clientSource, "RemoteFunction") and not has(clientSource, "DataStore")
	and not has(read("src/shared/ClearedGround.luau"), "DataStore"))
local probe = read("tools/probes/m5_01_cleared.luau")
check("the probe exists and reports through Log, Stage and Done", has(probe, "script:SetAttribute(\"Done\"") and has(probe, "script:SetAttribute(\"Log\"")
	and has(probe, "script:SetAttribute(\"Stage\""))
check("the probe puts the live flag back and never touches the saved profile", has(probe, "s.Minibosses[FLAG] = had")
	and not has(probe, "RecordMinibossDefeat") and not has(probe, "ProfileStore"))

print(string.format("cleared ground: %d scene, %d parts, %d light, %d smoke; %d passed, %d failed", #Kit.Scenes, count, lights, smokes, passed, failed))
if failed > 0 then
	process.exit(1)
end
