--!strict
local TownsfolkData = {}

export type Role = "merchant" | "stroller" | "waterCarrier" | "caravanHand"
export type Anchor = { d: number, offset: number }
export type RGB = { number }
export type Resident = {
	role: Role,
	d: number,
	offset: number,
	waypoints: { Anchor },
	startIndex: number,
	direction: number,
	paletteIndex: number,
	wrapIndex: number,
	skinIndex: number,
	idleSeed: number,
	facing: number,
}

TownsfolkData.CAP = 24
TownsfolkData.SEED = 20261129
TownsfolkData.ROAD = "B3_KilnWorks>B4_SaltPan"
TownsfolkData.EAST_GATE = 335
TownsfolkData.WEST_GATE = 690

TownsfolkData.Palette = {
	{ name = "Undyed linen", color = { 211, 192, 151 } },
	{ name = "Indigo", color = { 54, 67, 113 } },
	{ name = "Madder red", color = { 143, 57, 47 } },
	{ name = "Saffron", color = { 199, 139, 43 } },
}
TownsfolkData.HeadWraps = {
	{ 224, 210, 174 },
	{ 95, 121, 132 },
	{ 78, 57, 51 },
	{ 173, 109, 68 },
}
TownsfolkData.SkinTones = {
	{ 192, 133, 95 },
	{ 160, 100, 70 },
	{ 131, 83, 58 },
	{ 101, 64, 49 },
}

-- Merchants stand on the street side of the canopies.
local stalls: { Anchor } = {
	{ d = 372, offset = 9 }, { d = 414, offset = 9 }, { d = 456, offset = 9 },
	{ d = 393, offset = -9 }, { d = 435, offset = -9 },
	{ d = 586, offset = 9 }, { d = 628, offset = 9 },
	{ d = 586, offset = -9 }, { d = 628, offset = -9 },
}
local street: { Anchor } = {
	{ d = 348, offset = 4 }, { d = 394, offset = 5 }, { d = 441, offset = 4 }, { d = 488, offset = 5 },
	{ d = 535, offset = 4 }, { d = 581, offset = 5 }, { d = 628, offset = 4 }, { d = 675, offset = 4 },
}
local well: Anchor = { d = 514, offset = 24 }
local waterRoute: { Anchor } = {
	{ d = 486, offset = 7 },
	{ d = well.d, offset = 7 },
	{ d = well.d, offset = well.offset - 9 }, -- The well itself occupies the centre of the plaza side.
	{ d = 531, offset = 10 },
	{ d = 545, offset = 6 },
}
local camp: { Anchor } = {
	{ d = 286, offset = 23 }, { d = 298, offset = -23 },
	{ d = 312, offset = 25 }, { d = 317, offset = -28 },
}

type RoleSpec = { role: Role, anchors: { Anchor }, waypoints: { Anchor } }
local roles: { RoleSpec } = {
	{ role = "merchant", anchors = stalls, waypoints = stalls },
	{ role = "stroller", anchors = street, waypoints = street },
	{ role = "waterCarrier", anchors = { waterRoute[1], waterRoute[2], waterRoute[5] }, waypoints = waterRoute },
	{ role = "caravanHand", anchors = camp, waypoints = camp },
}
TownsfolkData.Roles = roles
TownsfolkData.Well = well

function TownsfolkData.newRandom(seed: number): (number, number) -> number
	local state = bit32.band(seed, 0xffffffff)
	if state == 0 then state = 0x6d2b79f5 end
	return function(low: number, high: number): number
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return low + state % (high - low + 1)
	end
end

function TownsfolkData.buildRoster(seed: number?): { Resident }
	local nextInt = TownsfolkData.newRandom(seed or TownsfolkData.SEED)
	local roster: { Resident } = {}
	for _, spec in roles do
		for index, anchor in spec.anchors do
			if #roster >= TownsfolkData.CAP then return roster end

			local route = { anchor }
			local startIndex = 1
			if spec.role == "stroller" then
				local side = if index % 2 == 0 then 1 else -1
				local laneShift = nextInt(-3, 3) / 2
				route = {}
				for _, point in spec.waypoints do
					table.insert(route, { d = point.d, offset = side * (point.offset + laneShift) })
				end
				startIndex = index
			elseif spec.role == "waterCarrier" then
				route = spec.waypoints
				startIndex = assert(table.find(route, anchor))
			end

			local spawn = route[startIndex]
			table.insert(roster, {
				role = spec.role,
				d = spawn.d,
				offset = spawn.offset,
				waypoints = route,
				startIndex = startIndex,
				direction = if nextInt(0, 1) == 0 then -1 else 1,
				paletteIndex = nextInt(1, #TownsfolkData.Palette),
				wrapIndex = nextInt(1, #TownsfolkData.HeadWraps),
				skinIndex = nextInt(1, #TownsfolkData.SkinTones),
				idleSeed = nextInt(1, 0xffffffff),
				facing = nextInt(-35, 35),
			})
		end
	end
	return roster
end

-- Overworld road points are { x, z, y }. Positive offsets follow BiomeDressing's side convention.
function TownsfolkData.toPosition(points: { { number } }, d: number, offset: number): (number, number)
	assert(#points > 0, "Townsfolk road has no points")
	local remaining = math.max(d, 0)
	local x, z = points[1][1], points[1][2]
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0 then
			local t = math.min(remaining / length, 1)
			x, z = a[1] + dx * t - dz / length * offset, a[2] + dz * t + dx / length * offset
			if remaining <= length then break end
			remaining -= length
		end
	end
	return x, z
end

return TownsfolkData
