--!strict
-- Offline checks for the Observatory's fight box, dressing and approach.
local O = require("../src/shared/Overworld")
local Faces = require("../src/shared/ArenaFaces")
local World = require("../src/shared/WorldDefinitions")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function near(a: number, b: number, tolerance: number?): boolean
	return math.abs(a - b) <= (tolerance or 1e-6)
end

local function contains(box: any, p: any): boolean
	return O.contains(box, p.X, p.Y, p.Z)
end

local court = assert(O.Courts.SovereignWu)
local arena, gate = court.Arena, court.Gate
local c, s, ring = arena.Center, arena.Size, O.CourtRing
local west = c.X - s.X / 2
local reserved = O.ReservedArenas.SovereignWu.Arena
check("walled Observatory in GoldenRavine", court.Name == "The Starless Observatory" and court.Region == "GoldenRavine"
	and not court.OpenRim and c.X == -7100 and c.Y == 258 and c.Z == -1830 and s.X == 240 and s.Y == 100 and s.Z == 240
	and court.Floor == 238 and court.PadY == 236 and arena.FillSpacing == 70)
check("reserved site matches the fight footprint", reserved.Center.X == c.X and reserved.Center.Z == c.Z
	and reserved.Center.Y == court.Floor + 3 and reserved.Size.X == s.X and reserved.Size.Y == s.Y and reserved.Size.Z == s.Z)
local boss = World.Bosses.SovereignWu
check("Wu and his Shen-locked gate are live", not boss.Inactive and boss.Spawn == court.Spawn and boss.Arena == arena
	and boss.FogGate == gate.Id and World.CourtGates[gate.Id] == gate and rawget(World.FogGates, gate.Id) == nil
	and gate.Court and gate.Boss == boss.Id and gate.Requires == "GrandmasterShen" and court.Requires == gate.Requires)
check("Wu spawns at centre facing west", contains(arena, court.Spawn) and court.Spawn.X == c.X and court.Spawn.Z == c.Z
	and court.Spawn.Y == court.Floor + 3 and court.Spawn.Yaw == 90)

local apertureEnds = {}
for _, wall in Faces.walls(s, arena.Entrance) do
	if wall.Offset[1] == -s.X / 2 then
		table.insert(apertureEnds, math.abs(wall.Offset[3]) - wall.Size[3] / 2)
	end
end
local approach = Faces.approach(s, arena.Entrance)
check("west wall aperture and approach line up", arena.Entrance == "-X" and gate.Placement.X == west and gate.Placement.Z == c.Z
	and #apertureEnds == 2 and apertureEnds[1] == gate.Size.X / 2 and apertureEnds[2] == gate.Size.X / 2
	and gate.Size.Y == 34 and gate.Size.Z == 1.5 and gate.Placement.Yaw == -90
	and approach.Offset[1] + approach.Size[1] / 2 == -s.X / 2 and approach.Offset[3] == 0)
local trigger, muster = gate.Trigger, gate.Muster
check("trigger fits just inside the west wall", trigger.Center.X == west + 11 and trigger.Center.Z == c.Z
	and math.abs(trigger.Center.X - c.X) + trigger.Size.X / 2 < s.X / 2
	and math.abs(trigger.Center.Y - c.Y) + trigger.Size.Y / 2 < s.Y / 2 and trigger.Size.Z < s.Z)
check("entry and return sit on their side of the gate", contains(arena, gate.Inside) and gate.Inside.X == west + 19
	and not contains(arena, gate.Outside) and gate.Outside.X == west - 24 and gate.Inside.Z == c.Z and gate.Outside.Z == c.Z)
check("muster is outside and holds the return point", muster.Center.X == west - 16 and muster.Center.Z == c.Z
	and muster.Center.X + muster.Size.X / 2 <= west and not contains(arena, muster.Center) and contains(muster, gate.Outside))
check("grounds wrap the court ring", gate.Grounds.Center.X == c.X and gate.Grounds.Center.Y == c.Y and gate.Grounds.Center.Z == c.Z
	and gate.Grounds.Size.X == s.X + 2 * (ring + 6) and gate.Grounds.Size.Z == s.Z + 2 * (ring + 6)
	and gate.Grounds.Size.Y == s.Y)

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in a do
		if not deepEqual(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end
	return true
end

local pieces = O.courtDressing("SovereignWu")
check("dressing is deterministic and under 120 pieces", #pieces > 0 and #pieces < 120
	and deepEqual(pieces, O.courtDressing("SovereignWu")))
local clearance = math.huge
local inlaysInside, laneClear = true, true
local tall, snapped, gatePiers, circles, rays, cylinders, balls = 0, 0, 0, 0, 0, 0, 0
for _, piece in pieces do
	local a = piece.At
	local yaw, roll = math.rad(a.Yaw), math.rad(piece.Roll or 0)
	local halfX = (math.abs(math.cos(roll)) * piece.Size[1] + math.abs(math.sin(roll)) * piece.Size[2]) / 2
	local halfZ = piece.Size[3] / 2
	local ex = math.abs(math.cos(yaw)) * halfX + math.abs(math.sin(yaw)) * halfZ
	local ez = math.abs(math.sin(yaw)) * halfX + math.abs(math.cos(yaw)) * halfZ
	if piece.Solid then
		local dx = math.abs(a.X - c.X) - s.X / 2 - ex
		local dz = math.abs(a.Z - c.Z) - s.Z / 2 - ez
		clearance = math.min(clearance, math.max(dx, dz))
		laneClear = laneClear and (a.X + ex <= west - 84 or a.X - ex >= west or math.abs(a.Z - c.Z) - ez >= approach.Size[3] / 2)
	elseif piece.Inlay then
		inlaysInside = inlaysInside and math.abs(a.X - c.X) + ex < s.X / 2 and math.abs(a.Z - c.Z) + ez < s.Z / 2
			and piece.Size[2] <= 0.1 and near(a.Y - piece.Size[2] / 2, court.Floor + 1, 0.05)
			and deepEqual(piece.Color, court.Palette.Inlay)
	end
	if piece.Name == "ObservatoryPier" and piece.Solid and piece.Material == "Slate" and piece.Size[1] == 14 and piece.Size[3] == 14 then
		local h = piece.Size[2]
		if h == 64 and deepEqual(piece.Color, court.Palette.Masonry) then tall += 1 end
		if h >= 24 and h <= 36 and deepEqual(piece.Color, court.Palette.Soot) then snapped += 1 end
	end
	if piece.Name == "ObservatoryGatePier" and piece.Solid and piece.Size[2] > 64 then gatePiers += 1 end
	if piece.Name == "StarChartCircle" and piece.Inlay and not piece.Solid then circles += 1 end
	if piece.Name == "StarChartRay" and piece.Inlay and not piece.Solid then rays += 1 end
	if piece.Name == "ArmillaryPlinth" and piece.Shape == "Cylinder" and piece.Roll == 90 and a.X > c.X then cylinders += 1 end
	if piece.Name == "FallenArmillary" and piece.Shape == "Ball" and a.X > c.X then balls += 1 end
end
check("solid dressing clears the fight box and the entrance lane", clearance >= ring - 1e-6 and laneClear)
check("eight tall piers, four snapped piers and two taller gate piers", tall == 8 and snapped == 4 and gatePiers == 2)
check("two flush segmented circles and eight non-solid rays inside", inlaysInside and circles == 48 and rays == 8)
check("fallen armillary and three upright plinth tiers on the east", cylinders == 3 and balls == 1)

-- The uploaded Starless Observatory kit dresses the primitives (BossArenas keeps each primitive as the hidden collider).
local Registry = require("../src/shared/LandmarkKitRegistry") :: any
local named, unknown, ribs, ribsLoose, scales = 0, 0, 0, 0, true
for _, piece in pieces do
	if piece.Landmark then
		named += 1
		if Registry[piece.Landmark] == nil then unknown += 1 end
		scales = scales and (piece.LandmarkScale or 1) > 0.5 and (piece.LandmarkScale or 1) < 1.25
	end
	if piece.Name == "ObservatoryRib" then
		ribs += 1
		if piece.Solid or piece.Landmark ~= "Observatory_RibBroken" then ribsLoose += 1 end
	end
end
check("every pier, the gate piers and the armillary wear a registered kit piece", named == 12 + 2 + 1 + ribs and unknown == 0 and scales)
check("eight broken non-solid ribs spring from the whole piers", ribs == 8 and ribsLoose == 0)

local region = O.Regions.GoldenRavine.Bounds
local westEdge = region.Center.X - region.Size.X / 2
local stream
for _, river in O.TerrainDef.Rivers do
	if river.Id == "AmberfallStream" then stream = river end
end
assert(stream, "AmberfallStream missing")

local function streamClearance(x: number, z: number, hx: number, hz: number, ux: number, uz: number): number
	local clearance = math.huge
	for k = 2, #stream.Points do
		local a, b = stream.Points[k - 1], stream.Points[k]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = x - (a[1] + t * dx), z - (a[2] + t * dz)
		local distance = math.sqrt(px * px + pz * pz)
		if distance == 0 then return -math.huge end
		-- Project the footprint onto the direction from the stream to its centre.
		local extent = (math.abs(px * ux + pz * uz) * hx + math.abs(pz * ux - px * uz) * hz) / distance
		clearance = math.min(clearance, distance - extent)
	end
	return clearance - stream.Width / 2 - stream.Bank
end

local heights: { [string]: number? } = { Arena = 236, Forecourt = 236, ShelfLanding = 210 }
local padWest = math.huge
for _, pad in court.Pads do
	local y: number = O.heightAt(pad.X, pad.Z)
	local expected = heights[pad.Id]
	check(pad.Id .. " pad is at its intended height", expected ~= nil and near(y, expected, 1))
	local gap = streamClearance(pad.X, pad.Z, pad.HX, pad.HZ, 1, 0)
	check(pad.Id .. " pad clears the stream carve by 30 studs", gap >= 30)
	padWest = math.min(padWest, pad.X - pad.HX - pad.Blend)
	print(string.format("%s pad Y %.2f, stream carve clearance >= %.2f", pad.Id :: string, y, gap))
end
check("all court pads present", #court.Pads == 3)
check("pad blends clear GoldenRavine's west edge by 30 studs", padWest - westEdge >= 30)

local shelfId, gateId = "G11_ObservatoryShelf", "G11_ObservatoryGate"
local caravanId = "B1_CaravanDescent"
local shelf, forecourt = assert(O.Nodes[shelfId]), assert(O.Nodes[gateId])
check("route junctions stand on their pads", shelf.Kind == "junction" and forecourt.Kind == "junction"
	and shelf.Region == court.Region and forecourt.Region == court.Region
	and O.TerrainDef.RoadOnly[shelfId] and O.TerrainDef.RoadOnly[gateId]
	and near(shelf.Position.Y, O.heightAt(shelf.Position.X, shelf.Position.Z), 3)
	and near(forecourt.Position.Y, O.heightAt(forecourt.Position.X, forecourt.Position.Z), 3))

local road: any, stair: any
for _, candidate in O.terrainData().Roads do
	if candidate.A == caravanId and candidate.B == shelfId then road = candidate end
end
for _, ramp in O.Blockout.Ramps do
	if ramp.Id == "ObservatoryStair" then stair = ramp end
end
assert(road and stair, "Observatory road or stair missing")
local shortcut
for _, edge in O.Edges do
	if edge.A == shelfId and edge.B == gateId then shortcut = edge end
end
check("optional road feeds the shortcut stair", road.Kind == "optional" and shortcut ~= nil and shortcut.Kind == "shortcut"
	and #stair.Edges == 1 and stair.Edges[1] == shelfId .. ">" .. gateId and stair.Region == court.Region)
local maxGrade = O.TerrainDef.Road.MaxGrade
local roadGrade: number, groundGrade: number = 0, 0
for k = 2, #road.Points do
	local p, q = road.Points[k - 1], road.Points[k]
	local dx, dz = q[1] - p[1], q[2] - p[2]
	local run = math.sqrt(dx * dx + dz * dz)
	roadGrade = math.max(roadGrade, math.abs(q[3] - p[3]) / run)
	local previous = O.heightAt(p[1], p[2])
	for j = 1, 4 do
		local y = O.heightAt(p[1] + dx * j / 4, p[2] + dz * j / 4)
		groundGrade = math.max(groundGrade, math.abs(y - previous) / (run / 4))
		previous = y
	end
end
check("optional road stays within Road.MaxGrade", roadGrade <= maxGrade + 1e-6 and groundGrade <= maxGrade + 1e-6)

local a, b = stair.A, stair.B
local dx, dz = b.X - a.X, b.Z - a.Z
local run = math.sqrt(dx * dx + dz * dz)
local stairGrade: number = (b.Y - a.Y) / run
check("late stair climbs at a walkable grade", stair.Width == 12 and stair.Bed == 12 and stair.Late
	and stairGrade > 0 and stairGrade <= maxGrade)
check("stair ends land at the pad heights", a.Y == 210 and b.Y == 236
	and near(O.heightAt(a.X, a.Z), a.Y, 0.5) and near(O.heightAt(b.X, b.Z), b.Y, 0.5))
local reach = stair.Width / 2 + 1 + stair.Bed
local stairGap = streamClearance((a.X + b.X) / 2, (a.Z + b.Z) / 2, run / 2, reach, dx / run, dz / run)
check("stair bed clears the stream carve and west edge by 30 studs",
	stairGap >= 30 and math.min(a.X, b.X) - reach - westEdge >= 30)
print(string.format("road %.2f studs, grade %.3f designed / %.3f sampled; stair %.2f studs, grade %.3f",
	road.Length :: number, roadGrade, groundGrade, run, stairGrade))
print(string.format("west edge margin %.2f; stair stream clearance >= %.2f; %d dressing pieces, solid clearance %.2f",
	padWest - westEdge, stairGap, #pieces, clearance))
print(string.format("Wu court: %d passed, %d failed", passed, failed))
if failed > 0 then error("Wu court regression failed") end
