--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/SaltRoadCamp
-- Expansion M1-04: unpaid caravan guards and their toll captain stopping a Salt Compact cart on the Basin Cistern
-- to Dune Ruin caravan road (Overworld.terrainData().Roads, Altar_BasinCistern>B6_DuneRuin, segment 38).
-- Engine-free data: the camp's frame, its props, its sounds, the crew's homes and the Compact's cargo list. The
-- server builds it (Services/SaltRoadCampService); tools/test_salt_road_bandits.luau checks the frame against the
-- built road, the budget, the ground under every prop and the gap between solid props and the foes' homes.
--
-- Frame: segment 38's midpoint at heightAt, turned along the road (local +Z runs westward toward B6_DuneRuin;
-- local -Z faces back toward Altar_BasinCistern, where an approaching player meets the two bandits first, then the
-- stopped cart, then the toll captain behind it). Y in a prop row is its centre above the floor at its anchor (the
-- cart shares one anchor at (0, 0) so its frame stays rigid; roadside props seat at their own local x, z).

export type Prop = {
	Name: string,
	Size: { number },
	At: { number }, -- local x, height of the centre above the floor, local z
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Anchor: { number }?, -- optional local { x, z } where the ground is sampled (keeps multi-part assemblies rigid)
	Color: string, -- a key of SaltRoadCamp.Colors
	Material: string, -- an Enum.Material name
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?, -- collides when true
	Transparency: number?,
}
export type Home = { Spawn: string, Mob: string, At: { number }, Yaw: number, Radius: number }
export type CampSound = { Name: string, Key: string, On: string, Volume: number, Reach: number }

local Camp = {}

Camp.Id = "SaltRoadCamp"
Camp.Region = "AridBasin"
Camp.Road = "Altar_BasinCistern>B6_DuneRuin"
Camp.Segment = 38
Camp.Frame = table.freeze({ X = -8748.46765, Z = -1659.91793, Y = 151.43420, Yaw = -77.70059 })
Camp.FloorLift = 2
-- Card budget (M1-04 acceptance 5, matching M1-03).
Camp.MaxParts = 250
Camp.MaxSounds = 4
-- The camp is raised while a player is within Activate studs of the Saltreach's box, as BiomeDressingService
-- raises the region's dressing, and taken down after UnloadAfter seconds with nobody near.
Camp.Activate = 1000
Camp.UnloadAfter = 60

Camp.Captain = "TollCaptain"
Camp.Flag = "TollCaptain" -- world.minibosses: the cargo list opens once this is set
Camp.Discovery = "SaltRoadCargoList" -- world.discoveries: set by the first reading; pays nothing
Camp.NotePart = "CargoList"
Camp.ReadDistance = 10

-- Homes in the camp frame; Overworld.Minibosses.TollCaptain holds the same spots in world space. A yaw of 0 faces
-- local -Z (eastward toward Altar_BasinCistern). The two bandits hold the road ahead of the toll bar; the toll
-- captain stands behind the stopped cart watching the road.
Camp.Homes = table.freeze({
	{ Spawn = "AR_TollRoad_Captain", Mob = "TollCaptain", At = { 2, 16 }, Yaw = 0, Radius = 3 },
	{ Spawn = "AR_TollRoad_Bandit_A", Mob = "SaltRoadBandit", At = { -4.5, -18.5 }, Yaw = 15, Radius = 3 },
	{ Spawn = "AR_TollRoad_Bandit_B", Mob = "SaltRoadBandit", At = { 5.5, -17.5 }, Yaw = -15, Radius = 3 },
} :: { Home })

Camp.Colors = table.freeze({
	Wood = { 96, 72, 50 },
	OldWood = { 82, 64, 46 },
	Plank = { 122, 94, 64 },
	Iron = { 66, 64, 62 },
	Ore = { 58, 52, 50 },
	Bronze = { 128, 96, 52 },
	Canvas = { 174, 158, 126 },
	Sack = { 150, 128, 96 },
	Cord = { 104, 84, 58 },
	Salt = { 232, 230, 222 },
	Clay = { 150, 88, 58 },
	Ochre = { 154, 74, 46 },
	Wool = { 98, 84, 70 },
	Leather = { 88, 62, 44 },
	Parchment = { 214, 201, 168 },
	Stone = { 116, 108, 96 },
	Char = { 40, 36, 34 },
	Ash = { 70, 66, 62 },
	LampGlow = { 236, 178, 108 },
} :: { [string]: { number } })

local function prop(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Prop
end
local CART_ANCHOR = table.freeze({ 0, 0 })
local function cart(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Prop
	local merged: { [string]: any } = { Anchor = CART_ANCHOR }
	for key, value in extra or {} do
		merged[key] = value
	end
	return prop(name, size, at, color, material, merged)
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
local UPRIGHT = { 0, 0, 90 } -- a Cylinder's axis is its local X; this stands it up

Camp.Props = table.freeze({
	-- The stopped Salt Compact caravan cart: oak bed, iron-rimmed wheels chocked with stones, lowered tailgate,
	-- draft shafts resting on the limestone road, half-rolled canvas tilt. Shares CART_ANCHOR so its frame stays level.
	cart("CartBed", { 5.2, 0.35, 8.4 }, { 0, 1.9, 0 }, "Plank", "WoodPlanks", SOLID),
	cart("CartAxle", { 0.4, 0.4, 6.2 }, { 0, 1.5, 0.4 }, "OldWood", "Wood", turned({ 0, 90, 0 }, { Shape = "Cylinder", Solid = true })),
	cart("CartBeamLeft", { 0.32, 0.35, 8.6 }, { -2.2, 1.65, 0 }, "Wood", "Wood"),
	cart("CartBeamRight", { 0.32, 0.35, 8.6 }, { 2.2, 1.65, 0 }, "Wood", "Wood"),
	cart("CartShaftLeft", { 0.24, 0.24, 3.4 }, { -1.5, 1.05, -5.6 }, "Wood", "Wood", turned({ -26, 0, 0 })),
	cart("CartShaftRight", { 0.24, 0.24, 3.4 }, { 1.5, 1.05, -5.6 }, "Wood", "Wood", turned({ -26, 0, 0 })),
	cart("CartYokeBar", { 3.3, 0.2, 0.24 }, { 0, 0.65, -6.5 }, "OldWood", "Wood"),
	cart("CartSideLeft", { 0.28, 1.8, 8.4 }, { -2.46, 2.95, 0 }, "Plank", "WoodPlanks", SOLID),
	cart("CartSideRight", { 0.28, 1.8, 8.4 }, { 2.46, 2.95, 0 }, "Plank", "WoodPlanks", SOLID),
	cart("CartFrontBoard", { 5.2, 1.8, 0.28 }, { 0, 2.95, -4.06 }, "Plank", "WoodPlanks", SOLID),
	cart("CartTailgate", { 5.0, 0.26, 1.8 }, { 0, 1.92, 5.1 }, "Plank", "WoodPlanks", solid({ 10, 0, 0 })),
	cart("CartRailLeft", { 0.34, 0.16, 8.5 }, { -2.46, 3.9, 0 }, "Wood", "Wood"),
	cart("CartRailRight", { 0.34, 0.16, 8.5 }, { 2.46, 3.9, 0 }, "Wood", "Wood"),
	cart("CartStrapFront", { 5.3, 0.14, 0.16 }, { 0, 2.3, -4.06 }, "Iron", "Metal"),
	cart("CartStrapBack", { 5.3, 0.14, 0.16 }, { 0, 3.55, -4.06 }, "Iron", "Metal"),
	cart("CartHingeLeft", { 0.24, 0.12, 0.65 }, { -1.8, 2.02, 4.25 }, "Iron", "Metal"),
	cart("CartHingeRight", { 0.24, 0.12, 0.65 }, { 1.8, 2.02, 4.25 }, "Iron", "Metal"),
	cart("CartWheelLeft", { 0.42, 3.0, 3.0 }, { -2.95, 1.5, 0.4 }, "Wood", "Wood", { Shape = "Cylinder", Solid = true }),
	cart("CartWheelRight", { 0.42, 3.0, 3.0 }, { 2.95, 1.5, 0.4 }, "Wood", "Wood", { Shape = "Cylinder", Solid = true }),
	cart("CartHubLeft", { 0.62, 0.8, 0.8 }, { -2.95, 1.5, 0.4 }, "Iron", "Metal", { Shape = "Cylinder" }),
	cart("CartHubRight", { 0.62, 0.8, 0.8 }, { 2.95, 1.5, 0.4 }, "Iron", "Metal", { Shape = "Cylinder" }),
	cart("CartRimLeft", { 0.46, 3.08, 3.08 }, { -2.95, 1.5, 0.4 }, "Iron", "Metal", { Shape = "Cylinder" }),
	cart("CartRimRight", { 0.46, 3.08, 3.08 }, { 2.95, 1.5, 0.4 }, "Iron", "Metal", { Shape = "Cylinder" }),
	cart("WheelChockLeft", { 0.65, 0.5, 0.7 }, { -2.95, 0.25, 1.85 }, "Stone", "Rock", turned({ 0, 12, 0 })),
	cart("WheelChockRight", { 0.65, 0.5, 0.7 }, { 2.95, 0.25, 1.85 }, "Stone", "Rock", turned({ 0, -14, 0 })),
	-- Canvas tilt hoops and half-rolled cover (carries the wind bed sound).
	cart("CartHoopFront", { 5.0, 0.16, 0.16 }, { 0, 5.75, -3.5 }, "OldWood", "Wood"),
	cart("CartHoopMid", { 5.0, 0.16, 0.16 }, { 0, 5.75, -0.4 }, "OldWood", "Wood"),
	cart("CartHoopBack", { 5.0, 0.16, 0.16 }, { 0, 5.75, 2.7 }, "OldWood", "Wood"),
	cart("CartCanopy", { 5.1, 0.1, 4.6 }, { 0, 5.85, -1.6 }, "Canvas", "Fabric"),
	cart("CartCanopyLeft", { 0.1, 2.0, 4.6 }, { -2.52, 4.85, -1.6 }, "Canvas", "Fabric"),
	cart("CartCanopyRight", { 0.1, 2.0, 4.6 }, { 2.52, 4.85, -1.6 }, "Canvas", "Fabric"),
	cart("CartCanopyRoll", { 5.15, 0.55, 0.55 }, { 0, 5.95, 0.85 }, "Canvas", "Fabric", { Shape = "Cylinder" }),
	-- Cargo on the cart: two remaining ore crates, three pressed salt-cake bales, spare axle and wheel pins under the bed.
	cart("OreCrate", { 1.9, 1.4, 1.6 }, { -1.1, 2.78, -2.5 }, "Plank", "WoodPlanks", solid({ 0, 4, 0 })),
	cart("OreCrateBand", { 1.96, 0.1, 1.66 }, { -1.1, 2.38, -2.5 }, "Iron", "Metal", turned({ 0, 4, 0 })),
	cart("OreCrateBand", { 1.96, 0.1, 1.66 }, { -1.1, 3.18, -2.5 }, "Iron", "Metal", turned({ 0, 4, 0 })),
	cart("OreCrate", { 1.9, 1.4, 1.6 }, { 1.1, 2.78, -2.3 }, "Plank", "WoodPlanks", solid({ 0, -6, 0 })),
	cart("OreCrateBand", { 1.96, 0.1, 1.66 }, { 1.1, 2.38, -2.3 }, "Iron", "Metal", turned({ 0, -6, 0 })),
	cart("OreCrateBand", { 1.96, 0.1, 1.66 }, { 1.1, 3.18, -2.3 }, "Iron", "Metal", turned({ 0, -6, 0 })),
	cart("SaltBale", { 1.7, 1.1, 1.3 }, { -1.1, 2.63, 0.3 }, "Salt", "Salt", solid({ 0, 6, 0 })),
	cart("SaltBaleCord", { 1.74, 0.08, 1.34 }, { -1.1, 2.63, 0.3 }, "Cord", "Fabric", turned({ 0, 6, 0 })),
	cart("SaltBale", { 1.7, 1.1, 1.3 }, { 1.0, 2.63, 0.6 }, "Salt", "Salt", solid({ 0, -5, 0 })),
	cart("SaltBaleCord", { 1.74, 0.08, 1.34 }, { 1.0, 2.63, 0.6 }, "Cord", "Fabric", turned({ 0, -5, 0 })),
	cart("SaltBale", { 1.6, 1.0, 1.2 }, { -0.1, 3.68, 0.4 }, "Salt", "Salt", solid({ 0, 12, 0 })),
	cart("SaltBaleCord", { 1.64, 0.08, 1.24 }, { -0.1, 3.68, 0.4 }, "Cord", "Fabric", turned({ 0, 12, 0 })),
	cart("SpareAxle", { 0.3, 0.3, 4.8 }, { 0, 1.35, -1.6 }, "OldWood", "Wood", turned({ 0, 90, 0 }, { Shape = "Cylinder" })),
	cart("WheelPin", { 0.12, 0.12, 0.9 }, { -1.4, 1.35, -1.2 }, "Iron", "Metal", turned({ 0, 90, 0 }, { Shape = "Cylinder" })),
	cart("WheelPin", { 0.12, 0.12, 0.9 }, { 1.4, 1.35, -1.2 }, "Iron", "Metal", turned({ 0, 90, 0 }, { Shape = "Cylinder" })),
	-- The readable Compact cargo list, pinned under an iron scale weight on the lowered tailgate.
	cart("CargoList", { 1.35, 0.04, 1.7 }, { 0.55, 2.1, 4.95 }, "Parchment", "SmoothPlastic", turned({ 10, -14, 0 })),
	cart("ScaleWeight", { 0.42, 0.36, 0.42 }, { 0.95, 2.26, 4.65 }, "Iron", "Metal", turned({ 10, 18, 0 })),
	cart("TallyReed", { 0.08, 0.08, 0.95 }, { -0.15, 2.13, 5.15 }, "Ochre", "Wood", turned({ 10, 32, 0 })),

	-- The roadside toll bar ahead of the cart: stone-weighted trestles, a striped beam and a dull bronze bell. The left half
	-- is lowered across the road; the right half is swung up on its post (75 degrees), the bandits' own way through, so
	-- the road stays walkable without a jump.
	prop("TollFootLeft", { 1.5, 0.8, 1.5 }, { -6.2, 0.4, -8.5 }, "Stone", "Rock", SOLID),
	prop("TollPostLeft", { 0.45, 4.8, 0.45 }, { -6.2, 2.8, -8.5 }, "OldWood", "Wood", SOLID),
	prop("TollBraceLeft", { 0.25, 2.2, 0.25 }, { -6.2, 1.5, -7.8 }, "Wood", "Wood", turned({ -35, 0, 0 })),
	prop("TollFootRight", { 1.5, 0.8, 1.5 }, { 6.2, 0.4, -8.5 }, "Stone", "Rock", SOLID),
	prop("TollPostRight", { 0.45, 4.2, 0.45 }, { 6.2, 2.5, -8.5 }, "OldWood", "Wood", SOLID),
	prop("TollBraceRight", { 0.25, 2.2, 0.25 }, { 6.2, 1.5, -7.8 }, "Wood", "Wood", turned({ -35, 0, 0 })),
	prop("TollBeamLeft", { 6.2, 0.32, 0.32 }, { -3.1, 3.05, -8.5 }, "Plank", "Wood", SOLID),
	prop("TollBeamRight", { 6.2, 0.32, 0.32 }, { 5.4, 6.04, -8.5 }, "Plank", "Wood", solid({ 0, 0, -75 })),
	prop("TollBand", { 0.9, 0.36, 0.36 }, { -2.4, 3.05, -8.5 }, "Ochre", "Wood"),
	prop("TollBand", { 0.9, 0.36, 0.36 }, { 5.22, 6.72, -8.5 }, "Ochre", "Wood", { Turn = { 0, 0, -75 } }),
	prop("TollPin", { 0.16, 0.16, 0.65 }, { -6.2, 3.05, -8.5 }, "Iron", "Metal", { Shape = "Cylinder" }),
	prop("TollBellHook", { 0.1, 0.55, 0.1 }, { -5.65, 4.7, -8.5 }, "Iron", "Metal"),
	prop("TollBellCup", { 0.75, 0.8, 0.8 }, { -5.65, 4.15, -8.5 }, "Bronze", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("TollBellLip", { 0.12, 0.96, 0.96 }, { -5.65, 3.78, -8.5 }, "Bronze", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),

	-- Spilled cargo dragged off the cart onto the south verge: two ore crates (one pried open), ore chunks,
	-- bell-bronze scrap sack, and one stoppered oil jar.
	prop("SpilledCrate", { 1.9, 1.4, 1.6 }, { 7.8, 0.7, -1.2 }, "Plank", "WoodPlanks", solid({ 0, 18, 0 })),
	prop("SpilledCrateBand", { 1.96, 0.1, 1.66 }, { 7.8, 0.32, -1.2 }, "Iron", "Metal", turned({ 0, 18, 0 })),
	prop("SpilledCrateBand", { 1.96, 0.1, 1.66 }, { 7.8, 1.08, -1.2 }, "Iron", "Metal", turned({ 0, 18, 0 })),
	prop("SpilledCrate", { 1.9, 1.4, 1.6 }, { 9.2, 0.7, 0.8 }, "Plank", "WoodPlanks", solid({ 0, -24, 0 })),
	prop("SpilledCrateBand", { 1.96, 0.1, 1.66 }, { 9.2, 0.32, 0.8 }, "Iron", "Metal", turned({ 0, -24, 0 })),
	prop("SpilledCrateBand", { 1.96, 0.1, 1.66 }, { 9.2, 1.08, 0.8 }, "Iron", "Metal", turned({ 0, -24, 0 })),
	prop("PriedLid", { 1.85, 0.12, 1.55 }, { 10.6, 0.25, 1.6 }, "Plank", "WoodPlanks", turned({ 14, -40, 0 })),
	prop("RawOreChunk", { 0.55, 0.42, 0.5 }, { 9.9, 0.21, 1.9 }, "Ore", "Basalt", turned({ 10, 22, 0 })),
	prop("RawOreChunk", { 0.48, 0.36, 0.45 }, { 10.5, 0.18, 0.8 }, "Ore", "Basalt", turned({ 0, -30, 12 })),
	prop("RawOreChunk", { 0.6, 0.38, 0.52 }, { 9.3, 0.19, 2.3 }, "Ore", "Basalt", turned({ 8, 48, 0 })),
	prop("RawOreChunk", { 0.42, 0.34, 0.4 }, { 8.6, 0.17, 2.0 }, "Ore", "Basalt", turned({ 0, 15, -8 })),
	prop("BronzeScrapSack", { 1.5, 1.7, 1.2 }, { 7.4, 0.85, 1.9 }, "Sack", "Fabric", solid({ 0, 28, 0 })),
	prop("BronzeScrapCord", { 0.55, 0.5, 0.5 }, { 7.4, 1.9, 1.9 }, "Cord", "Fabric", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("BronzeScrapRim", { 0.16, 0.9, 0.9 }, { 8.05, 0.35, 2.55 }, "Bronze", "Metal", turned({ 0, 0, 58 }, { Shape = "Cylinder" })),
	prop("OilJar", { 1.25, 0.88, 0.88 }, { 6.9, 0.62, -2.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.32, 0.46, 0.46 }, { 6.9, 1.38, -2.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("OilJarStopper", { 0.18, 0.36, 0.36 }, { 6.9, 1.6, -2.6 }, "OldWood", "Wood", turned(UPRIGHT, { Shape = "Cylinder" })),

	-- Toll lantern post on the north verge (carries the single steady light and LampBurning sound) and second oil jar.
	prop("LampFoot", { 1.2, 0.5, 1.2 }, { -8.5, 0.25, -3.0 }, "Stone", "Rock", SOLID),
	prop("LampPost", { 0.35, 6.0, 0.35 }, { -8.5, 3.0, -3.0 }, "Wood", "Wood", SOLID),
	prop("LampArm", { 1.8, 0.25, 0.25 }, { -7.7, 5.7, -3.0 }, "Wood", "Wood"),
	prop("LampHook", { 0.08, 0.6, 0.08 }, { -7.0, 5.3, -3.0 }, "Iron", "Metal"),
	prop("LampCage", { 0.6, 0.8, 0.6 }, { -7.0, 4.65, -3.0 }, "Iron", "Metal", { Transparency = 0.55 }),
	prop("LampGlow", { 0.35, 0.45, 0.35 }, { -7.0, 4.62, -3.0 }, "LampGlow", "SmoothPlastic"),
	prop("OilJar", { 1.15, 0.82, 0.82 }, { -9.5, 0.58, -2.3 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.3, 0.42, 0.42 }, { -9.5, 1.28, -2.3 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("OilJarStopper", { 0.16, 0.34, 0.34 }, { -9.5, 1.48, -2.3 }, "OldWood", "Wood", turned(UPRIGHT, { Shape = "Cylinder" })),

	-- Cold roadside watch fire and two bedrolls on the north verge, clear of the fighting lanes.
	prop("FireAsh", { 0.08, 1.9, 1.9 }, { -12.0, 0.04, 5.5 }, "Ash", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("CharredLog", { 1.5, 0.34, 0.34 }, { -12.0, 0.2, 5.5 }, "Char", "Basalt", turned({ 0, 26, 0 })),
	prop("CharredLog", { 1.4, 0.3, 0.3 }, { -11.9, 0.42, 5.4 }, "Char", "Basalt", turned({ 0, -48, 0 })),
	prop("FireStone", { 0.65, 0.45, 0.55 }, { -10.8, 0.2, 5.5 }, "Stone", "Rock", turned({ 0, 14, 0 })),
	prop("FireStone", { 0.65, 0.45, 0.55 }, { -11.6, 0.2, 6.6 }, "Stone", "Rock", turned({ 0, 82, 0 })),
	prop("FireStone", { 0.65, 0.45, 0.55 }, { -12.9, 0.2, 6.2 }, "Stone", "Rock", turned({ 0, 146, 0 })),
	prop("FireStone", { 0.65, 0.45, 0.55 }, { -13.0, 0.2, 4.9 }, "Stone", "Rock", turned({ 0, 218, 0 })),
	prop("FireStone", { 0.65, 0.45, 0.55 }, { -11.6, 0.2, 4.4 }, "Stone", "Rock", turned({ 0, 294, 0 })),
	prop("Bedroll", { 1.35, 0.32, 3.4 }, { -13.4, 0.16, 1.6 }, "Wool", "Fabric", turned({ 0, 12, 0 })),
	prop("BedrollRoll", { 1.35, 0.64, 0.64 }, { -13.7, 0.32, -0.1 }, "Wool", "Fabric", turned({ 0, 12, 0 }, { Shape = "Cylinder" })),
	prop("Bedroll", { 1.35, 0.32, 3.4 }, { -10.8, 0.16, 8.6 }, "Wool", "Fabric", turned({ 0, -18, 0 })),
	prop("BedrollRoll", { 1.35, 0.64, 0.64 }, { -10.3, 0.32, 10.2 }, "Wool", "Fabric", turned({ 0, -18, 0 }, { Shape = "Cylinder" })),
	prop("WaterSkin", { 0.65, 0.32, 0.95 }, { -11.6, 0.16, 2.8 }, "Leather", "Fabric", turned({ 0, 35, 0 })),
} :: { Prop })

-- Two looping beds, both quiet and short-reaching. Keys are PresentationAssets.Audio slots (project-owned uploads).
Camp.Sounds = table.freeze({
	{ Name = "LampBurning", Key = "VesperTorch", On = "LampGlow", Volume = 0.25, Reach = 40 },
	{ Name = "WindInCanvas", Key = "Wind", On = "CartCanopy", Volume = 0.105, Reach = 50 },
} :: { CampSound })
-- One steady lantern light. Nothing in the camp flickers or pulses.
Camp.Light = table.freeze({ On = "LampGlow", Range = 16, Brightness = 0.9 })

-- The Compact's cargo list on the cart tailgate (antislop: plain caravan manifest, concrete counts that match the
-- cart and verge props, one line struck out).
Camp.Note = table.freeze({
	Title = "Compact cargo list, cistern road",
	StruckIndex = 5,
	Lines = table.freeze({
		"1. Raw iron ore, four bound crates, Basin Cistern to Qasr Melh weigher.",
		"2. Pressed salt cakes, three corded bales, Dune Ruin road store.",
		"3. Lamp oil, two stoppered clay jars. Cistern yard.",
		"4. Spare cart axle and two iron wheel pins. Caravan shed.",
		"5. Escort pay, three road guards, cistern run: 9 ore.",
		"6. Bell-bronze scrap, one tied sack. Weigh at Qasr Melh gate.",
		"Checked at the Basin Cistern. Deliver intact to the factor.",
		"Scratched at the foot: three runs unpaid. Take the ore here and sell it back at the gate.",
	}),
})

-- Shown to a reader without the Flag: one who has not fought the captain, or did too little of the damage to earn it.
Camp.Refusal = "Only someone who fought the captain can read this."

-- World x, z of a point in the camp frame (CFrame.Angles(0, yaw, 0) convention).
function Camp.toWorld(lx: number, lz: number): (number, number)
	local r = math.rad(Camp.Frame.Yaw)
	return Camp.Frame.X + lx * math.cos(r) + lz * math.sin(r), Camp.Frame.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The reading card (SaltRoadCampService.showPage), in pixels.
Camp.Page = table.freeze({ Width = 470, Height = 400, Pad = 14, TitleHeight = 26, TitleSize = 22, Gap = 8, Body = 17, MinBody = 14 })

-- Plain-text cargo list (title shown above it).
function Camp.noteText(): string
	return table.concat(Camp.Note.Lines, "\n")
end

-- RichText cargo list: wraps the struck line's manifest text in <s>...</s> so Roblox renders a strikethrough bar.
function Camp.noteRichText(): string
	local out: { string } = {}
	for index, line in Camp.Note.Lines do
		if index == Camp.Note.StruckIndex then
			local base, suffix = string.match(line, "^(.-)( %([^()]+%))$")
			if base and suffix then
				table.insert(out, "<s>" .. base .. "</s>" .. suffix)
			else
				table.insert(out, "<s>" .. line .. "</s>")
			end
		else
			table.insert(out, line)
		end
	end
	return table.concat(out, "\n")
end

return table.freeze(Camp)
