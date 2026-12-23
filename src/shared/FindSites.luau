--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/FindSites
-- Where each find (NarrativeCatalog.Finds) stands in the world, and what it is built from. A find is read once in place
-- through WorldService.ReadFind under its own id, pays nothing, and is never a POI: a POI is recorded by proximity
-- (Overworld.revealedAt), which would record the find before anyone read it. Engine-free data: Services/FindService raises
-- the sites near players; tools/test_find_sites.luau checks them against the catalog and the ground.
--
-- Site frame: origin at the floor (Floor, world Y) over X, Z, turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the
-- front, which faces the way a player arrives. At = { x, y, z } with y the centre's height above the floor; a row with On
-- is placed in that earlier row's own frame instead. Floor is heightAt(X, Z) plus the written voxel lift (2) plus 0.3, as
-- for the hidden walls, so nothing floats. Parts only, never MeshParts: Snowfields stands at its MeshParts budget.

export type Part = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	On: string?, -- an earlier row's Name: At and Turn are in that part's frame
	Color: string, -- a key of FindSites.Colors
	Material: string, -- an Enum.Material name
	Role: string, -- Base, Dress or Prop (the part that carries the prompt)
	Solid: boolean?,
}
export type Site = {
	Id: string, -- the find's id in NarrativeCatalog.Finds, and its discovery id
	Region: string,
	X: number,
	Z: number,
	Y: number, -- heightAt(X, Z)
	Floor: number,
	Yaw: number,
	Why: string,
	Parts: { Part },
	Prop: string,
}

local Kit = {}

-- Uploaded model asset ids for the finds (the Expansion chat builds the five props), keyed by site Id, e.g.
-- RingedScale = "rbxassetid://123". A model's pivot is its foot centre, set on the site floor at the site's yaw. When one
-- is set and loads, it stands in for the part build: the parts stay, invisible, as the prompt anchor and the collision.
Kit.Models = {
	WardenRopeWard = "rbxassetid://75370004120092",
	ScrapedStarChart = "rbxassetid://102321468238536",
	CompactBuyersTag = "rbxassetid://116740602039159",
	RingedScale = "rbxassetid://84221593438454",
	-- over the 20 MB upload limit, so split verbatim (tools/assets/glb_split.py; work/finds_up4/slate_split_proof.md):
	-- Center is each part's bounding-box centre in the site frame, from the split's foot-space centres.
	OssuaryLookout = {
		{ Id = "rbxassetid://103083661127888", Center = { 0.0, 1.2222, 0.0 } }, -- rock and its rime, atlas maps
		{ Id = "rbxassetid://129429097363954", Center = { 0.2533, 1.1805, 1.2558 } }, -- the slate
	},
} :: { [string]: string | { { Id: string, Center: { number } } } }

Kit.Tag = "AsuraFindSite" -- CollectionService tag on each built site model
Kit.SiteAttribute = "AsuraFindId"
Kit.RoleAttribute = "AsuraFindRole"
Kit.FloorLift = 2
Kit.FloorPad = 0.3
Kit.Activate = 400 -- raised while a player is within this many studs (XZ) and the region's terrain is written
Kit.UnloadAfter = 60
Kit.TouchDistance = 8 -- the prompt's reach; the server allows 2 studs of slack
Kit.MaxParts = 16
-- The reading card, as the easter eggs' (EasterEggs.Page).
Kit.Page = table.freeze({ Width = 380, Height = 120, Pad = 12, TitleHeight = 24, TitleSize = 20, Gap = 6, Body = 17, MinBody = 14 })

Kit.Colors = table.freeze({
	FrostStone = { 126, 132, 138 },
	BasaltGrey = { 84, 88, 94 },
	Slate = { 58, 60, 64 },
	Scratch = { 168, 170, 172 },
	Rime = { 214, 228, 236 },
	Snow = { 236, 240, 244 },
	OldWood = { 92, 72, 52 },
	PaleWood = { 150, 124, 92 },
	Hemp = { 150, 132, 96 },
	WardenCloth = { 78, 80, 104 },
	AmberStone = { 168, 128, 82 },
	SunWood = { 138, 104, 70 },
	SaltWhite = { 232, 228, 218 },
	Iron = { 70, 70, 74 },
	SandDrift = { 196, 164, 118 },
	WyrmScale = { 92, 138, 172 }, -- azure, so the shed scale shows on dark basalt in the gallery's shade
	Ash = { 96, 94, 92 },
} :: { [string]: { number } })

local function part(name: string, size: { number }, at: { number }, color: string, material: string, role: string, extra: { [string]: any }?): Part
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material, Role = role }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Part
end

-- The slate's scratches: six short pale cuts across its upper face, one per night watched, a hair proud of the face.
local function scratches(): { Part }
	local rows: { Part } = {}
	for i, x in { -0.7, -0.44, -0.18, 0.08, 0.34, 0.6 } do
		table.insert(rows, part("Scratch", { 0.05, 0.4, 0.02 }, { x, 0.3 + (i % 2) * 0.05, -0.11 }, "Scratch", "Slate", "Dress",
			{ On = "Slate", Turn = { 0, 0, if i % 2 == 0 then 6 else -5 } }))
	end
	return rows
end

local sites: { Site } = {
	{
		Id = "OssuaryLookout",
		Region = "Snowfields",
		-- the lookout ledge (Overworld TerrainDef.Frostmere, pad LookoutLedge at 459), at the foot of its lantern
		X = -2010, Z = -4440, Y = 459, Floor = 461.3, Yaw = 90,
		Why = "The south shoulder lookout over the ossuary court (ROUTE_STUDY 7.1): the ledge the climb ends on, facing the path's last leg",
		Prop = "Slate",
		Parts = {
			part("Rock", { 3.6, 2.4, 2.8 }, { 0, 1.0, 0.2 }, "BasaltGrey", "Rock", "Base", { Turn = { 0, 12, 4 }, Solid = true }),
			part("RockSpall", { 1.6, 1.1, 1.4 }, { 1.7, 0.45, -0.6 }, "FrostStone", "Rock", "Base", { Turn = { 8, -20, 0 }, Solid = true }),
			part("Snowcap", { 3.0, 0.35, 2.2 }, { 0.1, 2.3, 0.4 }, "Snow", "Snow", "Dress", { Turn = { 0, 12, 3 } }),
			-- the slate leans on the rock's west face, its foot frozen into a skin of rime
			part("Slate", { 2.0, 1.5, 0.2 }, { -0.05, 0.95, -1.4 }, "Slate", "Slate", "Prop", { Turn = { 18, 0, 0 } }), -- top back against the rock
			part("RimeFoot", { 2.3, 0.32, 0.55 }, { 0, -0.7, 0.02 }, "Rime", "Glacier", "Dress", { On = "Slate" }),
			part("RimeEdge", { 0.24, 1.1, 0.3 }, { 0.98, -0.1, 0 }, "Rime", "Glacier", "Dress", { On = "Slate", Turn = { 0, 0, 4 } }),
		},
	},
	{
		Id = "WardenRopeWard",
		Region = "Forest",
		-- the boulder field past the Gateway Glade, behind Start_Rock_0009 from the glade-to-Terrace road (52 studs off it)
		X = -2412.1, Z = -1543.4, Y = 64.913, Floor = 68.03, Yaw = -6.2,
		Why = "The first sheltered stop out of the glade: a Bell Warden staked a rope ward here, out of sight of the road",
		Prop = "Tag",
		Parts = {
			part("Footstones", { 1.4, 0.6, 1.2 }, { 0.2, 0.1, 0.3 }, "BasaltGrey", "Rock", "Base", { Solid = true, Turn = { 0, 25, 0 } }),
			part("Stake", { 0.5, 4.2, 0.5 }, { 0, 1.8, 0 }, "OldWood", "Wood", "Base", { Turn = { 0, 0, 4 }, Solid = true }),
			part("RopeHigh", { 0.62, 0.22, 0.62 }, { 0, 1.0, 0 }, "Hemp", "Fabric", "Dress", { On = "Stake" }),
			part("RopeLow", { 0.62, 0.22, 0.62 }, { 0, 0.6, 0 }, "Hemp", "Fabric", "Dress", { On = "Stake", Turn = { 0, 0, 8 } }),
			part("RopeEnd", { 0.12, 1.4, 0.12 }, { 0.36, 0.1, 0 }, "Hemp", "Fabric", "Dress", { On = "Stake", Turn = { 0, 0, 12 } }),
			part("Cloth", { 0.5, 0.9, 0.04 }, { -0.3, 1.5, -0.27 }, "WardenCloth", "Fabric", "Dress", { On = "Stake", Turn = { 0, 0, -6 } }),
			part("Tag", { 1.1, 0.7, 0.1 }, { 0, 1.4, -0.3 }, "PaleWood", "Wood", "Prop", { On = "Stake" }),
		},
	},
	{
		Id = "ScrapedStarChart",
		Region = "GoldenRavine",
		-- the far-side rim, in the lee of an Amber_Fallen_Log, 45 studs off G4_FarSide>G4_NorthRim
		X = -6376.1, Z = -3324.2, Y = 297.866, Floor = 300.39, Yaw = -103.6,
		Why = "A rest out of the wind just past the crossing, near the monastery road: a star chart left on a flat stone",
		Prop = "Chart",
		Parts = {
			part("Stone", { 2.6, 0.8, 2.0 }, { 0, 0.2, 0.2 }, "AmberStone", "Sandstone", "Base", { Solid = true, Turn = { 0, 10, 2 } }),
			part("Chart", { 1.8, 0.12, 1.3 }, { 0, 0.66, 0 }, "Slate", "Slate", "Prop", { Turn = { 0, 15, 0 } }),
			part("Weight", { 0.4, 0.3, 0.35 }, { 0.6, 0.2, 0.4 }, "BasaltGrey", "Rock", "Dress", { On = "Chart" }),
		},
	},
	{
		Id = "CompactBuyersTag",
		Region = "AridBasin",
		-- a hollow below the caravan road above the kiln works, behind Tide_Boulder_C, 51 studs off Altar_BasinCistern>B3_KilnWorks
		X = -8377.2, Z = -3230.2, Y = 132.143, Floor = 134.7, Yaw = 137.4,
		Why = "A kiln hand's spot out of sight of the caravan road: a Compact crate, its buyer's tag still nailed on",
		Prop = "Tag",
		Parts = {
			part("Drift", { 2.8, 0.4, 1.4 }, { 0.2, -0.1, 0.6 }, "SandDrift", "Sand", "Dress"),
			part("Crate", { 2.0, 1.6, 1.6 }, { 0, 0.6, 0 }, "SunWood", "WoodPlanks", "Base", { Solid = true, Turn = { 0, 8, 0 } }),
			part("Lid", { 2.1, 0.15, 1.7 }, { 0, 0.86, 0.05 }, "SunWood", "WoodPlanks", "Dress", { On = "Crate", Turn = { 0, 0, -6 } }),
			part("SaltCrust", { 1.4, 0.12, 1.1 }, { 0.1, 0.12, 0 }, "SaltWhite", "Salt", "Dress", { On = "Lid" }),
			part("Band", { 2.05, 0.12, 0.1 }, { 0, 0.3, -0.81 }, "Iron", "Metal", "Dress", { On = "Crate" }),
			part("Tag", { 0.8, 0.5, 0.06 }, { 0.3, 0.05, -0.84 }, "PaleWood", "Wood", "Prop", { On = "Crate" }),
		},
	},
	{
		Id = "RingedScale",
		Region = "MountainAscent",
		-- beside the Ash_Pilgrim_Shelter at the gallery turn, 57 studs off M2_Gallery>Altar_MountainRefuge
		X = -7964.0, Z = -6556.0, Y = 921.259, Floor = 924.33, Yaw = 155.7,
		Why = "The pilgrims' last shelter before the refuge: a shed scale on the basalt, grown round an iron ring",
		Prop = "Scale",
		Parts = {
			part("Ash", { 2.2, 0.2, 1.0 }, { 0, -0.15, -1.0 }, "Ash", "Sand", "Dress"),
			part("Rock", { 3.0, 1.8, 2.4 }, { 0, 0.6, 0.4 }, "BasaltGrey", "Basalt", "Base", { Solid = true, Turn = { 0, 20, 5 } }),
			-- the scale leans on the rock's front face, the ring sunk into its lower half
			part("Scale", { 1.6, 2.0, 0.14 }, { 0, 0.95, -1.0 }, "WyrmScale", "Slate", "Prop", { Turn = { 16, 0, 8 } }),
			part("RingTop", { 0.5, 0.08, 0.1 }, { 0, -0.1, -0.09 }, "Iron", "Metal", "Dress", { On = "Scale" }),
			part("RingFoot", { 0.5, 0.08, 0.1 }, { 0, -0.5, -0.09 }, "Iron", "Metal", "Dress", { On = "Scale" }),
			part("RingLeft", { 0.08, 0.48, 0.1 }, { -0.21, -0.3, -0.09 }, "Iron", "Metal", "Dress", { On = "Scale" }),
			part("RingRight", { 0.08, 0.48, 0.1 }, { 0.21, -0.3, -0.09 }, "Iron", "Metal", "Dress", { On = "Scale" }),
		},
	},
}
for _, row in scratches() do
	table.insert(sites[1].Parts, row) -- the slate's six nights
end
-- the star chart's pits: scratched in a pattern no sky holds
for i, at in { { -0.6, -0.4 }, { -0.25, 0.3 }, { 0.1, -0.2 }, { 0.45, 0.45 }, { -0.5, 0.35 }, { 0.65, -0.35 } } do
	table.insert(sites[3].Parts, part("Pit" .. i, { 0.12, 0.04, 0.12 }, { at[1], 0.07, at[2] }, "Scratch", "Slate", "Dress", { On = "Chart" }))
end
Kit.Sites = sites

function Kit.byId(id: string): Site?
	for _, site in Kit.Sites do
		if site.Id == id then
			return site
		end
	end
	return nil
end

local function deepFreeze(value: any)
	if type(value) ~= "table" or table.isfrozen(value) then
		return
	end
	for _, child in value do
		deepFreeze(child)
	end
	table.freeze(value)
end
deepFreeze(Kit.Sites)

return table.freeze(Kit)
