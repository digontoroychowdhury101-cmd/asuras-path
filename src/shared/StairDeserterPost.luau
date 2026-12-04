--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/StairDeserterPost
-- Expansion M1-05: stair deserters and Quartermaster Seln at the Pass Foot guard post shoulder on the Ashen Stair
-- (southwest of BiomeDressing Climb_GuardPost_PassFoot at (-8244, 313.79, -4838)).
-- Engine-free data: the post frame, its props (stone toll plinth, iron-bound toll box with open lid and garrison
-- ledger, brass coin stacks and one stray under the hinge, steady iron watch lamp, weathered garrison notice post,
-- supply crates and a cold watch ring), its sounds, the crew's homes and the toll book text.
-- The server builds it (Services/StairDeserterPostService); tools/test_stair_deserters.luau checks the frame
-- against the built guard post, the budget, the ground under every prop, the clearance from every site and the
-- room to fight.
--
-- Frame: the toll box's centre at heightAt, yaw 0 (local +Z runs north, local +X east). The quartermaster waits
-- uphill of the box with a deserter on either hand; an approaching player comes up the shoulder from the south.

export type Prop = {
	Name: string,
	Size: { number },
	At: { number }, -- local x, height of centre above anchor surface, local z
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Anchor: { number }?, -- optional local { x, z } where ground is sampled (keeps multi-part assemblies level)
	Color: string, -- a key of StairDeserterPost.Colors
	Material: string, -- an Enum.Material name
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?, -- collides when true
	Transparency: number?,
}
export type Home = { Spawn: string, Mob: string, At: { number }, Yaw: number, Radius: number }
export type PostSound = { Name: string, Key: string, On: string, Volume: number, Reach: number }

local Post = {}

Post.Id = "StairDeserterPost"
Post.GuardPost = "Climb_GuardPost_PassFoot"
Post.Region = "MountainAscent"
Post.Frame = table.freeze({ X = -8276, Z = -4814, Y = 300.077247, Yaw = 0 })
-- The toll box's solid stone base: its centre in the post frame and a circle that holds the plinth (5.0 by 3.3).
Post.Box = table.freeze({ At = table.freeze({ 0, 0 }), Radius = 2.995 })
Post.FloorLift = 2
Post.MinNormalY = 0.85
-- Card budget (M1-05 acceptance 5, matching M1-03 and M1-04).
Post.MaxParts = 250
Post.MaxSounds = 4
-- Raised while a player is within Activate studs of MountainAscent's box, and removed after UnloadAfter seconds empty.
Post.Activate = 1000
Post.UnloadAfter = 60

Post.Captain = "DeserterQuartermaster"
Post.Flag = "DeserterQuartermaster" -- world.minibosses: the toll book opens once this is set
Post.Discovery = "StairTollLedger" -- world.discoveries: set by the first reading; pays nothing
Post.LedgerPart = "TollLedger"
Post.PromptText = "Garrison toll ledger"
Post.ReadDistance = 10

-- Homes in the post frame; Overworld.Minibosses.DeserterQuartermaster holds the same spots in world space.
-- Quartermaster Seln holds the shoulder beside the toll box, with a deserter uphill on either side.
Post.Homes = table.freeze({
	{ Spawn = "MA_Stair_Quartermaster", Mob = "DeserterQuartermaster", At = { 4, 8 }, Yaw = 112, Radius = 3 },
	{ Spawn = "MA_Stair_Deserter_A", Mob = "StairDeserter", At = { -4, 16 }, Yaw = 105, Radius = 3 },
	{ Spawn = "MA_Stair_Deserter_B", Mob = "StairDeserter", At = { 10, 14 }, Yaw = 128, Radius = 3 },
} :: { Home })

Post.Colors = table.freeze({
	Stone = { 76, 78, 82 },
	SlateDark = { 58, 60, 64 },
	Wood = { 85, 63, 42 },
	OldWood = { 70, 52, 36 },
	Plank = { 104, 78, 52 },
	Iron = { 55, 57, 60 },
	Brass = { 154, 118, 60 },
	Cloth = { 132, 118, 96 },
	Banner = { 116, 48, 42 },
	Wool = { 86, 78, 72 },
	Leather = { 74, 52, 38 },
	Cord = { 98, 82, 58 },
	Parchment = { 218, 200, 158 },
	Wax = { 134, 46, 38 },
	Ink = { 34, 34, 38 },
	Ash = { 72, 70, 68 },
	Char = { 38, 36, 35 },
	Chalk = { 210, 208, 200 },
	LampGlow = { 235, 174, 92 },
} :: { [string]: { number } })

local function prop(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Prop
end

local BOX_ANCHOR = table.freeze({ 0, 0 })
local WAYPOST_ANCHOR = table.freeze({ -5.5, 1.0 })
local CAMP_ANCHOR = table.freeze({ -7.0, -2.0 })

local function anchored(anchor: { number }, name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	local merged: { [string]: any } = { Anchor = anchor }
	for key, value in extra or {} do
		merged[key] = value
	end
	return prop(name, size, at, color, material, merged)
end
local function box(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	return anchored(BOX_ANCHOR, name, size, at, color, material, extra)
end
local function way(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	return anchored(WAYPOST_ANCHOR, name, size, at, color, material, extra)
end
local function camp(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	return anchored(CAMP_ANCHOR, name, size, at, color, material, extra)
end

local SOLID = { Solid = true }
local function solid(turn: { number }?): { [string]: any }
	return { Solid = true, Turn = turn }
end
local function turned(turn: { number }, more: { [string]: any }?): { [string]: any }
	local extra: { [string]: any } = { Turn = turn }
	for key, value in more or {} do
		extra[key] = value
	end
	return extra
end
local UPRIGHT = { 0, 0, 90 } -- Cylinder axis is local X; this stands it upright

Post.Props = table.freeze({
	-- 1. Dressed slate plinth sunk into the Pass Foot shoulder (it reaches below the anchor so the downhill edge never
	-- floats), the iron-bound garrison toll box with its lid propped open, the ledger, brass coins (one stray under
	-- the hinge) and the single steady iron watch lamp.
	box("StoneSeat", { 5.0, 2.6, 3.3 }, { 0, -0.2, 0 }, "Stone", "Slate", SOLID),
	box("StoneCap", { 5.0, 0.14, 3.3 }, { 0, 1.07, 0 }, "SlateDark", "Slate"),
	box("PlinthCornerFL", { 0.42, 0.18, 0.42 }, { -2.28, 1.12, 1.44 }, "Iron", "Metal"),
	box("PlinthCornerFR", { 0.42, 0.18, 0.42 }, { 2.28, 1.12, 1.44 }, "Iron", "Metal"),
	box("PlinthCornerBL", { 0.42, 0.18, 0.42 }, { -2.28, 1.12, -1.44 }, "Iron", "Metal"),
	box("PlinthCornerBR", { 0.42, 0.18, 0.42 }, { 2.28, 1.12, -1.44 }, "Iron", "Metal"),

	-- Iron-bound toll box resting on the left side of the plinth.
	box("TollBoxBottom", { 3.2, 0.28, 1.8 }, { -0.45, 1.24, 0 }, "Wood", "Wood"),
	box("BoxFront", { 3.2, 0.42, 0.14 }, { -0.45, 1.52, 0.83 }, "Plank", "WoodPlanks"),
	box("BoxBack", { 3.2, 0.46, 0.14 }, { -0.45, 1.54, -0.83 }, "Plank", "WoodPlanks"),
	box("BoxLeft", { 0.14, 0.42, 1.52 }, { -1.98, 1.52, 0 }, "Plank", "WoodPlanks"),
	box("BoxRight", { 0.14, 0.42, 1.52 }, { 1.08, 1.52, 0 }, "Plank", "WoodPlanks"),
	box("BoxStrapFL", { 0.18, 0.46, 0.18 }, { -2.01, 1.52, 0.86 }, "Iron", "Metal"),
	box("BoxStrapFR", { 0.18, 0.46, 0.18 }, { 1.11, 1.52, 0.86 }, "Iron", "Metal"),
	box("BoxStrapBL", { 0.18, 0.46, 0.18 }, { -2.01, 1.54, -0.86 }, "Iron", "Metal"),
	box("BoxStrapBR", { 0.18, 0.46, 0.18 }, { 1.11, 1.54, -0.86 }, "Iron", "Metal"),
	box("BoxFrontBand", { 3.24, 0.08, 0.06 }, { -0.45, 1.38, 0.91 }, "Iron", "Metal"),
	box("BoxBackBand", { 3.24, 0.08, 0.06 }, { -0.45, 1.38, -0.91 }, "Iron", "Metal"),
	box("SideHandleLeft", { 0.1, 0.1, 0.56 }, { -2.08, 1.54, 0 }, "Iron", "Metal"),
	box("SideHandleRight", { 0.1, 0.1, 0.56 }, { 1.18, 1.54, 0 }, "Iron", "Metal"),
	box("TollBoxLid", { 3.24, 0.16, 1.76 }, { -0.45, 2.50, -0.96 }, "Wood", "WoodPlanks", turned({ 81, 0, 0 })),
	box("LidStrapLeft", { 0.16, 0.19, 1.78 }, { -1.56, 2.50, -0.96 }, "Iron", "Metal", turned({ 81, 0, 0 })),
	box("LidStrapRight", { 0.16, 0.19, 1.78 }, { 0.66, 2.50, -0.96 }, "Iron", "Metal", turned({ 81, 0, 0 })),
	box("LeftHinge", { 0.22, 0.22, 0.26 }, { -1.56, 1.77, -0.89 }, "Iron", "Metal"),
	box("RightHinge", { 0.22, 0.22, 0.26 }, { 0.66, 1.77, -0.89 }, "Iron", "Metal"),
	box("Hasp", { 0.28, 0.37, 0.12 }, { -0.45, 1.50, 0.94 }, "Iron", "Metal"),
	box("LockStaple", { 0.14, 0.14, 0.14 }, { -0.45, 1.38, 0.96 }, "Iron", "Metal"),
	box("Padlock", { 0.28, 0.32, 0.14 }, { -0.45, 1.24, 1.14 }, "Iron", "Metal", turned({ 12, 18, 0 })),
	box("CoinDivider", { 0.10, 0.34, 1.50 }, { 0.22, 1.52, 0 }, "OldWood", "Wood"),

	-- Readable garrison toll ledger, ink pot, reed pen, wax weight and brass coin stacks.
	box("LedgerCover", { 1.52, 0.06, 1.02 }, { -0.78, 1.44, 0.04 }, "Leather", "Fabric", turned({ 0, -7, 0 })),
	box("LedgerSpine", { 0.10, 0.14, 1.02 }, { -1.52, 1.49, -0.05 }, "Leather", "Fabric", turned({ 0, -7, 0 })),
	box("TollLedger", { 1.40, 0.12, 0.92 }, { -0.76, 1.53, 0.05 }, "Parchment", "SmoothPlastic", turned({ 0, -7, 0 })),
	box("LedgerMarker", { 0.08, 0.03, 0.62 }, { -0.30, 1.60, 0.24 }, "Banner", "Fabric", turned({ 0, -14, 0 })),
	box("InkPot", { 0.28, 0.26, 0.26 }, { -1.56, 1.52, 0.46 }, "Ink", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("InkPotRim", { 0.06, 0.20, 0.20 }, { -1.56, 1.67, 0.46 }, "SlateDark", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("TallyReed", { 0.06, 0.06, 0.88 }, { -0.22, 1.61, -0.20 }, "OldWood", "Wood", turned({ 0, 26, 0 })),
	box("WaxWeight", { 0.24, 0.14, 0.24 }, { -1.24, 1.64, -0.28 }, "Wax", "SmoothPlastic", turned({ 0, 14, 0 })),
	box("CoinStackA", { 0.24, 0.26, 0.26 }, { 0.56, 1.50, 0.34 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("CoinStackB", { 0.20, 0.26, 0.26 }, { 0.84, 1.48, 0.28 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("CoinStackC", { 0.30, 0.26, 0.26 }, { 0.66, 1.53, -0.08 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("LooseCoinA", { 0.06, 0.26, 0.26 }, { 0.46, 1.41, -0.34 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("LooseCoinB", { 0.06, 0.26, 0.26 }, { 0.88, 1.41, -0.24 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("HingeCoin", { 0.08, 0.27, 0.27 }, { 0.74, 1.43, -0.61 }, "Brass", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),

	-- Steady garrison watch lamp on the right end of the stone plinth (carries the single steady PointLight and LampBurning sound).
	box("LampBase", { 0.66, 0.16, 0.66 }, { 1.82, 1.22, 0.20 }, "Iron", "Metal"),
	box("LampStrutFL", { 0.06, 0.58, 0.06 }, { 1.60, 1.58, 0.42 }, "Iron", "Metal"),
	box("LampStrutFR", { 0.06, 0.58, 0.06 }, { 2.04, 1.58, 0.42 }, "Iron", "Metal"),
	box("LampStrutBL", { 0.06, 0.58, 0.06 }, { 1.60, 1.58, -0.02 }, "Iron", "Metal"),
	box("LampStrutBR", { 0.06, 0.58, 0.06 }, { 2.04, 1.58, -0.02 }, "Iron", "Metal"),
	box("LampGlass", { 0.41, 0.55, 0.41 }, { 1.82, 1.57, 0.20 }, "LampGlow", "Glass", { Transparency = 0.3 }),
	box("LampWick", { 0.14, 0.18, 0.14 }, { 1.82, 1.44, 0.20 }, "LampGlow", "SmoothPlastic"),
	box("LampCap", { 0.62, 0.16, 0.62 }, { 1.82, 1.91, 0.20 }, "Iron", "Metal"),
	box("LampChimney", { 0.24, 0.22, 0.24 }, { 1.82, 2.09, 0.20 }, "Iron", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	box("LampRing", { 0.20, 0.06, 0.20 }, { 1.82, 2.24, 0.20 }, "Iron", "Metal"),
	box("TallySlate", { 0.88, 0.06, 0.64 }, { 1.72, 1.18, -0.82 }, "SlateDark", "Slate", turned({ 0, 16, 0 })),
	box("ChalkStub", { 0.08, 0.08, 0.28 }, { 1.92, 1.24, -0.68 }, "Chalk", "SmoothPlastic", turned({ 0, -28, 0 })),

	-- 2. Weathered garrison toll-notice post and tattered pass pennant anchored on the uphill shoulder west of the box.
	way("NoticeFoot", { 1.5, 1.1, 1.5 }, { -5.5, 0.15, 1.0 }, "Stone", "Rock", SOLID),
	way("NoticePost", { 0.42, 6.2, 0.42 }, { -5.5, 3.1, 1.0 }, "OldWood", "Wood", SOLID),
	way("NoticeBraceA", { 0.24, 2.1, 0.24 }, { -5.5, 1.3, 1.65 }, "Wood", "Wood", turned({ -34, 0, 0 })),
	way("NoticeBraceB", { 0.24, 2.1, 0.24 }, { -6.15, 1.3, 1.0 }, "Wood", "Wood", turned({ 0, 0, -34 })),
	way("NoticeArm", { 2.2, 0.24, 0.24 }, { -4.55, 5.2, 1.0 }, "OldWood", "Wood"),
	way("NoticeBoard", { 1.9, 1.3, 0.14 }, { -4.60, 4.35, 1.0 }, "Plank", "WoodPlanks"),
	way("NoticeTrimTop", { 1.96, 0.10, 0.20 }, { -4.60, 5.02, 1.0 }, "Iron", "Metal"),
	way("NoticeTrimBot", { 1.96, 0.10, 0.20 }, { -4.60, 3.68, 1.0 }, "Iron", "Metal"),
	way("NoticeHookL", { 0.08, 0.28, 0.08 }, { -5.20, 5.10, 1.0 }, "Iron", "Metal"),
	way("NoticeHookR", { 0.08, 0.28, 0.08 }, { -4.00, 5.10, 1.0 }, "Iron", "Metal"),
	way("NoticeSheet", { 1.26, 0.84, 0.04 }, { -4.60, 4.36, 1.09 }, "Parchment", "SmoothPlastic", turned({ 0, 0, -3 })),
	way("NoticePinA", { 0.10, 0.10, 0.08 }, { -5.12, 4.68, 1.11 }, "Iron", "Metal"),
	way("NoticePinB", { 0.10, 0.10, 0.08 }, { -4.08, 4.64, 1.11 }, "Iron", "Metal"),
	way("TollFlagStaff", { 0.12, 2.6, 0.12 }, { -5.5, 6.8, 1.0 }, "Iron", "Metal"),
	way("TollFlagCloth", { 1.85, 0.92, 0.06 }, { -4.58, 7.25, 1.0 }, "Banner", "Fabric", turned({ 0, 8, -4 })),
	way("TollFlagCord", { 0.08, 0.08, 0.34 }, { -5.44, 7.55, 1.0 }, "Cord", "Fabric"),

	-- 3. Deserters' uphill watch camp: iron-banded supply crate, ration barrel, water cask, cold ash fire ring,
	-- kettle, and two rolled wool bedrolls well behind the fighting ground.
	camp("SupplyCrate", { 2.0, 1.5, 1.7 }, { -6.4, 0.75, -1.6 }, "Plank", "WoodPlanks", solid({ 0, 14, 0 })),
	camp("CrateBandLow", { 2.06, 0.10, 1.76 }, { -6.4, 0.38, -1.6 }, "Iron", "Metal", turned({ 0, 14, 0 })),
	camp("CrateBandHigh", { 2.06, 0.10, 1.76 }, { -6.4, 1.16, -1.6 }, "Iron", "Metal", turned({ 0, 14, 0 })),
	camp("CrateLid", { 2.04, 0.12, 1.74 }, { -6.4, 1.56, -1.6 }, "Wood", "WoodPlanks", turned({ 0, 14, 0 })),
	camp("RationBarrel", { 1.9, 1.35, 1.35 }, { -8.2, 0.95, -1.3 }, "OldWood", "Wood", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	camp("BarrelHoopLow", { 0.10, 1.40, 1.40 }, { -8.2, 0.48, -1.3 }, "Iron", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("BarrelHoopHigh", { 0.10, 1.40, 1.40 }, { -8.2, 1.42, -1.3 }, "Iron", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("BarrelLid", { 0.08, 1.24, 1.24 }, { -8.2, 1.90, -1.3 }, "Plank", "Wood", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("GrainSack", { 1.35, 1.45, 1.10 }, { -7.4, 0.72, -0.3 }, "Cloth", "Fabric", solid({ 0, -22, 0 })),
	camp("GrainSackNeck", { 0.44, 0.42, 0.42 }, { -7.4, 1.55, -0.3 }, "Cord", "Fabric", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("WaterCask", { 1.40, 0.96, 0.96 }, { -5.3, 0.56, -2.9 }, "Wood", "Wood", turned({ 0, 32, 0 }, { Shape = "Cylinder", Solid = true })),
	camp("CaskStrapA", { 0.08, 1.00, 1.00 }, { -5.65, 0.56, -2.68 }, "Iron", "Metal", turned({ 0, 32, 0 }, { Shape = "Cylinder" })),
	camp("CaskStrapB", { 0.08, 1.00, 1.00 }, { -4.95, 0.56, -3.12 }, "Iron", "Metal", turned({ 0, 32, 0 }, { Shape = "Cylinder" })),
	camp("CaskSpigot", { 0.24, 0.10, 0.10 }, { -4.68, 0.56, -3.28 }, "Brass", "Metal", turned({ 0, 32, 0 })),

	-- Cold ash fire ring and tin kettle.
	camp("FireAsh", { 0.10, 2.0, 2.0 }, { -7.2, 0.05, -3.6 }, "Ash", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("CharredLogA", { 1.45, 0.30, 0.30 }, { -7.2, 0.20, -3.6 }, "Char", "Basalt", turned({ 0, 22, 0 })),
	camp("CharredLogB", { 1.35, 0.28, 0.28 }, { -7.15, 0.40, -3.65 }, "Char", "Basalt", turned({ 0, -52, 0 })),
	camp("FireStoneA", { 0.62, 0.42, 0.52 }, { -6.1, 0.21, -3.6 }, "Stone", "Rock", turned({ 0, 10, 0 })),
	camp("FireStoneB", { 0.62, 0.42, 0.52 }, { -6.7, 0.21, -2.6 }, "Stone", "Rock", turned({ 0, 68, 0 })),
	camp("FireStoneC", { 0.62, 0.42, 0.52 }, { -7.8, 0.21, -2.6 }, "Stone", "Rock", turned({ 0, 128, 0 })),
	camp("FireStoneD", { 0.62, 0.42, 0.52 }, { -8.3, 0.21, -3.6 }, "Stone", "Rock", turned({ 0, 192, 0 })),
	camp("FireStoneE", { 0.62, 0.42, 0.52 }, { -7.7, 0.21, -4.5 }, "Stone", "Rock", turned({ 0, 250, 0 })),
	camp("FireStoneF", { 0.62, 0.42, 0.52 }, { -6.6, 0.21, -4.5 }, "Stone", "Rock", turned({ 0, 308, 0 })),
	camp("IronKettle", { 0.58, 0.66, 0.66 }, { -6.4, 0.32, -4.0 }, "Iron", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	camp("KettleHandle", { 0.08, 0.42, 0.62 }, { -6.4, 0.72, -4.0 }, "Iron", "Metal"),
	camp("TinCup", { 0.34, 0.28, 0.28 }, { -5.85, 0.17, -4.25 }, "Iron", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),

	-- Two rolled garrison bedrolls and weapon rack frame behind the camp.
	camp("BedrollA", { 1.30, 0.30, 3.20 }, { -9.4, 0.15, -3.0 }, "Wool", "Fabric", turned({ 0, 16, 0 })),
	camp("BedrollRollA", { 1.30, 0.58, 0.58 }, { -9.8, 0.29, -4.5 }, "Wool", "Fabric", turned({ 0, 16, 0 }, { Shape = "Cylinder" })),
	camp("BedrollB", { 1.30, 0.30, 3.20 }, { -7.2, 0.15, -5.8 }, "Wool", "Fabric", turned({ 0, -24, 0 })),
	camp("BedrollRollB", { 1.30, 0.58, 0.58 }, { -6.5, 0.29, -7.2 }, "Wool", "Fabric", turned({ 0, -24, 0 }, { Shape = "Cylinder" })),
	camp("RackPostLeft", { 0.24, 3.2, 0.24 }, { -4.4, 1.6, -5.2 }, "OldWood", "Wood", SOLID),
	camp("RackPostRight", { 0.24, 3.2, 0.24 }, { -2.2, 1.6, -5.8 }, "OldWood", "Wood", SOLID),
	camp("RackCrossTop", { 2.5, 0.18, 0.18 }, { -3.3, 2.75, -5.5 }, "Wood", "Wood", turned({ 0, 15, 0 })),
	camp("RackCrossLow", { 2.5, 0.18, 0.18 }, { -3.3, 0.75, -5.5 }, "Wood", "Wood", turned({ 0, 15, 0 })),
} :: { Prop })

-- Two quiet, short-reaching ambient loops from project-owned PresentationAssets.Audio slots.
Post.Sounds = table.freeze({
	{ Name = "LampBurning", Key = "VesperTorch", On = "LampGlass", Volume = 0.22, Reach = 36 },
	{ Name = "PassWind", Key = "AshenStairWind", On = "TollFlagCloth", Volume = 0.18, Reach = 48 },
} :: { PostSound })

-- One steady iron watch lamp. Nothing at the post flickers or pulses.
Post.Light = table.freeze({ On = "LampGlass", Range = 14, Brightness = 0.85 })

-- The garrison toll book inside the open box: still counts coins for a garrison that marched away. Plain tally
-- lines (antislop: concrete counts that agree line to line, no speech, no gore).
Post.Ledger = table.freeze({
	Title = "Pass Foot Toll Book",
	Lines = table.freeze({
		"The two on the stair brought in five coins and counted four.",
		"One under the hinge. That makes five.",
		"Last tally, twelve. This tally, seventeen.",
		"All seventeen for the garrison.",
		"Seln",
	}),
})

-- Shown to a reader without the Flag: one who has not fought Quartermaster Seln, or did too little of the damage to earn it.
Post.Refusal = "Seln is still keeping the toll."

-- World x, z of a point in the post frame (CFrame.Angles(0, yaw, 0) convention).
function Post.toWorld(lx: number, lz: number): (number, number)
	local r = math.rad(Post.Frame.Yaw)
	return Post.Frame.X + lx * math.cos(r) + lz * math.sin(r), Post.Frame.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The reading card layout (StairDeserterPostService.showPage), in pixels.
Post.Page = table.freeze({ Width = 440, Height = 280, Pad = 14, TitleHeight = 26, TitleSize = 22, Gap = 8, Body = 17, MinBody = 14 })

-- Plain-text toll book lines (title shown above them).
function Post.ledgerText(): string
	return table.concat(Post.Ledger.Lines, "\n")
end

return table.freeze(Post)
