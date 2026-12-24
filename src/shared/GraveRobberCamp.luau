--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/GraveRobberCamp
-- Expansion M1-03: the Salt Compact's dig camp on the Canyon Tomb forecourt (Overworld Pad.Tomb, win-124).
-- Engine-free data: the camp's frame, its props, its sounds, the crew's homes and the ledger page. The server builds
-- it (Services/GraveRobberCampService); tools/test_grave_robbers.luau checks the frame against the pad, the budget,
-- the ground under every prop and the gap between props and the foes' homes.
--
-- Frame: the forecourt pad's centre, at heightAt, turned like the tomb facade (BiomeDressing): local -Z faces the
-- road, local +X runs back toward the salt pan. The facade and its steps stand near local X 0; the camp keeps to
-- local X 9..46 and Z -32..-56, where the pad is level. Y in a prop row is its centre above the floor; the floor is
-- the written voxel surface, FloorLift studs above heightAt.

export type Prop = {
	Name: string,
	Size: { number },
	At: { number }, -- local x, height of the centre above the floor, local z
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of GraveRobberCamp.Colors
	Material: string, -- an Enum.Material name
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?, -- collides when true
	Transparency: number?,
}
export type Home = { Spawn: string, Mob: string, At: { number }, Yaw: number, Radius: number }
export type CampSound = { Name: string, Key: string, On: string, Volume: number, Reach: number }

local Camp = {}

Camp.Id = "GraveRobberCamp"
Camp.Region = "AridBasin"
Camp.Frame = table.freeze({ X = -9110.58997, Z = -3876.67750, Y = 159.57783, Yaw = -76.90534 })
Camp.FloorLift = 2
-- Card budget (M1-03 acceptance 7).
Camp.MaxParts = 250
Camp.MaxSounds = 4
-- The camp is raised while a player is within this many studs of the Saltreach's box, as BiomeDressingService
-- raises the region's dressing, and taken down after UnloadAfter seconds with nobody near.
Camp.Activate = 1000
Camp.UnloadAfter = 60

Camp.Captain = "GraveRobberCaptain"
Camp.Flag = "GraveRobberCaptain" -- world.minibosses: the ledger opens once this is set
Camp.Discovery = "GraveRobberLedger" -- world.discoveries: set by the first reading; pays nothing
Camp.LedgerPart = "LedgerPage"
Camp.ReadDistance = 10
Camp.BowlPart = "GraveBowl"
Camp.BowlDistance = 8

-- Homes in the camp frame; Overworld.Minibosses.GraveRobberCaptain holds the same spots in world space. A yaw of 0
-- faces the road, -90 faces local +X. The captain watches its grave with its back half to the road; the three
-- diggers stand between it and the road. A digger's radius is 0: it works its own pit instead of walking a beat.
Camp.Homes = table.freeze({
	{ Spawn = "AR_GraveRobber_Captain", Mob = "GraveRobberCaptain", At = { 16, -37 }, Yaw = -90, Radius = 3 },
	{ Spawn = "AR_GraveRobber_Digger_A", Mob = "GraveRobberDigger", At = { 26, -48.5 }, Yaw = 180, Radius = 0 },
	{ Spawn = "AR_GraveRobber_Digger_B", Mob = "GraveRobberDigger", At = { 16, -50 }, Yaw = 0, Radius = 0 },
	{ Spawn = "AR_GraveRobber_Digger_C", Mob = "GraveRobberDigger", At = { 35, -53 }, Yaw = -120, Radius = 0 },
} :: { Home })

Camp.Colors = table.freeze({
	Sandstone = { 176, 150, 112 },
	Spoil = { 196, 170, 128 },
	Linen = { 198, 186, 160 },
	Cord = { 104, 84, 58 },
	Bronze = { 128, 96, 52 },
	BowlInside = { 62, 48, 32 },
	Wood = { 96, 72, 50 },
	Plank = { 120, 92, 62 },
	Iron = { 70, 68, 66 },
	WornSteel = { 150, 146, 138 }, -- the digger's spade: light enough to read against his dark clothes
	SteelEdge = { 196, 192, 182 }, -- its worn cutting edge
	Sack = { 150, 128, 96 },
	Salt = { 232, 230, 222 },
	Clay = { 150, 88, 58 },
	Canvas = { 166, 148, 116 },
	Wool = { 98, 84, 70 },
	Parchment = { 214, 201, 168 },
	Stone = { 112, 106, 98 },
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
	-- The opened grave: a stone cist with its lid levered off and leaning on the south kerb. Inside, a linen
	-- bundle bound with cord and a bronze bowl. Nothing in it is unwrapped.
	prop("CistFloor", { 7, 0.4, 3.6 }, { 26, 0.05, -36 }, "Sandstone", "Sandstone", SOLID),
	prop("CistKerbNorth", { 7, 1.5, 0.5 }, { 26, 0.6, -34.45 }, "Sandstone", "Sandstone", SOLID),
	prop("CistKerbSouth", { 7, 1.2, 0.5 }, { 26, 0.45, -37.55 }, "Sandstone", "Sandstone", SOLID),
	prop("CistKerbEast", { 0.5, 1.5, 2.6 }, { 29.25, 0.6, -36 }, "Sandstone", "Sandstone", SOLID),
	prop("CistKerbWest", { 0.5, 1.5, 2.6 }, { 22.75, 0.6, -36 }, "Sandstone", "Sandstone", SOLID),
	prop("CistLid", { 7.4, 0.6, 3.8 }, { 26, 0.85, -39.6 }, "Sandstone", "Sandstone", solid({ -18, 0, 0 })),
	prop("LinenBundle", { 4.2, 1, 1 }, { 25.4, 0.75, -35.7 }, "Linen", "Fabric", { Shape = "Cylinder" }),
	prop("BundleCord", { 0.12, 1.06, 1.06 }, { 24.3, 0.75, -35.7 }, "Cord", "Fabric", { Shape = "Cylinder" }),
	prop("BundleCord", { 0.12, 1.06, 1.06 }, { 26.6, 0.75, -35.7 }, "Cord", "Fabric", { Shape = "Cylinder" }),
	prop(Camp.BowlPart, { 0.45, 1.1, 1.1 }, { 28.2, 0.48, -36.4 }, "Bronze", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("GraveBowlInside", { 0.05, 0.85, 0.85 }, { 28.2, 0.72, -36.4 }, "BowlInside", "Metal", turned(UPRIGHT, { Shape = "Cylinder" })),
	-- The spoil heap, with a spade still in it.
	prop("Spoil", { 4.5, 4.5, 4.5 }, { 34, -1.3, -33.5 }, "Spoil", "Sand", { Shape = "Ball", Solid = true }),
	prop("Spoil", { 3.2, 3.2, 3.2 }, { 31.8, -0.9, -32.6 }, "Spoil", "Sand", { Shape = "Ball", Solid = true }),
	prop("Spoil", { 2.6, 2.6, 2.6 }, { 35.6, -0.8, -35.2 }, "Spoil", "Sand", { Shape = "Ball", Solid = true }),
	prop("SpadeHandle", { 0.22, 3.4, 0.22 }, { 33.8, 2.4, -33.6 }, "Wood", "Wood", turned({ 0, 0, 12 })),
	prop("SpadeBlade", { 0.9, 1.1, 0.12 }, { 34.1, 0.45, -33.6 }, "Iron", "Metal", turned({ 0, 0, 12 })),
	-- A second spade against the cist, and the broken one by the cold fire (the ledger's "one spade broken").
	prop("SpadeHandle", { 0.22, 3.2, 0.22 }, { 30.4, 2, -35.4 }, "Wood", "Wood", turned({ 0, 0, 22 })),
	prop("SpadeBlade", { 0.85, 1, 0.1 }, { 31.05, 0.5, -35.4 }, "Iron", "Metal", turned({ 0, 0, 22 })),
	prop("BrokenSpadeHandle", { 0.22, 0.22, 1.8 }, { 21.5, 0.11, -52.5 }, "Wood", "Wood", turned({ 0, 35, 0 })),
	prop("BrokenSpadeBlade", { 0.85, 0.1, 1 }, { 22.6, 0.05, -53.6 }, "Iron", "Metal", turned({ 0, 20, 0 })),
	-- Sacks by the tarp: two tied, two torn, salt spilt from both, and a bell rim and a bronze shard showing.
	prop("Sack", { 1.6, 2, 1.2 }, { 42.2, 1, -43.5 }, "Sack", "Fabric", solid({ 0, 15, 0 })),
	prop("SackNeck", { 0.6, 0.55, 0.55 }, { 42.2, 2.25, -43.5 }, "Cord", "Fabric", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("Sack", { 1.5, 1.8, 1.2 }, { 43.6, 0.9, -42 }, "Sack", "Fabric", solid({ 0, -20, 4 })),
	prop("SackNeck", { 0.6, 0.5, 0.5 }, { 43.65, 2.05, -42 }, "Cord", "Fabric", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("TornSack", { 2, 1.1, 1.5 }, { 40.6, 0.55, -45.4 }, "Sack", "Fabric", solid({ 0, 40, 0 })),
	prop("TornSackFlap", { 1, 0.08, 0.9 }, { 41.6, 0.9, -46.3 }, "Sack", "Fabric", turned({ 25, 40, 0 })),
	prop("SpiltSalt", { 2.6, 0.08, 1.8 }, { 41, 0.04, -46.8 }, "Salt", "Salt", turned({ 0, 30, 0 })),
	prop("TornSack", { 1.8, 1, 1.4 }, { 37.4, 0.5, -46.6 }, "Sack", "Fabric", solid({ 0, -30, 6 })),
	prop("SpiltSalt", { 1.8, 0.07, 1.2 }, { 36.6, 0.035, -47.6 }, "Salt", "Salt", turned({ 0, -10, 0 })),
	prop("BronzeShard", { 0.9, 0.5, 0.7 }, { 41.9, 0.25, -47.2 }, "Bronze", "Metal", turned({ 10, 30, 15 })),
	prop("BellRim", { 0.15, 1, 1 }, { 39.8, 0.3, -46.1 }, "Bronze", "Metal", turned({ 0, 0, 60 }, { Shape = "Cylinder" })),
	-- Lamp oil: two jars standing, one empty on its side; the lamp hangs from a post and gives a steady light.
	prop("OilJar", { 1.3, 0.9, 0.9 }, { 38.6, 0.65, -38.2 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.35, 0.5, 0.5 }, { 38.6, 1.45, -38.2 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("OilJar", { 1.1, 0.8, 0.8 }, { 39.6, 0.55, -37.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.3, 0.42, 0.42 }, { 39.6, 1.25, -37.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("EmptyOilJar", { 1.1, 0.8, 0.8 }, { 37.5, 0.4, -36.9 }, "Clay", "SmoothPlastic", turned({ 0, 30, 0 }, { Shape = "Cylinder" })),
	prop("LampFoot", { 1.2, 0.5, 1.2 }, { 32, 0.25, -43 }, "Stone", "Rock", SOLID),
	prop("LampPost", { 0.35, 6, 0.35 }, { 32, 3, -43 }, "Wood", "Wood", SOLID),
	prop("LampArm", { 1.8, 0.25, 0.25 }, { 32.8, 5.7, -43 }, "Wood", "Wood"),
	prop("LampHook", { 0.08, 0.6, 0.08 }, { 33.5, 5.3, -43 }, "Iron", "Metal"),
	prop("LampCage", { 0.6, 0.8, 0.6 }, { 33.5, 4.65, -43 }, "Iron", "Metal", { Transparency = 0.55 }),
	prop("LampGlow", { 0.35, 0.45, 0.35 }, { 33.5, 4.62, -43 }, "LampGlow", "SmoothPlastic"),
	-- The lean-to: a canvas sheet off a ridge pole, one corner torn and hanging, a bedroll under it.
	prop("TarpPole", { 0.3, 4.4, 0.3 }, { 42, 2.2, -36.5 }, "Wood", "Wood", SOLID),
	prop("TarpPole", { 0.3, 4.4, 0.3 }, { 42, 2.2, -43.5 }, "Wood", "Wood", SOLID),
	prop("TarpRidge", { 0.3, 0.3, 7.6 }, { 42, 4.35, -40 }, "Wood", "Wood"),
	prop("TarpCloth", { 5.4, 0.08, 7.8 }, { 43.7, 2.28, -40 }, "Canvas", "Fabric", solid({ 0, 0, -50.7 })),
	prop("TarpTornCorner", { 0.08, 2.2, 1.6 }, { 42, 3.1, -44.6 }, "Canvas", "Fabric", turned({ 0, 0, 8 })),
	prop("Bedroll", { 1.4, 0.35, 3.6 }, { 44.2, 0.18, -40.5 }, "Wool", "Fabric", turned({ 0, 5, 0 })),
	prop("BedrollRoll", { 1.4, 0.7, 0.7 }, { 44.2, 0.35, -42.5 }, "Wool", "Fabric", { Shape = "Cylinder" }),
	-- Crates. The captain's ledger page lies on the nearest one under a stone, beside a tally stick.
	prop("Crate", { 2.2, 1.6, 1.6 }, { 36.5, 0.8, -40.5 }, "Plank", "WoodPlanks", solid({ 0, 10, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 36.5, 0.35, -40.5 }, "Iron", "Metal", turned({ 0, 10, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 36.5, 1.25, -40.5 }, "Iron", "Metal", turned({ 0, 10, 0 })),
	prop("LedgerPage", { 1.3, 0.04, 1.7 }, { 36.5, 1.62, -40.5 }, "Parchment", "SmoothPlastic", turned({ 0, 18, 0 })),
	prop("LedgerStone", { 0.55, 0.35, 0.45 }, { 36.9, 1.8, -40.1 }, "Stone", "Rock", turned({ 0, 25, 0 })),
	prop("TallyStick", { 0.1, 0.1, 1.2 }, { 36.1, 1.66, -40.9 }, "Wood", "Wood", turned({ 0, -30, 0 })),
	prop("Crate", { 2.2, 1.6, 1.6 }, { 38.9, 0.8, -41.4 }, "Plank", "WoodPlanks", solid({ 0, -6, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 38.9, 0.35, -41.4 }, "Iron", "Metal", turned({ 0, -6, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 38.9, 1.25, -41.4 }, "Iron", "Metal", turned({ 0, -6, 0 })),
	prop("Crate", { 1.8, 1.3, 1.3 }, { 38.9, 2.25, -41.3 }, "Plank", "WoodPlanks", solid({ 0, 22, 0 })),
	prop("CrateBand", { 1.86, 0.12, 1.36 }, { 38.9, 2.25, -41.3 }, "Iron", "Metal", turned({ 0, 22, 0 })),
	-- A mattock against the stacked crates.
	prop("MattockHaft", { 0.2, 3, 0.2 }, { 40.25, 1.5, -42.6 }, "Wood", "Wood", turned({ 0, 0, 15 })),
	prop("MattockHead", { 1.6, 0.25, 0.25 }, { 39.85, 2.95, -42.6 }, "Iron", "Metal", turned({ 0, 0, 15 })),
	-- A barrow of spoil near the next plot.
	prop("BarrowTray", { 1.4, 0.7, 2.2 }, { 9, 1.1, -47 }, "Plank", "WoodPlanks", solid({ -6, 0, 0 })),
	prop("BarrowLoad", { 1.2, 0.3, 1.9 }, { 9, 1.5, -47 }, "Spoil", "Sand", turned({ -6, 0, 0 })),
	prop("BarrowWheel", { 0.25, 1.1, 1.1 }, { 9, 0.55, -48.5 }, "Wood", "Wood", { Shape = "Cylinder" }),
	prop("BarrowHandle", { 0.15, 0.15, 2 }, { 8.5, 0.75, -45.6 }, "Wood", "Wood", turned({ -15, 0, 0 })),
	prop("BarrowHandle", { 0.15, 0.15, 2 }, { 9.5, 0.75, -45.6 }, "Wood", "Wood", turned({ -15, 0, 0 })),
	prop("BarrowLeg", { 0.15, 0.7, 0.15 }, { 8.5, 0.35, -46.2 }, "Wood", "Wood"),
	prop("BarrowLeg", { 0.15, 0.7, 0.15 }, { 9.5, 0.35, -46.2 }, "Wood", "Wood"),
	-- The next plot, staked and strung, not yet opened.
	prop("PlotStake", { 0.15, 1, 0.15 }, { 9, 0.4, -40 }, "Wood", "Wood"),
	prop("PlotStake", { 0.15, 1, 0.15 }, { 14, 0.4, -40 }, "Wood", "Wood"),
	prop("PlotStake", { 0.15, 1, 0.15 }, { 9, 0.4, -42.2 }, "Wood", "Wood"),
	prop("PlotStake", { 0.15, 1, 0.15 }, { 14, 0.4, -42.2 }, "Wood", "Wood"),
	prop("PlotString", { 5, 0.04, 0.04 }, { 11.5, 0.8, -40 }, "Cord", "Fabric"),
	prop("PlotString", { 5, 0.04, 0.04 }, { 11.5, 0.8, -42.2 }, "Cord", "Fabric"),
	prop("PlotString", { 0.04, 0.04, 2.2 }, { 9, 0.8, -41.1 }, "Cord", "Fabric"),
	prop("PlotString", { 0.04, 0.04, 2.2 }, { 14, 0.8, -41.1 }, "Cord", "Fabric"),
	-- Last night's fire, cold: a ring of stones, two charred logs and ash.
	prop("FireAsh", { 0.08, 2, 2 }, { 24, 0.04, -51 }, "Ash", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("CharredLog", { 1.6, 0.35, 0.35 }, { 24, 0.2, -51 }, "Char", "Basalt", turned({ 0, 30, 0 })),
	prop("CharredLog", { 1.5, 0.32, 0.32 }, { 24.1, 0.45, -51.1 }, "Char", "Basalt", turned({ 0, -45, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 25.3, 0.2, -51 }, "Stone", "Rock", turned({ 0, 10, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 24.65, 0.2, -49.9 }, "Stone", "Rock", turned({ 0, 70, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 23.35, 0.2, -49.9 }, "Stone", "Rock", turned({ 0, 130, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 22.7, 0.2, -51 }, "Stone", "Rock", turned({ 0, 190, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 23.35, 0.2, -52.1 }, "Stone", "Rock", turned({ 0, 250, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 24.65, 0.2, -52.1 }, "Stone", "Rock", turned({ 0, 310, 0 })),
} :: { Prop })

-- Two looping beds, both quiet and short-reaching. Keys are PresentationAssets.Audio slots (project-owned uploads).
Camp.Sounds = table.freeze({
	{ Name = "LampBurning", Key = "VesperTorch", On = "LampGlow", Volume = 0.25, Reach = 40 },
	{ Name = "WindInTarp", Key = "Wind", On = "TarpCloth", Volume = 0.105, Reach = 50 },
} :: { CampSound })
-- One steady lamp light. Nothing in the camp flickers or pulses.
Camp.Light = table.freeze({ On = "LampGlow", Range = 16, Brightness = 0.9 })

-- The ledger page (antislop, story-grimdark 3.6: a soldier's-eye list, not a speech). The camp shows what the
-- page lists: grave six is the opened cist, the lamp oil, the broken spade, three diggers.
Camp.Ledger = table.freeze({
	Title = "Dig ledger, Canyon Tomb",
	Lines = table.freeze({
		"Grave 1. Bones in linen, no goods. Filled in again.",
		"Grave 2. Bell-bronze bowl, rim cracked. Compact weigher, Qasr Melh. 3 ore.",
		"Grave 3. Two bell clappers, one belt hook. Compact weigher. 4 ore.",
		"Grave 4. Small bell, whole. Held back for the steward. Not in the weigher's book.",
		"Grave 5. Bowl and prayer beads. Bowl to the weigher, 2 ore. Beads sold at the bazaar, 1 ore.",
		"Grave 6. Opened. Bones in cloth and a bowl. Not yet weighed.",
		"Paid out: three diggers, 1 ore a day each. Lamp oil, two jars. One spade broken.",
		"A Chapter monk asked at the cistern about the old graves. Work the forecourt after dark.",
	}),
})

-- Shown to a reader without the Flag: one who has not fought the captain, or did too little of the damage to earn it.
Camp.Refusal = "Only someone who fought the captain can read this."

-- World x, z of a point in the camp frame (CFrame.Angles(0, yaw, 0) convention).
function Camp.toWorld(lx: number, lz: number): (number, number)
	local r = math.rad(Camp.Frame.Yaw)
	return Camp.Frame.X + lx * math.cos(r) + lz * math.sin(r), Camp.Frame.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The reading card (GraveRobberCampService.showPage), in pixels. The lines scale down to fit but never below MinBody;
-- test_grave_robbers checks the lines fit at MinBody with a wide margin.
Camp.Page = table.freeze({ Width = 470, Height = 400, Pad = 14, TitleHeight = 26, TitleSize = 22, Gap = 8, Body = 17, MinBody = 14 })

-- The page's lines as one block (the title is shown above it).
-- The diggers' idle dig (GraveRobberCampService.dig): while a camp digger stands unengaged at its pit, the server
-- plays Clip on it with a spade in its right hand (Haft and Blade, in RightHand space) and its blade hidden. The
-- clip's "Dig" marker names the Blade part, so Footsteps.dig throws the earth there. Clip is
-- assets/animations/grave_robbers/GraveRobberDigger_Dig.rbxmx as uploaded; with Clip "" no one digs.
Camp.Dig = table.freeze({
	Clip = "rbxassetid://91195697744724", -- uploaded 14 Dec (creator yes 16:40)
	Modes = table.freeze({ Idle = true, Patrol = true }), -- AIService modes with no player engaged
	MaxSpeed = 1, -- studs/s: a foe walking home is not digging
	Attribute = "AsuraAnimationPlaying", -- FighterAnimations leaves a model alone while this is set
	-- tools/animation/grave_robbers/dig_clip.py prints these: the haft runs from the right hand to the left hand's spot.
	Grip = { -0.8933, 0.2971, -0.7442 },
	Below = 1.85, -- haft length past the right hand toward the blade
	Above = 2.0, -- haft length past the right hand toward the left
	Haft = { Name = "SpadeHaft", Width = 0.16, Color = "Wood", Material = "Wood" },
	-- A spade outline, not a plank: a socket narrower than the blade (its shoulders), a square-topped blade, and a
	-- rounded cutting end (a disc as wide as the blade, centred on its lower edge) with a bright worn rim.
	Blade = { Name = "SpadeBlade", Width = 0.8, Length = 0.45, Thick = 0.08, Color = "WornSteel", Material = "Metal" },
	Socket = { Name = "SpadeSocket", Width = 0.22, Length = 0.24, Color = "WornSteel", Material = "Metal" },
	Tip = { Name = "SpadeTip", Color = "WornSteel", Material = "Metal", Shape = "Cylinder" },
	Edge = { Name = "SpadeEdge", Band = 0.06, Color = "SteelEdge", Material = "Metal", Shape = "Cylinder" },
})

-- Whether a camp digger should be digging now (the service also needs Dig.Clip set).
function Camp.shouldDig(mode: string?, speed: number, health: number): boolean
	return health > 0 and mode ~= nil and Camp.Dig.Modes[mode] == true and speed <= Camp.Dig.MaxSpeed
end

function Camp.ledgerText(): string
	return table.concat(Camp.Ledger.Lines, "\n")
end

return table.freeze(Camp)
