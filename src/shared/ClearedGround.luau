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

function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- A group's world centre (x, z) and its facing (degrees, CFrame.Angles(0, yaw, 0)).
function Kit.groupAt(scene: Scene, group: Group): (number, number, number)
	local x, z = Kit.toWorld(scene.Site, group.At[1], group.At[2])
	return x, z, scene.Site.Yaw + group.Yaw
end

return table.freeze(Kit)
