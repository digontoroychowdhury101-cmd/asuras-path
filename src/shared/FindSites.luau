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
}
for _, site in sites do
	for _, row in scratches() do
		table.insert(site.Parts, row)
	end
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
