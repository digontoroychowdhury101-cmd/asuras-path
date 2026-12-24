--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/HiddenWalls
-- Expansion M3-01, "Walls that remember" (DESIGN.md EX-12). Three sealed stone stores, one each in the Bellwood, the
-- Saltreach and Frostmere Heads. A thin crack in the front shows only from the left. Three hits on it open the store
-- for the player who struck it, and a room behind holds one readable find (template T1).
-- Engine-free data: one row per wall, the shared shell every wall is cut from, each room's props and its find. The
-- server builds them (Services/HiddenWallService); the client shows a wall open to the players who opened it
-- (StarterPlayerScripts/HiddenWalls); tools/test_walls_that_remember.luau checks the rows against the ground.
--
-- Wall frame: origin at the room's floor centre, turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the front,
-- which faces the nearest road; +X is the right as seen from the road. At = { x, y, z } with y the centre's height
-- above the floor. The floor is the plinth top, at Floor (world Y): the highest heightAt under the plinth plus the
-- written voxel lift (2) plus 0.3, so the plinth never floats and its sides sink into the ground.

export type Paint = { Color: string, Material: string }
export type Part = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Paint: string?, -- a key of the wall's Paints (shell rows)
	Color: string?, -- a key of HiddenWalls.Colors (room rows)
	Material: string?, -- an Enum.Material name (room rows)
	Role: string, -- Shell, Seal, Crack, Chip, Rubble, Dress or Prop; Notice or Clue on a roadside notice
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?,
}
-- A roadside notice that hints at a wall (optional). Frame as a wall's: origin at the footing's top centre, -Z faces the
-- road, Floor = the highest heightAt under the footing + FloorLift + FloorPad.
export type Clue = { X: number, Z: number, Y: number, Floor: number, Yaw: number, Road: string, Why: string, Object: string,
	Title: string, Line: string }
export type Wall = {
	Id: string, -- also the discovery id saved when the wall opens
	Region: string,
	Name: string,
	X: number,
	Z: number,
	Y: number, -- heightAt(X, Z)
	Floor: number,
	Yaw: number,
	Road: string, -- the road the front faces ("A>B" in Overworld.terrainData().Roads)
	Why: string,
	Paints: { [string]: Paint },
	Room: { Part },
	Prop: { Part: string, Object: string, Title: string, Lines: { string } },
	Light: { On: string, Range: number, Brightness: number },
	Sound: { Name: string, Key: string, On: string, Volume: number, Reach: number },
	Clue: Clue?, -- nil: no notice (M3-01's three walls)
}

local Kit = {}

Kit.Tag = "AsuraHiddenWall" -- CollectionService tag on each built wall model
Kit.WallAttribute = "AsuraWallId" -- on the model: the wall's id (its discovery)
Kit.RoleAttribute = "AsuraWallRole" -- on each part: its Role
Kit.FloorLift = 2 -- the written voxel surface stands this far above heightAt
Kit.FloorPad = 0.3 -- the plinth top stands this far above the highest written ground under it
Kit.PlinthHalf = 6.5
-- Card budget (M3-01): each wall and room under 60 parts, at most one sound.
Kit.MaxParts = 60
Kit.MaxSounds = 1
-- Streaming: a wall is raised while a player is within Activate studs of it (XZ) and its region's terrain is
-- written, and taken down UnloadAfter seconds after the last player leaves that range.
Kit.Activate = 600
Kit.UnloadAfter = 60
-- The front plane and the sealed opening (local frame).
Kit.Front = -5.5
Kit.SealHalf = 2
Kit.SealHeight = 6
-- A swing counts as a hit on the seal when, at the end of its active window, the swinger's root stands in front
-- of the seal (within Reach studs of the front plane and Side studs past either edge, Low..High above the floor),
-- faces into it (the look's share along local +Z at least Facing) and the blade's tip reached within Short studs
-- of the front plane. Counted hits on one wall are at least MinGap seconds apart; HitsToOpen opens it.
Kit.Hit = { Reach = 7, Side = 1.5, Low = -1, High = 8, Facing = 0.5, Short = 1, MinGap = 0.35 }
Kit.HitsToOpen = 3
Kit.ReadDistance = 6

Kit.Colors = table.freeze({
	Granite = { 122, 120, 110 },
	GraniteDark = { 92, 90, 84 },
	Moss = { 86, 102, 64 },
	Sandstone = { 178, 152, 114 },
	SandstoneDark = { 146, 122, 90 },
	SaltCrust = { 228, 224, 212 },
	FrostStone = { 126, 132, 138 },
	BasaltGrey = { 84, 88, 94 },
	Snow = { 236, 240, 244 },
	Seam = { 22, 20, 19 },
	Wood = { 98, 74, 52 },
	Plank = { 122, 94, 64 },
	Clay = { 150, 90, 60 },
	Bronze = { 128, 96, 52 },
	Iron = { 70, 68, 66 },
	Wax = { 222, 208, 176 },
	Slate = { 58, 60, 64 },
	Salt = { 232, 230, 222 },
	Cord = { 104, 84, 58 },
	Linen = { 198, 186, 160 },
	Wool = { 98, 84, 70 },
} :: { [string]: { number } })

local UPRIGHT = { 0, 0, 90 } -- a Cylinder's axis is its local X; this stands it up

local function part(name: string, size: { number }, at: { number }, role: string, extra: { [string]: any }?): Part
	local row: any = { Name = name, Size = size, At = at, Role = role }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Part
end
local function dress(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local more: { [string]: any } = { Color = color, Material = material }
	for key, value in extra or {} do
		more[key] = value
	end
	return part(name, size, at, "Dress", more)
end

-- The shell every wall shares: a plinth, four walls (the front split round a 4 by 6 opening), a two-step roof and
-- four corner stones. Interior 8 by 8, 7 high. The opening is sealed by two stone halves. The right half stands
-- 0.6 proud of the front, and the crack is three thin dark slabs on its left-facing side, joined end to end into one
-- zig-zag fracture (each leans about local X, in the face's own plane, so no end sinks into the stone): seen from the
-- left they read as one break line, from the front they are edge-on, and from the right the proud half hides them.
-- Two chips lie under the crack for everyone. Rubble stays hidden until the wall opens for a player.
Kit.Shell = table.freeze({
	part("Plinth", { 13, 4, 13 }, { 0, -2, 0 }, "Shell", { Paint = "Base", Solid = true }),
	part("BackWall", { 11, 7, 1.5 }, { 0, 3.5, 4.75 }, "Shell", { Paint = "Stone", Solid = true }),
	part("LeftWall", { 1.5, 7, 8 }, { -4.75, 3.5, 0 }, "Shell", { Paint = "Stone", Solid = true }),
	part("RightWall", { 1.5, 7, 8 }, { 4.75, 3.5, 0 }, "Shell", { Paint = "Stone", Solid = true }),
	part("FrontPierLeft", { 3.5, 7, 1.5 }, { -3.75, 3.5, -4.75 }, "Shell", { Paint = "Stone", Solid = true }),
	part("FrontPierRight", { 3.5, 7, 1.5 }, { 3.75, 3.5, -4.75 }, "Shell", { Paint = "Stone", Solid = true }),
	part("Lintel", { 4, 1, 1.5 }, { 0, 6.5, -4.75 }, "Shell", { Paint = "Stone", Solid = true }),
	part("Roof", { 12.4, 1, 12.4 }, { 0, 7.5, 0 }, "Shell", { Paint = "Roof", Solid = true }),
	part("RoofCap", { 10, 0.8, 10 }, { 0, 8.4, 0 }, "Shell", { Paint = "Cap", Solid = true }),
	part("CornerFrontLeft", { 1.8, 7.6, 1.8 }, { -5.6, 3.8, -5.6 }, "Shell", { Paint = "Base", Solid = true }),
	part("CornerFrontRight", { 1.8, 7.6, 1.8 }, { 5.6, 3.8, -5.6 }, "Shell", { Paint = "Base", Solid = true }),
	part("CornerBackLeft", { 1.8, 7.6, 1.8 }, { -5.6, 3.8, 5.6 }, "Shell", { Paint = "Base", Solid = true }),
	part("CornerBackRight", { 1.8, 7.6, 1.8 }, { 5.6, 3.8, 5.6 }, "Shell", { Paint = "Base", Solid = true }),
	part("SealLeft", { 2.05, 6, 1.5 }, { -0.975, 3, -4.75 }, "Seal", { Paint = "Stone", Solid = true }),
	part("SealRight", { 1.95, 6, 2.1 }, { 1.025, 3, -5.05 }, "Seal", { Paint = "Stone", Solid = true }),
	part("CrackLow", { 0.06, 1.96, 0.22 }, { 0.02, 1.096, -5.717 }, "Crack", { Paint = "Dark", Turn = { 5, 0, 0 } }),
	part("CrackMid", { 0.06, 1.96, 0.22 }, { 0.02, 2.986, -5.75 }, "Crack", { Paint = "Dark", Turn = { -7, 0, 0 } }),
	part("CrackHigh", { 0.06, 1.96, 0.22 }, { 0.02, 4.875, -5.783 }, "Crack", { Paint = "Dark", Turn = { 5, 0, 0 } }),
	part("Chip", { 0.5, 0.3, 0.4 }, { -0.6, 0.15, -6.25 }, "Chip", { Paint = "Stone", Turn = { 0, 25, 10 } }),
	part("Chip", { 0.35, 0.25, 0.3 }, { -1.1, 0.12, -5.95 }, "Chip", { Paint = "Stone", Turn = { 0, -40, 0 } }),
	part("Rubble", { 1.4, 0.7, 1.1 }, { -0.9, 0.35, -5.2 }, "Rubble", { Paint = "Stone", Turn = { 0, 20, 6 } }),
	part("Rubble", { 1.1, 0.6, 0.9 }, { 0.8, 0.3, -4.4 }, "Rubble", { Paint = "Stone", Turn = { 0, -35, 0 } }),
	part("Rubble", { 0.9, 0.5, 0.8 }, { 1.3, 0.25, -6 }, "Rubble", { Paint = "Stone", Turn = { 8, 60, 0 } }),
	part("Rubble", { 0.7, 0.4, 0.6 }, { -1.5, 0.2, -3.6 }, "Rubble", { Paint = "Stone", Turn = { 0, 10, 12 } }),
} :: { Part })

-- The roadside notice a row's Clue raises (expansion M3-07): a footing, a stone post and cap in the wall's own paints,
-- and a plank board on its road face, which carries the read prompt. As the M3-02 notices.
Kit.Notice = table.freeze({
	part("Footing", { 3, 3, 2 }, { 0, -1.5, 0 }, "Notice", { Paint = "Base", Solid = true }),
	part("Post", { 2.2, 4.4, 0.7 }, { 0, 2.2, 0.2 }, "Notice", { Paint = "Stone", Solid = true }),
	part("Cap", { 2.7, 0.45, 1.1 }, { 0, 4.625, 0.2 }, "Notice", { Paint = "Base", Solid = true }),
	part("Board", { 1.7, 1.6, 0.1 }, { 0, 2.9, -0.2 }, "Clue", { Color = "Plank", Material = "Wood" }),
} :: { Part })

-- Each draught is a quiet loop on the low crack: a fair clue for a player standing at it.
local function draught(): { Name: string, Key: string, On: string, Volume: number, Reach: number }
	return { Name = "Draught", Key = "Wind", On = "CrackLow", Volume = 0.085, Reach = 16 }
end

-- Rows. Spots were picked by a scan beside each road (tools/test_walls_that_remember.luau re-checks them): flat
-- ground off the road, within reach of it on a gentle slope, clear of every altar, landmark, POI, encounter,
-- miniboss, arena, river and dressing placement. Yaw turns the front toward the nearest road point.
Kit.Walls = table.freeze({
	{
		Id = "BellwoodHiddenRoom",
		Region = "Forest",
		Name = "Founders' store",
		X = -2790.6, Z = -2204.2, Y = 140.498, Floor = 142.96, Yaw = 51.91,
		Road = "Altar_BellTerrace>Altar_BambooShrine",
		Why = "Level leaf-litter 50 studs off the Bell Terrace to Bamboo Shrine road, 290 studs from the terrace altar",
		Paints = {
			Base = { Color = "GraniteDark", Material = "Slate" },
			Stone = { Color = "Granite", Material = "Slate" },
			Roof = { Color = "GraniteDark", Material = "Slate" },
			Cap = { Color = "Moss", Material = "Grass" },
			Dark = { Color = "Seam", Material = "Slate" },
		},
		-- The founders kept the seventh bell's mould here: a shelf, the mould in two halves, a bronze drip on the
		-- floor, and a tally board with seven cuts, the seventh struck through.
		Room = {
			dress("ShelfBlock", { 0.9, 2.2, 1.4 }, { -2.6, 1.1, 3.2 }, "GraniteDark", "Slate", { Solid = true }),
			dress("ShelfBlock", { 0.9, 2.2, 1.4 }, { 2.6, 1.1, 3.2 }, "GraniteDark", "Slate", { Solid = true }),
			dress("ShelfPlank", { 6.4, 0.3, 1.6 }, { 0, 2.35, 3.2 }, "Plank", "Wood", { Solid = true }),
			dress("MouldHalf", { 1.6, 1.8, 1.8 }, { -1.8, 3.3, 3.2 }, "Clay", "Sandstone", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("MouldHalf", { 1.6, 1.6, 1.6 }, { 0.05, 3.3, 2.85 }, "Clay", "Sandstone", { Shape = "Cylinder", Turn = { 0, 30, 0 } }),
			dress("BronzeDrip", { 0.06, 1.6, 1.6 }, { 1.4, 0.03, 1.2 }, "Bronze", "Metal", { Shape = "Cylinder", Turn = UPRIGHT }),
			part("TallyBoard", { 2.4, 1.6, 0.15 }, { 1.8, 3.3, 3.85 }, "Prop", { Color = "Wood", Material = "Wood" }),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 1.05, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 1.3, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 1.55, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 1.8, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 2.05, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 2.3, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyCut", { 0.08, 0.8, 0.03 }, { 2.55, 3.3, 3.76 }, "Seam", "Wood"),
			dress("TallyStrike", { 0.08, 1, 0.03 }, { 2.55, 3.3, 3.755 }, "Seam", "Wood", { Turn = { 0, 0, 40 } }),
			dress("Candle", { 0.5, 0.3, 0.3 }, { -2.95, 2.75, 2.65 }, "Wax", "SmoothPlastic", { Shape = "Cylinder", Turn = UPRIGHT }),
		},
		Prop = {
			Part = "TallyBoard",
			Object = "Tally board",
			Title = "Founders' tally",
			Lines = {
				"Seven moulds broken out. Six bells weighed and carried up the hill.",
				"The seventh weighed the same as the others and rang a half-tone flat.",
				"Its mould stays in here. Do not recast it.",
			},
		},
		Light = { On = "Candle", Range = 10, Brightness = 0.6 },
		Sound = draught(),
	},
	{
		Id = "SaltreachHiddenRoom",
		Region = "AridBasin",
		Name = "Weigher's cell",
		X = -8626.2, Z = -1915.8, Y = 149.146, Floor = 151.6, Yaw = -100.05,
		Road = "Altar_BasinCistern>B6_DuneRuin",
		Why = "Level sand 45 studs off the Basin Cistern to Dune Ruin road, past the last dune dressing and well clear of Qasr Melh's street",
		Paints = {
			Base = { Color = "SandstoneDark", Material = "Sandstone" },
			Stone = { Color = "Sandstone", Material = "Sandstone" },
			Roof = { Color = "SandstoneDark", Material = "Sandstone" },
			Cap = { Color = "SaltCrust", Material = "Salt" },
			Dark = { Color = "Seam", Material = "Slate" },
		},
		-- A Compact weigher's cell: a bench with a bronze scale, a heavy set of weights, a slate, salt cakes and a lamp.
		Room = {
			dress("BenchTop", { 5.5, 0.35, 1.8 }, { 0, 2.6, 2.8 }, "Plank", "Wood", { Solid = true }),
			dress("BenchLeg", { 0.4, 2.42, 1.4 }, { -2.3, 1.21, 2.8 }, "Wood", "Wood", { Solid = true }),
			dress("BenchLeg", { 0.4, 2.42, 1.4 }, { 2.3, 1.21, 2.8 }, "Wood", "Wood", { Solid = true }),
			dress("ScalePost", { 0.2, 2.2, 0.2 }, { -1.4, 3.875, 2.9 }, "Bronze", "Metal"),
			dress("ScaleBeam", { 2.6, 0.12, 0.12 }, { -1.4, 4.9, 2.9 }, "Bronze", "Metal"),
			dress("ScaleCord", { 0.04, 0.85, 0.04 }, { -2.6, 4.45, 2.9 }, "Cord", "Fabric"),
			dress("ScaleCord", { 0.04, 0.85, 0.04 }, { -0.2, 4.45, 2.9 }, "Cord", "Fabric"),
			dress("ScalePan", { 0.08, 0.9, 0.9 }, { -2.6, 4, 2.9 }, "Bronze", "Metal", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("ScalePan", { 0.08, 0.9, 0.9 }, { -0.2, 4, 2.9 }, "Bronze", "Metal", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("Weight", { 0.55, 0.5, 0.55 }, { 1, 3.025, 2.4 }, "Iron", "Metal"),
			dress("Weight", { 0.45, 0.4, 0.45 }, { 1.6, 2.975, 2.45 }, "Iron", "Metal"),
			dress("Weight", { 0.35, 0.3, 0.35 }, { 2.05, 2.925, 2.5 }, "Iron", "Metal"),
			part("WeigherSlate", { 1.4, 0.06, 1 }, { -0.2, 2.805, 3.2 }, "Prop", { Color = "Slate", Material = "Slate", Turn = { 0, 12, 0 } }),
			dress("SaltCake", { 1.4, 0.6, 0.9 }, { -2.8, 0.3, 0.8 }, "Salt", "Salt", { Turn = { 0, 10, 0 } }),
			dress("SaltCake", { 1.4, 0.6, 0.9 }, { -2.75, 0.9, 0.85 }, "Salt", "Salt", { Turn = { 0, -5, 0 } }),
			dress("Lamp", { 0.5, 0.25, 0.35 }, { 2.3, 2.9, 3.3 }, "Clay", "SmoothPlastic"),
		},
		Prop = {
			Part = "WeigherSlate",
			Object = "Weigher's slate",
			Title = "Weigher's slate",
			Lines = {
				"Light set for selling to the caravans. Heavy set for buying from the diggers.",
				"Keep the heavy set in here. The steward holds the only other key.",
			},
		},
		Light = { On = "Lamp", Range = 10, Brightness = 0.6 },
		Sound = draught(),
	},
	{
		Id = "FrostmereHiddenRoom",
		Region = "Snowfields",
		Name = "Chapter lake store",
		X = -3748.6, Z = -6042.2, Y = 578.204, Floor = 581, Yaw = 51.04,
		Road = "Altar_SnowRefuge>S4_LakeMargin",
		Why = "Level snow 60 studs off the Snow Refuge to Lake Margin road, 500 studs short of the frozen lake",
		Paints = {
			Base = { Color = "BasaltGrey", Material = "Basalt" },
			Stone = { Color = "FrostStone", Material = "Slate" },
			Roof = { Color = "BasaltGrey", Material = "Slate" },
			Cap = { Color = "Snow", Material = "Snow" },
			Dark = { Color = "Seam", Material = "Slate" },
		},
		-- The Ossuary Chapter's store by the lake road: a stone ledge, a burial roll tied with cord, a coil of cord,
		-- a folded blanket, an ice spear in the corner and a candle stub.
		Room = {
			dress("Ledge", { 7, 1.4, 1.6 }, { 0, 0.7, 3.2 }, "BasaltGrey", "Basalt", { Solid = true }),
			part("BurialRoll", { 1.6, 0.5, 0.5 }, { 0.8, 1.65, 3.1 }, "Prop", { Color = "Linen", Material = "Fabric", Shape = "Cylinder", Turn = { 0, 15, 0 } }),
			dress("RollCord", { 0.08, 0.54, 0.54 }, { 0.8, 1.65, 3.1 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 15, 0 } }),
			dress("CordCoil", { 0.2, 0.7, 0.7 }, { -1.8, 1.5, 3.2 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("Blanket", { 1.2, 0.2, 0.9 }, { -0.8, 1.5, 3 }, "Wool", "Fabric", { Turn = { 0, -8, 0 } }),
			dress("SpearShaft", { 0.12, 5.5, 0.12 }, { -3.4, 2.75, 3.4 }, "Wood", "Wood", { Turn = { 0, 0, -6 } }),
			dress("SpearHead", { 0.1, 0.7, 0.25 }, { -3.07, 5.83, 3.4 }, "Iron", "Metal", { Turn = { 0, 0, -6 } }),
			dress("Candle", { 0.4, 0.3, 0.3 }, { 2.6, 1.6, 3.3 }, "Wax", "SmoothPlastic", { Shape = "Cylinder", Turn = UPRIGHT }),
		},
		Prop = {
			Part = "BurialRoll",
			Object = "Burial roll",
			Title = "Chapter roll, lake post",
			Lines = {
				"Taken from under the ice this winter: four. Named three.",
				"The fourth wore no cord. Buried with the others all the same.",
			},
		},
		Light = { On = "Candle", Range = 10, Brightness = 0.6 },
		Sound = draught(),
	},
	-- Expansion M3-07 (template T2): the fourth wall, on the same shell, rules and draught.
	{
		Id = "AmberfallHiddenRoom",
		Region = "GoldenRavine",
		Name = "Wardens' cord store",
		X = -6648.0, Z = -3807.2, Y = 337.565, Floor = 340.36, Yaw = -107.42,
		Road = "G4_FarSide>G4_NorthRim",
		Why = "Level sandstone 58 studs off the Far Side to North Rim road in Amberfall Ravine, 448 studs from the Wardens' cliff monastery",
		Paints = {
			Base = { Color = "SandstoneDark", Material = "Sandstone" },
			Stone = { Color = "Sandstone", Material = "Sandstone" },
			Roof = { Color = "SandstoneDark", Material = "Sandstone" },
			Cap = { Color = "Moss", Material = "Grass" },
			Dark = { Color = "Seam", Material = "Slate" },
		},
		-- The Bell Wardens' spare cords: a peg rail on two posts with seven pegs. Six hold an oiled bell cord, coiled with
		-- its tail hanging; the seventh holds a small loop of grey twine. A bench with the ledger and a candle, and an oil
		-- jar with a rag over its mouth.
		Room = {
			dress("RackPost", { 0.4, 5.2, 0.4 }, { -3.3, 2.6, 3.6 }, "Wood", "Wood", { Solid = true }),
			dress("RackPost", { 0.4, 5.2, 0.4 }, { 3.3, 2.6, 3.6 }, "Wood", "Wood", { Solid = true }),
			part("PegRail", { 7, 0.5, 0.3 }, { 0, 4.6, 3.75 }, "Prop", { Color = "Plank", Material = "Wood" }),
			dress("Peg", { 0.14, 0.14, 0.5 }, { -2.7, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { -1.8, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { -0.9, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { 0, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { 0.9, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { 1.8, 4.6, 3.35 }, "Wood", "Wood"),
			dress("Peg", { 0.14, 0.14, 0.5 }, { 2.7, 4.6, 3.35 }, "Wood", "Wood"),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { -2.7, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { -1.8, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { -0.9, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { 0, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { 0.9, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordCoil", { 0.2, 0.76, 0.76 }, { 1.8, 4.28, 3.3 }, "Cord", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { -2.52, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { -1.62, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { -0.72, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { 0.18, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { 1.08, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("CordTail", { 0.09, 1.5, 0.09 }, { 1.98, 3.2, 3.32 }, "Cord", "Fabric"),
			dress("TwineLoop", { 0.06, 0.5, 0.5 }, { 2.7, 4.42, 3.3 }, "FrostStone", "Fabric", { Shape = "Cylinder", Turn = { 0, 90, 0 } }),
			dress("Bench", { 2.2, 1.4, 1.2 }, { 2.2, 0.7, 2.4 }, "SandstoneDark", "Sandstone", { Solid = true }),
			dress("LedgerCover", { 1.06, 0.05, 0.78 }, { 1.9, 1.425, 2.4 }, "Wood", "Wood", { Turn = { 0, -12, 0 } }),
			dress("Ledger", { 1, 0.12, 0.72 }, { 1.9, 1.51, 2.4 }, "Linen", "Fabric", { Turn = { 0, -12, 0 } }),
			dress("Candle", { 0.5, 0.3, 0.3 }, { 2.9, 1.65, 2.6 }, "Wax", "SmoothPlastic", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("OilJar", { 0.9, 0.8, 0.8 }, { -2.5, 0.45, 2.5 }, "Clay", "SmoothPlastic", { Shape = "Cylinder", Turn = UPRIGHT }),
			dress("OilRag", { 0.7, 0.06, 0.5 }, { -2.5, 0.93, 2.5 }, "Wool", "Fabric", { Turn = { 0, 20, 0 } }),
		},
		Prop = {
			Part = "PegRail",
			Object = "Cord rack",
			Title = "Wardens' cord rack",
			Lines = {
				"Six bell cords hang oiled and coiled, rung each dawn by the sister house.",
				"The seventh peg holds a loop of grey twine, never oiled.",
				"A margin note reads: ring the six, since a quiet bell is not a bell at rest.",
			},
		},
		Light = { On = "Candle", Range = 10, Brightness = 0.6 },
		Sound = draught(),
		Clue = {
			X = -6504.7, Z = -3455.6, Y = 302.929, Floor = 305.5, Yaw = -32.96,
			Road = "G4_FarSide>G4_NorthRim",
			Why = "Beside the Far Side to North Rim road in Amberfall Ravine, 380 studs south of the store, passed on the way to it",
			Object = "Notice board",
			Title = "Wardens' notice",
			Line = "Spare cords for the Wardens' bells are kept up this road, where the stone breathes cold.",
		},
	},
} :: { Wall })

-- The wall with this id, or nil.
function Kit.byId(id: string): Wall?
	for _, wall in Kit.Walls do
		if wall.Id == id then
			return wall
		end
	end
	return nil
end

-- Every part row of a wall: the shared shell, then its room.
function Kit.partsOf(wall: Wall): { Part }
	local out = table.clone(Kit.Shell) :: { Part }
	for _, row in wall.Room do
		table.insert(out, row)
	end
	return out
end

-- Colour key and material name of a row on this wall (shell rows through the wall's Paints).
function Kit.look(wall: Wall, row: Part): (string, string)
	if row.Paint then
		local paint = wall.Paints[row.Paint]
		return paint.Color, paint.Material
	end
	return row.Color :: string, row.Material :: string
end

-- World x, z of a point in the wall frame (CFrame.Angles(0, yaw, 0) convention).
function Kit.toWorld(wall: Wall, lx: number, lz: number): (number, number)
	local r = math.rad(wall.Yaw)
	return wall.X + lx * math.cos(r) + lz * math.sin(r), wall.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The set of ids in an AsuraDiscoveries attribute (sorted, comma-joined; nil or "" before the profile loads).
function Kit.parseFound(raw: any): { [string]: boolean }
	local found: { [string]: boolean } = {}
	if type(raw) == "string" then
		for id in string.gmatch(raw, "[^,]+") do
			found[id] = true
		end
	end
	return found
end

-- The find's reading as one block (the title is shown above it).
function Kit.textOf(wall: Wall): string
	return table.concat(wall.Prop.Lines, "\n")
end

-- The reading card (HiddenWallService.showNote), in pixels. The lines scale down to fit but never below MinBody.
Kit.Page = table.freeze({ Width = 440, Height = 200, Pad = 14, TitleHeight = 26, TitleSize = 22, Gap = 8, Body = 17, MinBody = 14 })

return table.freeze(Kit)
