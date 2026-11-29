--!strict
local Data = require("../src/shared/TownsfolkData")
local BiomeDressing = require("../src/shared/BiomeDressing")
local Overworld = require("../src/shared/Overworld")

local failures = 0
local function check(name: string, condition: boolean)
	if not condition then
		failures += 1
		print("FAIL " .. name)
	end
end

local path = BiomeDressing.pathOf(Data.ROAD)
local town = Overworld.TerrainDef.Pad.Town
check("town uses the kiln road", Data.ROAD == town.A .. ">" .. town.B and path.Length >= 690)
check("robe and wrap palettes are non-empty", #Data.Palette > 0 and #Data.HeadWraps > 0)

local function checkAnchor(role: Data.Role, anchor: Data.Anchor, label: string)
	check(label .. " is on the town terrace", anchor.d >= 270 and anchor.d <= 690)
	if role == "merchant" then
		check(label .. " is within 20 studs of the road", math.abs(anchor.offset) <= 20)
	elseif role == "stroller" then
		check(label .. " is within the gate and street limits", anchor.d >= Data.EAST_GATE
			and anchor.d <= Data.WEST_GATE and math.abs(anchor.offset) <= 12)
	elseif role == "caravanHand" then
		check(label .. " is in the east caravan camp", anchor.d >= 284 and anchor.d <= 318)
	end
end

for _, spec in Data.Roles do
	check(spec.role .. " has spawn anchors and waypoints", #spec.anchors > 0 and #spec.waypoints > 0)
	for index, anchor in spec.anchors do
		checkAnchor(spec.role, anchor, string.format("%s anchor %d", spec.role, index))
	end
	for index, waypoint in spec.waypoints do
		checkAnchor(spec.role, waypoint, string.format("%s waypoint %d", spec.role, index))
	end
end
check("well is at d 514, offset +24", Data.Well.d == 514 and Data.Well.offset == 24)

local roster = Data.buildRoster()
local repeatRoster = Data.buildRoster(Data.SEED)
local alternate = Data.buildRoster(Data.SEED + 1)
check("population is positive and capped at 24", Data.CAP == 24 and #roster > 0 and #roster <= Data.CAP)
check("all seeds produce the same population", #roster == #repeatRoster and #roster == #alternate)

local changedPosition = false
local changedAppearance = false
local roleCounts: { [Data.Role]: number } = {}
for index, resident in roster do
	local label = string.format("%s %d", resident.role, index)
	roleCounts[resident.role] = (roleCounts[resident.role] or 0) + 1
	checkAnchor(resident.role, resident, label)
	check(label .. " starts on its route", resident.d == resident.waypoints[resident.startIndex].d
		and resident.offset == resident.waypoints[resident.startIndex].offset)
	check(label .. " has valid palette indices", Data.Palette[resident.paletteIndex] ~= nil
		and Data.HeadWraps[resident.wrapIndex] ~= nil and Data.SkinTones[resident.skinIndex] ~= nil)
	local repeated, other = repeatRoster[index], alternate[index]
	local x, z = Data.toPosition(path.Points, resident.d, resident.offset)
	local rx, rz = Data.toPosition(path.Points, repeated.d, repeated.offset)
	local ox, oz = Data.toPosition(path.Points, other.d, other.offset)
	check(label .. " resolves to exactly the same spawn position", x == rx and z == rz)
	check(label .. " repeats its appearance and route selection", resident.role == repeated.role
		and resident.paletteIndex == repeated.paletteIndex and resident.wrapIndex == repeated.wrapIndex
		and resident.skinIndex == repeated.skinIndex and resident.facing == repeated.facing
		and resident.idleSeed == repeated.idleSeed and resident.direction == repeated.direction
		and resident.startIndex == repeated.startIndex and #resident.waypoints == #repeated.waypoints)
	changedPosition = changedPosition or x ~= ox or z ~= oz
	changedAppearance = changedAppearance or resident.paletteIndex ~= other.paletteIndex or resident.wrapIndex ~= other.wrapIndex
		or resident.skinIndex ~= other.skinIndex
	for waypointIndex, point in resident.waypoints do
		local waypointLabel = string.format("%s route point %d", label, waypointIndex)
		checkAnchor(resident.role, point, waypointLabel)
		local repeatedPoint = repeated.waypoints[waypointIndex]
		local px, pz = Data.toPosition(path.Points, point.d, point.offset)
		local qx, qz = Data.toPosition(path.Points, repeatedPoint.d, repeatedPoint.offset)
		check(waypointLabel .. " resolves to exactly the same position", px == qx and pz == qz)
	end
end
for _, spec in Data.Roles do
	check(spec.role .. " is represented in the roster", (roleCounts[spec.role] or 0) > 0)
end
check("a different seed changes a resolved spawn position", changedPosition)
check("a different seed changes an appearance", changedAppearance)

local campAnchors = Data.Roles[#Data.Roles].anchors
table.insert(campAnchors, { d = 316, offset = 26 })
local capped = Data.buildRoster()
table.remove(campAnchors)
check("an extra camp anchor is truncated", #capped == Data.CAP and capped[#capped].d == roster[#roster].d)

-- Attire: same resident -> same pieces; each role carries its props; every piece is buildable and capped.
local function names(attire: Data.Attire): string
	local list = {}
	for _, piece in attire.pieces do
		table.insert(list, string.format("%s:%d,%d,%d:%s:%g", piece.name, piece.tint[1], piece.tint[2], piece.tint[3],
			piece.material, piece.scale))
	end
	return table.concat(list, "|")
end
local function has(attire: Data.Attire, name: string): boolean
	for _, piece in attire.pieces do
		if piece.name == name then return true end
	end
	return false
end
local headwearSeen: { [string]: boolean } = {}
local strollerProps, bearded, shawled, maxParts = 0, 0, 0, 0
local differentAttire = false
for index, resident in roster do
	local label = string.format("%s %d attire", resident.role, index)
	local attire = Data.planAttire(resident)
	local again = Data.planAttire(repeatRoster[index])
	check(label .. " repeats piece for piece", names(attire) == names(again) and attire.headwear == again.headwear
		and attire.hem == again.hem and attire.legs[1] == again.legs[1] and attire.skin[1] == again.skin[1])
	differentAttire = differentAttire or names(attire) ~= names(Data.planAttire(alternate[index]))
	check(label .. " stays within the part cap", #attire.pieces <= Data.ATTIRE_CAP and Data.ATTIRE_CAP + 1 <= 18)
	maxParts = math.max(maxParts, #attire.pieces + 1)
	local seen: { [string]: boolean } = {}
	for _, piece in attire.pieces do
		check(label .. " piece " .. piece.name .. " is a known cut", Data.Pieces[piece.name] == true)
		check(label .. " piece " .. piece.name .. " is worn once", not seen[piece.name])
		check(label .. " piece " .. piece.name .. " has a known material", Data.Materials[piece.material] == true)
		check(label .. " piece " .. piece.name .. " has an 8-bit colour", #piece.tint == 3 and piece.tint[1] >= 0
			and piece.tint[1] <= 255 and piece.tint[2] >= 0 and piece.tint[2] <= 255 and piece.tint[3] >= 0 and piece.tint[3] <= 255)
		seen[piece.name] = true
	end
	for _, name in { "Robe", "SleeveL", "SleeveR", "Sash", "SkirtL", "SkirtR", "FlareL", "FlareR", "EyeL", "EyeR" } do
		check(label .. " wears " .. name, seen[name] == true)
	end
	for _, name in Data.RoleProps[resident.role] do
		check(label .. " carries its role prop " .. name, seen[name] == true)
	end
	local headPieces = if attire.headwear == "turban" then { "Turban", "WrapTail" }
		elseif attire.headwear == "keffiyeh" then { "HeadCap", "HeadDrape", "Agal" } else { "HeadCap", "ScarfDrape" }
	for _, name in headPieces do
		check(label .. " " .. attire.headwear .. " includes " .. name, seen[name] == true)
	end
	check(label .. " beard matches its plan", has(attire, "Beard") == attire.beard
		and not (attire.beard and (attire.headwear == "scarf" or attire.veiled)))
	check(label .. " veil only on a turban", has(attire, "Litham") == attire.veiled and (not attire.veiled or attire.headwear == "turban"))
	check(label .. " shawl matches its plan", has(attire, "Shawl") == attire.shawl)
	check(label .. " hem reaches below the knee", attire.hem > 0.4 and attire.hem <= 1)
	if resident.role == "waterCarrier" then
		check(label .. " balances the jar on cloth, not a keffiyeh", attire.headwear ~= "keffiyeh")
	end
	if resident.role == "stroller" then
		for _, name in Data.StrollerProps do
			if seen[name] then strollerProps += 1 end
		end
		for _, other in { "Apron", "Pouch", "HeadJar", "JarLip", "Cloak", "Staff" } do
			check(label .. " carries no other role's " .. other, not seen[other])
		end
	end
	headwearSeen[attire.headwear] = true
	if attire.beard then bearded += 1 end
	if attire.shawl then shawled += 1 end
end
check("a different seed changes someone's attire", differentAttire)
check("the town shows turbans, keffiyehs and scarves", headwearSeen.turban and headwearSeen.keffiyeh and headwearSeen.scarf or false)
check("some residents have beards and some do not", bearded > 0 and bearded < #roster)
check("some residents wear shawls", shawled > 0)
check("some strollers carry a satchel or basket", strollerProps > 0)

-- Gait: the server only flags Walking and Stride; the client poses joints from these pure curves.
check("cadence follows walk speed", math.abs(Data.cadence(8.5) - 8.5 / Data.STEP_LENGTH) < 1e-9 and Data.cadence(6.5) < Data.cadence(8.5))
local still = true
for step = 0, 15 do
	local phase = step * math.pi / 8
	local hip, knee, shoulder, elbow = Data.gait(phase, 0)
	still = still and hip == 0 and knee == 0 and shoulder == 0 and elbow == 0 and Data.bob(phase, 0) == 0
	local hipL, kneeL, shoulderL = Data.gait(phase, 1)
	local hipR, _, shoulderR = Data.gait(phase + math.pi, 1)
	check(string.format("gait step %d mirrors the legs", step), math.abs(hipL + hipR) < 1e-9)
	check(string.format("gait step %d swings arms against legs", step), shoulderL * hipL <= 0 and math.abs(shoulderL + shoulderR) < 1e-9)
	check(string.format("gait step %d bends knees backward only", step), kneeL <= 0 and kneeL >= -0.6)
	check(string.format("gait step %d stays under 25 degrees at the hip", step), math.abs(hipL) <= math.rad(25))
end
check("a standing resident holds the rest pose", still)
local yawStanding = Data.idle(2, 5, 0)
local yawWalking = Data.idle(2, 5, 1)
check("idle head turn fades out while walking", yawWalking == 0 and yawStanding ~= 0)

local corner = { { 0, 0 }, { 10, 0 }, { 10, 10 } }
local x1, z1 = Data.toPosition(corner, 5, 2)
local x2, z2 = Data.toPosition(corner, 15, 2)
check("offset follows the local road tangent across turns", x1 == 5 and z1 == 2 and x2 == 8 and z2 == 5)

if failures > 0 then error(string.format("Townsfolk checks failed (%d)", failures)) end
print(string.format("PASS townsfolk: %d residents, valid anchors and palettes, deterministic positions and attire"
	.. " (at most %d extra parts each), client gait curves", #roster, maxParts))
