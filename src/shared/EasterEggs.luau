--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/EasterEggs
-- Expansion M3-02, "Five easter eggs from the lore's props" (DESIGN.md section 3, template T2). Five small things grown
-- from props the lore already has: a seventh censer stand that will not take a flame, seven hooks with six cords, a
-- bell that rings flat, an empty seventh bowl and a seventh seat at a table. Touching one shows one short line and
-- saves its discovery once (pays nothing). Each has a roadside notice elsewhere in its region as a fair clue.
-- Engine-free data: one row per egg with its parts, its line and its notice. Services/EasterEggService builds them;
-- tools/test_easter_eggs.luau checks every spot against the ground and every keep-out list.
--
-- Site frame: origin at the footing's top centre, turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the front,
-- which faces the nearest road. At = { x, y, z } with y above the floor. Floor (world Y) is the highest heightAt under
-- the footing plus the written voxel lift (2) plus 0.3, so the footing never floats and its sides sink into the ground.
-- Never explain why the seventh vow failed (DESIGN.md section 3): the lines say what is there, nothing more.

export type Part = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of EasterEggs.Colors
	Material: string, -- an Enum.Material name
	Role: string, -- Footing, Dress or Prop (the one part that carries the prompt)
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?,
}
export type Site = { X: number, Z: number, Y: number, Floor: number, Yaw: number, Road: string, Foot: { number }, Why: string }
export type Clue = { Site: Site, Object: string, Title: string, Line: string, Parts: { Part } }
export type Egg = {
	Id: string, -- also the discovery id saved on the first touch
	Region: string,
	Name: string, -- the note's title
	Object: string, -- the prompt's object text
	Action: string, -- the prompt's verb
	Line: string,
	Prop: string, -- the part that carries the prompt
	Seven: { Item: string, Mark: string }?, -- six Items each with a Mark; the Prop is the seventh, bare
	Site: Site,
	Parts: { Part },
	Sound: { Key: string, On: string }?,
	Clue: Clue,
}
export type SiteEntry = { Id: string, Kind: string, Egg: Egg, Region: string, Site: Site, Parts: { Part }, Prop: string }

local Kit = {}

Kit.Tag = "AsuraEasterEgg" -- CollectionService tag on each built site model
Kit.SiteAttribute = "AsuraEggSite" -- on the model: the site's id (the egg's id, or its notice's)
Kit.RoleAttribute = "AsuraEggRole" -- on each part: its Role
Kit.FloorLift = 2 -- the written voxel surface stands this far above heightAt
Kit.FloorPad = 0.3 -- the footing's top stands this far above the highest written ground under it
-- Card budget (M3-02, mobile): each site under 40 parts; one sound in the whole kit (the bell).
Kit.MaxParts = 40
Kit.MaxSounds = 1
-- Streaming: a site is raised while a player is within Activate studs of it (XZ) and its region's terrain is
-- written, and taken down UnloadAfter seconds after the last player leaves that range.
Kit.Activate = 400
Kit.UnloadAfter = 60
Kit.TouchDistance = 8 -- the prompts' reach; the server allows 2 studs of slack
-- The flat bell: the project's Bell sample a half-tone down. Each ring starts silent and eases up to Peak over Ramp
-- seconds in Step-second steps (smoothstep), so it never starts loud. One ring at a time: a touch within Cooldown
-- seconds of the last ring saves as usual but does not restart it.
Kit.Bell = table.freeze({ Key = "Bell", Pitch = 2 ^ (-1 / 12), Peak = 0.3, Ramp = 0.9, Step = 1 / 30, Reach = 60, Cooldown = 5 })

Kit.Colors = table.freeze({
	Granite = { 122, 120, 110 },
	GraniteDark = { 92, 90, 84 },
	Sandstone = { 178, 152, 114 },
	SandstoneDark = { 146, 122, 90 },
	BasaltGrey = { 84, 88, 94 },
	FrostStone = { 126, 132, 138 },
	Wood = { 98, 74, 52 },
	Plank = { 122, 94, 64 },
	Clay = { 150, 90, 60 },
	Bronze = { 128, 96, 52 },
	Iron = { 70, 68, 66 },
	Ash = { 112, 108, 102 },
	Ember = { 196, 104, 54 }, -- a lit tip, SmoothPlastic: no glow, no light
	Salt = { 232, 230, 222 },
	Cord = { 104, 84, 58 },
	Cushion = { 108, 74, 60 },
} :: { [string]: { number } })

local UPRIGHT = { 0, 0, 90 } -- a Cylinder's axis is its local X; this stands it up

local function part(name: string, size: { number }, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local row: any = { Name = name, Size = size, At = at, Color = color, Material = material, Role = "Dress" }
	for key, value in extra or {} do
		row[key] = value
	end
	return row :: Part
end
local function footing(size: { number }, color: string, material: string): Part
	return part("Footing", { size[1], 3, size[2] }, { 0, -1.5, 0 }, color, material, { Role = "Footing", Solid = true })
end
local function upright(name: string, height: number, across: number, at: { number }, color: string, material: string, extra: { [string]: any }?): Part
	local more: { [string]: any } = { Shape = "Cylinder", Turn = UPRIGHT }
	for key, value in extra or {} do
		more[key] = value
	end
	return part(name, { height, across, across }, at, color, material, more)
end

-- A roadside notice: a stone post on a footing, a cap, and a board on its road face (the prop).
local function notice(stone: string, stoneMaterial: string, board: string): { Part }
	return {
		footing({ 3, 2 }, stone, stoneMaterial),
		part("Post", { 2.2, 4.4, 0.7 }, { 0, 2.2, 0.2 }, stone, stoneMaterial, { Solid = true }),
		part("Cap", { 2.7, 0.45, 1.1 }, { 0, 4.625, 0.2 }, stone, stoneMaterial, { Solid = true }),
		part("Notice", { 1.7, 1.6, 0.1 }, { 0, 2.9, -0.2 }, board, "Wood", { Role = "Prop" }),
	}
end

-- Seven censer stands in a row on a sandstone step. Six hold ash and a lit stick; the seventh, at the right end, holds
-- a dry stick and a clean dish.
local function censers(): { Part }
	local rows = { footing({ 15, 4.5 }, "SandstoneDark", "Sandstone") }
	for k = 1, 7 do
		local x = -8 + 2 * k
		table.insert(rows, upright("Stand", 2.2, 0.45, { x, 1.1, 0.5 }, "Bronze", "Metal", { Solid = true }))
		if k < 7 then
			table.insert(rows, upright("Dish", 0.25, 1.3, { x, 2.325, 0.5 }, "Bronze", "Metal"))
			table.insert(rows, upright("Ash", 0.05, 1.05, { x, 2.47, 0.5 }, "Ash", "Slate"))
			table.insert(rows, part("Stick", { 0.08, 0.9, 0.08 }, { x, 2.9, 0.5 }, "Wood", "Wood"))
			table.insert(rows, part("Ember", { 0.12, 0.14, 0.12 }, { x, 3.42, 0.5 }, "Ember", "SmoothPlastic"))
		else
			table.insert(rows, upright("SeventhDish", 0.25, 1.3, { x, 2.325, 0.5 }, "Bronze", "Metal", { Role = "Prop" }))
			table.insert(rows, part("DryStick", { 0.08, 0.9, 0.08 }, { x, 2.9, 0.5 }, "Wood", "Wood"))
		end
	end
	return rows
end

-- A timber rack on a basalt step: seven iron hooks, six with a knotted cord; the seventh, at the right end, bare.
local function hooks(): { Part }
	local rows = {
		footing({ 10, 3 }, "BasaltGrey", "Basalt"),
		part("RackPost", { 0.7, 6.2, 0.7 }, { -4.3, 3.1, 0.6 }, "Wood", "Wood", { Solid = true }),
		part("RackPost", { 0.7, 6.2, 0.7 }, { 4.3, 3.1, 0.6 }, "Wood", "Wood", { Solid = true }),
		part("Rail", { 9.3, 0.6, 0.5 }, { 0, 5.6, 0.6 }, "Wood", "Wood", { Solid = true }),
	}
	for k = 1, 7 do
		local x = -4.8 + 1.2 * k
		table.insert(rows, part(if k < 7 then "Hook" else "SeventhHook", { 0.14, 0.6, 0.14 }, { x, 5, 0.25 }, "Iron", "Metal",
			if k < 7 then nil else { Role = "Prop" }))
		table.insert(rows, part("HookTip", { 0.14, 0.14, 0.35 }, { x, 4.73, 0.1 }, "Iron", "Metal"))
		if k < 7 then
			table.insert(rows, part("Cord", { 0.12, 2.6, 0.12 }, { x, 3.4, 0.05 }, "Cord", "Fabric"))
			table.insert(rows, part("Knot", { 0.32, 0.32, 0.32 }, { x, 2.05, 0.05 }, "Cord", "Fabric", { Shape = "Ball" }))
		end
	end
	return rows
end

-- A small bronze bell in a timber frame on a granite step, with a pull cord.
local function bell(): { Part }
	return {
		footing({ 6, 4 }, "GraniteDark", "Slate"),
		part("FramePost", { 0.7, 7.4, 0.7 }, { -2.4, 3.7, 0.6 }, "Wood", "Wood", { Solid = true }),
		part("FramePost", { 0.7, 7.4, 0.7 }, { 2.4, 3.7, 0.6 }, "Wood", "Wood", { Solid = true }),
		part("Beam", { 5.8, 0.7, 0.9 }, { 0, 7.55, 0.6 }, "Wood", "Wood", { Solid = true }),
		part("Hanger", { 0.25, 0.7, 0.25 }, { 0, 6.85, 0.6 }, "Iron", "Metal"),
		part("Crown", { 0.9, 0.9, 0.9 }, { 0, 6.45, 0.6 }, "Bronze", "Metal", { Shape = "Ball" }),
		upright("Bell", 1.7, 1.9, { 0, 5.4, 0.6 }, "Bronze", "Metal", { Role = "Prop" }),
		upright("Lip", 0.18, 2.15, { 0, 4.6, 0.6 }, "Bronze", "Metal"),
		part("Pull", { 0.1, 2.4, 0.1 }, { 0, 3.3, 0.6 }, "Cord", "Fabric"),
	}
end

-- Seven salt bowls on a sandstone ledge. Six hold salt; the seventh, at the right end, is empty.
local function bowls(): { Part }
	local rows = {
		footing({ 14, 4 }, "SandstoneDark", "Sandstone"),
		part("Ledge", { 13.2, 1.2, 2.2 }, { 0, 0.6, 0.6 }, "Sandstone", "Sandstone", { Solid = true }),
	}
	for k = 1, 7 do
		local x = -7.2 + 1.8 * k
		table.insert(rows, upright(if k < 7 then "Bowl" else "SeventhBowl", 0.5, 1.2, { x, 1.45, 0.6 }, "Clay", "Sandstone",
			if k < 7 then nil else { Role = "Prop" }))
		if k < 7 then
			table.insert(rows, upright("Salt", 0.06, 0.95, { x, 1.71, 0.6 }, "Salt", "Salt"))
		end
	end
	return rows
end

-- A refectory table on a granite pad: three seats a side, each with a cup before it, and a seventh seat at the far end
-- with no cup.
local function table_(): { Part }
	local rows = {
		footing({ 11, 8 }, "Granite", "Slate"),
		part("TableTop", { 7, 0.35, 2.6 }, { 0, 1.85, 0.4 }, "Plank", "Wood", { Solid = true }),
		part("TableLeg", { 0.35, 1.68, 0.35 }, { -3.1, 0.84, -0.6 }, "Wood", "Wood", { Solid = true }),
		part("TableLeg", { 0.35, 1.68, 0.35 }, { 3.1, 0.84, -0.6 }, "Wood", "Wood", { Solid = true }),
		part("TableLeg", { 0.35, 1.68, 0.35 }, { -3.1, 0.84, 1.4 }, "Wood", "Wood", { Solid = true }),
		part("TableLeg", { 0.35, 1.68, 0.35 }, { 3.1, 0.84, 1.4 }, "Wood", "Wood", { Solid = true }),
	}
	for _, side in { { -1.5, -0.55 }, { 2.3, 1.35 } } do
		for _, x in { -2.4, 0, 2.4 } do
			table.insert(rows, upright("Seat", 0.9, 1.2, { x, 0.45, side[1] }, "Cushion", "Fabric", { Solid = true }))
			table.insert(rows, upright("Cup", 0.35, 0.55, { x, 2.2, side[2] }, "Clay", "Sandstone"))
		end
	end
	table.insert(rows, upright("SeventhSeat", 0.9, 1.2, { 4.7, 0.45, 0.4 }, "Cushion", "Fabric", { Role = "Prop", Solid = true }))
	return rows
end

-- Rows. Spots were picked by a scan beside each road (tools/test_easter_eggs.luau re-checks them): level ground off the
-- road, a gentle walk from it, clear of every altar, landmark, POI, fight, arena, river, hidden wall and dressing
-- placement. Yaw turns the front toward the nearest road point. Each notice stands in the same region, beside a road the
-- player walks before reaching its egg, at least 300 studs from it.
Kit.Eggs = table.freeze({
	{
		Id = "FlatBell",
		Region = "Forest",
		Name = "Flat bell",
		Object = "Small bell",
		Action = "Ring",
		Line = "It rings flat, a half-tone low.",
		Prop = "Bell",
		Site = { X = -2992.7, Z = -2243.6, Y = 147.208, Floor = 149.69, Yaw = 148.28, Road = "Altar_BellTerrace>F2_HermitHut", Foot = { 6, 4 },
			Why = "Level leaf-litter 66 studs off the Hermit's road, 245 studs below the Bell Terrace altar" },
		Parts = bell(),
		Sound = { Key = "Bell", On = "Bell" },
		Clue = {
			Site = { X = -2484.1, Z = -1946.7, Y = 105.069, Floor = 107.41, Yaw = 157.49, Road = "Altar_MonasteryGate>F3_RiverRavine", Foot = { 3, 2 },
				Why = "Beside the glade's river road, the first road out of the Gateway Glade" },
			Object = "Notice board",
			Title = "Pilgrims' notice",
			Line = "A small bell on the Hermit's road, below the Bell Terrace, rings flat. Leave it be.",
			Parts = notice("Granite", "Slate", "Plank"),
		},
	},
	{
		Id = "SeventhCenser",
		Region = "GoldenRavine",
		Name = "Seventh censer stand",
		Object = "Censer stand",
		Action = "Light",
		Line = "Six sticks burn. The seventh will not take a flame.",
		Prop = "SeventhDish",
		Seven = { Item = "Dish", Mark = "Ember" },
		Site = { X = -6621.1, Z = -3972.3, Y = 332.73, Floor = 335.57, Yaw = -79.3, Road = "G4_FarSide>G4_NorthRim", Foot = { 15, 4.5 },
			Why = "Level rim ground 69 studs off the Far Side to North Rim road, above the Amberfall monastery" },
		Parts = censers(),
		Clue = {
			Site = { X = -6284.9, Z = -3554.4, Y = 312.665, Floor = 315.06, Yaw = 60.37, Road = "G5_MonasteryRoad>G5_FallsHead", Foot = { 3, 2 },
				Why = "Beside the monastery road to the falls head, 540 studs south of the stands" },
			Object = "Shrine board",
			Title = "Shrine rule",
			Line = "At the north rim stands, light six sticks. Do not try the seventh.",
			Parts = notice("Sandstone", "Sandstone", "Plank"),
		},
	},
	{
		Id = "SeventhBowl",
		Region = "AridBasin",
		Name = "Seventh bowl",
		Object = "Empty bowl",
		Action = "Touch",
		Line = "Six bowls hold salt. The seventh is clean and dry.",
		Prop = "SeventhBowl",
		Seven = { Item = "Bowl", Mark = "Salt" },
		Site = { X = -8617.4, Z = -2905.5, Y = 157.652, Floor = 160.2, Yaw = -34.63, Road = "Altar_BasinCistern>B5_Canyon", Foot = { 14, 4 },
			Why = "Level sand 62 studs off the Basin Cistern to Canyon road, short of the canyon's fights" },
		Parts = bowls(),
		Clue = {
			Site = { X = -7861.4, Z = -2914.3, Y = 159.469, Floor = 161.89, Yaw = -113.34, Road = "B1_CaravanDescent>Altar_BasinCistern", Foot = { 3, 2 },
				Why = "Beside the caravan road down into the Saltreach, 750 studs east of the bowls" },
			Object = "Cistern stone",
			Title = "Cistern custom",
			Line = "On the canyon road ledge, salt six bowls each morning. Leave the last one bare.",
			Parts = notice("Sandstone", "Sandstone", "Plank"),
		},
	},
	{
		Id = "SeventhHook",
		Region = "Snowfields",
		Name = "Seventh hook",
		Object = "Bare hook",
		Action = "Touch",
		Line = "Seven hooks, six cords. The bare hook is worn as smooth as the rest.",
		Prop = "SeventhHook",
		Seven = { Item = "Hook", Mark = "Cord" },
		Site = { X = -3505.5, Z = -6699.4, Y = 652.54, Floor = 655.15, Yaw = -39.66, Road = "Altar_SnowRefuge>S3_Watchpost", Foot = { 10, 3 },
			Why = "Level snow 46 studs off the Snow Refuge to Watchpost road, 300 studs above the refuge" },
		Parts = hooks(),
		Clue = {
			Site = { X = -3723.2, Z = -6308.9, Y = 606.141, Floor = 608.51, Yaw = -119.89, Road = "Altar_SnowRefuge>S4_LakeMargin", Foot = { 3, 2 },
				Why = "Beside the lake road out of the Snow Refuge, where the Chapter goes out on the ice" },
			Object = "Chapter board",
			Title = "Chapter post",
			Line = "Before the ice, hang your cord on the watch road rack. Count the hooks.",
			Parts = notice("BasaltGrey", "Basalt", "Plank"),
		},
	},
	{
		Id = "SeventhSeat",
		Region = "Forest",
		Name = "Seventh seat",
		Object = "End seat",
		Action = "Touch",
		Line = "The end seat is swept. No cup is set before it.",
		Prop = "SeventhSeat",
		Seven = { Item = "Seat", Mark = "Cup" },
		Site = { X = -3972.8, Z = -3836.8, Y = 256.857, Floor = 259.56, Yaw = -29.81, Road = "Altar_BambooShrine>Altar_DesecratedCloister",
			Foot = { 11, 8 }, Why = "Level ground 66 studs off the Bamboo Shrine to Cloister road, 300 studs from the Feast tablet" },
		Parts = table_(),
		Clue = {
			Site = { X = -3508.5, Z = -3613.7, Y = 239.461, Floor = 241.93, Yaw = -9.46, Road = "Altar_BambooShrine>Altar_DesecratedCloister",
				Foot = { 3, 2 }, Why = "Beside the same road, 510 studs before the table for a walker from the Bamboo Shrine" },
			Object = "Cloister stone",
			Title = "Refectory rule",
			Line = "On the shrine road, short of the cloister, the table is set for seven. Six sit.",
			Parts = notice("Granite", "Slate", "Plank"),
		},
	},
} :: { Egg })

-- The egg with this id, or nil.
function Kit.byId(id: string): Egg?
	for _, egg in Kit.Eggs do
		if egg.Id == id then
			return egg
		end
	end
	return nil
end

-- The site id of an egg's notice.
function Kit.clueId(egg: Egg): string
	return egg.Id .. "_Clue"
end

-- Every built site: each egg, then its notice.
function Kit.sites(): { SiteEntry }
	local out: { SiteEntry } = {}
	for _, egg in Kit.Eggs do
		table.insert(out, { Id = egg.Id, Kind = "Egg", Egg = egg, Region = egg.Region, Site = egg.Site, Parts = egg.Parts, Prop = egg.Prop })
		table.insert(out, { Id = Kit.clueId(egg), Kind = "Clue", Egg = egg, Region = egg.Region, Site = egg.Clue.Site, Parts = egg.Clue.Parts,
			Prop = "Notice" })
	end
	return out
end

-- World x, z of a point in a site's frame (CFrame.Angles(0, yaw, 0) convention).
function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The note card (EasterEggService), in pixels: a title and one line.
Kit.Page = table.freeze({ Width = 380, Height = 120, Pad = 12, TitleHeight = 24, TitleSize = 20, Gap = 6, Body = 17, MinBody = 14 })

return table.freeze(Kit)
