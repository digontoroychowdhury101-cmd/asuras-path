--!strict
local TownsfolkData = {}

export type Role = "merchant" | "stroller" | "waterCarrier" | "caravanHand"
export type Anchor = { d: number, offset: number }
export type RGB = { number }
export type Headwear = "turban" | "keffiyeh" | "scarf"
-- One welded Part of a resident's attire. TownsfolkService owns the geometry for each name.
export type Piece = { name: string, tint: RGB, material: string, scale: number }
export type Attire = {
	headwear: Headwear,
	veiled: boolean,
	beard: boolean,
	shawl: boolean,
	hem: number, -- share of the lower leg the robe skirt covers
	skin: RGB,
	legs: RGB,
	pieces: { Piece },
}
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
	{ name = "Sand", color = { 190, 163, 120 } },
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

TownsfolkData.Dyes = {
	agal = { 36, 31, 29 },
	leather = { 96, 66, 44 },
	clay = { 150, 86, 56 },
	straw = { 184, 152, 98 },
	wood = { 104, 76, 50 },
	eye = { 30, 23, 20 },
	beard = { 46, 35, 29 },
	grey = { 128, 121, 112 },
	shade = { 54, 40, 30 },
}

TownsfolkData.ATTIRE_CAP = 17 -- with the walk collider, 18 extra parts per resident
TownsfolkData.STEP_LENGTH = 4.4 -- studs covered by one full gait cycle (two steps)
TownsfolkData.Materials = { Fabric = true, Leather = true, Plaster = true, Wood = true, SmoothPlastic = true }
TownsfolkData.Pieces = {
	Robe = true, SleeveL = true, SleeveR = true, Sash = true,
	SkirtL = true, SkirtR = true, FlareL = true, FlareR = true,
	Turban = true, WrapTail = true, Litham = true, HeadCap = true, HeadDrape = true, Agal = true, ScarfDrape = true,
	EyeL = true, EyeR = true, Beard = true, Shawl = true,
	Apron = true, Pouch = true, HeadJar = true, JarLip = true, Cloak = true, Staff = true, Satchel = true, HeadBasket = true,
}
-- Every resident of a role carries these; strollers carry one of StrollerProps or nothing.
TownsfolkData.RoleProps = {
	merchant = { "Apron", "Pouch" },
	waterCarrier = { "HeadJar", "JarLip" },
	caravanHand = { "Cloak", "Staff" },
	stroller = {},
} :: { [Role]: { string } }
TownsfolkData.StrollerProps = { "Satchel", "HeadBasket" }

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

			local route: { Anchor } = { anchor }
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

-- Cumulative percentages: up to the first a turban, up to the second a keffiyeh, otherwise a
-- headscarf. Water carriers balance the jar on a turban or a scarf.
local HEADWEAR: { [Role]: { number } } = {
	merchant = { 50, 80 },
	stroller = { 35, 60 },
	waterCarrier = { 55, 55 },
	caravanHand = { 60, 100 },
}
local ATTIRE_SALT = 0x2c1b3c6d

function TownsfolkData.dye(name: string): RGB
	for _, entry in TownsfolkData.Palette do
		if entry.name == name then return entry.color end
	end
	error("Unknown townsfolk dye " .. name)
end

local function mix(a: RGB, b: RGB, t: number): RGB
	return {
		math.round(a[1] + (b[1] - a[1]) * t),
		math.round(a[2] + (b[2] - a[2]) * t),
		math.round(a[3] + (b[3] - a[3]) * t),
	}
end

-- The pieces one resident wears, decided only by its roster entry. All rolls are drawn in a fixed
-- order before any choice, so one choice never shifts the colour of a later piece.
function TownsfolkData.planAttire(resident: Resident): Attire
	local roll = TownsfolkData.newRandom(bit32.bxor(resident.idleSeed, ATTIRE_SALT))
	local palette, dyes, role = TownsfolkData.Palette, TownsfolkData.Dyes, resident.role
	local headRoll, veilRoll, beardRoll, shawlRoll, indigoRoll = roll(1, 100), roll(1, 100), roll(1, 100), roll(1, 100), roll(1, 100)
	local propRoll, greyRoll, jarScale = roll(1, 3), roll(1, 100), roll(88, 112) / 100
	local function otherDye(): RGB
		return palette[(resident.paletteIndex - 1 + roll(1, #palette - 1)) % #palette + 1].color
	end
	local sash, accent = otherDye(), otherDye()
	local robe = palette[resident.paletteIndex].color
	local wrap = TownsfolkData.HeadWraps[resident.wrapIndex]

	local cut = HEADWEAR[role]
	local headwear: Headwear = if headRoll <= cut[1] then "turban" elseif headRoll <= cut[2] then "keffiyeh" else "scarf"
	local veiled = headwear == "turban" and role == "caravanHand" and veilRoll <= 70
	local beard = headwear ~= "scarf" and not veiled
		and beardRoll <= (if role == "merchant" or role == "caravanHand" then 55 else 35)
	local shawl = role ~= "caravanHand" and shawlRoll <= (if role == "merchant" then 35 else 45)

	local pieces: { Piece } = {}
	local function add(name: string, tint: RGB, material: string?, scale: number?)
		table.insert(pieces, { name = name, tint = tint, material = material or "Fabric", scale = scale or 1 })
	end
	for _, name in { "Robe", "SleeveL", "SleeveR" } do add(name, robe) end
	add("Sash", sash)
	for _, name in { "SkirtL", "SkirtR", "FlareL", "FlareR" } do add(name, robe) end

	if headwear == "turban" then
		local cloth = if role == "caravanHand" and indigoRoll <= 60 then TownsfolkData.dye("Indigo") else wrap
		add("Turban", cloth)
		add("WrapTail", cloth)
		if veiled then add("Litham", cloth) end
	elseif headwear == "keffiyeh" then
		add("HeadCap", wrap)
		add("HeadDrape", wrap)
		add("Agal", dyes.agal)
	else
		add("HeadCap", accent)
		add("ScarfDrape", accent)
	end
	add("EyeL", dyes.eye, "SmoothPlastic")
	add("EyeR", dyes.eye, "SmoothPlastic")
	if beard then add("Beard", if greyRoll <= 25 then dyes.grey else dyes.beard) end
	if shawl then add("Shawl", if headwear == "scarf" then sash else accent) end

	if role == "merchant" then
		local linen = TownsfolkData.dye("Undyed linen")
		add("Apron", if robe == linen then TownsfolkData.dye("Sand") else linen)
		add("Pouch", dyes.leather, "Leather")
	elseif role == "waterCarrier" then
		add("HeadJar", dyes.clay, "Plaster", jarScale)
		add("JarLip", mix(dyes.clay, dyes.shade, 0.3), "Plaster", jarScale)
	elseif role == "caravanHand" then
		add("Cloak", mix(sash, dyes.shade, 0.35))
		add("Staff", dyes.wood, "Wood")
	elseif propRoll == 2 then
		add("Satchel", dyes.leather, "Leather")
	elseif propRoll == 3 then
		add("HeadBasket", dyes.straw)
	end
	assert(#pieces <= TownsfolkData.ATTIRE_CAP, "Townsfolk attire exceeds its part cap")

	return {
		headwear = headwear,
		veiled = veiled,
		beard = beard,
		shawl = shawl,
		hem = if role == "caravanHand" then 0.55 else 0.85,
		skin = TownsfolkData.SkinTones[resident.skinIndex],
		legs = mix(robe, dyes.shade, 0.7),
		pieces = pieces,
	}
end

-- Gait cycles per second for a walk speed in studs per second.
function TownsfolkData.cadence(walkSpeed: number): number
	return walkSpeed / TownsfolkData.STEP_LENGTH
end

-- Joint angles in radians (hip, knee, shoulder, elbow) for one side of the body at a gait phase;
-- the other side runs half a cycle behind. Weight is 0 standing and 1 in full stride. A positive
-- angle about the joint's X axis carries the limb forward, so a bending knee is negative.
function TownsfolkData.gait(phase: number, weight: number): (number, number, number, number)
	local swing = math.sin(phase)
	return swing * 0.42 * weight,
		-math.max(0, math.cos(phase)) * 0.6 * weight,
		-swing * 0.3 * weight,
		(0.12 + 0.18 * math.max(0, -swing)) * weight
end

-- The body drops slightly as each foot lands, twice per cycle.
function TownsfolkData.bob(phase: number, weight: number): number
	return -math.abs(math.sin(phase)) * 0.08 * weight
end

-- Neck yaw and waist pitch while standing: a slow look along the street, and breathing.
function TownsfolkData.idle(clock: number, seed: number, weight: number): (number, number)
	return math.sin(clock * 0.31 + seed) * 0.28 * (1 - weight), math.sin(clock * 1.4 + seed * 2) * 0.02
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
