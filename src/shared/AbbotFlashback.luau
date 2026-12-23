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
-- A prop: a ghost part (bell frame, flame, chain link). Hold = { figure name, from, to }: between those times it rides in
-- that figure's right hand instead of following its keys.
export type Row = { Name: string, Size: { number }, Shape: string, Tone: string, Keys: { Key }, Hold: { any }? }
-- A figure: a ghost body (the player's own rig, stripped, scaled by Scale). FigureKey = { t, x, y, z, hidden, yaw, pose }:
-- y is unused (the feet are put on the ground each frame), yaw in degrees (0 faces local -Z, the lake), pose a Kit.Poses name.
export type FigureKey = { any }
export type Figure = { Name: string, Scale: number, Tone: string, Keys: { FigureKey } }

local function row(name: string, size: { number }, shape: string, tone: string, keys: { Key }, hold: { any }?): Row
	return { Name = name, Size = size, Shape = shape, Tone = tone, Keys = keys, Hold = hold }
end

local Kit = {}
-- The switch. OFF since 24 Dec 2026, by decision. While off nothing is staged, saved as seen or told
-- to a player, so it can come back for everyone.
Kit.Enabled = false
Kit.Settle = 2 -- seconds a player stands there before it starts
Kit.Id = "FlashbackAbbot" -- the saved discovery (world.discoveries), through WorldService.ReadFind
Kit.Attribute = "AsuraFlashback"
Kit.Boss = "GrandmasterShen"
Kit.Near = 80 -- flat studs from the stair toe; the lake arena's west edge is 31 from it
Kit.Rise = 30 -- and at most this far above or below it
Kit.Length = 26
Kit.Leave = 150
Kit.MaxParts = 20 -- props (Rows); the figures are rigs, at most MaxFigures of them
Kit.MaxFigures = 5
Kit.Ghost = 0.6 -- transparency of a shown ghost: the real textured bodies, see-through, no fill (orchestrator card, 20 Dec); flames are Neon and show at Flame
Kit.Tint = { 200, 214, 232 } -- cool silver laid over each body's own textures
-- The shot (stage-local studs): low and about 10 studs back up the stair from the action's middle, looking at chest
-- height on the bell's line, pushing a tenth of the way in over the scene.
Kit.Camera = table.freeze({ X = -2.5, Z = 10, Height = 3.5, FocusY = 2.8, Push = 0.1 })
-- Who the figures are (orchestrator, 19 Dec ruling): real bodies already in the place, worn over each ghost rig so a
-- viewer tells monk from abbot from woman by silhouette. The Abbot is Anselm's own body, the kneelers the Oath-Bound
-- monk the opening dresses its stand-in in, the woman the closest robed body there is (no veiled-woman model exists).
-- The bell is a real uploaded bronze bell in place of the sphere. Copied to ReplicatedStorage.CastFolder in Play only.
Kit.Bodies = table.freeze({ Abbot = "AsuraBoss_GrandmasterShen_P1", Villager = "AsuraBoss_CorruptWanderingMonk",
	Woman = "AsuraArmor_AshenPilgrim" })
Kit.BellBody = "Foundry_Bell"
Kit.CastFolder = "AsuraFlashbackCast"
local SOURCES = table.freeze({ AsuraBoss_GrandmasterShen_P1 = "AsuraAssets", AsuraBoss_CorruptWanderingMonk = "AsuraAssets",
	AsuraArmor_AshenPilgrim = "AsuraAssets", Foundry_Bell = "AsuraFoundryKit" })
function Kit.bodyOf(figure: string): string?
	return Kit.Bodies[(string.gsub(figure, "%d+$", ""))]
end
-- Server only: copy the cast's bodies and the bell where the client can clone them (once; nothing is written in Edit).
function Kit.stageCast()
	local replicated = game:GetService("ReplicatedStorage")
	local folder = replicated:FindFirstChild(Kit.CastFolder) or Instance.new("Folder")
	folder.Name = Kit.CastFolder
	for name, from in SOURCES do
		local library = game:GetService("ServerStorage"):FindFirstChild(from)
		local source = library and library:FindFirstChild(name)
		if source and not folder:FindFirstChild(name) then source:Clone().Parent = folder end
	end
	folder.Parent = replicated
end
-- How far the world dims while the memory plays (a ColorCorrectionEffect, eased in and out over a second).
Kit.Dim = table.freeze({ Brightness = -0.08, Saturation = -0.4, Contrast = 0.06 }) -- the world reads as memory: about 40% grey
Kit.Ease = 0.5 -- seconds for the grade, vignette and ghosts to come and go (easing-curves)
Kit.Vignette = 0.45 -- darkest edge of the memory vignette (0 none, 1 black)
Kit.Sound = { Id = "rbxassetid://92658341982807", Volume = 0.35 } -- VesperBellDistant, once, 2D: a faint far bell (elevenlabs-sfx pick, 20 Dec)
Kit.Flame = 0.05
Kit.Tones = table.freeze({
	Cloth = { 212, 212, 208 }, -- pale ash-white ghosts (orchestrator, 18 Dec); the Abbot a shade darker and larger
	Abbot = { 186, 184, 180 },
	Veil = { 242, 240, 236 },
	Bronze = { 92, 74, 58 }, -- aged dark bronze, no green
	Flame = { 255, 176, 92 },
	Crown = { 246, 246, 240 },
	Iron = { 120, 124, 128 },
})

-- Joint rotations in degrees about the joint's own X, Y, Z (R15 names). +X swings a limb forward (an arm up in front, a
-- thigh up), -X bends a knee back and tips the torso forward at the waist. Rotations only: no limb ever moves position.
Kit.Poses = table.freeze({
	Stand = {},
	Walk = { LeftShoulder = { 18, 0, 0 }, RightShoulder = { -12, 0, 0 }, LeftHip = { -16, 0, 0 }, RightHip = { 20, 0, 0 }, RightKnee = { -18, 0, 0 } },
	Carry = { RightShoulder = { 70, 0, 0 }, RightElbow = { 35, 0, 0 }, LeftShoulder = { 10, 0, 0 } },
	Offer = { RightShoulder = { 45, 0, 0 }, RightElbow = { 10, 0, 0 }, Waist = { -25, 0, 0 }, Neck = { -15, 0, 0 } },
	Kneel = { Waist = { -12, 0, 0 }, Neck = { -20, 0, 0 }, RightHip = { 90, 0, 0 }, RightKnee = { -90, 0, 0 }, LeftHip = { -5, 0, 0 },
		LeftKnee = { -90, 0, 0 }, LeftShoulder = { 8, 0, 0 }, RightShoulder = { 8, 0, 0 } },
	Hunch = { Waist = { -20, 0, 0 }, Neck = { 10, 0, 0 }, LeftShoulder = { 25, 0, 0 }, RightShoulder = { 25, 0, 0 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 40, 0, 0 } },
	Eat = { Waist = { -8, 0, 0 }, Neck = { 28, 0, 0 }, RightShoulder = { 110, 0, 0 }, RightElbow = { 70, 0, 0 } },
	Lift = { LeftShoulder = { 160, 0, 0 }, RightShoulder = { 160, 0, 0 }, LeftElbow = { 15, 0, 0 }, RightElbow = { 15, 0, 0 }, Neck = { 12, 0, 0 } },
	Bowed = { Waist = { -35, 0, 0 }, Neck = { -25, 0, 0 }, RightHip = { 90, 0, 0 }, RightKnee = { -90, 0, 0 }, LeftHip = { -5, 0, 0 },
		LeftKnee = { -90, 0, 0 }, LeftShoulder = { -10, 0, 0 }, RightShoulder = { -10, 0, 0 } },
})

-- Stage frame: origin on the ground at the stair toe, local -Z toward the lake, +X along the shore.
local rows: { Row } = {}
local figures: { Figure } = {}
local function standing(name: string, size: { number }, shape: string, x: number, y: number, z: number)
	table.insert(rows, row(name, size, shape, "Bronze", { { 0, x, y, z, 1 }, { 1, x, y, z, 0 }, { 24.5, x, y, z, 0 }, { 26, x, y, z, 1 } }))
end
standing("BellPostL", { 0.6, 8, 0.6 }, "Block", -2.8, 4, 0.4)
standing("BellPostR", { 0.6, 8, 0.6 }, "Block", 2.8, 4, 0.4)
standing("BellBeam", { 6.6, 0.6, 0.6 }, "Block", 0, 8, 0.4)
standing("Bell", { 2.8, 3.4, 2.8 }, "Ball", 0, 5.9, 0.4)

-- Three villagers walk in from -X with lamps lit, set the flame at the bell's foot, step back, kneel, and fade as the
-- Abbot eats their flame. Each flame rides in its villager's hand until set down.
for i = 1, 3 do
	local x0, z = -16 - 2.5 * (i - 1), ({ -1.6, 0.4, -0.6 })[i]
	local come, set, kneel = 0.5 + 1.2 * (i - 1), 3.2 + 1.2 * (i - 1), -5.5 - 1.8 * (i - 1)
	local eaten = 10 + 1.6 * (i - 1)
	table.insert(figures, { Name = "Villager" .. i, Scale = 1, Tone = "Cloth", Keys = {
		{ 0, x0, 0, z, 1, -90, "Carry" }, { come, x0, 0, z, 0, -90, "Carry" }, { set, -2.6, 0, z, 0, -90, "Carry" },
		{ set + 0.8, -2.6, 0, z, 0, -90, "Offer" }, { set + 2, kneel, 0, z, 0, -90, "Walk" }, { set + 2.8, kneel, 0, z, 0, -90, "Kneel" },
		{ eaten, kneel, 0, z, 0, -90, "Kneel" }, { eaten + 1.2, kneel, 0, z, 1, -90, "Kneel" } } })
	local lx = -1.6 + 1.1 * (i - 1)
	table.insert(rows, row("Flame" .. i, { 0.5, 0.7, 0.5 }, "Ball", "Flame", {
		{ 0, lx, 0.4, -1.2, 1 }, { come, lx, 0.4, -1.2, 0 }, { set + 0.8, lx, 0.4, -1.2, 0 }, { eaten, lx, 0.4, -1.2, 0 },
		{ eaten + 0.7, 3.4, 4.9, 0.2, 0 }, { eaten + 0.9, 3.4, 4.9, 0.2, 1 } }, { "Villager" .. i, come, set + 0.8 }))
end

-- The Abbot, larger than the villagers, waits hunched beside the bell, takes each flame to his mouth, straightens, and is
-- bowed to his knees as the chain settles.
table.insert(figures, { Name = "Abbot", Scale = 1.3, Tone = "Abbot", Keys = {
	{ 0, 4.4, 0, 1.0, 1, 90, "Hunch" }, { 1, 4.4, 0, 1.0, 0, 90, "Hunch" }, { 9.4, 4.4, 0, 1.0, 0, 90, "Hunch" },
	{ 10, 3.6, 0, 0.8, 0, 90, "Eat" }, { 14, 3.6, 0, 0.8, 0, 90, "Eat" }, { 15, 3.6, 0, 0.8, 0, 90, "Stand" },
	{ 24.5, 3.6, 0, 0.8, 0, 90, "Stand" }, { 26, 3.6, 0, 0.8, 1, 90, "Stand" } } }) -- he stands: his bow waits for a rigged elder (card, 20 Dec)

-- The veiled woman in a white blossom crown comes once the villagers are gone, walks up and lifts the chain over him.
table.insert(figures, { Name = "Woman", Scale = 1.1, Tone = "Veil", Keys = {
	{ 0, -10, 0, 1.6, 1, -90, "Stand" }, { 14.5, -10, 0, 1.6, 1, -90, "Stand" }, { 15.5, -10, 0, 1.6, 0, -90, "Walk" },
	{ 17.5, -0.2, 0, 1.6, 0, -90, "Walk" }, { 18, -0.2, 0, 1.6, 0, -90, "Stand" }, { 19, -0.2, 0, 1.6, 0, -90, "Lift" },
	{ 21.5, -0.2, 0, 1.6, 0, -90, "Lift" }, { 22.5, -0.2, 0, 1.6, 0, -90, "Stand" }, { 24.5, -0.2, 0, 1.6, 0, -90, "Stand" },
	{ 26, -0.2, 0, 1.6, 1, -90, "Stand" } } })
table.insert(rows, row("Crown", { 1.6, 0.4, 1.6 }, "Cylinder", "Crown", {
	{ 0, -10, 6.9, 1.6, 1 }, { 14.5, -10, 6.9, 1.6, 1 }, { 15.5, -10, 6.9, 1.6, 0 }, { 17.5, -0.2, 6.9, 1.6, 0 },
	{ 24.5, -0.2, 6.9, 1.6, 0 }, { 26, -0.2, 6.9, 1.6, 1 } }))

-- Three heavy links rise from her lifted hands, arc over the Abbot and settle across his shoulders.
local function link(i: number, over: { number }, rest: { number })
	table.insert(rows, row("Chain" .. i, { 0.7, 0.7, 1.5 }, "Ball", "Iron", {
		{ 0, -0.2, 8.4, 1.6, 1 }, { 19, -0.2, 8.4, 1.6, 1 }, { 19.5, -0.2 + 0.5 * i, 8.6, 1.6, 0 },
		{ 20.6, over[1], over[2], over[3], 0 }, { 21.6, rest[1], rest[2], rest[3], 0 },
		{ 24.5, rest[1], rest[2], rest[3], 0 }, { 26, rest[1], rest[2], rest[3], 1 } }))
end
link(1, { 1.6, 9.2, 0.8 }, { 2.9, 5.4, 0.4 })
link(2, { 2.4, 9.6, 0.8 }, { 3.6, 5.6, 0.8 })
link(3, { 3.2, 9.2, 0.8 }, { 4.3, 5.4, 1.2 })
Kit.Rows = rows
Kit.Figures = figures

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

-- A figure at time t: stage-local x, z, hidden (0..1), yaw in degrees and its joint rotations in degrees, each blended
-- linearly between the two keys around t (a pose eases into the next over the gap between keys).
function Kit.figureAt(f: Figure, t: number): (number, number, number, number, { [string]: { number } })
	local keys = f.Keys
	local a, b, u = keys[1], keys[1], 0
	if t >= keys[#keys][1] then
		a, b = keys[#keys], keys[#keys]
	elseif t > keys[1][1] then
		for i = 2, #keys do
			if t <= keys[i][1] then
				a, b = keys[i - 1], keys[i]
				u = if b[1] > a[1] then (t - a[1]) / (b[1] - a[1]) else 1
				break
			end
		end
	end
	u = u * u * (3 - 2 * u) -- ease in and out: no pose snaps
	local pa, pb = Kit.Poses[a[7]], Kit.Poses[b[7]]
	local joints: { [string]: { number } } = {}
	for _, pose in { pa, pb } do
		for name in pose do
			local ra, rb = pa[name] or { 0, 0, 0 }, pb[name] or { 0, 0, 0 }
			joints[name] = { ra[1] + (rb[1] - ra[1]) * u, ra[2] + (rb[2] - ra[2]) * u, ra[3] + (rb[3] - ra[3]) * u }
		end
	end
	local function mix(k: number): number return a[k] + (b[k] - a[k]) * u end
	return mix(2), mix(4), mix(5), mix(6), joints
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
