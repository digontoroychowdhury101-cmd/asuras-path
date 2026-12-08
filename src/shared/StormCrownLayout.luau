--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/StormCrownLayout
-- Deterministic placement of the Storm Crown architectural kit (12 rim pillars + 3-piece
-- trilithon gate) around an OpenRim boss court such as Overworld.Courts.AzureWyrm.
-- Pure numbers and plain tables: no Roblox userdata, no mutable state, no side effects.
--
-- Source of truth for kit dimensions:
--   assets/source/landmarks/storm_crown_kit/parts.json
-- Source of truth for ring slot positions:
--   Overworld.crownDressing(court) in src/shared/Overworld.luau, pushed out by RING_PUSH for the kit's wider plinth.

export type Vec3Like = { X: number, Y: number, Z: number }

-- Expected court table shape (matches Overworld.Courts.AzureWyrm):
--   {
--       Arena = { Center = { X, Y, Z }, Size = { X, Y, Z } },
--       Floor = number,        -- court voxel floor Y (optional; falls back to Arena.Center.Y - 20)
--       Ring = number?,        -- optional override; defaults to Overworld.CourtRing (8)
--   }
-- A flatter table { Center = { X, Y, Z }, Size = { X, Y, Z }, Floor = number? } is also accepted.
export type CourtLike = {
	Arena: { Center: Vec3Like, Size: Vec3Like }?,
	Center: Vec3Like?,
	Size: Vec3Like?,
	Floor: number?,
	floor: number?,
	Ring: number?,
}

export type Placement = {
	x: number,
	y: number,
	z: number,
	yaw_degrees: number,
}

export type Footprint = {
	halfX: number,
	halfZ: number,
}

export type Entry = {
	Name: string,
	At: Placement,
	Footprint: Footprint,
	Solid: boolean,
}

local StormCrownLayout = {}

-- Piece names matching assets/source/landmarks/storm_crown_kit/manifest.json ("pieces")
-- and assets/source/landmarks/storm_crown_kit/parts.json ("pieces" and "gate.pieces_gate").
StormCrownLayout.PIECES = {
	PillarStanding = "StormCrown_PillarStanding",
	PillarSnapped = "StormCrown_PillarSnapped",
	PillarFallen = "StormCrown_PillarFallen",
	GatePier = "StormCrown_GatePier",
	GateLintel = "StormCrown_GateLintel",
	GateStair = "StormCrown_GateStair",
}

-- The gate stair (parts.json gate.stair): threshold platform 3.6 up, six risers of 0.6 on 2.0 treads. The outer flight
-- runs five treads to y = 20 between low cheek walls whose newels end at y = 20.8; the inner flight drops inside the
-- passage to the gate's inner face. Gate frame: +y = world +Z (outward).
StormCrownLayout.GATE_STAIR_HALF_X = 17.6 -- cheek walls x 15..17.4 plus the newel's 0.2
StormCrownLayout.GATE_STAIR_OUTER_FLIGHT_Y = 20.0 -- foot of the walkable outer flight (bottom tread's nose)
StormCrownLayout.GATE_STAIR_OUTER_Y = 20.8 -- newels' outer face
StormCrownLayout.GATE_STAIR_INNER_Y = 10.0 -- the inner flight ends at the gate's inner face

-- Default court ring clearance matching Overworld.CourtRing in src/shared/Overworld.luau.
StormCrownLayout.COURT_RING = 8

-- Constants mirrored directly from assets/source/landmarks/storm_crown_kit/parts.json.
-- Gate pier, plinth tiers, skirt, clearances, lintel and cap:
StormCrownLayout.PIER_X_MIN = 16.0 -- gate.pier.x[1]
StormCrownLayout.PIER_X_MAX = 38.0 -- gate.pier.x[2]
StormCrownLayout.PIER_Y_MIN = -10.0 -- gate.pier.y[1]
StormCrownLayout.PIER_Y_MAX = 10.0 -- gate.pier.y[2]
StormCrownLayout.STEP_GROW = 3.0 -- gate.pier.plinth.lower.grow_out (lower plinth tier, along x)
StormCrownLayout.STEP_GROW_Y = 2.4 -- gate.pier.plinth.lower.grow_y (front and arena faces; stops at the fight box face)
StormCrownLayout.STEP_UPPER_GROW = 1.8 -- gate.pier.plinth.upper.grow_out[1] (upper tier's first course)
StormCrownLayout.SKIRT_GROW = 3.4 -- gate.pier.skirt.grow (buried basalt skirt)
StormCrownLayout.OPENING_AT_FLOOR_HALF = 15.0 -- gate.clearances.opening_at_floor_half
StormCrownLayout.OPENING_AT_PEDESTAL_HALF = 15.6 -- gate.clearances.opening_at_pedestal_half
StormCrownLayout.OPENING_AT_SHAFT_HALF = 16.8 -- gate.clearances.opening_at_shaft_half
StormCrownLayout.VEIL_HALF_WIDTH = 13.0 -- gate.clearances.veil_half_width
StormCrownLayout.VEIL_HEIGHT = 34.0 -- gate.clearances.veil_height
StormCrownLayout.SOFFIT = 42.6 -- gate.clearances.soffit
StormCrownLayout.KEYSTONE_BOTTOM = 42.6 -- gate.clearances.keystone_bottom
StormCrownLayout.LINTEL_HALF_X = 38.4 -- gate.lintel.x[2] (symmetric [-38.4, 38.4])
StormCrownLayout.LINTEL_HALF_Y = 10.0 -- gate.lintel.y[2] (symmetric [-10.0, 10.0])
StormCrownLayout.CAP_HALF_X = 39.2 -- gate.lintel.cap.x[2] (symmetric [-39.2, 39.2])
StormCrownLayout.CAP_HALF_Y = 10.8 -- gate.lintel.cap.y[2] (symmetric [-10.8, 10.8])

-- Pillar plinth, shaft and piece dimensions from assets/source/landmarks/storm_crown_kit/parts.json:
StormCrownLayout.PILLAR_HEIGHT = 88.8 -- pillar.height
StormCrownLayout.PILLAR_PLINTH_WIDTH = 20.0 -- pillar.plinth.steps[1].w
StormCrownLayout.PILLAR_PLINTH_HALF = StormCrownLayout.PILLAR_PLINTH_WIDTH / 2 -- 10.0
StormCrownLayout.PILLAR_DADO_WIDTH = 15.6 -- pillar.plinth.dado.w
StormCrownLayout.PILLAR_BASE_MOULDING_R = 7.0 -- pillar.plinth.base_moulding.r_max
StormCrownLayout.PILLAR_SHAFT_R_FOOT = 6.0 -- pillar.shaft.r_foot
StormCrownLayout.PILLAR_SHAFT_R_NECK = 5.7 -- pillar.shaft.r_neck
StormCrownLayout.PILLAR_SNAPPED_CREST = 58 -- pieces.StormCrown_PillarSnapped.crest_about
StormCrownLayout.PILLAR_FALLEN_LENGTH = 70 -- pieces.StormCrown_PillarFallen.length_about
StormCrownLayout.PILLAR_FALLEN_WIDTH = StormCrownLayout.PILLAR_BASE_MOULDING_R * 2 -- 14.0 (drum/moulding width)
StormCrownLayout.PILLAR_FALLEN_HEIGHT = 12.4 -- pieces.StormCrown_PillarFallen.height_about

-- Composite gate footprint half-extents computed from the constants above, including the lower
-- plinth tier and buried skirt (X spans +-41.4, Z spans gate z +-13.4 for parts.json values).
StormCrownLayout.GATE_FOOTPRINT_HALF_X = math.max(
	StormCrownLayout.PIER_X_MAX + StormCrownLayout.SKIRT_GROW,
	StormCrownLayout.PIER_X_MAX + StormCrownLayout.STEP_GROW,
	StormCrownLayout.LINTEL_HALF_X,
	StormCrownLayout.CAP_HALF_X
)
StormCrownLayout.GATE_FOOTPRINT_HALF_Z = math.max(
	StormCrownLayout.PIER_Y_MAX + StormCrownLayout.SKIRT_GROW,
	StormCrownLayout.PIER_Y_MAX + StormCrownLayout.STEP_GROW_Y,
	StormCrownLayout.LINTEL_HALF_Y,
	StormCrownLayout.CAP_HALF_Y
)
StormCrownLayout.GATE_LINTEL_FOOTPRINT_HALF_X = math.max(
	StormCrownLayout.LINTEL_HALF_X,
	StormCrownLayout.CAP_HALF_X
)
StormCrownLayout.GATE_LINTEL_FOOTPRINT_HALF_Z = math.max(
	StormCrownLayout.LINTEL_HALF_Y,
	StormCrownLayout.CAP_HALF_Y
)

-- Fixed 12-slot pillar ruin pattern, indexed by ring slot k = 0..11 (table indices 1..12).
-- Counts: 7 Standing, 3 Snapped, 2 Fallen.
--   k = 0  (SE face, beside gate):  Standing — frames the gate cleanly on the east.
--   k = 1  (SE corner):             Standing — tight corner slot (lim = half + ring + 7).
--   k = 2  (East-South face):       Snapped  — broken shaft with fallen drum along the rim.
--   k = 3  (East-North face):       Fallen   — lies tangent to the ring; 10.84 outside box, 49.45 outside orbit.
--   k = 4  (NE corner):             Standing — tight corner slot.
--   k = 5  (North-East face):       Snapped  — broken shaft across from the gate.
--   k = 6  (North-West face):       Fallen   — lies tangent to the ring; 10.84 outside box, 49.45 outside orbit.
--   k = 7  (NW corner):             Standing — tight corner slot.
--   k = 8  (West-North face):       Standing — unbroken silhouette balancing the west rim.
--   k = 9  (West-South face):       Snapped  — broken shaft on the west approach side.
--   k = 10 (SW corner):             Standing — tight corner slot.
--   k = 11 (SW face, beside gate):  Standing — frames the gate cleanly on the west.
StormCrownLayout.SLOT_PATTERN = {
	StormCrownLayout.PIECES.PillarStanding, -- k = 0
	StormCrownLayout.PIECES.PillarStanding, -- k = 1
	StormCrownLayout.PIECES.PillarSnapped,  -- k = 2
	StormCrownLayout.PIECES.PillarFallen,   -- k = 3
	StormCrownLayout.PIECES.PillarStanding, -- k = 4
	StormCrownLayout.PIECES.PillarSnapped,  -- k = 5
	StormCrownLayout.PIECES.PillarFallen,   -- k = 6
	StormCrownLayout.PIECES.PillarStanding, -- k = 7
	StormCrownLayout.PIECES.PillarStanding, -- k = 8
	StormCrownLayout.PIECES.PillarSnapped,  -- k = 9
	StormCrownLayout.PIECES.PillarStanding, -- k = 10
	StormCrownLayout.PIECES.PillarStanding, -- k = 11
}

-- World-axis AABB half-extents for a local box of half-extents (localHalfX, localHalfZ)
-- rotated by yawDegrees about +Y.
local function rotatedHalfExtents(localHalfX: number, localHalfZ: number, yawDegrees: number): Footprint
	local rad = math.rad(yawDegrees)
	local c = math.abs(math.cos(rad))
	local s = math.abs(math.sin(rad))
	return {
		halfX = c * localHalfX + s * localHalfZ,
		halfZ = s * localHalfX + c * localHalfZ,
	}
end

-- Cardinal inward yaw (degrees about +Y, front +Z = (sin yaw, cos yaw)):
-- keeps upright plinths square to the court box while turning their carved front inward.
local function cardinalInwardYaw(dx: number, dz: number): number
	if math.abs(dx) > math.abs(dz) then
		return if dx > 0 then -90 else 90
	end
	return if dz > 0 then 180 else 0
end

-- Exact ring-tangent yaw for a Fallen pillar: local +Z (front) points inward (-dx, -dz),
-- so local +X (the 70-stud drum axis) runs tangent to the ring around the arena centre.
local function ringTangentYaw(dx: number, dz: number): number
	return math.deg(math.atan2(-dx, -dz))
end

-- The 12 pillar ring centres: Overworld.crownDressing's ring, pushed out by the kit plinth's extra half-width. The
-- blockout pillars are 14 across (half 7); the kit plinth is PILLAR_PLINTH_WIDTH (20) across, so every centre moves out
-- PILLAR_PLINTH_HALF - 7 (3 studs) and each inner face keeps the blockout's clearance (parts.json footprint_rule).
StormCrownLayout.RING_PUSH = StormCrownLayout.PILLAR_PLINTH_HALF - 7
local function ringSlotPosition(cx: number, cz: number, half: number, ring: number, k: number): (number, number)
	local push = StormCrownLayout.RING_PUSH
	local r = half + ring + 10 + push
	local a = (k + 0.5) * math.pi / 6
	local px = cx + math.sin(a) * r * 1.12
	local pz = cz + math.cos(a) * r * 1.12
	local lim = half + ring + 7 + push
	px = math.clamp(px, cx - lim - 12, cx + lim + 12)
	pz = math.clamp(pz, cz - lim - 12, cz + lim + 12)
	if math.abs(px - cx) < lim and math.abs(pz - cz) < lim then
		if math.abs(px - cx) > math.abs(pz - cz) then
			px = cx + math.sign(px - cx) * lim
		else
			pz = cz + math.sign(pz - cz) * lim
		end
	end
	return px, pz
end

-- Returns the deterministic list of 15 Storm Crown kit placements (12 pillars + 3 gate pieces).
function StormCrownLayout.place(court: CourtLike): { Entry }
	local arena = court.Arena
	local c: Vec3Like = if arena then arena.Center else assert(court.Center, "StormCrownLayout.place: court requires Arena.Center or Center")
	local s: Vec3Like = if arena then arena.Size else assert(court.Size, "StormCrownLayout.place: court requires Arena.Size or Size")
	-- Match Overworld.crownDressing: read court.Floor directly; if absent, Arena.Center sits 20 over Floor.
	local floorY: number = court.Floor or court.floor or (c.Y - 20)
	local half = s.X / 2
	local ring = court.Ring or StormCrownLayout.COURT_RING

	local list: { Entry } = {}

	-- 12 rim pillar slots (k = 0..11): Overworld.crownDressing's ring, pushed out by RING_PUSH.
	local plinthHalf = StormCrownLayout.PILLAR_PLINTH_HALF
	local fallenHalfL = StormCrownLayout.PILLAR_FALLEN_LENGTH / 2
	local fallenHalfW = StormCrownLayout.PILLAR_FALLEN_WIDTH / 2

	for k = 0, 11 do
		local px, pz = ringSlotPosition(c.X, c.Z, half, ring, k)
		local dx, dz = px - c.X, pz - c.Z
		local pieceName = StormCrownLayout.SLOT_PATTERN[k + 1]
		local yaw: number
		local footprint: Footprint
		if pieceName == StormCrownLayout.PIECES.PillarFallen then
			yaw = ringTangentYaw(dx, dz)
			footprint = rotatedHalfExtents(fallenHalfL, fallenHalfW, yaw)
		else
			yaw = cardinalInwardYaw(dx, dz)
			footprint = rotatedHalfExtents(plinthHalf, plinthHalf, yaw)
		end
		table.insert(list, {
			Name = pieceName,
			At = { x = px, y = floorY, z = pz, yaw_degrees = yaw },
			Footprint = footprint,
			Solid = true,
		})
	end

	-- Trilithon gate at the south face: passage centre (c.X, floorY, c.Z + half + ring + 4).
	-- Pier is placed twice at the same pivot (yaw 0 and yaw 180); lintel rests overhead at yaw 0.
	local gateZ = c.Z + half + ring + 4
	local pierHalfX = StormCrownLayout.GATE_FOOTPRINT_HALF_X
	local pierHalfZ = StormCrownLayout.GATE_FOOTPRINT_HALF_Z
	local lintelHalfX = StormCrownLayout.GATE_LINTEL_FOOTPRINT_HALF_X
	local lintelHalfZ = StormCrownLayout.GATE_LINTEL_FOOTPRINT_HALF_Z

	table.insert(list, {
		Name = StormCrownLayout.PIECES.GatePier,
		At = { x = c.X, y = floorY, z = gateZ, yaw_degrees = 0 },
		Footprint = rotatedHalfExtents(pierHalfX, pierHalfZ, 0),
		Solid = true,
	})
	table.insert(list, {
		Name = StormCrownLayout.PIECES.GatePier,
		At = { x = c.X, y = floorY, z = gateZ, yaw_degrees = 180 },
		Footprint = rotatedHalfExtents(pierHalfX, pierHalfZ, 180),
		Solid = true,
	})
	table.insert(list, {
		Name = StormCrownLayout.PIECES.GateLintel,
		At = { x = c.X, y = floorY, z = gateZ, yaw_degrees = 0 },
		Footprint = rotatedHalfExtents(lintelHalfX, lintelHalfZ, 0),
		Solid = true,
	})
	table.insert(list, {
		Name = StormCrownLayout.PIECES.GateStair,
		At = { x = c.X, y = floorY, z = gateZ, yaw_degrees = 0 },
		Footprint = rotatedHalfExtents(StormCrownLayout.GATE_STAIR_HALF_X, StormCrownLayout.GATE_STAIR_OUTER_Y, 0),
		Solid = true,
	})

	return list
end

return StormCrownLayout
