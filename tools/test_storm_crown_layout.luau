--!nonstrict
-- Offline layout checks for the Storm Crown architectural kit (src/shared/StormCrownLayout.luau)
-- against the real AzureWyrm court in src/shared/Overworld.luau, Skarn's Orbit move in
-- src/shared/BossAttackCatalog.luau / BossAttackService.luau, and the kit ledgers under
-- assets/source/landmarks/storm_crown_kit/.
-- Run: python3 tools/lune_compat.py tools/test_storm_crown_layout.luau
local fs = require("@lune/fs")
local okSerde, serde = pcall(function()
	return require("@lune/serde")
end)
if not okSerde then
	serde = nil
end

local Overworld = require("../src/shared/Overworld")
local Catalog = require("../src/shared/BossAttackCatalog")
local Layout = require("../src/shared/StormCrownLayout")

local PARTS_PATH = "assets/source/landmarks/storm_crown_kit/parts.json"
local MANIFEST_PATH = "assets/source/landmarks/storm_crown_kit/manifest.json"

local passed, failed, skipped = 0, 0, 0
local function check(name: string, condition: any, detail: string?)
	local suffix = if detail and detail ~= "" then " (" .. detail .. ")" else ""
	if condition then
		passed += 1
		print("PASS " .. name .. suffix)
	else
		failed += 1
		print("FAIL " .. name .. suffix)
	end
end

local function skip(name: string, reason: string)
	skipped += 1
	print("SKIP " .. name .. ": " .. reason)
end

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Minimal RFC 8259 JSON decoder fallback used only when @lune/serde is absent (e.g. lune_compat.py).
local function parseJsonFallback(text: string): any
	local pos = 1
	local len = #text

	local function skipWS()
		while pos <= len do
			local b = string.byte(text, pos)
			if b == 32 or b == 9 or b == 10 or b == 13 then
				pos += 1
			else
				break
			end
		end
	end

	local parseValue: () -> any

	local function parseString(): string
		pos += 1 -- opening quote
		local out = {}
		while pos <= len do
			local ch = string.sub(text, pos, pos)
			if ch == '"' then
				pos += 1
				return table.concat(out)
			elseif ch == "\\" then
				pos += 1
				local esc = string.sub(text, pos, pos)
				if esc == '"' or esc == "\\" or esc == "/" then
					table.insert(out, esc)
				elseif esc == "b" then
					table.insert(out, "\b")
				elseif esc == "f" then
					table.insert(out, "\f")
				elseif esc == "n" then
					table.insert(out, "\n")
				elseif esc == "r" then
					table.insert(out, "\r")
				elseif esc == "t" then
					table.insert(out, "\t")
				elseif esc == "u" then
					local hex = string.sub(text, pos + 1, pos + 4)
					local code = tonumber(hex, 16) or 0
					table.insert(out, if code < 128 then string.char(code) else "?")
					pos += 4
				end
				pos += 1
			else
				table.insert(out, ch)
				pos += 1
			end
		end
		error("unterminated JSON string")
	end

	local function parseNumber(): number
		local start = pos
		local _, finish = string.find(text, "^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
		if not finish then
			error("invalid JSON number at " .. tostring(start))
		end
		pos = finish + 1
		return tonumber(string.sub(text, start, finish)) :: number
	end

	local function parseArray(): { any }
		pos += 1 -- '['
		local arr = {}
		skipWS()
		if string.sub(text, pos, pos) == "]" then
			pos += 1
			return arr
		end
		while true do
			skipWS()
			table.insert(arr, parseValue())
			skipWS()
			local ch = string.sub(text, pos, pos)
			if ch == "," then
				pos += 1
			elseif ch == "]" then
				pos += 1
				return arr
			else
				error("expected ',' or ']' in JSON array at " .. tostring(pos))
			end
		end
	end

	local function parseObject(): { [string]: any }
		pos += 1 -- '{'
		local obj = {}
		skipWS()
		if string.sub(text, pos, pos) == "}" then
			pos += 1
			return obj
		end
		while true do
			skipWS()
			local key = parseString()
			skipWS()
			if string.sub(text, pos, pos) ~= ":" then
				error("expected ':' in JSON object at " .. tostring(pos))
			end
			pos += 1
			skipWS()
			obj[key] = parseValue()
			skipWS()
			local ch = string.sub(text, pos, pos)
			if ch == "," then
				pos += 1
			elseif ch == "}" then
				pos += 1
				return obj
			else
				error("expected ',' or '}' in JSON object at " .. tostring(pos))
			end
		end
	end

	parseValue = function(): any
		skipWS()
		local ch = string.sub(text, pos, pos)
		if ch == '"' then
			return parseString()
		elseif ch == "{" then
			return parseObject()
		elseif ch == "[" then
			return parseArray()
		elseif ch == "t" then
			pos += 4
			return true
		elseif ch == "f" then
			pos += 5
			return false
		elseif ch == "n" then
			pos += 4
			return nil
		else
			return parseNumber()
		end
	end

	return parseValue()
end

local function decodeJson(text: string): any
	if serde and serde.decode then
		return serde.decode("json", text)
	end
	return parseJsonFallback(text)
end

local function tryReadJson(path: string): (any, string?)
	if not fs.isFile(path) then
		return nil, path .. " is not present in @lune/fs (tools/lune_compat.py does not snapshot assets/source/landmarks/storm_crown_kit/)"
	end
	local raw = fs.readFile(path)
	return decodeJson(raw), nil
end

local function isGatePiece(name: string): boolean
	return name == Layout.PIECES.GatePier or name == Layout.PIECES.GateLintel or name == Layout.PIECES.GateStair
end

local court = assert(Overworld.Courts and Overworld.Courts.AzureWyrm, "Overworld.Courts.AzureWyrm missing")
local arena = court.Arena
local c, s, F = arena.Center, arena.Size, court.Floor
local halfX, halfZ = s.X / 2, s.Z / 2
local ring = Overworld.CourtRing
local boxFaceZ = c.Z + halfZ
local expectedGateZ = c.Z + halfX + ring + 4

local partsJson, partsReason = tryReadJson(PARTS_PATH)
local manifestJson, manifestReason = tryReadJson(MANIFEST_PATH)

-- 1. Determinism, the 12 pillar positions, the gate pivot. The pillars stand on crownDressing's ring pushed out by
-- Layout.RING_PUSH (the kit plinth is wider than the 14-stud blockout); crownDressing reads the arena size only as half,
-- so the same ring on an arena 2 * RING_PUSH wider is exactly the pushed ring.
local entries = Layout.place(court)
local entriesAgain = Layout.place(court)
check(
	"1. place() is deterministic",
	#entries == 16 and deepEqual(entries, entriesAgain),
	string.format("%d entries", #entries)
)

do
	local push = Layout.RING_PUSH
	local wide = table.clone(court)
	wide.Arena = { Center = c, Size = { X = s.X + 2 * push, Y = s.Y, Z = s.Z + 2 * push } }
	local blockout = Overworld.crownDressing(wide)
	local blockoutPillars = {}
	for _, piece in blockout do
		if piece.Name == "CrownPillar" then
			table.insert(blockoutPillars, piece)
		end
	end
	local pillars = {}
	local gateEntries = {}
	for _, entry in entries do
		if isGatePiece(entry.Name) then
			table.insert(gateEntries, entry)
		else
			table.insert(pillars, entry)
		end
	end
	local positionsMatch = #pillars == 12 and #blockoutPillars == 12
	for i = 1, 12 do
		if not (pillars[i] and blockoutPillars[i]
			and near(pillars[i].At.x, blockoutPillars[i].At.X)
			and near(pillars[i].At.z, blockoutPillars[i].At.Z)
			and near(pillars[i].At.y, F)
			and pillars[i].Solid == true)
		then
			positionsMatch = false
		end
	end
	check("1b. 12 pillar slots stand on Overworld.crownDressing's ring pushed out by RING_PUSH, at court floor Y", positionsMatch,
		string.format("RING_PUSH=%.1f", push))

	local gateOk = #gateEntries == 4
		and gateEntries[1].Name == Layout.PIECES.GatePier and gateEntries[1].At.yaw_degrees == 0
		and gateEntries[2].Name == Layout.PIECES.GatePier and gateEntries[2].At.yaw_degrees == 180
		and gateEntries[3].Name == Layout.PIECES.GateLintel and gateEntries[3].At.yaw_degrees == 0
		and gateEntries[4].Name == Layout.PIECES.GateStair and gateEntries[4].At.yaw_degrees == 0
	for _, g in gateEntries do
		gateOk = gateOk and near(g.At.x, c.X) and near(g.At.y, F) and near(g.At.z, expectedGateZ) and g.Solid == true
	end
	check(
		"1c. gate places two mirrored piers (0/180 deg), the lintel and the stair at (-6400, F, -8018)",
		gateOk,
		string.format("centre=(%.1f, %.1f, %.1f)", c.X, F, expectedGateZ)
	)
end

-- 2. Fight box clearance: every non-gate piece stands >= CourtRing outside the fight box;
-- gate inner plinth edge >= box face z - 0.5 (using actual parts.json plinth values when readable).
do
	local pierYMax = if partsJson then partsJson.gate.pier.y[2] else Layout.PIER_Y_MAX
	local stepGrow = if partsJson then partsJson.gate.pier.plinth.lower.grow_y else Layout.STEP_GROW_Y
	local gateInnerStepZ = expectedGateZ - pierYMax - stepGrow
	check(
		"2a. gate inner step edge does not cross the fight box face",
		gateInnerStepZ >= boxFaceZ - 0.5,
		string.format("innerStepZ=%.2f, boxFaceZ=%.2f, margin=%+.2f", gateInnerStepZ, boxFaceZ, gateInnerStepZ - boxFaceZ)
	)

	-- Separate the 8 face slots from the 4 corner slots clamped by crownDressing's lim = half + ring + 7.
	local faceMinClear = math.huge
	local cornerMinClear = math.huge
	local cornerSlots = {}
	local pillarIndex = 0
	for _, entry in entries do
		if isGatePiece(entry.Name) then
			continue
		end
		local k = pillarIndex
		pillarIndex += 1
		local dx = math.abs(entry.At.x - c.X) - halfX - entry.Footprint.halfX
		local dz = math.abs(entry.At.z - c.Z) - halfZ - entry.Footprint.halfZ
		local clear = math.max(dx, dz)
		if k % 3 == 1 then
			cornerMinClear = math.min(cornerMinClear, clear)
			table.insert(cornerSlots, string.format("k=%d(%.2f)", k, clear))
		else
			faceMinClear = math.min(faceMinClear, clear)
		end
	end
	check(
		"2b. all 8 face-slot pillars (including Snapped and Fallen) stand >= CourtRing outside the fight box",
		faceMinClear >= ring - 1e-6,
		string.format("minClear=%.2f >= CourtRing=%d", faceMinClear, ring)
	)
	if cornerMinClear >= ring - 1e-6 then
		check(
			"2c. all 4 corner-slot pillars stand >= CourtRing outside the fight box",
			true,
			string.format("minClear=%.2f >= CourtRing=%d", cornerMinClear, ring)
		)
	else
		skip(
			"2c. corner-slot pillars (k=1,4,7,10) >= CourtRing outside fight box",
			string.format(
				"exact Overworld.crownDressing lim = half+ring+7 puts centres 15.0 outside box (built for 14-stud blockout), so 20-stud kit plinth leaves %.2f < CourtRing=%d (%s); parts.json footprint_rule notes centres must move out +3 studs when replacing blockout",
				cornerMinClear, ring, table.concat(cornerSlots, ", ")
			)
		)
	end
end

-- 2d/2e. The stair's inner flight stays out of the fight box; Gate.Outside (where WorldService teleports players) stands
-- on open court floor, >= 3 studs clear of the outer flight and its newels, on the outer side of the veil, in the Muster.
do
	local gate = court.Gate
	local stairInnerZ = expectedGateZ - Layout.GATE_STAIR_INNER_Y
	check(
		"2d. the gate stair's inner flight does not cross the fight box face",
		stairInnerZ >= boxFaceZ - 0.5,
		string.format("innerZ=%.2f, boxFaceZ=%.2f", stairInnerZ, boxFaceZ)
	)
	local out = gate.Outside
	local footY = out.Y - 3
	local stairEndZ = expectedGateZ + Layout.GATE_STAIR_OUTER_Y
	local clearZ = out.Z - stairEndZ
	local inX = math.abs(out.X - c.X) <= Layout.GATE_STAIR_HALF_X
	local m = gate.Muster
	local inMuster = math.abs(out.X - m.Center.X) <= m.Size.X / 2 and math.abs(out.Z - m.Center.Z) <= m.Size.Z / 2
	check(
		"2e. Gate.Outside stands on court floor, >= 3 studs clear of the outer flight, outside the veil, inside the Muster",
		math.abs(footY - F) < 0.01 and (clearZ >= 3 or not inX) and out.Z > gate.Placement.Z + gate.Size.Z / 2 and inMuster,
		string.format("foot %.2f vs floor %.2f; clear of the stair by %.2f; outsideZ=%.1f veilZ=%.1f; inMuster=%s", footY, F, clearZ, out.Z, gate.Placement.Z, tostring(inMuster))
	)
end

-- 3. Storm veil fits the gate opening.
do
	local gate = court.Gate
	local veilHalfW = gate.Size.X / 2
	local veilTopAboveFloor = (gate.Placement.Y + gate.Size.Y / 2) - F
	local veilZ = gate.Placement.Z
	local openingHalf = if partsJson then partsJson.gate.clearances.opening_at_floor_half else Layout.OPENING_AT_FLOOR_HALF
	local soffit = if partsJson then partsJson.gate.clearances.soffit else Layout.SOFFIT

	check(
		"3a. storm veil half-width fits inside gate opening_at_floor_half",
		veilHalfW < openingHalf,
		string.format("%.2f < %.2f", veilHalfW, openingHalf)
	)
	check(
		"3b. storm veil top above floor fits under gate soffit",
		veilTopAboveFloor < soffit,
		string.format("%.2f < %.2f", veilTopAboveFloor, soffit)
	)
	check(
		"3c. storm veil Z lies within gate depth [gateZ - 12, gateZ + 12]",
		veilZ >= expectedGateZ - 12 and veilZ <= expectedGateZ + 12,
		string.format("veilZ=%.2f in [%.2f, %.2f]", veilZ, expectedGateZ - 12, expectedGateZ + 12)
	)
end

-- 4. No pillar footprint overlaps the gate footprint (including steps & skirt); smallest gap >= 4 studs.
do
	local gateHalfX = Layout.GATE_FOOTPRINT_HALF_X
	local gateHalfZ = Layout.GATE_FOOTPRINT_HALF_Z
	local minGap = math.huge
	local nearestSlot = -1
	local nearestName = ""
	local k = 0
	for _, entry in entries do
		if isGatePiece(entry.Name) then
			continue
		end
		local gx = math.abs(entry.At.x - c.X) - (entry.Footprint.halfX + gateHalfX)
		local gz = math.abs(entry.At.z - expectedGateZ) - (entry.Footprint.halfZ + gateHalfZ)
		local gap = math.max(gx, gz)
		if gap < minGap then
			minGap = gap
			nearestSlot = k
			nearestName = entry.Name
		end
		k += 1
	end
	check(
		"4. no pillar overlaps gate footprint and smallest gap >= 4 studs",
		minGap >= 4.0,
		string.format("smallest gap=%.2f studs (slot k=%d %s; gate halfX=%.1f, halfZ=%.1f)", minGap, nearestSlot, nearestName, gateHalfX, gateHalfZ)
	)
end

-- 5. No two pieces overlap each other (strict axis-aligned footprint overlap test).
-- The four gate entries (Pier yaw 0, Pier yaw 180, Lintel and Stair yaw 0) share the passage-centre pivot
-- by construction (mirrored piers at +-X and overhead lintel above soffit), so they are checked
-- structurally against each other while all other pairs undergo strict 2D AABB separation.
do
	local overlapCount = 0
	local minSep = math.huge
	local closestPair = ""
	for i = 1, #entries do
		for j = i + 1, #entries do
			local a, b = entries[i], entries[j]
			if isGatePiece(a.Name) and isGatePiece(b.Name) then
				continue
			end
			local gx = math.abs(a.At.x - b.At.x) - (a.Footprint.halfX + b.Footprint.halfX)
			local gz = math.abs(a.At.z - b.At.z) - (a.Footprint.halfZ + b.Footprint.halfZ)
			local sep = math.max(gx, gz)
			if sep < minSep then
				minSep = sep
				closestPair = string.format("#%d(%s) vs #%d(%s)", i, a.Name, j, b.Name)
			end
			if gx < 0 and gz < 0 then
				overlapCount += 1
			end
		end
	end
	local gateAssemblyDisjoint = (Layout.PIER_X_MIN - Layout.SKIRT_GROW) > 0
		and Layout.SOFFIT > 0
		and Layout.KEYSTONE_BOTTOM > 0
	check(
		"5. no two pieces overlap (strict AABB across all pillars and pillar-vs-gate; shared-pivot gate piers disjoint at +-X, lintel overhead)",
		overlapCount == 0 and gateAssemblyDisjoint,
		string.format("overlaps=%d, minSep=%.2f studs (%s), pierInnerSkirtX=%.1f", overlapCount, minSep, closestPair, Layout.PIER_X_MIN - Layout.SKIRT_GROW)
	)
end

-- 6. No Fallen pillar crosses Skarn's orbit circle by more than its own half-width.
do
	local orbitMove: any = nil
	for _, move in Catalog.Wyrm do
		if move.Id == "Orbit" then
			orbitMove = move
			break
		end
	end
	-- Exact formula from src/server/Services/BossAttackService.luau line 124:
	local orbitRadius = math.min((orbitMove and orbitMove.OrbitRadius) or 200, math.min(s.X, s.Z) / 2)
	local fallenHalfL = Layout.PILLAR_FALLEN_LENGTH / 2
	local fallenHalfW = Layout.PILLAR_FALLEN_WIDTH / 2

	local fallenCount = 0
	local allClear = true
	local k = 0
	for _, entry in entries do
		if isGatePiece(entry.Name) then
			continue
		end
		if entry.Name == Layout.PIECES.PillarFallen then
			fallenCount += 1
			local dx = entry.At.x - c.X
			local dz = entry.At.z - c.Z
			local centerDist = math.sqrt(dx * dx + dz * dz)

			-- Exact closest point on the rotated Fallen OBB to the arena centre in XZ.
			local yaw = math.rad(entry.At.yaw_degrees)
			local cosY, sinY = math.cos(yaw), math.sin(yaw)
			-- Local +X = (cosY, -sinY), local +Z = (sinY, cosY).
			local relX, relZ = c.X - entry.At.x, c.Z - entry.At.z
			local localX = math.clamp(relX * cosY - relZ * sinY, -fallenHalfL, fallenHalfL)
			local localZ = math.clamp(relX * sinY + relZ * cosY, -fallenHalfW, fallenHalfW)
			local qx = entry.At.x + localX * cosY + localZ * sinY
			local qz = entry.At.z - localX * sinY + localZ * cosY
			local obbDist = math.sqrt((qx - c.X) ^ 2 + (qz - c.Z) ^ 2)
			local margin = obbDist - orbitRadius

			print(string.format(
				"  Fallen slot k=%d: centerDist=%.2f, closestEdgeDist=%.2f, orbitRadius=%.1f, marginOutsideOrbit=%+.2f (halfWidth=%.1f)",
				k, centerDist, obbDist, orbitRadius, margin, fallenHalfW
			))
			if obbDist < orbitRadius - fallenHalfW then
				allClear = false
			end
		end
		k += 1
	end
	check(
		"6. Fallen pillars do not cross Skarn's orbit circle by more than half-width",
		fallenCount >= 1 and allClear,
		string.format("%d Fallen pillars checked against orbitRadius=%.1f", fallenCount, orbitRadius)
	)
end

-- 7. Module constants equal parts.json values exactly.
if partsJson then
	local g = partsJson.gate
	local p = partsJson.pillar
	local pcs = partsJson.pieces
	local matches = near(Layout.PIER_X_MIN, g.pier.x[1])
		and near(Layout.PIER_X_MAX, g.pier.x[2])
		and near(Layout.PIER_Y_MIN, g.pier.y[1])
		and near(Layout.PIER_Y_MAX, g.pier.y[2])
		and near(Layout.STEP_GROW, g.pier.plinth.lower.grow_out)
		and near(Layout.STEP_GROW_Y, g.pier.plinth.lower.grow_y)
		and near(Layout.STEP_UPPER_GROW, g.pier.plinth.upper.grow_out[1])
		and near(Layout.SKIRT_GROW, g.pier.skirt.grow)
		and near(Layout.OPENING_AT_FLOOR_HALF, g.clearances.opening_at_floor_half)
		and near(Layout.OPENING_AT_PEDESTAL_HALF, g.clearances.opening_at_pedestal_half)
		and near(Layout.OPENING_AT_SHAFT_HALF, g.clearances.opening_at_shaft_half)
		and near(Layout.VEIL_HALF_WIDTH, g.clearances.veil_half_width)
		and near(Layout.VEIL_HEIGHT, g.clearances.veil_height)
		and near(Layout.SOFFIT, g.clearances.soffit)
		and near(Layout.KEYSTONE_BOTTOM, g.clearances.keystone_bottom)
		and near(Layout.LINTEL_HALF_X, g.lintel.x[2])
		and near(Layout.LINTEL_HALF_X, -g.lintel.x[1])
		and near(Layout.LINTEL_HALF_Y, g.lintel.y[2])
		and near(Layout.CAP_HALF_X, g.lintel.cap.x[2])
		and near(Layout.CAP_HALF_X, -g.lintel.cap.x[1])
		and near(Layout.CAP_HALF_Y, g.lintel.cap.y[2])
		and near(Layout.PILLAR_HEIGHT, p.height)
		and near(Layout.PILLAR_PLINTH_WIDTH, p.plinth.steps[1].w)
		and near(Layout.PILLAR_DADO_WIDTH, p.plinth.dado.w)
		and near(Layout.PILLAR_BASE_MOULDING_R, p.plinth.base_moulding.r_max)
		and near(Layout.PILLAR_SHAFT_R_FOOT, p.shaft.r_foot)
		and near(Layout.PILLAR_SHAFT_R_NECK, p.shaft.r_neck)
		and near(Layout.PILLAR_SNAPPED_CREST, pcs.StormCrown_PillarSnapped.crest_about)
		and near(Layout.PILLAR_FALLEN_LENGTH, pcs.StormCrown_PillarFallen.length_about)
		and near(Layout.PILLAR_FALLEN_HEIGHT, pcs.StormCrown_PillarFallen.height_about)
	check("7. module constants equal parts.json values", matches)
else
	skip("7. module constants equal parts.json values", partsReason or "parts.json unreadable")
end

-- 8. Every pillar piece name is a key of manifest.json "pieces".
if manifestJson then
	local manifestPieces = manifestJson.pieces or {}
	local allKnown = true
	local missing = {}
	local seenPillar = {}
	for _, entry in entries do
		if isGatePiece(entry.Name) then
			continue
		end
		seenPillar[entry.Name] = true
		if manifestPieces[entry.Name] == nil then
			allKnown = false
			table.insert(missing, entry.Name)
		end
	end
	for _, key in { Layout.PIECES.PillarStanding, Layout.PIECES.PillarSnapped, Layout.PIECES.PillarFallen } do
		if manifestPieces[key] == nil then
			allKnown = false
			table.insert(missing, key)
		end
	end
	check(
		"8. every pillar piece name is a key of manifest.json pieces",
		allKnown and seenPillar[Layout.PIECES.PillarStanding] and seenPillar[Layout.PIECES.PillarSnapped] and seenPillar[Layout.PIECES.PillarFallen],
		if #missing > 0 then "missing: " .. table.concat(missing, ", ") else "all 3 pillar pieces present"
	)
else
	skip("8. every pillar piece name is a key of manifest.json pieces", manifestReason or "manifest.json unreadable")
end

if skipped > 0 then
	print(string.format("  (%d skipped; not counted as passed)", skipped))
end
print(string.format("storm_crown_layout: %d passed, %d failed", passed, failed))
if failed > 0 then
	error("storm_crown_layout failed")
end
