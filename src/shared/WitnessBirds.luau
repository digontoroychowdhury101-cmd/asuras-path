--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/WitnessBirds
-- Expansion M3-03, "Witness birds" (DESIGN.md EX-31, template T5). Six crows sit at old posts: two on the Bell Terrace
-- road, two in Qasr Melh and two on the Ashen Stair. Each repeats half of what a dead monk once said. Each story's two
-- halves sit in different places, so the listener walks between them. Hearing both halves sets the story's discovery
-- flag once (pays nothing).
-- Engine-free data: the three stories, the six crows and their posts, the crow's parts and its idle pose.
-- Services/WitnessBirdService raises each post (a light anchor carrying the Listen prompt) and decides what was heard;
-- the crow itself, its idle motion, its caw and its line are built on the listener's client
-- (Controllers/WitnessBirds.client), only near that player. tools/test_witness_birds.luau checks every spot.
--
-- Site frame: origin at the footing's top centre, turned by Yaw (CFrame.Angles(0, yaw, 0)). Local -Z is the front,
-- which faces the nearest road. Floor (world Y) is the highest heightAt under the footing plus the written voxel lift
-- (2) plus 0.3, so the footing never floats. Crow frame: origin at the crow's feet on the perch, local -Z its beak.
-- Never explain why the seventh vow failed (DESIGN.md section 3): the lines say what a monk saw and did, nothing more.

export type Row = {
	Name: string,
	Size: { number },
	At: { number },
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of WitnessBirds.Colors
	Material: string, -- an Enum.Material name
	Role: string, -- post: Footing, Dress or Prop (carries the prompt); crow: Body, Head, WingL or WingR
	Shape: string?, -- "Ball"; a block when nil
	Solid: boolean?,
}
export type Site = { X: number, Z: number, Y: number, Floor: number, Yaw: number, Road: string, Foot: { number }, Why: string }
export type Crow = {
	Id: string,
	Story: string, -- the story's id, which is also the discovery saved once both halves are heard
	Half: number, -- 1 or 2
	Place: string, -- BellTerraceRoad, QasrMelh, AshenStair, SaltreachRoad or FrostmereRoad
	Region: string,
	Line: string,
	Phase: number, -- seconds added to the idle clock, so no two crows move together
	Turn: number, -- degrees the crow sits turned on its perch
	Stone: string, -- the footing's colour key
	StoneMaterial: string,
	Site: Site,
}
export type Story = { Id: string, Name: string, Halves: { string } }

local Kit = {}

Kit.Tag = "AsuraCrowPost" -- CollectionService tag on each raised post model
Kit.SiteAttribute = "AsuraCrow" -- on the post model and its prompt: the crow's id
Kit.RoleAttribute = "AsuraCrowRole" -- on each part: its Role
Kit.HeardAttribute = "AsuraCrowHeard" -- on the player, set by the server: "<crow id>#<count>" for each heard line
Kit.FloorLift = 2
Kit.FloorPad = 0.3
-- Card budget (mobile): a post under 6 parts on the server, a crow under 14 parts and one sound on the client.
Kit.MaxPostParts = 6
Kit.MaxCrowParts = 14
-- Server streaming: a post is raised while a player is within Activate studs of it (XZ) and its region's terrain is
-- written, and taken down UnloadAfter seconds after the last player leaves that range.
Kit.Activate = 400
Kit.UnloadAfter = 60
-- Client streaming: the crow is built while its post has streamed in and the local player is within Raise studs; it is
-- taken down past Drop studs. It moves only within AnimateWithin studs.
Kit.Raise = 160
Kit.Drop = 200
Kit.AnimateWithin = 100
Kit.ListenDistance = 10 -- the Listen prompt's reach; the server allows 2 studs of slack
Kit.LineSeconds = 9 -- a shown line closes after this long, or once its listener walks LineLeave studs off
Kit.LineLeave = 24
-- The caw: the project's raven call, a little higher for a smaller bird, quiet and eased in from silence along a
-- smoothstep over Ramp seconds.
Kit.Caw = table.freeze({ Key = "VesperRaven", Pitch = 1.12, Peak = 0.22, Ramp = 0.6, Reach = 50 })

Kit.Colors = table.freeze({
	Granite = { 122, 120, 110 },
	Sandstone = { 178, 152, 114 },
	Basalt = { 84, 88, 94 },
	OldWood = { 92, 80, 66 },
	Cord = { 120, 52, 40 },
	Feather = { 28, 28, 33 },
	Sheen = { 40, 42, 52 },
	Beak = { 46, 44, 42 },
	Eye = { 88, 72, 52 },
} :: { [string]: { number } })

-- Three stories, each in two halves. The halves sit in different places.
Kit.Stories = table.freeze({
	table.freeze({ Id = "TheShortRope", Name = "The short rope", Halves = table.freeze({ "CrowRopeTerrace", "CrowRopeStair" }) }),
	table.freeze({ Id = "TheSevenBowls", Name = "The seven bowls", Halves = table.freeze({ "CrowBowlsMarket", "CrowBowlsTerrace" }) }),
	table.freeze({ Id = "TheStairRoll", Name = "The Stair roll", Halves = table.freeze({ "CrowRollStair", "CrowRollMarket" }) }),
	table.freeze({ Id = "TheSameQuestion", Name = "The same question", Halves = table.freeze({ "CrowCountSalt", "CrowCountFrost" }) }),
} :: { Story })

-- The six crows. Spots come from a scan beside each road (tools/test_witness_birds.luau re-checks them): level ground a
-- few studs off the road (in Qasr Melh, beside the street between its buildings), a gentle walk from it, clear of every
-- altar, landmark, fight, arena, river, hidden wall, easter egg and dressing placement. Yaw turns the front to the road.
Kit.Crows = table.freeze({
	{
		Id = "CrowRopeTerrace", Story = "TheShortRope", Half = 1, Place = "BellTerraceRoad", Region = "Forest", Phase = 0, Turn = -20,
		Line = "Take the Terrace rope up the Stair. The summit bell has none.",
		Stone = "Granite", StoneMaterial = "Slate",
		Site = { X = -2882.0, Z = -2673.0, Y = 116.074, Floor = 118.52, Yaw = 101.57, Road = "Altar_BellTerrace>Altar_BambooShrine", Foot = { 2.6, 2.6 },
			Why = "Level grass 24 studs off the Bell Terrace to Bamboo Shrine road, 680 studs below the Terrace" },
	},
	{
		Id = "CrowRopeStair", Story = "TheShortRope", Half = 2, Place = "AshenStair", Region = "MountainAscent", Phase = 3.7, Turn = 25,
		Line = "It came up two arms short. We knotted our sashes on and rang it.",
		Stone = "Basalt", StoneMaterial = "Basalt",
		Site = { X = -7850.2, Z = -6157.4, Y = 847.29, Floor = 849.98, Yaw = 45.88, Road = "M2_RockSteps>Altar_MountainRefuge", Foot = { 2.6, 2.6 },
			Why = "A level step 30 studs off the Rock Steps to Mountain Refuge road, on the main climb" },
	},
	{
		Id = "CrowBowlsMarket", Story = "TheSevenBowls", Half = 1, Place = "QasrMelh", Region = "AridBasin", Phase = 1.9, Turn = 15,
		Line = "Seven bowls from the Qasr Melh kilns. I paid the potter in salt.",
		Stone = "Sandstone", StoneMaterial = "Sandstone",
		Site = { X = -8872.5, Z = -3151.0, Y = 153.501, Floor = 155.81, Yaw = -118.24, Road = "B3_KilnWorks>B4_SaltPan", Foot = { 2.6, 2.6 },
			Why = "Beside Qasr Melh's street at the well plaza, 13 studs off its middle, between the lanterns and the palms" },
	},
	{
		Id = "CrowBowlsTerrace", Story = "TheSevenBowls", Half = 2, Place = "BellTerraceRoad", Region = "Forest", Phase = 5.3, Turn = -10,
		Line = "On the Terrace road I set out all seven. I filled six.",
		Stone = "Granite", StoneMaterial = "Slate",
		Site = { X = -3237.5, Z = -2487.4, Y = 156.341, Floor = 158.69, Yaw = 79.11, Road = "Altar_BellTerrace>F2_HermitHut", Foot = { 2.6, 2.6 },
			Why = "Level grass 24 studs off the Hermit's road, across it from the Bell face burial ground" },
	},
	{
		Id = "CrowRollStair", Story = "TheStairRoll", Half = 1, Place = "AshenStair", Region = "MountainAscent", Phase = 2.6, Turn = 20,
		Line = "Seven names are cut in the slate at the Stair post. I swept it on my way down.",
		Stone = "Basalt", StoneMaterial = "Basalt",
		Site = { X = -7915.7, Z = -4688.2, Y = 374.544, Floor = 376.91, Yaw = -46.70, Road = "G4_NorthRim>M1_PassFoot", Foot = { 2.6, 2.6 },
			Why = "Level grass 30 studs off the North Rim road where it comes down to the Stair's foot, 360 studs from the nearest guard post" },
	},
	{
		Id = "CrowRollMarket", Story = "TheStairRoll", Half = 2, Place = "QasrMelh", Region = "AridBasin", Phase = 4.4, Turn = -15,
		Line = "In Qasr Melh they asked for the post roll. I gave six names and walked on.",
		Stone = "Sandstone", StoneMaterial = "Sandstone",
		Site = { X = -8926.3, Z = -3037.3, Y = 153.501, Floor = 155.81, Yaw = 35.82, Road = "B3_KilnWorks>B4_SaltPan", Foot = { 2.6, 2.6 },
			Why = "Beside Qasr Melh's street among the west stalls, 15 studs off its middle, between a stall and a lantern line" },
	},
	{
		Id = "CrowCountSalt", Story = "TheSameQuestion", Half = 1, Place = "SaltreachRoad", Region = "AridBasin", Phase = 0.8, Turn = 18,
		Line = "The salt buyer asked what six chains weigh, and I told him I only count them.",
		Stone = "Sandstone", StoneMaterial = "Sandstone",
		Site = { X = -7865.8, Z = -2814.0, Y = 155.320, Floor = 157.730, Yaw = -87.17, Road = "B1_CaravanDescent>Altar_BasinCistern", Foot = { 2.6, 2.6 },
			Why = "Level sand 28.5 studs off the Caravan Descent road to the Basin Cistern, east of Qasr Melh" },
	},
	{
		Id = "CrowCountFrost", Story = "TheSameQuestion", Half = 2, Place = "FrostmereRoad", Region = "Snowfields", Phase = 6.4, Turn = -18,
		Line = "The grave-digger asked too, and when I told him the same, he took off his hat.",
		Stone = "Granite", StoneMaterial = "Slate",
		Site = { X = -3747.1, Z = -6664.0, Y = 628.587, Floor = 630.947, Yaw = 175.00, Road = "Altar_SnowRefuge>S5_WhitePass", Foot = { 2.6, 2.6 },
			Why = "Level snow 28.5 studs off the White Pass road, just past Snow Refuge" },
	},
} :: { Crow })

-- The post: an old timber post on a stone footing, with a perch bar, a cap and a faded cord. The Post carries the
-- Listen prompt. The crow sits on the perch at Kit.Perch.
function Kit.postRows(crow: Crow): { Row }
	return {
		{ Name = "Footing", Size = { crow.Site.Foot[1], 3, crow.Site.Foot[2] }, At = { 0, -1.5, 0 }, Color = crow.Stone, Material = crow.StoneMaterial,
			Role = "Footing", Solid = true },
		{ Name = "Post", Size = { 0.8, 7.2, 0.8 }, At = { 0, 3.6, 0 }, Color = "OldWood", Material = "Wood", Role = "Prop", Solid = true },
		{ Name = "Perch", Size = { 3, 0.35, 0.45 }, At = { 0, 6.2, 0 }, Color = "OldWood", Material = "Wood", Role = "Dress" },
		{ Name = "Cap", Size = { 1.1, 0.35, 1.1 }, At = { 0, 7.375, 0 }, Color = "OldWood", Material = "Wood", Role = "Dress" },
		{ Name = "Cord", Size = { 0.12, 1.4, 0.12 }, At = { -1.3, 5.3, 0 }, Color = "Cord", Material = "Fabric", Role = "Dress" },
	}
end
Kit.Prop = "Post"
Kit.Perch = table.freeze({ 0.85, 6.375, 0 }) -- the crow's feet, on top of the perch bar

-- The crow, in its own frame. Head rows turn about Neck; each wing lifts about its shoulder.
Kit.CrowRows = table.freeze({
	{ Name = "LegL", Size = { 0.08, 0.35, 0.08 }, At = { -0.15, 0.175, 0 }, Color = "Beak", Material = "SmoothPlastic", Role = "Body" },
	{ Name = "LegR", Size = { 0.08, 0.35, 0.08 }, At = { 0.15, 0.175, 0 }, Color = "Beak", Material = "SmoothPlastic", Role = "Body" },
	{ Name = "Body", Size = { 0.75, 0.75, 1.35 }, At = { 0, 0.7, 0.05 }, Turn = { 12, 0, 0 }, Color = "Feather", Material = "Fabric", Role = "Body" },
	{ Name = "Chest", Size = { 0.8, 0.8, 0.8 }, At = { 0, 0.72, -0.4 }, Color = "Feather", Material = "Fabric", Role = "Body", Shape = "Ball" },
	{ Name = "Tail", Size = { 0.55, 0.1, 0.75 }, At = { 0, 0.5, 0.85 }, Turn = { 25, 0, 0 }, Color = "Sheen", Material = "Fabric", Role = "Body" },
	{ Name = "WingL", Size = { 0.14, 0.6, 1.2 }, At = { -0.4, 0.78, 0.15 }, Turn = { 12, 0, 0 }, Color = "Sheen", Material = "Fabric", Role = "WingL" },
	{ Name = "WingR", Size = { 0.14, 0.6, 1.2 }, At = { 0.4, 0.78, 0.15 }, Turn = { 12, 0, 0 }, Color = "Sheen", Material = "Fabric", Role = "WingR" },
	{ Name = "Head", Size = { 0.62, 0.62, 0.62 }, At = { 0, 1.25, -0.5 }, Color = "Feather", Material = "Fabric", Role = "Head", Shape = "Ball" },
	{ Name = "Beak", Size = { 0.16, 0.16, 0.48 }, At = { 0, 1.2, -0.95 }, Color = "Beak", Material = "SmoothPlastic", Role = "Head" },
	{ Name = "EyeL", Size = { 0.12, 0.12, 0.12 }, At = { -0.25, 1.33, -0.68 }, Color = "Eye", Material = "SmoothPlastic", Role = "Head", Shape = "Ball" },
	{ Name = "EyeR", Size = { 0.12, 0.12, 0.12 }, At = { 0.25, 1.33, -0.68 }, Color = "Eye", Material = "SmoothPlastic", Role = "Head", Shape = "Ball" },
} :: { Row })
Kit.Neck = table.freeze({ 0, 1.1, -0.35 })
Kit.Shoulders = table.freeze({ WingL = { -0.35, 1.0, 0.15, -1 }, WingR = { 0.35, 1.0, 0.15, 1 } }) -- x, y, z, the side's sign

-- The idle pose at a time t (seconds, with the crow's Phase added): a slow look from side to side, a small head bob and
-- now and then a short wing shuffle. Smooth sines only: no random, no jumps, and every motion slower than once a second.
Kit.Pose = table.freeze({ YawDeg = 24, YawHz = 0.11, BobDeg = 6, BobHz = 0.45, WingDeg = 8, WingHz = 0.07, WingSharp = 4 })
function Kit.pose(t: number): (number, number, number)
	local P = Kit.Pose
	local yaw = P.YawDeg * math.sin(2 * math.pi * P.YawHz * t)
	local bob = P.BobDeg * math.sin(2 * math.pi * P.BobHz * t)
	local wing = P.WingDeg * (0.5 - 0.5 * math.cos(2 * math.pi * P.WingHz * t)) ^ P.WingSharp
	return yaw, bob, wing
end

-- Lookups.
function Kit.byId(id: string): Crow?
	for _, crow in Kit.Crows do
		if crow.Id == id then
			return crow
		end
	end
	return nil
end
function Kit.story(id: string): Story?
	for _, story in Kit.Stories do
		if story.Id == id then
			return story
		end
	end
	return nil
end
-- The other half's crow.
function Kit.partner(crow: Crow): Crow?
	local story = Kit.story(crow.Story)
	if not story then
		return nil
	end
	return Kit.byId(story.Halves[if crow.Half == 1 then 2 else 1])
end
-- The whole story, both halves in order (shown once the story is found).
function Kit.whole(story: Story): string
	local first, second = Kit.byId(story.Halves[1]), Kit.byId(story.Halves[2])
	return (if first then first.Line else "") .. " " .. (if second then second.Line else "")
end

-- World x, z of a point in a site's frame (CFrame.Angles(0, yaw, 0) convention).
function Kit.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(site.Yaw)
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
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

-- The crow id in a HeardAttribute value ("<crow id>#<count>"), or nil.
function Kit.parseHeard(raw: any): string?
	if type(raw) ~= "string" then
		return nil
	end
	return string.match(raw, "^([%w_]+)#%d+$")
end

-- The speech bubble (the client), in pixels.
Kit.Page = table.freeze({ Width = 300, Height = 96, Pad = 10, Body = 17, MinBody = 13, Above = 1.6 })

return table.freeze(Kit)
