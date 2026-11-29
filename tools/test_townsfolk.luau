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

local corner = { { 0, 0 }, { 10, 0 }, { 10, 10 } }
local x1, z1 = Data.toPosition(corner, 5, 2)
local x2, z2 = Data.toPosition(corner, 15, 2)
check("offset follows the local road tangent across turns", x1 == 5 and z1 == 2 and x2 == 8 and z2 == 5)

if failures > 0 then error(string.format("Townsfolk checks failed (%d)", failures)) end
print(string.format("PASS townsfolk: %d residents, valid anchors and palettes, deterministic positions", #roster))
