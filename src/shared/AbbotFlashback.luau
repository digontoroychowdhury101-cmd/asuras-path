--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/AbbotFlashback
-- The Abbot's flashback (creator's interview, 14 Dec 2026; CANON_MAP 1.7; lore_spine row 1). Once a player has laid the Abbot
-- (GrandmasterShen) to rest and stands near the stair toe of the colossal temple, pale ghosts play once at the toe: villagers
-- bring lamps to a bell, the Abbot eats each flame, the villagers fade, a veiled woman in a white crown lifts a chain over him.
-- No words. Engine-free data and rules. WorldService decides (due, then ReadFind once, set-only) and sets the read-only player
-- attribute Attribute; Controllers/AbbotFlashback.client plays it on that player's client only. Nothing is solid, nothing
-- touches the lake, its arena box or its barrier. tools/test_abbot_flashback.luau checks the gate, caps and keep-outs.
local Overworld = if script then require(script.Parent.Overworld) else require("./Overworld")

export type Key = { number } -- { t, x, y, z, hidden }: seconds, stage-local studs, 0 = shown .. 1 = gone
export type Row = { Name: string, Size: { number }, Shape: string, Tone: string, Keys: { Key } }

local Kit = {}
Kit.Id = "FlashbackAbbot" -- the saved discovery (world.discoveries), through WorldService.ReadFind
Kit.Attribute = "AsuraFlashback"
Kit.Boss = "GrandmasterShen"
Kit.Near = 80 -- flat studs from the stair toe; the lake arena's west edge is 31 from it
Kit.Rise = 30 -- and at most this far above or below it
Kit.Settle = 2
Kit.Length = 33
Kit.Leave = 150
Kit.MaxParts = 20
Kit.Ghost = 0.45 -- transparency of a shown ghost; flames are Neon and show at Flame
Kit.Flame = 0.1
Kit.Tones = table.freeze({
	Cloth = { 180, 199, 190 },
	Skin = { 226, 222, 200 },
	Bronze = { 92, 74, 58 }, -- aged dark bronze, no green
	Flame = { 255, 196, 120 },
	Crown = { 246, 246, 240 },
	Iron = { 120, 124, 128 },
})

local function row(name: string, size: { number }, shape: string, tone: string, keys: { Key }): Row
	return { Name = name, Size = size, Shape = shape, Tone = tone, Keys = keys }
end

-- Stage frame: origin on the ground at the stair toe, local -Z toward the lake (where the player comes from), +X along the
-- shore. Figures keep to a band along X so the toe's one ground height holds for all of them.
local rows: { Row } = {}
local function standing(name: string, size: { number }, shape: string, x: number, y: number, z: number)
	table.insert(rows, row(name, size, shape, "Bronze", {
		{ 0, x, y, z, 1 }, { 1.5, x, y, z, 0 }, { 31.5, x, y, z, 0 }, { 33, x, y, z, 1 } }))
end
standing("BellPostL", { 0.4, 5.6, 0.4 }, "Block", -1.9, 2.8, 0.4)
standing("BellPostR", { 0.4, 5.6, 0.4 }, "Block", 1.9, 2.8, 0.4)
standing("BellBeam", { 4.4, 0.4, 0.4 }, "Block", 0, 5.6, 0.4)
standing("Bell", { 1.8, 2.2, 1.8 }, "Ball", 0, 4.2, 0.4)

-- Three villagers walk in from -X with lit lamps, set them at the bell's foot in turn, step back and kneel, and fade.
for i = 1, 3 do
	local x0, z = -13 - 3 * (i - 1), ({ -1.0, 0.6, -0.4 })[i]
	local at, kneel = 4 + 1.5 * (i - 1), -5.5 - 1.6 * (i - 1)
	local function body(name: string, size: { number }, tone: string, y: number, low: number)
		table.insert(rows, row(name .. i, size, "Ball", tone, {
			{ 0, x0, y, z, 1 }, { 1, x0, y, z, 0 }, { at, -2.4, y, z, 0 }, { at + 1.2, -2.4, y, z, 0 },
			{ at + 3, kneel, low, z, 0 }, { 18, kneel, low, z, 0 }, { 21, kneel, low, z, 1 } }))
	end
	body("Villager", { 1.3, 2.6, 1.1 }, "Cloth", 1.3, 0.9)
	body("VillagerHead", { 0.75, 0.75, 0.75 }, "Skin", 2.95, 2.3)
	-- The lamp's flame: in the hand, set down before the bell, then drawn up into the Abbot's mouth and gone.
	local lx, eat = -1.0 + 0.9 * (i - 1), 12 + 2 * (i - 1)
	table.insert(rows, row("Flame" .. i, { 0.45, 0.6, 0.45 }, "Ball", "Flame", {
		{ 0, x0 + 0.6, 2.0, z, 1 }, { 1, x0 + 0.6, 2.0, z, 0 }, { at, -1.8, 2.0, z, 0 }, { at + 1.2, lx, 0.35, -0.8, 0 },
		{ eat, lx, 0.35, -0.8, 0 }, { eat + 0.6, 2.0, 3.9, 0.4, 0 }, { eat + 0.9, 2.0, 3.9, 0.4, 1 } }))
end

-- The Abbot beside the bell: steps to it to eat, then bows as the chain closes on him.
local function abbot(name: string, size: { number }, y: number, low: number)
	table.insert(rows, row(name, size, "Ball", if name == "AbbotHead" then "Skin" else "Cloth", {
		{ 0, 3.2, y, 1.0, 1 }, { 1.5, 3.2, y, 1.0, 0 }, { 10, 3.2, y, 1.0, 0 }, { 11.5, 2.4, y, 1.0, 0 },
		{ 28, 2.4, y, 1.0, 0 }, { 30, 2.4, low, 1.0, 0 }, { 31.5, 2.4, low, 1.0, 0 }, { 33, 2.4, low, 1.0, 1 } }))
end
abbot("Abbot", { 2.0, 3.6, 1.6 }, 1.8, 1.2)
abbot("AbbotHead", { 1.0, 1.0, 1.0 }, 4.15, 3.4)

-- The veiled woman in a white blossom crown: comes once the villagers are gone and walks up to lift the chain.
local function woman(name: string, size: { number }, tone: string, y: number)
	table.insert(rows, row(name, size, "Ball", tone, {
		{ 0, -9, y, 1.2, 1 }, { 21.5, -9, y, 1.2, 1 }, { 23.5, -9, y, 1.2, 0 }, { 25.5, -3.5, y, 1.2, 0 },
		{ 31.5, -3.5, y, 1.2, 0 }, { 33, -3.5, y, 1.2, 1 } }))
end
woman("Woman", { 1.4, 3.2, 1.2 }, "Cloth", 1.6)
woman("WomanVeil", { 0.95, 1.15, 0.95 }, "Cloth", 3.75)
woman("WomanCrown", { 1.3, 0.35, 1.3 }, "Crown", 4.45)

-- Two links rise from her hands, arc over the Abbot and settle on his shoulders.
local function link(i: number, over: { number }, rest: { number })
	table.insert(rows, row("Chain" .. i, { 0.5, 0.5, 1.1 }, "Ball", "Iron", {
		{ 0, -3.0, 2.4, 1.0, 1 }, { 25.5, -3.0, 2.4, 1.0, 1 }, { 26, -3.0, 2.4, 1.0, 0 },
		{ 27.5, over[1], over[2], over[3], 0 }, { 29, rest[1], rest[2], rest[3], 0 },
		{ 31.5, rest[1], rest[2], rest[3], 0 }, { 33, rest[1], rest[2], rest[3], 1 } }))
end
link(1, { 0.4, 5.4, 0.6 }, { 1.8, 3.6, 1.0 })
link(2, { 1.6, 5.0, 0.8 }, { 2.9, 3.4, 1.0 })
Kit.Rows = rows

-- A row's pose at time t: stage-local x, y, z and how hidden (0..1), linear between keys, held past either end.
function Kit.pose(r: Row, t: number): (number, number, number, number)
	local keys = r.Keys
	if t <= keys[1][1] then return keys[1][2], keys[1][3], keys[1][4], keys[1][5] end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then
			local u = if b[1] > a[1] then (t - a[1]) / (b[1] - a[1]) else 1
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u, a[5] + (b[5] - a[5]) * u
		end
	end
	local last = keys[#keys]
	return last[2], last[3], last[4], last[5]
end

-- The stage in world numbers: origin (the stair toe at water level) and the flat unit direction toward the lake arena.
function Kit.stage(): ({ X: number, Y: number, Z: number }, { X: number, Z: number })
	local lake = Overworld.shenLake()
	local toe, a = lake.StairToe, lake.Arena.Center
	local fx, fz = a.X - toe.X, a.Z - toe.Z
	local n = math.sqrt(fx * fx + fz * fz)
	return { X = toe.X, Y = toe.Y - 1, Z = toe.Z }, { X = fx / n, Z = fz / n }
end

-- Stage-local to world on flat ground, as CFrame.lookAt(origin, origin + toward) * CFrame.new(x, y, z).
function Kit.world(x: number, y: number, z: number): (number, number, number)
	local o, f = Kit.stage()
	return o.X - f.Z * x - f.X * z, o.Y + y, o.Z + f.X * x - f.Z * z
end

-- The server's begin rule: the Abbot is down, the scene unseen, and the player near the toe.
function Kit.due(bosses: { [string]: boolean }, discoveries: { [string]: boolean }, x: number, y: number, z: number): boolean
	if not bosses[Kit.Boss] or discoveries[Kit.Id] then return false end
	local o = Kit.stage()
	return math.abs(y - o.Y) <= Kit.Rise and (x - o.X) ^ 2 + (z - o.Z) ^ 2 <= Kit.Near ^ 2
end

-- The lamp line (lore_spine row 1: "the dark lamp-line on the temple road, lit after the defeat"). The colossal temple's own
-- stair lanterns (kit meshes, no new art) stay dark until this player has laid the Abbot to rest; then
-- Controllers/TempleLamps.client gives each a warm light on that player's client only.
Kit.LampPath = table.freeze({ Overworld.Root, "Forest", "Landmark_Bellwood", "Bellwood_ColossalTemple" })
Kit.LampLight = "AbbotLampLight"
Kit.LampBrightness = 1.6
Kit.LampRange = 18
-- Before the fall each lantern's own texture is tinted down to this, so its paper panes read unlit (they glow by colour map
-- alone); lit, the authored tint comes back.
Kit.LampDark = table.freeze({ 104, 96, 88 })
Kit.TintAttribute = "AsuraLampTint" -- the authored SurfaceAppearance.Color, kept on it while dimmed
function Kit.isLamp(name: string): boolean
	return string.match(name, "^Bellwood_ColossalTemple__Lantern%d+_") ~= nil
end

return table.freeze(Kit)
