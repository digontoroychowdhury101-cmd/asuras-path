--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/ClearedGround
-- Expansion M5-01, "Cleared ground at the Warden's graves" (DESIGN.md section 10, template T5). Once a player has
-- beaten the Hollow-Bell Warden, his grave field is quiet for that player: a lit censer on a stone, a monk kneeling
-- towards the graves, a porter resting against his pack. A player who has not beaten him sees the field as it was.
-- Engine-free data. WorldService mirrors the session's cleared guard flags (world.minibosses, already saved) into the
-- read-only player attribute Kit.Attribute; Controllers/ClearedGround.client builds the scene on that player's client
-- only, near the player, once the Forest's ground is written. Nothing here is saved and nothing is solid.
-- tools/test_cleared_ground.luau checks the flag gate, the part cap, the ground and every keep-out.
--
-- Site frame: the scene's centre on the arena's edge, turned by Yaw (CFrame.Angles(0, yaw, 0)), local -Z facing the
-- Warden's spawn. Each group has its own frame: At (site-local x, z), Yaw added to the site's, and Floor (world Y) =
-- heightAt at the group's centre plus the written voxel lift (2). Every group's base parts sink Kit.Sink below the floor.

local Overworld = if script then require(script.Parent.Overworld) else require("./Overworld")

export type Row = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of ClearedGround.Colors
	Material: string, -- an Enum.Material name
	Shape: string?, -- "Ball" or "Cylinder"; a block when nil
	Light: boolean?, -- carries the scene's one steady PointLight (Kit.Light)
	Smoke: boolean?, -- carries a thin steady Smoke (Kit.Smoke), as the incense altars' censers do
}
export type Group = { Name: string, At: { number }, Yaw: number, Floor: number, Rows: { Row } }
export type Site = { X: number, Z: number, Yaw: number, Why: string }
export type Scene = {
	Id: string,
	Flag: string, -- the world.minibosses flag that shows it (the guard's Reward.Flag)
	Guard: string, -- the Overworld.Minibosses entry it stands beside
	Region: string,
	Fight: number, -- studs round the guard's spawn kept clear: no part stands within Fight + 2
	Site: Site,
	Groups: { Group },
}

local Kit = {}

Kit.Attribute = "AsuraGuardsCleared" -- on the player, set by WorldService: sorted, comma-joined cleared guard flags
Kit.MapRoot = "Map_Overworld" -- Overworld.Root: carries RegionReadySeconds_<region> once that region's ground is written
Kit.LogTag = "[ClearedGround]"
Kit.FloorLift = 2
Kit.Sink = 0.3
Kit.MaxParts = 60
Kit.MaxLights = 1
-- Client distances: built within Raise studs of the player, taken down past Drop.
Kit.Raise = 160
Kit.Drop = 200
Kit.Light = table.freeze({ Color = table.freeze({ 255, 150, 80 }), Range = 10, Brightness = 1.2, Shadows = false })
Kit.Smoke = table.freeze({ Size = 0.3, RiseVelocity = 1.5, Opacity = 0.06, Color = table.freeze({ 200, 196, 190 }) })

Kit.Colors = table.freeze({
	Robe = { 150, 104, 60 }, -- a faded ochre robe
	RobeDark = { 86, 60, 40 },
	Skin = { 188, 146, 112 },
	Hemp = { 164, 146, 112 },
	Indigo = { 66, 72, 92 },
	Straw = { 186, 158, 100 },
	Cloth = { 120, 100, 78 },
	Rope = { 146, 124, 88 },
	OldWood = { 96, 72, 50 },
	Granite = { 104, 100, 94 },
	Bronze = { 122, 92, 46 }, -- the incense altars' censer bronze
	AgedBronze = { 92, 64, 40 },
	Incense = { 112, 66, 46 },
	Ember = { 255, 140, 60 },
	Fruit = { 214, 128, 38 },
	Lacquer = { 58, 40, 32 },
	Sandal = { 74, 58, 42 },
	Clay = { 150, 112, 82 },
})

local CENSER: { Row } = {
	{ Name = "CenserStone", Size = { 2.4, 1.4, 2 }, At = { 0, 0.4, 0 }, Color = "Granite", Material = "Slate" },
	{ Name = "CenserBowl", Size = { 0.7, 1.2, 1.2 }, At = { 0, 1.45, 0 }, Turn = { 0, 0, 90 }, Color = "Bronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "CenserLip", Size = { 0.12, 1.4, 1.4 }, At = { 0, 1.8, 0 }, Turn = { 0, 0, 90 }, Color = "Bronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "IncenseA", Size = { 0.07, 1.1, 0.07 }, At = { -0.18, 2.3, 0.05 }, Turn = { 0, 0, 6 }, Color = "Incense", Material = "Wood" },
	{ Name = "IncenseB", Size = { 0.07, 1.2, 0.07 }, At = { 0.02, 2.35, -0.1 }, Color = "Incense", Material = "Wood" },
	{ Name = "IncenseC", Size = { 0.07, 1, 0.07 }, At = { 0.2, 2.25, 0.1 }, Turn = { 0, 0, -7 }, Color = "Incense", Material = "Wood" },
	{ Name = "Ember", Size = { 0.1, 0.1, 0.1 }, At = { 0.02, 2.98, -0.1 }, Color = "Ember", Material = "SmoothPlastic", Shape = "Ball", Light = true, Smoke = true },
	{ Name = "OfferingA", Size = { 0.38, 0.38, 0.38 }, At = { 0.8, 1.29, -0.45 }, Color = "Fruit", Material = "SmoothPlastic", Shape = "Ball" },
	{ Name = "OfferingB", Size = { 0.38, 0.38, 0.38 }, At = { 0.75, 1.29, 0 }, Color = "Fruit", Material = "SmoothPlastic", Shape = "Ball" },
	{ Name = "OfferingCup", Size = { 0.3, 0.35, 0.35 }, At = { -0.8, 1.25, -0.4 }, Turn = { 0, 0, 90 }, Color = "Clay", Material = "SmoothPlastic", Shape = "Cylinder" },
}

-- Kneeling on his heels, bowed, palms together, facing the graves; his staff laid beside him and his bowl at his knee.
local MONK: { Row } = {
	{ Name = "MonkShins", Size = { 1.6, 0.6, 1.9 }, At = { 0, 0, 0.25 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkLap", Size = { 1.6, 0.6, 1.4 }, At = { 0, 0.55, -0.05 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkTorso", Size = { 1.45, 1.7, 0.9 }, At = { 0, 1.65, 0.3 }, Turn = { -12, 0, 0 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkSash", Size = { 1.5, 0.25, 0.95 }, At = { 0, 1.05, 0.43 }, Turn = { -12, 0, 0 }, Color = "RobeDark", Material = "Fabric" },
	{ Name = "MonkHead", Size = { 0.85, 0.85, 0.85 }, At = { 0, 2.9, 0.02 }, Color = "Skin", Material = "SmoothPlastic", Shape = "Ball" },
	{ Name = "MonkArmL", Size = { 0.42, 1.1, 0.5 }, At = { -0.88, 1.9, 0.2 }, Turn = { -30, 0, 0 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkArmR", Size = { 0.42, 1.1, 0.5 }, At = { 0.88, 1.9, 0.2 }, Turn = { -30, 0, 0 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkForearmL", Size = { 0.4, 0.4, 0.95 }, At = { -0.42, 1.68, -0.38 }, Turn = { 0, -35, 0 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkForearmR", Size = { 0.4, 0.4, 0.95 }, At = { 0.42, 1.68, -0.38 }, Turn = { 0, 35, 0 }, Color = "Robe", Material = "Fabric" },
	{ Name = "MonkHands", Size = { 0.28, 0.6, 0.3 }, At = { 0, 1.95, -0.72 }, Color = "Skin", Material = "SmoothPlastic" },
	{ Name = "MonkStaff", Size = { 0.16, 0.16, 5.2 }, At = { 1.45, -0.2, 0 }, Turn = { 0, 6, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "MonkBowl", Size = { 0.4, 0.8, 0.8 }, At = { -1.25, -0.1, -0.4 }, Turn = { 0, 0, 90 }, Color = "Lacquer", Material = "SmoothPlastic", Shape = "Cylinder" },
}

-- Sitting on the ground, legs out, leaning back on his roped bundle and its carrying frame; hat off, stick against the pack.
local PORTER: { Row } = {
	{ Name = "PackBundle", Size = { 2.4, 2, 1.5 }, At = { 0, 0.7, 1.55 }, Color = "Cloth", Material = "Fabric" },
	{ Name = "PackRopeLow", Size = { 2.5, 0.16, 1.6 }, At = { 0, 0.25, 1.55 }, Color = "Rope", Material = "Fabric" },
	{ Name = "PackRopeHigh", Size = { 2.5, 0.16, 1.6 }, At = { 0, 1.25, 1.55 }, Color = "Rope", Material = "Fabric" },
	{ Name = "PackRailL", Size = { 0.25, 3.8, 0.25 }, At = { -1, 1.5, 2.45 }, Turn = { 10, 0, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "PackRailR", Size = { 0.25, 3.8, 0.25 }, At = { 1, 1.5, 2.45 }, Turn = { 10, 0, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "PackCrossbar", Size = { 2.3, 0.2, 0.2 }, At = { 0, 2.9, 2.7 }, Color = "OldWood", Material = "Wood" },
	{ Name = "PorterSeat", Size = { 1.5, 0.6, 1.2 }, At = { 0, 0, 0.3 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "PorterLegL", Size = { 0.55, 0.55, 2 }, At = { -0.4, -0.02, -1.2 }, Turn = { 0, 6, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "PorterLegR", Size = { 0.55, 0.55, 2 }, At = { 0.42, -0.02, -1.15 }, Turn = { 0, -10, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "PorterFootL", Size = { 0.5, 0.6, 0.35 }, At = { -0.51, 0.2, -2.33 }, Turn = { 0, 6, 0 }, Color = "Sandal", Material = "Wood" },
	{ Name = "PorterFootR", Size = { 0.5, 0.6, 0.35 }, At = { 0.6, 0.2, -2.27 }, Turn = { 0, -10, 0 }, Color = "Sandal", Material = "Wood" },
	{ Name = "PorterTorso", Size = { 1.5, 1.8, 0.85 }, At = { 0, 1.2, 0.45 }, Turn = { 18, 0, 0 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "PorterHead", Size = { 0.85, 0.85, 0.85 }, At = { 0, 2.45, 0.85 }, Color = "Skin", Material = "SmoothPlastic", Shape = "Ball" },
	{ Name = "PorterHeadband", Size = { 0.18, 0.9, 0.9 }, At = { 0, 2.6, 0.86 }, Turn = { 0, 0, 90 }, Color = "Indigo", Material = "Fabric", Shape = "Cylinder" },
	{ Name = "PorterArmL", Size = { 0.42, 1.1, 0.45 }, At = { -0.92, 1.35, 0.55 }, Turn = { 25, 0, 0 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "PorterArmR", Size = { 0.42, 1.1, 0.45 }, At = { 0.92, 1.35, 0.55 }, Turn = { 25, 0, 0 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "PorterForearmL", Size = { 0.4, 0.38, 1 }, At = { -0.62, 0.45, -0.17 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "PorterForearmR", Size = { 0.4, 0.38, 1 }, At = { 0.64, 0.45, -0.17 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "PorterHatBrim", Size = { 0.12, 1.9, 1.9 }, At = { 1.7, -0.22, -0.6 }, Turn = { 0, 0, 90 }, Color = "Straw", Material = "Fabric", Shape = "Cylinder" },
	{ Name = "PorterHatCrown", Size = { 0.45, 0.8, 0.8 }, At = { 1.7, 0.1, -0.6 }, Turn = { 0, 0, 90 }, Color = "Straw", Material = "Fabric", Shape = "Cylinder" },
	{ Name = "PorterStick", Size = { 0.18, 4.4, 0.18 }, At = { 1.45, 1.9, 1.75 }, Turn = { 0, 0, 14 }, Color = "OldWood", Material = "Wood" },
}

local function freezeRows(rows: { Row }): { Row }
	for _, row in rows do
		table.freeze(row)
	end
	return table.freeze(rows)
end

local TOMB_CENSER: { Row } = {
	{ Name = "CenserStone", Size = { 2.15, 0.55, 1.65 }, At = { 0, 0.12, 0 }, Color = "Granite", Material = "Slate" },
	{ Name = "CenserFoot", Size = { 0.22, 0.66, 0.66 }, At = { 0, 0.5, 0 }, Turn = { 0, 0, 90 }, Color = "Bronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "CenserBowl", Size = { 0.43, 1.04, 1.04 }, At = { 0, 0.78, 0 }, Turn = { 0, 0, 90 }, Color = "Bronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "CenserRim", Size = { 0.09, 1.16, 1.16 }, At = { 0, 1, 0 }, Turn = { 0, 0, 90 }, Color = "Bronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "CenserAsh", Size = { 0.03, 0.84, 0.84 }, At = { 0, 1.05, 0 }, Turn = { 0, 0, 90 }, Color = "Lacquer", Material = "Slate", Shape = "Cylinder" },
	{ Name = "CenserIncenseA", Size = { 0.06, 0.68, 0.06 }, At = { -0.1, 1.4, 0 }, Turn = { -7, 0, 6 }, Color = "Incense", Material = "Wood" },
	{ Name = "CenserIncenseB", Size = { 0.06, 0.56, 0.06 }, At = { 0.1, 1.34, -0.08 }, Turn = { 4, 0, -8 }, Color = "Incense", Material = "Wood" },
	{ Name = "CenserEmber", Size = { 0.105, 0.105, 0.105 }, At = { -0.136, 1.74, -0.041 }, Color = "Ember", Material = "SmoothPlastic", Shape = "Ball", Light = true },
}

-- Kneeling back on his heels, as the monk does, facing local -Z. Every limb is a box turned about X only, with its two
-- ends on its two joints and the next limb starting on the same joint: hip (0.38, 0.45, 0.3) to knee (0.38, -0.075,
-- -0.75) for the thigh, knee to ankle along the ground for the shin, the boot flat behind the ankle, shoulder
-- (0.72, 2, 0.05) to elbow (0.72, 1.15, 0) to wrist (0.72, 0.62, -0.55) for the arm. Left and right limbs have
-- equal sizes, nothing is scaled, and knee, shin and boot bottoms sit at -Kit.Sink like the monk's shins.
local DIGGER: { Row } = {
	{ Name = "DiggerSeat", Size = { 1.18, 0.6, 0.72 }, At = { 0, 0.5, 0.3 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerTorso", Size = { 1.23, 1.53, 0.7 }, At = { 0, 1.45, 0.15 }, Turn = { -11.3, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerSash", Size = { 1.28, 0.2, 0.77 }, At = { 0, 0.95, 0.25 }, Turn = { -11.3, 0, 0 }, Color = "RobeDark", Material = "Fabric" },
	{ Name = "DiggerNeck", Size = { 0.34, 0.43, 0.34 }, At = { 0, 2.41, -0.05 }, Turn = { -13.5, 0, 0 }, Color = "Skin", Material = "SmoothPlastic" },
	{ Name = "DiggerHood", Size = { 0.83, 0.92, 0.82 }, At = { 0, 3, -0.05 }, Color = "Indigo", Material = "Fabric", Shape = "Ball" },
	{ Name = "DiggerFace", Size = { 0.63, 0.69, 0.55 }, At = { 0, 2.95, -0.3 }, Color = "Skin", Material = "SmoothPlastic", Shape = "Ball" },
	{ Name = "DiggerThighL", Size = { 0.5, 1.174, 0.5 }, At = { -0.38, 0.188, -0.225 }, Turn = { 63.4, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerThighR", Size = { 0.5, 1.174, 0.5 }, At = { 0.38, 0.188, -0.225 }, Turn = { 63.4, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerKneeL", Size = { 0.45, 0.45, 0.45 }, At = { -0.38, -0.075, -0.75 }, Color = "Indigo", Material = "Fabric", Shape = "Ball" },
	{ Name = "DiggerKneeR", Size = { 0.45, 0.45, 0.45 }, At = { 0.38, -0.075, -0.75 }, Color = "Indigo", Material = "Fabric", Shape = "Ball" },
	{ Name = "DiggerShinL", Size = { 0.42, 0.45, 1.2 }, At = { -0.38, -0.075, -0.15 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerShinR", Size = { 0.42, 0.45, 1.2 }, At = { 0.38, -0.075, -0.15 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerBootL", Size = { 0.46, 0.26, 0.6 }, At = { -0.38, -0.17, 0.75 }, Color = "Sandal", Material = "SmoothPlastic" },
	{ Name = "DiggerBootR", Size = { 0.46, 0.26, 0.6 }, At = { 0.38, -0.17, 0.75 }, Color = "Sandal", Material = "SmoothPlastic" },
	{ Name = "DiggerSleeveL", Size = { 0.44, 0.85, 0.44 }, At = { -0.72, 1.575, 0.025 }, Turn = { 3.4, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerSleeveR", Size = { 0.44, 0.85, 0.44 }, At = { 0.72, 1.575, 0.025 }, Turn = { 3.4, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerForearmL", Size = { 0.36, 0.764, 0.37 }, At = { -0.72, 0.885, -0.275 }, Turn = { 46.1, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerForearmR", Size = { 0.36, 0.764, 0.37 }, At = { 0.72, 0.885, -0.275 }, Turn = { 46.1, 0, 0 }, Color = "Indigo", Material = "Fabric" },
	{ Name = "DiggerHandL", Size = { 0.25, 0.34, 0.24 }, At = { -0.72, 0.5, -0.672 }, Turn = { 46.1, 0, 0 }, Color = "Skin", Material = "SmoothPlastic" },
	{ Name = "DiggerHandR", Size = { 0.25, 0.34, 0.24 }, At = { 0.72, 0.5, -0.672 }, Turn = { 46.1, 0, 0 }, Color = "Skin", Material = "SmoothPlastic" },
	{ Name = "FoldedCloth", Size = { 1.55, 0.16, 0.54 }, At = { 0, 0.34, -0.66 }, Color = "Hemp", Material = "Fabric" },
	{ Name = "ClothFold", Size = { 1.45, 0.09, 0.41 }, At = { 0, 0.465, -0.66 }, Color = "Straw", Material = "Fabric" },
}

local SPADE: { Row } = {
	{ Name = "SpadePost", Size = { 0.48, 3.2, 0.48 }, At = { 0, 1.48, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "SpadeBlade", Size = { 0.74, 0.53, 0.16 }, At = { 0.9, 0.34, -0.16 }, Turn = { 0, 0, 14.5 }, Color = "Granite", Material = "Metal" },
	{ Name = "SpadeSocket", Size = { 0.23, 0.38, 0.22 }, At = { 0.82, 0.62, -0.16 }, Turn = { 0, 0, 14.5 }, Color = "Granite", Material = "Metal" },
	{ Name = "SpadeHaft", Size = { 0.15, 2.45, 0.15 }, At = { 0.54, 1.69, -0.16 }, Turn = { 0, 0, 14.5 }, Color = "OldWood", Material = "Wood" },
	{ Name = "SpadeGrip", Size = { 0.45, 0.14, 0.16 }, At = { 0.23, 2.88, -0.16 }, Turn = { 0, 0, 14.5 }, Color = "OldWood", Material = "Wood" },
}

function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

local TOMB_SITE: Site = table.freeze({
	X = -9080.6,
	Z = -3940.7,
	Yaw = 155,
	Why = "The flat shelf just south of the forecourt pad, the nearest level ground outside it, turned to face the camp",
})

local function tombGroup(name: string, x: number, z: number, yaw: number, rows: { Row }): Group
	local worldX, worldZ = Kit.toWorld(TOMB_SITE, x, z)
	return table.freeze({
		Name = name,
		At = table.freeze({ x, z }),
		Yaw = yaw,
		Floor = Overworld.heightAt(worldX, worldZ) + Kit.FloorLift,
		Rows = freezeRows(rows),
	})
end

local BELL_SITE: Site = table.freeze({
	X = -2920,
	Z = -1928,
	Yaw = 8,
	Why = "The level shoulder across the Terrace approach from the Hermit's road, clear of the pavilion and the road watch",
})

local TERRACE_BELL: { Row } = {
	{ Name = "FootingL", Size = { 1.65, 0.6, 1.65 }, At = { -3.35, 0, 0 }, Color = "Granite", Material = "Slate" },
	{ Name = "FootingR", Size = { 1.65, 0.6, 1.65 }, At = { 3.35, 0, 0 }, Color = "Granite", Material = "Slate" },
	{ Name = "PostL", Size = { 0.82, 7.1, 0.9 }, At = { -3.35, 3.85, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "PostR", Size = { 0.82, 7.1, 0.9 }, At = { 3.35, 3.85, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "Beam", Size = { 8.4, 0.8, 1.06 }, At = { 0, 7.7, 0 }, Color = "OldWood", Material = "Wood" },
	{ Name = "BellHanger", Size = { 1.25, 0.43, 0.43 }, At = { 0, 6.75, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellCrown", Size = { 0.25, 1.18, 1.18 }, At = { 0, 6.1, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellShoulder", Size = { 0.28, 1.63, 1.63 }, At = { 0, 5.88, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellShoulderFlare", Size = { 0.34, 1.98, 1.98 }, At = { 0, 5.6, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellBody", Size = { 0.9, 2.16, 2.16 }, At = { 0, 5.02, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellSkirtTop", Size = { 0.45, 2.32, 2.32 }, At = { 0, 4.36, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellSkirt", Size = { 0.34, 2.59, 2.59 }, At = { 0, 3.98, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellSoundBow", Size = { 0.32, 3.04, 3.04 }, At = { 0, 3.67, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellClapperStem", Size = { 0.8, 0.14, 0.14 }, At = { 0, 3.53, 0 }, Turn = { 0, 0, 90 }, Color = "AgedBronze", Material = "Metal", Shape = "Cylinder" },
	{ Name = "BellClapper", Size = { 0.43, 0.43, 0.43 }, At = { 0, 3.13, 0 }, Color = "AgedBronze", Material = "Metal", Shape = "Ball" },
	{ Name = "RopeFromHanger", Size = { 1.6, 0.11, 0.11 }, At = { 0.96, 7.07, -0.21 }, Turn = { 0, 6.5, -2.2 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeAcrossBeam", Size = { 1.64, 0.11, 0.11 }, At = { 2.55, 7.17, -0.395 }, Turn = { 0, 6.8, 9.2 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeLead", Size = { 0.11, 3.55, 0.11 }, At = { 3.35, 5.55, -0.49 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeWrapLow", Size = { 0.97, 0.11, 1.04 }, At = { 3.35, 3.67, 0 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeWrap", Size = { 0.98, 0.11, 1.05 }, At = { 3.35, 3.8, 0 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeWrapHigh", Size = { 0.97, 0.11, 1.04 }, At = { 3.35, 3.93, 0 }, Color = "Rope", Material = "Fabric" },
	{ Name = "RopeKnot", Size = { 0.26, 0.26, 0.26 }, At = { 3.58, 3.8, -0.55 }, Color = "Rope", Material = "Fabric", Shape = "Ball" },
	{ Name = "RopeTail", Size = { 0.11, 0.55, 0.11 }, At = { 3.61, 3.52, -0.53 }, Turn = { 4, 0, 6 }, Color = "Rope", Material = "Fabric" },
}

-- Overlap the rim segments so the mouth stays open around the clapper without gaps through the lip.
for i = 1, 16 do
	local yaw = (i - 1) * 360 / 16
	local angle = math.rad(yaw)
	table.insert(TERRACE_BELL, {
		Name = "BellRim" .. i,
		Size = { 0.63, 0.31, 0.24 },
		At = { 1.4 * math.sin(angle), 3.365, 1.4 * math.cos(angle) },
		Turn = { 0, yaw, 0 },
		Color = "AgedBronze",
		Material = "Metal",
	})
end

Kit.Scenes = table.freeze({
	table.freeze({
		Id = "WardenGraves",
		Flag = "HollowBellWarden",
		Guard = "HollowBellWarden",
		Region = "Forest",
		Fight = 25, -- the Warden's held fighting ground (Overworld: hold(...HollowBellWarden.Placement, 25, 70))
		Site = table.freeze({ X = -3073.9, Z = -2089.9, Yaw = 205,
			Why = "The grave field's edge on the side away from the roads, 33 studs from the Warden's spawn, between a grave lantern and the reeds" }),
		Groups = table.freeze({
			table.freeze({ Name = "Censer", At = table.freeze({ 0, -2.4 }), Yaw = 0, Floor = 142.53, Rows = freezeRows(CENSER) }),
			table.freeze({ Name = "Monk", At = table.freeze({ 0, 0.6 }), Yaw = 0, Floor = 142.42, Rows = freezeRows(MONK) }),
			table.freeze({ Name = "Porter", At = table.freeze({ -6, 1.8 }), Yaw = -30, Floor = 142.16, Rows = freezeRows(PORTER) }),
		}),
	}),
	table.freeze({
		Id = "TombCamp",
		Flag = "GraveRobberCaptain",
		Guard = "GraveRobberCaptain",
		Region = "AridBasin",
		Fight = 60, -- the captain's leash in WorldDefinitions
		Site = TOMB_SITE,
		Groups = table.freeze({
			tombGroup("Censer", -2.3, -1.5, 0, TOMB_CENSER),
			tombGroup("Gravedigger", 0.4, 0.3, 56, DIGGER),
			tombGroup("Spade", 2.6, 0.65, -10, SPADE),
		}),
	}),
	table.freeze({
		Id = "TerraceBell",
		Flag = "HollowBellWarden",
		Guard = "HollowBellWarden",
		Region = "Forest",
		Fight = 25,
		Site = BELL_SITE,
		Groups = table.freeze({
			table.freeze({
				Name = "BellFrame",
				At = table.freeze({ 0, 0 }),
				Yaw = 0,
				Floor = Overworld.heightAt(BELL_SITE.X, BELL_SITE.Z) + Kit.FloorLift,
				Rows = freezeRows(TERRACE_BELL),
			}),
		}),
	}),
} :: { Scene })

function Kit.byId(id: string): Scene?
	for _, scene in Kit.Scenes do
		if scene.Id == id then
			return scene
		end
	end
	return nil
end

-- The set of flags in a Kit.Attribute value (nil or "" before the session publishes).
function Kit.parseCleared(raw: any): { [string]: boolean }
	local cleared: { [string]: boolean } = {}
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			cleared[id] = true
		end
	end
	return cleared
end

function Kit.shown(scene: Scene, cleared: { [string]: boolean }): boolean
	return cleared[scene.Flag] == true
end

function Kit.partCount(scene: Scene): number
	local n = 0
	for _, group in scene.Groups do
		n += #group.Rows
	end
	return n
end

-- A group's world centre (x, z) and its facing (degrees, CFrame.Angles(0, yaw, 0)).
function Kit.groupAt(scene: Scene, group: Group): (number, number, number)
	local x, z = Kit.toWorld(scene.Site, group.At[1], group.At[2])
	return x, z, scene.Site.Yaw + group.Yaw
end

return table.freeze(Kit)
