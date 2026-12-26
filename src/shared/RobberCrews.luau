--!strict
-- Camp frame: the site centre at heightAt, turned so local -Z faces the road point the tracks start from. A foe or
-- prop at local (x, z) is at toWorld(site, x, z); a home's Yaw is added to the frame's yaw (yaw 0 faces local -Z).

export type Prop = {
	Name: string,
	Size: { number },
	At: { number }, -- local x, height of the centre above the floor, local z
	Turn: { number }?, -- degrees about local X, Y, Z (CFrame.Angles order)
	Color: string, -- a key of RobberCrews.Colors
	Material: string, -- an Enum.Material name
	Shape: string?, -- "Cylinder" or "Ball"; a block when nil
	Solid: boolean?,
	Transparency: number?,
}
export type Site = {
	Id: string,
	X: number,
	Z: number,
	Y: number, -- heightAt (X, Z); the written voxel surface is FloorLift above it
	Approach: { number }, -- world x, z on a road centerline where the tracks begin
	Ref: { Name: string, X: number, Z: number }, -- a named place the rumour measures from
}
export type Region = { Id: string, Name: string, Discovery: string, Lore: { Title: string, Text: string }, Sites: { Site } }
export type Home = { Mob: string, At: { number }, Yaw: number, Radius: number }
export type Drop = { Essence: number, Ore: number }
export type Crew = {
	Id: string,
	Region: string,
	Site: Site,
	State: string, -- "Waiting" (picked, camp not raised), "Raised", "Cleared"
	PickedAt: number, -- or last sold: the waiting time counts from here
	RaisedAt: number?,
	ClearedAt: number?,
	EmptySince: number?,
	Earners: { [number]: boolean }, -- players who took a tenth of a crew foe's health (the server's M2-03 ledger)
	Buyers: { [number]: boolean }, -- players who bought this crew's rumour
	Foes: { [string]: number }, -- spawn id -> entity id while it lives
	Down: { [string]: boolean }, -- spawn ids of fallen foes
}
export type Event = { Kind: string, Region: string, Crew: Crew }
export type Context = { Online: number, Ready: (region: string) -> boolean, Nearest: (x: number, z: number) -> number }
export type Rng = { NextNumber: (Rng, number?, number?) -> number, NextInteger: (Rng, number, number) -> number }

local Progression = if script then require(script.Parent.ProgressionRules) else require("./ProgressionRules")
local Crews = {}

Crews.FloorLift = 2
Crews.Price = 80
-- After a crew ends, the next is eligible 6–10 minutes after the previous spawn.
-- A crew raises on player approach, and each region holds only one crew at a time.
Crews.Interval = table.freeze({ Min = 360, Max = 600 })
Crews.Activate = 260 -- a picked crew's camp is raised once a player is this close to its site
Crews.Leave = 420 -- a raised camp with nobody this close for Grace seconds is taken down, foes and all
Crews.Grace = 45
Crews.WaitMax = 480 -- a picked crew nobody came near is called off after this long
Crews.ClearedLife = 150 -- a defeated crew's camp (the tally board) stands this long
-- Budget (card: cheap). Parts counted for the camp and its three track stations; no Neon, no particles.
Crews.MaxParts = 60
Crews.MaxSounds = 1
Crews.MaxLights = 1
Crews.ReadDistance = 10
Crews.Prompt = "TallyBoard"
Crews.Foe = "GraveRobberDigger"
Crews.Attribute = "AsuraRobberCrew"

-- A kill pays the foe's regional Essence and one ore (WorldService.onEvent and M2-03's onPartyKill). The crew
-- adds one roll per player eligible on the last kill. Nothing here is a sovereign's:
-- no defeat flag, no remembrance, no gourd; the tally board is a discovery that pays no Essence.
Crews.Drops = table.freeze({
	Essence = table.freeze({ Min = Progression.regionEssence(10, "AridBasin"), Max = Progression.regionEssence(20, "AridBasin") }),
	Ore = table.freeze({ Min = 1, Max = 2 }),
	Ceiling = Progression.regionEssence(60, "AridBasin"), -- the guard figure a kill may not pass (D7)
})
Crews.MaxSafe = 9007199254740991

Crews.Colors = table.freeze({
	Wood = { 96, 72, 50 },
	Plank = { 120, 92, 62 },
	Iron = { 70, 68, 66 },
	Sack = { 150, 128, 96 },
	Salt = { 232, 230, 222 },
	Clay = { 150, 88, 58 },
	Canvas = { 166, 148, 116 },
	Wool = { 98, 84, 70 },
	Soil = { 84, 66, 48 },
	Spoil = { 196, 170, 128 },
	Stone = { 112, 106, 98 },
	Char = { 40, 36, 34 },
	Ash = { 70, 66, 62 },
	Oil = { 38, 30, 24 },
	Board = { 128, 100, 68 },
	Chalk = { 214, 210, 198 },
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

-- Homes in the camp frame (the road is local -Z). Two stand between the pit and the road; the third watches the pit.
Crews.Homes = table.freeze({
	{ Mob = Crews.Foe, At = { -5, -3 }, Yaw = 15, Radius = 3 },
	{ Mob = Crews.Foe, At = { 3.5, -3 }, Yaw = -15, Radius = 3 },
	{ Mob = Crews.Foe, At = { 0, 6 }, Yaw = 180, Radius = 3 },
} :: { Home })
Crews.CrewSize = #Crews.Homes

-- The camp: an open pit with its spoil and spades, sacks (two torn), lamp oil, a lamp on a post, two crates carrying
-- the tally board, a lean-to, a bedroll and last night's cold fire. Local x -12..12, z -6..14.
Crews.Props = table.freeze({
	prop("OpenPit", { 0.1, 5, 3.4 }, { 0, 0.03, 10 }, "Soil", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("PitRim", { 1.1, 0.5, 0.8 }, { -2.5, 0.25, 10.3 }, "Stone", "Rock", turned({ 0, 20, 0 })),
	prop("PitRim", { 1.0, 0.45, 0.7 }, { 2.6, 0.22, 9.6 }, "Stone", "Rock", turned({ 0, -25, 0 })),
	prop("Spoil", { 4.4, 4.4, 4.4 }, { 4.6, -1.3, 12.4 }, "Spoil", "Sand", { Shape = "Ball", Solid = true }),
	prop("Spoil", { 3, 3, 3 }, { 7.2, -0.9, 10.6 }, "Spoil", "Sand", { Shape = "Ball", Solid = true }),
	prop("SpadeHandle", { 0.22, 3.2, 0.22 }, { 3.6, 2.2, 12.4 }, "Wood", "Wood", turned({ 0, 0, 12 })),
	prop("SpadeBlade", { 0.9, 1.1, 0.12 }, { 3.9, 0.5, 12.4 }, "Iron", "Metal", turned({ 0, 0, 12 })),
	prop("SpadeHandle", { 0.22, 3, 0.22 }, { 9.6, 1.9, 1.8 }, "Wood", "Wood", turned({ 0, 0, 20 })),
	prop("SpadeBlade", { 0.85, 1, 0.1 }, { 10.2, 0.45, 1.8 }, "Iron", "Metal", turned({ 0, 0, 20 })),
	prop("Sack", { 1.6, 2, 1.2 }, { -9, 1, 6 }, "Sack", "Fabric", solid({ 0, 15, 0 })),
	prop("SackNeck", { 0.6, 0.55, 0.55 }, { -9, 2.25, 6 }, "Sack", "Fabric", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("TornSack", { 2, 1.1, 1.5 }, { -10.4, 0.55, 3.8 }, "Sack", "Fabric", solid({ 0, 40, 0 })),
	prop("SpiltSalt", { 2.6, 0.08, 1.8 }, { -9.6, 0.04, 2.8 }, "Salt", "Salt", turned({ 0, 30, 0 })),
	prop("OilJar", { 1.3, 0.9, 0.9 }, { -7.4, 0.65, 8.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.35, 0.5, 0.5 }, { -7.4, 1.45, 8.6 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("OilJar", { 1.1, 0.8, 0.8 }, { -6.2, 0.55, 9.2 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder", Solid = true })),
	prop("OilJarNeck", { 0.3, 0.42, 0.42 }, { -6.2, 1.25, 9.2 }, "Clay", "SmoothPlastic", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("EmptyOilJar", { 1.1, 0.8, 0.8 }, { -8.2, 0.4, 10.6 }, "Clay", "SmoothPlastic", turned({ 0, 30, 0 }, { Shape = "Cylinder" })),
	prop("OilStain", { 0.05, 2.4, 2.4 }, { -6.8, 0.03, 7.4 }, "Oil", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("LampFoot", { 1.2, 0.5, 1.2 }, { 8, 0.25, 5 }, "Stone", "Rock", SOLID),
	prop("LampPost", { 0.35, 6, 0.35 }, { 8, 3, 5 }, "Wood", "Wood", SOLID),
	prop("LampArm", { 1.8, 0.25, 0.25 }, { 8.8, 5.7, 5 }, "Wood", "Wood"),
	prop("LampHook", { 0.08, 0.6, 0.08 }, { 9.5, 5.3, 5 }, "Iron", "Metal"),
	prop("LampCage", { 0.6, 0.8, 0.6 }, { 9.5, 4.65, 5 }, "Iron", "Metal", { Transparency = 0.55 }),
	prop("LampGlow", { 0.35, 0.45, 0.35 }, { 9.5, 4.62, 5 }, "LampGlow", "SmoothPlastic"),
	prop("Crate", { 2.2, 1.6, 1.6 }, { 10.2, 0.8, -0.6 }, "Plank", "WoodPlanks", solid({ 0, 10, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 10.2, 0.4, -0.6 }, "Iron", "Metal", turned({ 0, 10, 0 })),
	prop("Crate", { 2.2, 1.6, 1.6 }, { 12.2, 0.8, 0.4 }, "Plank", "WoodPlanks", solid({ 0, -6, 0 })),
	prop("CrateBand", { 2.26, 0.12, 1.66 }, { 12.2, 0.4, 0.4 }, "Iron", "Metal", turned({ 0, -6, 0 })),
	prop("TallyBoard", { 1.5, 0.08, 1.1 }, { 10.2, 1.64, -0.6 }, "Board", "WoodPlanks", turned({ 0, 14, 0 })),
	prop("TallyChalk", { 1.1, 0.02, 0.7 }, { 10.2, 1.7, -0.6 }, "Chalk", "SmoothPlastic", turned({ 0, 14, 0 })),
	prop("TarpPole", { 0.3, 4.4, 0.3 }, { -11, 2.2, -1 }, "Wood", "Wood", SOLID),
	prop("TarpPole", { 0.3, 4.4, 0.3 }, { -11, 2.2, -8 }, "Wood", "Wood", SOLID),
	prop("TarpRidge", { 0.3, 0.3, 7.6 }, { -11, 4.35, -4.5 }, "Wood", "Wood"),
	prop("TarpCloth", { 5.4, 0.08, 7.8 }, { -12.7, 2.28, -4.5 }, "Canvas", "Fabric", turned({ 0, 0, 50.7 })),
	prop("Bedroll", { 1.4, 0.35, 3.6 }, { -13.2, 0.18, -4.8 }, "Wool", "Fabric", turned({ 0, 5, 0 })),
	prop("FireAsh", { 0.08, 2, 2 }, { 1, 0.04, -9 }, "Ash", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
	prop("CharredLog", { 1.6, 0.35, 0.35 }, { 1, 0.2, -9 }, "Char", "Basalt", turned({ 0, 30, 0 })),
	prop("CharredLog", { 1.5, 0.32, 0.32 }, { 1.1, 0.45, -9.1 }, "Char", "Basalt", turned({ 0, -45, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 2.3, 0.2, -9 }, "Stone", "Rock", turned({ 0, 10, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 0.35, 0.2, -7.9 }, "Stone", "Rock", turned({ 0, 130, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { -0.3, 0.2, -9 }, "Stone", "Rock", turned({ 0, 190, 0 })),
	prop("FireStone", { 0.7, 0.5, 0.6 }, { 0.35, 0.2, -10.1 }, "Stone", "Rock", turned({ 0, 250, 0 })),
} :: { Prop })

-- One loop of lamp wind in the tarp is all the camp sounds. Key is a PresentationAssets.Audio slot.
Crews.Sound = table.freeze({ Name = "LampBurning", Key = "VesperTorch", On = "LampGlow", Volume = 0.2, Reach = 36 })
Crews.Light = table.freeze({ On = "LampGlow", Range = 14, Brightness = 0.8 })

-- Tracks: three stations between the road point and the camp, in the order a walker meets them. A station's props sit
-- in its own frame (local -Z faces the camp's road end, the same turn as the camp); the service seats each on
-- heightAt. Two parts a station, so six for the trail.
Crews.TrackFractions = table.freeze({ 0.15, 0.38, 0.60 })
Crews.TrackKinds = table.freeze({ "Spade", "Sack", "Oil" })
Crews.TrackProps = table.freeze({
	Spade = table.freeze({
		prop("TrackSpadeHandle", { 0.22, 0.22, 3 }, { 0, 0.12, 0 }, "Wood", "Wood", turned({ 0, 20, 0 })),
		prop("TrackSpadeBlade", { 0.85, 0.1, 1 }, { 0.5, 0.06, 1.7 }, "Iron", "Metal", turned({ 0, 20, 0 })),
	}),
	Sack = table.freeze({
		prop("TrackTornSack", { 1.8, 0.9, 1.3 }, { 0, 0.45, 0 }, "Sack", "Fabric", turned({ 0, -30, 6 })),
		prop("TrackSpiltSalt", { 2.2, 0.07, 1.4 }, { 0.8, 0.035, 1.1 }, "Salt", "Salt", turned({ 0, 12, 0 })),
	}),
	Oil = table.freeze({
		prop("TrackOilStain", { 0.05, 2, 2 }, { 0, 0.03, 0 }, "Oil", "Slate", turned(UPRIGHT, { Shape = "Cylinder" })),
		prop("TrackEmptyJar", { 1.0, 0.7, 0.7 }, { 1.4, 0.35, 0.6 }, "Clay", "SmoothPlastic", turned({ 0, 40, 0 }, { Shape = "Cylinder" })),
	}),
} :: { [string]: { Prop } })
Crews.TrackSpread = 2.5 -- studs the stations swing off the straight line, alternately left and right

-- Sites per region. Each is clear of every altar, landmark, POI, encounter, guard post and crew, ring, arena, dressing
-- piece and road, on flat ground in the same region (tools/test_robber_crews.luau re-derives every figure).
-- AridBasin is the Saltreach, where the M1-03 dig camp sits; the Salt Compact crews work the whole basin.
Crews.Regions = {
	AridBasin = {
		Id = "AridBasin",
		Name = "the Saltreach",
		Discovery = "RobberCrewTally_AridBasin",
		Lore = {
			Title = "Crew tally",
			Text = "Nine graves. Six bowls sold. Put the broken ones back.",
		},
		Sites = {
			{ Id = "Saltreach_Wash", X = -9430, Z = -3510, Y = 168.565, Approach = { -9379.0, -3507.1 },
				Ref = { Name = "Canyon Tomb", X = -9110.6, Z = -3876.7 } },
			{ Id = "Saltreach_Shoulder", X = -8740, Z = -3660, Y = 186.642, Approach = { -8672.3, -3661.9 },
				Ref = { Name = "Canyon Tomb", X = -9110.6, Z = -3876.7 } },
			{ Id = "Saltreach_Rise", X = -8590, Z = -2220, Y = 122.212, Approach = { -8524.5, -2197.9 },
				Ref = { Name = "the Basin Cistern", X = -8100, Z = -2300 } },
			{ Id = "Saltreach_Flats", X = -9130, Z = -1770, Y = 121.184, Approach = { -9140.1, -1728.3 },
				Ref = { Name = "the Salt Caravan", X = -9510, Z = -1410 } },
		} :: { Site },
	} :: Region,
} :: { [string]: Region }

-------------------------------------------------------------------------------------------------
-- Geometry
-------------------------------------------------------------------------------------------------

-- Frame yaw in degrees: local -Z faces the road point.
function Crews.yaw(site: Site): number
	local dx, dz = site.Approach[1] - site.X, site.Approach[2] - site.Z
	local length = math.sqrt(dx * dx + dz * dz)
	return math.deg(math.atan2(-dx / length, -dz / length))
end

-- World x, z of a point in a site's frame (CFrame.Angles(0, yaw, 0) convention).
function Crews.toWorld(site: Site, lx: number, lz: number): (number, number)
	local r = math.rad(Crews.yaw(site))
	return site.X + lx * math.cos(r) + lz * math.sin(r), site.Z - lx * math.sin(r) + lz * math.cos(r)
end

-- The crew's three homes, ready for AIService spawn rows: { Mob, X, Z, Yaw (world degrees), Radius }.
function Crews.homes(site: Site): { { Mob: string, X: number, Z: number, Yaw: number, Radius: number } }
	local rows = {}
	local frame = Crews.yaw(site)
	for _, home in Crews.Homes do
		local x, z = Crews.toWorld(site, home.At[1], home.At[2])
		table.insert(rows, { Mob = home.Mob, X = x, Z = z, Yaw = frame + home.Yaw, Radius = home.Radius })
	end
	return rows
end

-- Track stations: { Kind, X, Z, Yaw }. They run from the road point to the camp, swinging off the line.
function Crews.stations(site: Site): { { Kind: string, X: number, Z: number, Yaw: number } }
	local ax, az = site.Approach[1], site.Approach[2]
	local dx, dz = site.X - ax, site.Z - az
	local length = math.sqrt(dx * dx + dz * dz)
	local px, pz = -dz / length, dx / length
	local rows = {}
	for index, fraction in Crews.TrackFractions do
		local side = if index % 2 == 1 then 1 else -1
		table.insert(rows, {
			Kind = Crews.TrackKinds[index],
			X = ax + dx * fraction + px * Crews.TrackSpread * side,
			Z = az + dz * fraction + pz * Crews.TrackSpread * side,
			Yaw = Crews.yaw(site),
		})
	end
	return rows
end

function Crews.partCount(): number
	local count = #Crews.Props
	for _, kind in Crews.TrackKinds do
		count += #Crews.TrackProps[kind]
	end
	return count
end

local function roadOffset(delta: number, positive: string, negative: string): string?
	local studs = math.floor(math.abs(delta) / 25 + 0.5) * 25
	return if studs > 0 then string.format("%d studs %s", studs, if delta > 0 then positive else negative) else nil
end

function Crews.rumourText(region: Region, site: Site): string
	local directions = {}
	local east = roadOffset(site.Approach[1] - site.Ref.X, "east", "west")
	-- The world map's north is -Z.
	local south = roadOffset(site.Approach[2] - site.Ref.Z, "south", "north")
	if east then table.insert(directions, east) end
	if south then table.insert(directions, south) end
	local from = if #directions == 0 then "near " else "about " .. table.concat(directions, " and ") .. " of "
	return "A crew opened a grave in " .. region.Name .. ". Look along the road " .. from .. site.Ref.Name
		.. ". A spade, a torn sack and an oil stain mark the way."
end

-------------------------------------------------------------------------------------------------
-- The rumour: what it costs and when it is for sale
-------------------------------------------------------------------------------------------------

Crews.Lines = table.freeze({
	None = "No crew has opened ground I know of. Ask again later.",
	Gone = "That crew has been dealt with. Ask again later.",
	Known = "I have told you where. Follow the tracks.",
	Cost = "Not enough Essence",
})

-- May this player buy this region's rumour now? Returns ok and the Hermit's line when not. A crew that is picked,
-- raised or standing is for sale once to each player; a defeated crew is not.
function Crews.canBuy(crew: Crew?, userId: number): (boolean, string?)
	if not crew then
		return false, Crews.Lines.None
	end
	if crew.State == "Cleared" then
		return false, Crews.Lines.Gone
	end
	if crew.Buyers[userId] then
		return false, Crews.Lines.Known
	end
	return true, nil
end

-- Inside Persistence.Transaction: takes the price from Essence. Throws (the transaction refuses) when short.
function Crews.chargeRumour(p: any)
	assert(type(p.qiEssence) == "number" and p.qiEssence >= Crews.Price, Crews.Lines.Cost)
	p.qiEssence -= Crews.Price
end

-------------------------------------------------------------------------------------------------
-- Drops
-------------------------------------------------------------------------------------------------

-- One roll for each player who earned a crew kill, in ascending id so a seeded Random is repeatable; each player gets
-- their own two draws.
function Crews.rollDrops(rng: Rng, earners: { [number]: boolean }): { [number]: Drop }
	local ids: { number } = {}
	for userId, earned in earners do
		if earned then
			table.insert(ids, userId)
		end
	end
	table.sort(ids)
	local result: { [number]: Drop } = {}
	for _, userId in ids do
		result[userId] = {
			Essence = rng:NextInteger(Crews.Drops.Essence.Min, Crews.Drops.Essence.Max),
			Ore = rng:NextInteger(Crews.Drops.Ore.Min, Crews.Drops.Ore.Max),
		}
	end
	return result
end

-- Banks a roll into a live session the way a kill does: Unbanked Essence and PendingOre, saved by the next flush.
function Crews.applyDrop(session: { Unbanked: number, PendingOre: number }, drop: Drop)
	session.Unbanked = math.min(Crews.MaxSafe, session.Unbanked + drop.Essence)
	session.PendingOre = math.min(Crews.MaxSafe, session.PendingOre + drop.Ore)
end

-------------------------------------------------------------------------------------------------
-- The scheduler: when a crew exists
-------------------------------------------------------------------------------------------------

local Scheduler = {}
Scheduler.__index = Scheduler

type RegionState = { NextAt: number, Last: string?, Serial: number, Crew: Crew? }
export type Scheduler = typeof(setmetatable({} :: { Regions: { [string]: Region }, State: { [string]: RegionState }, Rng: Rng }, Scheduler))

-- regions: Crews.Regions (or a test table). now: the clock reading at server start. The first crew of a region comes
-- one rolled interval after that, never at boot.
function Crews.newScheduler(regions: { [string]: Region }, rng: Rng, now: number): Scheduler
	local state: { [string]: RegionState } = {}
	for id in regions do
		state[id] = { NextAt = now + rng:NextNumber(Crews.Interval.Min, Crews.Interval.Max), Last = nil, Serial = 0, Crew = nil }
	end
	return setmetatable({ Regions = regions, State = state, Rng = rng }, Scheduler)
end

function Scheduler.live(self: Scheduler, region: string): Crew?
	local state = self.State[region]
	return if state then state.Crew else nil
end

function Scheduler.nextAt(self: Scheduler, region: string): number?
	local state = self.State[region]
	return if state then state.NextAt else nil
end

-- The server's pick: a site the previous crew did not use (while there is another) and no player is close enough to
-- raise at once.
local function pickSite(self: Scheduler, id: string, ctx: Context): Site?
	local region = self.Regions[id]
	local state = self.State[id]
	local options: { Site } = {}
	local last: Site? = nil
	for _, site in region.Sites do
		if ctx.Nearest(site.X, site.Z) > Crews.Activate then
			if site.Id == state.Last then last = site else table.insert(options, site) end
		end
	end
	if #options == 0 then
		return last
	end
	return options[self.Rng:NextInteger(1, #options)]
end

-- One tick. Returns the events it caused: Pick, Raise, Despawn (a raised camp out of range), Expire (a picked crew
-- nobody came near), Clear (a defeated crew's camp taken down).
function Scheduler.step(self: Scheduler, now: number, ctx: Context): { Event }
	local events: { Event } = {}
	for id in self.Regions do
		local state = self.State[id]
		local crew = state.Crew
		if crew then
			local near = ctx.Nearest(crew.Site.X, crew.Site.Z)
			if crew.State == "Waiting" then
				if now - crew.PickedAt >= Crews.WaitMax then
					state.Crew = nil
					table.insert(events, { Kind = "Expire", Region = id, Crew = crew })
				elseif near <= Crews.Activate and ctx.Ready(id) then
					crew.State, crew.EmptySince = "Raised", nil
					table.insert(events, { Kind = "Raise", Region = id, Crew = crew })
				end
			elseif crew.State == "Raised" or crew.State == "Cleared" then
				if near > Crews.Leave then
					crew.EmptySince = crew.EmptySince or now
				else
					crew.EmptySince = nil
				end
				local gone = crew.EmptySince ~= nil and now - crew.EmptySince >= Crews.Grace
				if crew.State == "Cleared" then
					local standing = crew.ClearedAt ~= nil and now - crew.ClearedAt >= Crews.ClearedLife
					if gone or standing then
						state.Crew = nil
						table.insert(events, { Kind = "Clear", Region = id, Crew = crew })
					end
				elseif gone and (next(crew.Buyers) == nil or now - crew.PickedAt >= Crews.WaitMax) then -- a sold camp waits for its buyer
					state.Crew = nil
					table.insert(events, { Kind = "Despawn", Region = id, Crew = crew })
				end
			end
		elseif now >= state.NextAt and ctx.Online > 0 and ctx.Ready(id) then
			local site = pickSite(self, id, ctx)
			if site then
				state.Serial += 1
				state.Last = site.Id
				local picked: Crew = {
					Id = string.format("RC_%s_%d", id, state.Serial), Region = id, Site = site, State = "Waiting", PickedAt = now,
					Earners = {}, Buyers = {}, Foes = {}, Down = {},
				}
				state.Crew = picked
				table.insert(events, { Kind = "Pick", Region = id, Crew = picked })
			end
		end
	end
	return events
end

function Scheduler.markRaised(self: Scheduler, crew: Crew, now: number)
	local state = self.State[crew.Region]
	if state and state.Crew == crew and crew.RaisedAt == nil then
		state.NextAt = now + self.Rng:NextNumber(Crews.Interval.Min, Crews.Interval.Max)
		crew.RaisedAt = now
	end
end

function Scheduler.retire(self: Scheduler, crew: Crew)
	local state = self.State[crew.Region]
	if state and state.Crew == crew then state.Crew = nil end
end

-- A foe fell. Marks it down, notes who earned it, and returns true the first time every foe of the crew is down.
function Scheduler.foeDown(self: Scheduler, region: string, spawnId: string, earners: { number }, now: number): boolean
	local state = self.State[region]
	local crew = if state then state.Crew else nil
	if not crew or crew.State ~= "Raised" or crew.Foes[spawnId] == nil or crew.Down[spawnId] then
		return false
	end
	crew.Down[spawnId] = true
	for _, userId in earners do
		crew.Earners[userId] = true
	end
	local down = 0
	for _ in crew.Down do
		down += 1
	end
	if down >= Crews.CrewSize and crew.State == "Raised" then
		crew.State, crew.ClearedAt, crew.EmptySince = "Cleared", now, nil
		return true
	end
	return false
end

return Crews
