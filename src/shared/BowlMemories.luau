--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/BowlMemories
-- Expansion M5-03, "Bowl Memories: three cracked bowls" (DESIGN.md EX-32, held to template T1 "Lore prop"). A cracked
-- offering bowl on a stone post at three old roadside sites, one in each of three regions. Touching one shows a single
-- line, one person and one fact about them. The first reading saves the discovery and pays 60 Essence (M5-05).
-- EX-32's ten-second played memory is left out: T1 is a one-line reading.
-- Engine-free data: one row per bowl with its parts and its line. Services/BowlMemoryService builds them;
-- tools/test_bowl_memories.luau checks every spot against the ground, the roads and every keep-out list.
--
-- Site frame: origin at the footing's top centre, turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the front,
-- which faces the nearest road. At = { x, y, z } with y above the floor. Floor (world Y) is the highest heightAt under
-- the footing plus the written voxel lift (2) plus 0.3, so the footing never floats and its sides sink into the ground.
-- The lines never explain why the seventh vow failed (DESIGN.md section 3): each names one person and one thing they did.

export type Part = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of BowlMemories.Colors
	Material: string, -- an Enum.Material name
	Role: string, -- Footing, Dress or Prop (the one part that carries the prompt)
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?,
}
export type Site = { X: number, Z: number, Y: number, Floor: number, Yaw: number, Road: string, Foot: { number }, Why: string }
export type Bowl = {
	Id: string, -- also the discovery id saved on the first touch
	Region: string,
	Name: string, -- the note's title
	Person: string, -- the one person the line names
	Line: string,
	Keeps: string, -- the part left in the bowl that the line names
	Site: Site,
	Parts: { Part },
}

local Kit = {}

Kit.Tag = "AsuraBowlMemory" -- CollectionService tag on each built bowl model
Kit.SiteAttribute = "AsuraBowlSite" -- on the model: the bowl's id
Kit.RoleAttribute = "AsuraBowlRole" -- on each part: its Role
Kit.Prop = "Bowl" -- the part that carries the prompt
Kit.Action = "Touch"
Kit.Object = "Cracked bowl"
Kit.Essence = 60
Kit.FloorLift = 2 -- the written voxel surface stands this far above heightAt
Kit.FloorPad = 0.3 -- the footing's top stands this far above the highest written ground under it
-- Card budget (M5-03, mobile): twelve parts a bowl at most, no sound, no light.
Kit.MaxParts = 12
-- Streaming: a bowl is raised while a player is within Activate studs of it (XZ) and its region's terrain is written,
-- and taken down UnloadAfter seconds after the last player leaves that range.
Kit.Activate = 400
Kit.UnloadAfter = 60
Kit.TouchDistance = 8 -- the prompt's reach; the server allows 2 studs of slack

Kit.Colors = table.freeze({
	SandstoneDark = { 146, 122, 90 },
	Sandstone = { 178, 152, 114 },
	FrostStone = { 126, 132, 138 },
	FrostStoneDark = { 100, 106, 112 },
	BasaltGrey = { 84, 88, 94 },
	BasaltDark = { 64, 66, 70 },
	Clay = { 150, 90, 60 },
	Shade = { 46, 38, 34 }, -- the bowl's dark well and its crack
	Cord = { 104, 84, 58 },
	Pebble = { 136, 132, 124 },
	Salt = { 232, 230, 222 },
} :: { [string]: { number } })

local UPRIGHT = { 0, 0, 90 } -- a Cylinder's axis is its local X; this stands it up
local BOWL_Y = 2.75 -- the bowl's centre above the floor: it sits on the cap stone
local RIM_Y = 3.0 -- the bowl's rim

local function part(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material, Role = "Dress" }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Part
end
local function upright(name: string, height: number, across: number, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local more: { [string]: any } = { Shape = "Cylinder", Turn = UPRIGHT }
	for key, value in extra or {} do
		more[key] = value
	end
	return part(name, { height, across, across }, at, color, material, more)
end

-- A stone post on a footing, a cap stone, and the clay bowl on it: split by a dark crack that runs through both walls,
-- its dark well showing at the rim, and one chipped shard lying on the cap beside it. Then whatever the line names.
local function bowlOn(stone: string, stoneDark: string, material: string, keeps: { Part }): { Part }
	local rows = {
		part("Footing", { 3.4, 3, 3.4 }, { 0, -1.5, 0 }, stoneDark, material, { Role = "Footing", Solid = true }),
		part("Post", { 1.5, 2.2, 1.5 }, { 0, 1.1, 0.2 }, stone, material, { Solid = true }),
		part("Cap", { 2.1, 0.3, 2.1 }, { 0, 2.35, 0.2 }, stone, material, { Solid = true }),
		upright("Bowl", 0.5, 1.4, { 0, BOWL_Y, 0.2 }, "Clay", "Sandstone", { Role = "Prop" }),
		upright("Well", 0.04, 1.1, { 0, RIM_Y - 0.01, 0.2 }, "Shade", "Slate"),
		part("Crack", { 0.07, 0.52, 1.36 }, { 0.25, BOWL_Y, 0.2 }, "Shade", "Slate"),
		part("Shard", { 0.34, 0.12, 0.26 }, { 0.78, 2.56, -0.3 }, "Clay", "Sandstone", { Turn = { 0, 28, 0 } }),
	}
	for _, row in keeps do
		table.insert(rows, row)
	end
	return rows
end

-- Rows. Spots were picked by a scan beside each road (tools/test_bowl_memories.luau re-checks them): level ground 30 to
-- 60 studs off the road, a gentle walk from it, clear of every altar, landmark, POI, fight, arena, river, hidden wall,
-- easter egg, crow post, odd corner, cleared-ground scene and dressing placement. Yaw turns the front toward the
-- nearest road point. Three regions the other expansion finds crowd least: none in the Bellwood or the Saltreach.
Kit.Bowls = table.freeze({
	{
		Id = "BowlMemoryRen",
		Region = "GoldenRavine",
		Name = "Bowl on the monastery road",
		Person = "Brother Ren",
		Line = "Brother Ren of the Cliff Monastery kept a spare bell cord coiled in this bowl.",
		Keeps = "Coil",
		Site = { X = -6258.0, Z = -3351.0, Y = 301.599, Floor = 303.9, Yaw = 65.1, Road = "G5_MonasteryRoad>G5_MonasteryRim", Foot = { 3.4, 3.4 },
			Why = "Level rim sand 38 studs off the Amberfall monastery road, below the Cliff Monastery" },
		Parts = bowlOn("Sandstone", "SandstoneDark", "Sandstone", {
			upright("Coil", 0.12, 0.8, { -0.1, RIM_Y + 0.06, 0.2 }, "Cord", "Fabric"),
		}),
	},
	{
		Id = "BowlMemoryYun",
		Region = "Snowfields",
		Name = "Bowl on the White Pass road",
		Person = "Sister Yun",
		Line = "Sister Yun of the Ossuary Chapter dropped a pebble in this bowl for every grave she dug.",
		Keeps = "Pebble",
		Site = { X = -4342.5, Z = -6982.1, Y = 686.784, Floor = 689.27, Yaw = -134.95, Road = "S3_Watchpost>S5_WhitePass", Foot = { 3.4, 3.4 },
			Why = "Level snow 44 studs off the Watchpost to White Pass road, far above the Snow Refuge" },
		Parts = bowlOn("FrostStone", "FrostStoneDark", "Slate", {
			part("Pebble", { 0.24, 0.24, 0.24 }, { -0.22, RIM_Y + 0.08, 0.05 }, "Pebble", "Pebble", { Shape = "Ball" }),
			part("Pebble", { 0.2, 0.2, 0.2 }, { 0.05, RIM_Y + 0.07, 0.42 }, "Pebble", "Pebble", { Shape = "Ball" }),
			part("Pebble", { 0.22, 0.22, 0.22 }, { -0.3, RIM_Y + 0.07, 0.4 }, "Pebble", "Pebble", { Shape = "Ball" }),
		}),
	},
	{
		Id = "BowlMemoryDeng",
		Region = "MountainAscent",
		Name = "Bowl on the stair road",
		Person = "Deng",
		Line = "Deng, a Compact porter, left a pinch of salt in this bowl each time he climbed the stair.",
		Keeps = "Salt",
		Site = { X = -7551.2, Z = -6562.6, Y = 984.881, Floor = 987.46, Yaw = 39.73, Road = "M1_WhitePassFoot>Altar_MountainRefuge", Foot = { 3.4, 3.4 },
			Why = "Level slate 38 studs off the road up to the Mountain Refuge, 200 studs below the altar" },
		Parts = bowlOn("BasaltGrey", "BasaltDark", "Basalt", {
			upright("Salt", 0.05, 0.45, { -0.15, RIM_Y + 0.02, 0.3 }, "Salt", "Salt"),
		}),
	},
} :: { Bowl })

-- The bowl with this id, or nil.
function Kit.byId(id: string): Bowl?
	for _, bowl in Kit.Bowls do
		if bowl.Id == id then
			return bowl
		end
	end
	return nil
end

-- World x, z of a point in a site's frame (CFrame.Angles(0, yaw, 0) convention).
function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The note card (BowlMemoryService), in pixels: a title and one line, as the easter eggs show theirs.
Kit.Page = table.freeze({ Width = 380, Height = 120, Pad = 12, TitleHeight = 24, TitleSize = 20, Gap = 6, Body = 17, MinBody = 14 })

return table.freeze(Kit)
