--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/Overworld
-- Canonical, engine-free data for the replacement overworld (GEOGRAPHY_PLAN.md). Every consumer
-- (terrain, regions, altars, route, map, compass, weather, encounters) reads this one table; there
-- is no second topology. Plain numbers, studs, yaw in degrees, north = world -Z, east = +X.
-- WorldDefinitions calls Overworld.apply(World) only while Overworld.Active is true. Active stays
-- true since the cutover (ticket 08): the old campaign regions, altars, gates and arenas leave the world.
-- Y values are planned elevations and are re-surveyed once terrain exists.

local Overworld: any = {}

-- Offline tests of the archived campaign builders text-replace this line with false to load the old corridor world.
Overworld.Active = true
Overworld.UnderhallEnabled = true
-- Boss arenas off the map (creator, 24 Dec 2026): the gate stays in the world, the arena stands far away in the same place. Drust is the trial.
-- Read once, as this module loads, on server and client: the Workspace attribute is saved in the place or set before Play, never flipped during
-- one. This file is also loaded outside Roblox, where there is no workspace: then it is off.
do
	local ok, on = pcall(function() return (workspace :: any):GetAttribute("AsuraFarArenas") end)
	Overworld.FarArenas = ok and on == true
end
-- Your own ground first: the ground under whoever is joining, travelling or waking is written before everything else, then the land
-- round every player. Read once like the switch above, and off until it has been measured.
do
	local ok, on = pcall(function() return (workspace :: any):GetAttribute("AsuraGroundFirst") end)
	Overworld.GroundFirst = ok and on == true
end
Overworld.Root = "Map_Overworld"
-- Region transitions blend over this many studs centred on each shared border.
Overworld.Blend = 200
Overworld.Frame = { MinX = -10000, MaxX = -1600, MinZ = -9200, MaxZ = -800, WaterY = 0 }
Overworld.DomainId = "AshColosseum"

local function v(x: number, y: number, z: number) return { X = x, Y = y, Z = z } end
local function at(x: number, y: number, z: number, yaw: number) return { X = x, Y = y, Z = z, Yaw = yaw } end
-- The gate looks west across the processional bridge toward Snow Refuge.
Overworld.Vesperhold = at(-2800, 650, -6400, -90)

-- Fade the ridge's cold air across its flanks and the last stretch into Snow Refuge.
function Overworld.vesperholdWeight(x: number, z: number): number
	local g = Overworld.Vesperhold
	local outside = math.max(math.abs(z - g.Z) - 175, g.X - 490 - x, x - (g.X + 430), 0)
	local t = math.clamp(1 - outside / 85, 0, 1)
	return t*t*(3-2*t)
end
-- Box from X, Z and Y extents.
local function box(x0: number, x1: number, z0: number, z1: number, y0: number, y1: number)
	return { Center = v((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Size = v(x1 - x0, y1 - y0, z1 - z0) }
end

-------------------------------------------------------------------------------------------------
-- Regions. Bounds are data only; the real borders are the transition bands below. The five boxes tile
-- Frame in XZ without overlap and their Y bands reach past every surface point (T09a: a grid of surface
-- points must all resolve to a region). The AshColosseum domain sits inside Mountain's box and is checked first.
-------------------------------------------------------------------------------------------------

local function region(id: string, name: string, biome: string, bounds: any, color: { number }, material: string, ambience: string)
	return { Id = id, Name = name, Biome = biome, Bounds = bounds, MapFolder = Overworld.Root, Blend = Overworld.Blend,
		Greybox = { Color = color, Material = material }, Ambience = ambience }
end

Overworld.RegionIds = { "Forest", "GoldenRavine", "AridBasin", "Snowfields", "MountainAscent" }
Overworld.Regions = {
	Forest = region("Forest", "The Bellwood", "Forest", box(-5200, -1600, -4200, -800, -100, 500), { 68, 92, 58 }, "Grass", "WindReeds"),
	GoldenRavine = region("GoldenRavine", "Amberfall Ravine", "DryRavine", box(-7600, -5200, -4200, -800, -200, 600), { 176, 140, 84 }, "Sand", "TempleBells"),
	AridBasin = region("AridBasin", "The Saltreach", "Arid", box(-10000, -7600, -4200, -800, -100, 450), { 190, 168, 128 }, "Sand", "WindReeds"),
	Snowfields = region("Snowfields", "Frostmere Heads", "Snow", box(-5600, -1600, -9200, -4200, 250, 1050), { 220, 228, 236 }, "Snow", "WindReeds"),
	MountainAscent = region("MountainAscent", "The Ashen Stair", "Alpine", box(-10000, -5600, -9200, -4200, 100, 1750), { 96, 92, 90 }, "Rock", "WindReeds"),
	-- Shen's sealed sanctum behind the summit barrier. Same Map_Overworld root: WorldService looks the
	-- folder up recursively, and one root suppresses the greybox of every overworld region.
	AshColosseum = region("AshColosseum", "Ash Colosseum", "Sanctum", box(-7270, -7130, -8325, -8175, 1565, 1635), { 58, 54, 52 }, "Basalt", "EmberCrowd"),
}
-- Level bands (R5; outputs/orchestration/LEVEL_BANDS_2026-12-08.md): the AsuraLevel a first-time player should have on arrival. They
-- state design intent only (no enemy has a level). The sealing pillars' sigils read them (RegionGates); the Ash Colosseum has none.
for id, band in { Forest = { 1, 4 }, Snowfields = { 3, 5 }, GoldenRavine = { 3, 5 }, AridBasin = { 4, 6 }, MountainAscent = { 5, 7 } } do
	Overworld.Regions[id].LevelBand = { Min = band[1], Max = band[2] }
end

-- Shared borders: 150..400 stud authored bands (terrain, vegetation and material gradient).
Overworld.Bands = {
	{ A = "Forest", B = "GoldenRavine", Width = 400, Kind = "ridge" }, -- the N-S divide
	{ A = "Forest", B = "Snowfields", Width = 250, Kind = "river" }, -- headwater river from the gorge
	{ A = "GoldenRavine", B = "AridBasin", Width = 300, Kind = "dry channel" },
	{ A = "GoldenRavine", B = "MountainAscent", Width = 250, Kind = "foothills" },
	{ A = "AridBasin", B = "MountainAscent", Width = 350, Kind = "foothills" },
	{ A = "Snowfields", B = "MountainAscent", Width = 300, Kind = "ridge" }, -- White Pass saddle
	{ A = "Snowfields", B = "GoldenRavine", Width = 250, Kind = "ridge" }, -- the divide's northern end
}

-- One continuous N-S ridge (rain shadow): Ashen Stair spur -> monastery ridge -> Amberfall east rim.
Overworld.Divide = {
	v(-5400, 520, -5000), v(-5300, 450, -4500), v(-5150, 350, -4000), v(-5050, 290, -3500), v(-5100, 300, -3000),
	v(-5250, 310, -2500), v(-5350, 300, -2000), v(-5300, 300, -1600), v(-5400, 300, -1200),
}

-------------------------------------------------------------------------------------------------
-- Altars (WorldDefinitions.Altar shape). Kept IDs relocate; four are new places.
-------------------------------------------------------------------------------------------------

local function altar(id: string, name: string, region: string, x: number, y: number, z: number, yaw: number, exit: any)
	return { Id = id, Name = name, Region = region, Placement = at(x, y, z, 0), Spawn = at(x, y + 3, z - 8, yaw),
		Radius = 9, Starting = false, Exit = at(exit[1], y + 3, exit[2], 0) }
end

Overworld.Altars = {
	Altar_MonasteryGate = altar("Altar_MonasteryGate", "Gateway Glade", "Forest", -2200, 60, -1400, 0, { -2200, -1440 }),
	Altar_BellTerrace = altar("Altar_BellTerrace", "Bell Terrace", "Forest", -3000, 140, -2000, 180, { -2980, -2040 }),
	Altar_BambooShrine = altar("Altar_BambooShrine", "Whispering Bamboo Shrine", "Forest", -2600, 220, -3600, 306, { -2570, -3640 }),
	Altar_DesecratedCloister = altar("Altar_DesecratedCloister", "Desecrated Cloister", "Forest", -4400, 200, -3900, 0, { -4440, -3940 }),
	Altar_ColosseumAntechamber = altar("Altar_ColosseumAntechamber", "Colosseum Antechamber", "MountainAscent", -7200, 1550, -8000, 0, { -7200, -8040 }),
	Altar_RavineOverlook = altar("Altar_RavineOverlook", "Ravine Overlook", "GoldenRavine", -5550, 300, -3150, 270, { -5600, -3150 }),
	Altar_BasinCistern = altar("Altar_BasinCistern", "Basin Cistern", "AridBasin", -8100, 40, -2300, 0, { -8100, -2340 }),
	Altar_SnowRefuge = altar("Altar_SnowRefuge", "Snow Refuge", "Snowfields", -3400, 620, -6400, 0, { -3400, -6440 }),
	-- 8 Dec (orchestrator): the ossuary court's checkpoint, on the forecourt's north side, off the way's axis and 47 studs from
	-- the gravedigger, facing the court door. A new id, additive only. It is not on LongRoute, so the tracker never sends anyone here.
	Altar_OssuaryForecourt = altar("Altar_OssuaryForecourt", "Ossuary Forecourt", "Snowfields", -2190, 373, -4766, 248, { -2150, -4750 }),
	Altar_MountainRefuge = altar("Altar_MountainRefuge", "Mountain Refuge", "MountainAscent", -7750, 1000, -6500, 0, { -7750, -6540 }),
	-- Expansion M1-08: the short way back to the grave-robber camp and the deserter post, each about 23 s at run speed along
	-- the canyon road (test_short_way_back). A new id, additive only, on a shoulder 47 studs off that road; its pad levels the
	-- 2.7-stud fall the ground had there.
	Altar_CanyonShoulder = altar("Altar_CanyonShoulder", "Canyon Shoulder", "MountainAscent", -8710, 266.5, -4360, 62, { -8737, -4374 }),
}

-- Retired altars stay in saved unlockedAltars; an activeAltar pointing at one respawns at the glade.
Overworld.RetiredAltars = {
	Altar_SanctuaryDepths = "Altar_MonasteryGate",
	Altar_CelestialPagoda = "Altar_MonasteryGate",
	Altar_SkyCitadel = "Altar_MonasteryGate",
}
-- Old campaign regions (not persisted keys). apply() removes them from the world.
Overworld.RetiredRegions = { "DesecratedMonastery", "BambooPass", "SanctuaryDepths", "CelestialPagoda", "SkyCitadel" }

-------------------------------------------------------------------------------------------------
-- Caches, lore, miniboss (positions only; rewards and text stay in ArsenalCatalog / NarrativeCatalog)
-------------------------------------------------------------------------------------------------

-- Position is the pad the ground is levelled to; the chest stands there unless Chest names other ground (same heightAt scale).
Overworld.Caches = {
	WaterfallAlcove = { Id = "WaterfallAlcove", Region = "Forest", Subarea = "F3", Position = v(-2820, 100, -2850) },
	SealedMausoleum = { Id = "SealedMausoleum", Region = "GoldenRavine", Subarea = "G4", Position = v(-6450, 290, -3250),
		Chest = v(-6459, 294.86, -3219) }, -- before the tomb: its doors are shut and its floor lies over the pad
	FoundersKiln = { Id = "FoundersKiln", Region = "AridBasin", Subarea = "B3", Position = v(-8520, 122, -3320) },
	PagodaRafters = { Id = "PagodaRafters", Region = "MountainAscent", Subarea = "M5", Position = v(-7180, 1620, -8060),
		Chest = v(-7178, 1578.02, -8138) }, -- on the summit terrace: Position is a rafter that was never built, a stair stands under it
	FrostWatchpost = { Id = "FrostWatchpost", Region = "Snowfields", Subarea = "S3", Position = v(-3520, 812, -7310),
		Chest = v(-3514, 812, -7306), New = true }, -- beside the prayer flags, whose line runs over the pad's middle
	SaltCaravan = { Id = "SaltCaravan", Region = "AridBasin", Subarea = "B6", Position = v(-9510, 48, -1410), New = true },
}
-- The middle of a cache's chest: the written ground surfaces 2 above heightAt, and the chest stands on a slab 0.1 proud of it.
function Overworld.chestAt(id: string): (number, number, number)
	local c = Overworld.Caches[id]
	local p = c.Chest or c.Position
	return p.X, p.Y + 3.1, p.Z
end

Overworld.Lore = {
	Pillars = { Id = "Pillars", Region = "Forest", Subarea = "F5", Position = v(-4300, 205, -3800) },
	Feast = { Id = "Feast", Region = "Forest", Subarea = "F5", Position = v(-4250, 205, -3950) },
	Bell = { Id = "Bell", Region = "Forest", Subarea = "F5", Position = v(-4520, 210, -3750) },
	Emissary = { Id = "Emissary", Region = "Forest", Subarea = "F5", Position = v(-4600, 205, -4000) },
	Bamboo = { Id = "Bamboo", Region = "Forest", Subarea = "F4", Position = v(-2520, 225, -3700) },
	Founder = { Id = "Founder", Region = "Forest", Subarea = "F4", Position = v(-2750, 220, -3520) },
	Wraith = { Id = "Wraith", Region = "Forest", Subarea = "F4", Position = v(-2400, 230, -3850) },
	Pagoda = { Id = "Pagoda", Region = "MountainAscent", Subarea = "M5", Position = v(-7150, 1556, -8030) },
	Dawn = { Id = "Dawn", Region = "MountainAscent", Subarea = "M5", Position = v(-7260, 1556, -8060) },
}

-- Spawn keeps its stable id; WorldDefinitions.Spawns is repointed at ticket 08.
Overworld.Minibosses = {
	HollowBellWarden = { Id = "HollowBellWarden", Spawn = "DM_Warden_Graves", Region = "Forest", Subarea = "F2", Placement = at(-3060, 140, -2060, 90), Radius = 4 },
	-- Expansion M1-03: the grave-robber camp on the Canyon Tomb forecourt (GraveRobberCamp.Homes, mapped to world
	-- space by Camp.toWorld; test_grave_robbers re-derives each spot). Crew are the captain's diggers.
	GraveRobberCaptain = {
		Id = "GraveRobberCaptain", Spawn = "AR_GraveRobber_Captain", Region = "AridBasin", Subarea = "B5",
		Placement = at(-9070.93, 159.578, -3869.48, -166.91), Radius = 3,
		Crew = {
			{ Spawn = "AR_GraveRobber_Digger_A", Mob = "GraveRobberDigger", Placement = at(-9057.46, 159.578, -3862.34, 103.09), Radius = 0 },
			{ Spawn = "AR_GraveRobber_Digger_B", Mob = "GraveRobberDigger", Placement = at(-9058.27, 159.578, -3872.42, -76.91), Radius = 0 },
			{ Spawn = "AR_GraveRobber_Digger_C", Mob = "GraveRobberDigger", Placement = at(-9051.04, 159.578, -3854.60, 163.09), Radius = 0 },
		},
	},
	-- Expansion M1-04: unpaid caravan guards stopping a Compact cart on Altar_BasinCistern>B6_DuneRuin segment 38
	-- (SaltRoadCamp.Homes, mapped to world space by Camp.toWorld; test_salt_road_bandits re-derives each spot).
	TollCaptain = {
		Id = "TollCaptain", Spawn = "AR_TollRoad_Captain", Region = "AridBasin", Subarea = "B6",
		Placement = at(-8763.67, 150.740, -1654.56, -77.70), Radius = 3,
		Crew = {
			{ Spawn = "AR_TollRoad_Bandit_A", Mob = "SaltRoadBandit", Placement = at(-8731.35, 152.183, -1668.26, -62.70), Radius = 3 },
			{ Spawn = "AR_TollRoad_Bandit_B", Mob = "SaltRoadBandit", Placement = at(-8730.20, 152.112, -1658.27, -92.70), Radius = 3 },
		},
	},
	-- Expansion M1-05: the deserter quartermaster and two pass hands on the shoulder southwest of the built
	-- Climb_GuardPost_PassFoot (StairDeserterPost.Homes maps to world space by Post.toWorld; test_stair_deserters
	-- re-derives each spot and its clearance from every site).
	DeserterQuartermaster = {
		Id = "DeserterQuartermaster", Spawn = "MA_Stair_Quartermaster", Region = "MountainAscent", Subarea = "M1",
		Placement = at(-8272, 297.515390, -4806, 112), Radius = 3,
		Crew = {
			{ Spawn = "MA_Stair_Deserter_A", Mob = "StairDeserter", Placement = at(-8280, 295.786019, -4798, 105), Radius = 3 },
			{ Spawn = "MA_Stair_Deserter_B", Mob = "StairDeserter", Placement = at(-8266, 298.468723, -4800, 128), Radius = 3 },
		},
	},
}

-- PvP rings keep their ids (saved match records name only the id); Ring_SanctuaryPromenade stays in the
-- lobby. Y is the ring floor height: the pad is flattened at Y - 2 because written terrain voxels surface about
-- 2 studs above heightAt (measured in Studio), so the floor lands on the voxel surface.
Overworld.Rings = {
	Ring_GatehouseCircle = { Region = "Forest", X = -2300, Y = 61, Z = -1320 },
	Ring_OctagonOfAsh = { Region = "MountainAscent", X = -8425, Y = 292, Z = -4625 },
}

-- The tutorial's Sparring Phantom keeps its spawn id (client and server look it up) on the glade, with the
-- same offset from the altar as at the old Monastery Gate.
Overworld.Training = { Spawn = "DM_Sparring_Phantom", Region = "Forest", Placement = at(-2185, 60, -1385, 200), Radius = 3 }

-------------------------------------------------------------------------------------------------
-- Ordinary encounters (ticket 09). The existing archetypes stand on flat, dry, road-side ground picked by a
-- scan of the road centrelines (grade over a 10 stud ring within the biome tolerance, off the chasm and the
-- channels) and keep clear of altars, arrival points, rings, caches, the summit gate and the glade. X, Z are
-- authored; Y is heightAt (a test re-derives it). WorldDefinitions spawns each at floor Y + 2 (the written
-- voxel surface), root 3 above it. Each home lies at least LeashRange + 12 inside its region box, so a
-- foe returning past its leash never leaves the biome, and at least Clearance.Margin beyond every
-- checkpoint's reach (leash + ring), so none is dragged into a rest or arrival point.
-- Terrain wiring: EncounterSpots mirrors Training/Minibosses ({ Spawn, Placement }) for OverworldTerrain.
-------------------------------------------------------------------------------------------------

local function group(id: string, region: string, edge: string, spawns: { any })
	local members = {}
	for _, s in spawns do
		table.insert(members, { Id = s[1], Mob = s[2], Region = region, X = s[3], Z = s[4], Y = s[5], Yaw = s[6], Radius = s[7], Group = id })
	end
	return { Id = id, Region = region, Edge = edge, Spawns = members }
end

Overworld.Encounters = {
	-- Metres of slack added to leash + checkpoint reach; the glade stays fight-free out to Glade studs.
	Clearance = { Margin = 10, Glade = 300, Ring = 34, Cache = 60, Gate = 150, Group = 140, Miniboss = 100 },
	-- Share of each region's foes that are Corrupt Wandering Monks (the rest Cursed Swordsmen); tests hold the actual share within 0.15.
	Mix = { Forest = 0.55, GoldenRavine = 0.4, AridBasin = 0.5, Snowfields = 0.6, MountainAscent = 0.35 },
	Groups = {
		group("Fo01", "Forest", "Altar_MonasteryGate>Altar_BellTerrace", { { "Fo01_A", "CorruptWanderingMonk", -2540, -1606, 83.8, 263, 5 } }),
		group("Fo02", "Forest", "Altar_MonasteryGate>Altar_BellTerrace", { { "Fo02_A", "CursedSwordsman", -2754, -1854, 125.2, 202, 5 } }),
		group("Fo03", "Forest", "Altar_BellTerrace>Altar_BambooShrine", { { "Fo03_A", "CorruptWanderingMonk", -2825, -2383, 131.2, 192, 5 }, { "Fo03_B", "CorruptWanderingMonk", -2827, -2396, 130.7, 192, 5 } }),
		group("Fo04", "Forest", "Altar_BellTerrace>Altar_BambooShrine", { { "Fo04_A", "CursedSwordsman", -2872, -2909, 109.3, 148, 5 } }),
		group("Fo05", "Forest", "Altar_BellTerrace>Altar_BambooShrine", { { "Fo05_A", "CursedSwordsman", -2594, -3451, 207.3, 191, 5 }, { "Fo05_B", "CorruptWanderingMonk", -2597, -3464, 208.6, 191, 5 } }),
		group("Fo06", "Forest", "Altar_BambooShrine>Altar_DesecratedCloister", { { "Fo06_A", "CursedSwordsman", -3132, -3721, 229.8, 286, 5 }, { "Fo06_B", "CorruptWanderingMonk", -3145, -3717, 230.0, 286, 5 } }),
		group("Fo07", "Forest", "Altar_BambooShrine>Altar_DesecratedCloister", { { "Fo07_A", "CorruptWanderingMonk", -3688, -3722, 251.6, 237, 5 }, { "Fo07_B", "CorruptWanderingMonk", -3700, -3730, 252.2, 237, 5 } }),
		group("Fo08", "Forest", "Altar_BambooShrine>Altar_DesecratedCloister", { { "Fo08_A", "CursedSwordsman", -4108, -3943, 235.3, 282, 5 }, { "Fo08_B", "CursedSwordsman", -4122, -3940, 233.4, 282, 5 } }),
		group("Fo09", "Forest", "Altar_MonasteryGate>F3_RiverRavine", { { "Fo09_A", "CorruptWanderingMonk", -2647, -2030, 124.3, 200, 5 } }),
		group("Fo10", "Forest", "F3_RiverRavine>Altar_BambooShrine", { { "Fo10_A", "CorruptWanderingMonk", -2715, -3114, 136.9, 222, 5 }, { "Fo10_B", "CursedSwordsman", -2724, -3124, 139.0, 222, 5 } }),
		-- win-128: the shelf route grades no road, so these two move to the far rim: Go02 holds the west bridgehead, Go01 the
		-- caravan road beyond it (the east bridgehead sits inside the Overlook altar's leash clearance). Same ids.
		group("Go01", "GoldenRavine", "G4_FarSide>B1_CaravanDescent", { { "Go01_A", "CursedSwordsman", -6541, -3225, 293.5, 280, 5 } }),
		group("Go02", "GoldenRavine", "G3_Crossing>G4_FarSide", { { "Go02_A", "CursedSwordsman", -6262, -3170, 290.1, 265, 5 }, { "Go02_B", "CorruptWanderingMonk", -6273, -3178, 290.3, 265, 5 } }),
		group("Go03", "GoldenRavine", "G4_FarSide>B1_CaravanDescent", { { "Go03_A", "CorruptWanderingMonk", -6733, -3155, 291.4, 308, 5 }, { "Go03_B", "CursedSwordsman", -6744, -3146, 290.9, 308, 5 } }),
		group("Go04", "GoldenRavine", "G4_FarSide>B1_CaravanDescent", { { "Go04_A", "CursedSwordsman", -7187, -3018, 238.8, 244, 5 } }),
		group("Go05", "GoldenRavine", "G4_FarSide>G4_NorthRim", { { "Go05_A", "CorruptWanderingMonk", -6607, -3621, 320.5, 204, 5 } }),
		group("Ar01", "AridBasin", "B1_CaravanDescent>Altar_BasinCistern", { { "Ar01_A", "CursedSwordsman", -7833, -2660, 144.6, 348, 5 }, { "Ar01_B", "CorruptWanderingMonk", -7835, -2646, 142.3, 348, 5 } }),
		group("Ar02", "AridBasin", "Altar_BasinCistern>B3_KilnWorks", { { "Ar02_A", "CorruptWanderingMonk", -8310, -2704, 138.1, 222, 5 }, { "Ar02_B", "CorruptWanderingMonk", -8320, -2714, 140.3, 222, 5 } }),
		group("Ar03", "AridBasin", "Altar_BasinCistern>B3_KilnWorks", { { "Ar03_A", "CursedSwordsman", -8359, -3062, 149.1, 182, 5 } }),
		group("Ar04", "AridBasin", "B3_KilnWorks>M1_PassFoot", { { "Ar04_A", "CursedSwordsman", -8434, -3770, 212.0, 199, 5 }, { "Ar04_B", "CorruptWanderingMonk", -8439, -3783, 213.8, 199, 5 } }),
		group("Ar05", "AridBasin", "Altar_BasinCistern>B5_Canyon", { { "Ar05_A", "CursedSwordsman", -8374, -2855, 155.2, 246, 5 } }),
		group("Ar06", "AridBasin", "Altar_BasinCistern>B5_Canyon", { { "Ar06_A", "CorruptWanderingMonk", -8700, -3433, 155.2, 169, 5 }, { "Ar06_B", "CorruptWanderingMonk", -8697, -3446, 156.8, 169, 5 } }),
		group("Ar07", "AridBasin", "B5_Canyon>M1_PassFoot", { { "Ar07_A", "CursedSwordsman", -8918, -4031, 162.8, 95, 5 }, { "Ar07_B", "CursedSwordsman", -8904, -4033, 165.2, 95, 5 } }),
		group("Sn01", "Snowfields", "Altar_BambooShrine>S1_HeadwaterGorge", { { "Sn01_A", "CorruptWanderingMonk", -2655, -4774, 431.4, 168, 5 } }),
		group("Sn02", "Snowfields", "S1_HeadwaterGorge>Altar_SnowRefuge", { { "Sn02_A", "CorruptWanderingMonk", -3079, -5590, 496.7, 232, 5 }, { "Sn02_B", "CorruptWanderingMonk", -3090, -5598, 498.5, 232, 5 } }),
		group("Sn03", "Snowfields", "S1_HeadwaterGorge>Altar_SnowRefuge", { { "Sn03_A", "CursedSwordsman", -3191, -6095, 585.8, 180, 5 } }),
		group("Sn04", "Snowfields", "Altar_SnowRefuge>S5_WhitePass", { { "Sn04_A", "CorruptWanderingMonk", -3917, -6612, 633.0, 288, 5 } }),
		group("Sn05", "Snowfields", "Altar_SnowRefuge>S5_WhitePass", { { "Sn05_A", "CursedSwordsman", -4475, -6433, 628.9, 257, 5 }, { "Sn05_B", "CorruptWanderingMonk", -4488, -6437, 630.3, 257, 5 } }),
		group("Sn06", "Snowfields", "Altar_SnowRefuge>S5_WhitePass", { { "Sn06_A", "CursedSwordsman", -4905, -6775, 743.8, 226, 5 } }),
		group("Sn07", "Snowfields", "S1_HeadwaterGorge>S3_Watchpost", { { "Sn07_A", "CursedSwordsman", -3369, -6207, 608.6, 180, 5 }, { "Sn07_B", "CorruptWanderingMonk", -3369, -6221, 609.7, 180, 5 } }),
		group("Mo01", "MountainAscent", "M1_PassFoot>M2_RockSteps", { { "Mo01_A", "CursedSwordsman", -8064, -5380, 593.2, 149, 5 }, { "Mo01_B", "CorruptWanderingMonk", -8057, -5392, 596.8, 149, 5 } }),
		group("Mo02", "MountainAscent", "M2_RockSteps>Altar_MountainRefuge", { { "Mo02_A", "CursedSwordsman", -7943, -5767, 659.2, 168, 5 } }),
		group("Mo03", "MountainAscent", "M1_WhitePassFoot>Altar_MountainRefuge", { { "Mo03_A", "CursedSwordsman", -6577, -6515, 1008.6, 308, 5 } }),
		group("Mo04", "MountainAscent", "M1_WhitePassFoot>Altar_MountainRefuge", { { "Mo04_A", "CorruptWanderingMonk", -7118, -6579, 1019.9, 237, 5 }, { "Mo04_B", "CursedSwordsman", -7130, -6586, 1018.7, 237, 5 } }),
		group("Mo05", "MountainAscent", "Altar_MountainRefuge>M4_ThousandSteps", { { "Mo05_A", "CursedSwordsman", -7631, -6748, 1005.3, 188, 5 }, { "Mo05_B", "CursedSwordsman", -7633, -6762, 1009.3, 188, 5 } }),
		group("Mo06", "MountainAscent", "M2_RockSteps>M2_Gallery", { { "Mo06_A", "CorruptWanderingMonk", -8232, -6091, 774.7, 164, 5 } }),
	},
}

-- Flat { Spawn, Region, Placement, Radius, Mob } list (same shape as Training/Minibosses) for WorldDefinitions and OverworldTerrain.
Overworld.EncounterSpots = {}
for _, g in Overworld.Encounters.Groups do
	for _, s in g.Spawns do
		table.insert(Overworld.EncounterSpots, { Spawn = s.Id, Mob = s.Mob, Region = s.Region, Placement = at(s.X, s.Y, s.Z, s.Yaw), Radius = s.Radius })
	end
end

-------------------------------------------------------------------------------------------------
-- Summit barrier and Shen's domain. Floor of the arena is Y 1580 (arena centre - 20, as before).
-------------------------------------------------------------------------------------------------

Overworld.Barrier = {
	Region = "AshColosseum",
	Boss = "GrandmasterShen",
	Arena = { Center = v(-7200, 1600, -8255), Size = v(120, 60, 130) },
	BossSpawn = at(-7200, 1583, -8290, 180),
	Gate = {
		Id = "Gate_AshColosseum",
		Boss = "GrandmasterShen",
		Placement = at(-7200, 1590, -8187, 0),
		Size = v(26, 20, 1.5),
		Trigger = { Center = v(-7200, 1590, -8198), Size = v(30, 20, 14) },
		Inside = at(-7200, 1583, -8206, 180),
		Outside = at(-7200, 1583, -8140, 0), -- on the temple side, in MountainAscent
	},
}

-- Grandmaster Shen's lake trial (win-106, creator 27 Nov 2026): Shen left the summit and fights on the Bellwood lake. The barrier
-- above stays as data and scenery (terrain pad, dressing, BarrierNode) but registers no gate. The lake gate has no wall: Summons
-- marks it as one WorldService opens only after the relic in the colossal temple's upper hall is taken (ShenLakeRules). Numbers
-- come from LandmarkLayout.shenLake (Basin.ShenLake). Built on first call, so loaders that read this module as plain data (no
-- relative require) never touch it. Cached in a local, since the module table is frozen.
local shenLakeCache: any = nil
function Overworld.shenLake(): any
	if shenLakeCache then return shenLakeCache end
	local hasScript = pcall(function() return script.Parent end)
	local Layout: any = if hasScript then require(script.Parent.LandmarkLayout) else require("./LandmarkLayout")
	local k = Layout.shenLake(Layout.Landmarks.Bellwood)
	local vx = k.Vortex
	local field = { Center = v(vx.X, k.StillTop + 11, vx.Z), Size = v(k.Arena.Size.X, 24, k.Arena.Size.Z), Radius = k.Arena.Radius }
	shenLakeCache = {
		Region = "Forest",
		Boss = "GrandmasterShen",
		Arena = k.Arena,
		BossSpawn = k.BossSpawn,
		StillTop = k.StillTop,
		Vortex = k.Vortex,
		StairToe = k.StairToe,
		Relic = k.Relic,
		Gate = {
			Id = "Gate_BellwoodLake",
			Boss = "GrandmasterShen",
			Summons = true,
			Placement = at(vx.X, vx.Y, vx.Z, k.BossSpawn.Yaw),
			Size = v(1, 1, 1),
			-- The wide ring closes once somebody is well inside it (Trigger) and takes along whoever stands on the water (Field).
			Trigger = if k.Deep then { Center = field.Center, Size = v((k.Arena.Radius - k.Deep) * 2, 24, (k.Arena.Radius - k.Deep) * 2), Radius = k.Arena.Radius - k.Deep } else field,
			Field = if k.Deep then field else nil,
			Meet = k.Meet,
			Inside = k.Inside,
			Outside = k.Outside,
		},
	}
	return shenLakeCache
end

local COURT_FLOOR = 179
local CROWN_FLOOR = 1640 -- TerrainDef.WyrmApex.Y + 2, the voxel surface of the Storm Crown
local OBS_FLOOR = 238 -- Observatory pad Y + 2, the voxel surface

-- With the Underhall on, the spawn is the hall floor as drawn (UnderhallLayout.Origin Y 152 + FloorTop 2 = 154) + 4.5,
-- rounded up, as for the other sites.
function Overworld.getSlumberingTitanCenter(enabled: boolean): { X: number, Y: number, Z: number }
	return if enabled then v(-3950, 159, -3500) else v(-3950, 246, -3500)
end

-- Arena sites for the archived bosses: data only, no region, fog gate or spawn is registered.
-- Centre Y is the spawn: heightAt at the centre + 4.5, rounded up, so the future slab top (Y - 2) sits
-- just above the terrain surface (heightAt + 2). The footprints are not flat (Wyrm falls 70-85 studs
-- across); activating a site needs an arena pad like the barrier's. The Twins' site is live since
-- expansion M4-01: its box is the court's footprint (Overworld.Courts), kept here so every clearance
-- check that keeps paths, eggs and dressing off the reserved sites still covers it.
Overworld.ReservedArenas = {
	-- Baize fights in the Ossuary court of the Frostmere basin (creator, 4 Dec 2026: the basin is colossal and the ring 220 across):
	-- the slab top at 376 over the court pad at 373 (TerrainDef.Frostmere), the bell tower east of the ring, the approach slab
	-- from the west (x -2150..-2110, the -X entrance face). Fill lanterns at 70 like the Twins' court: the default 80 grid leaves the 220 ring dark.
	VenerableBaize = {
		Region = "Snowfields",
		Arena = { Center = v(-2000, 378, -4720), Size = v(220, 100, 220), Entrance = "-X", FillSpacing = 70 },
	},
	-- The Titan is mossed stone over a body of roots: he sleeps under the deep Bellwood, below the flat highland shelf between
	-- the Bamboo Shrine and the Desecrated Cloister (creator, 4 Dec 2026: the Saltreach salt pan did not match him; the fight
	-- is to be an underground ruined temple). Site search over the Forest: 8 studs of relief across the box, 330 off the
	-- shrine-cloister road, 340 from anything placed. With UnderhallEnabled the box drops from the shelf to the hall floor carved
	-- below it (outputs/boss-integration-2026-12-03/titan-underhall/BRIEF.md).
	SlumberingTitan = { Region = "Forest", Arena = { Center = Overworld.getSlumberingTitanCenter(Overworld.UnderhallEnabled), Size = v(180, 100, 180) } },
	-- Sovereign Wu uses the Starless Observatory footprint.
	SovereignWu = { Region = "GoldenRavine", Arena = { Center = v(-7100, OBS_FLOOR + 3, -1830), Size = v(240, 100, 240) } },
	TwinSentinels = { Region = "Forest", Arena = { Center = v(-1900, 182, -3140), Size = v(240, 100, 280) } },
	-- The Wyrm fights on the Storm Crown (TerrainDef.WyrmApex, 4 Dec 2026): the court's footprint, as for the Twins.
	AzureWyrm = { Region = "MountainAscent", Arena = { Center = v(-6400, 1643, -8250), Size = v(440, 100, 440) } },
}

-- Courts (expansion M4-01, decision D9): an archived boss's fight brought back on its reserved site, behind a shut gate
-- the server opens. WorldDefinitions registers each court's gate, trigger, bounds and spawns together in World.CourtGates
-- (never World.FogGates: Shen's lake stays the one fog gate), BossArenas builds the floor, walls and dressing, and
-- WorldService admits only a player who has felled the gate's Requires boss, once the court is ready.
--
-- The Broken Processional Court of the Twin Sentinels, on the high shelf east of the Bellwood. Survey (heightAt before
-- the pads, tools/test_twins_court.luau section 1): centre 177.5, 130.6..206.4 over the old 180 x 180 box; the shelf
-- the way follows north stands 179..209. The court is a terrace at Floor (the voxel surface; the pad is two under it,
-- the floor slab's top one over it), cut into the east slope and built up on the west. The fight box is AR02's 240 x 280
-- (decision D17, card C-03), grown south from the 200 x 200 first build so the gate face stayed at Z -3000. The default
-- nine fill lanterns light at most about 206 studs square, so the court declares FillSpacing 70: sixteen lanterns of
-- range 60, worst reach about 0.81 (ArenaLightPlan; test_combat_presentation). The gate is on the north face; the
-- forecourt and the way run level from it to the shelf, which falls gently north toward the Gateway Glade (175 at
-- Z -2600, 115 at -2200, 40 at -1400; the walk from the glade altar never climbs steeper than 8 degrees).
Overworld.Courts = {
	TwinSentinels = {
		Id = "TwinSentinels",
		Name = "The Broken Processional Court",
		Region = "Forest",
		Requires = "GrandmasterShen",
		Floor = COURT_FLOOR,
		PadY = COURT_FLOOR - 2,
		-- Centre Y 20 over the floor (ArenaLighting's rule), 100 tall.
		Arena = { Center = v(-1900, COURT_FLOOR + 20, -3140), Size = v(240, 100, 280), FillSpacing = 70 },
		-- Zhao stands at Spawn (facing the gate); AIService puts the Iron Ox at Spawn * CFrame.new(16, 0, 0), which at yaw 180
		-- is 16 studs west: PartnerSpawn records where, so both spawn points are registered with the gate.
		Spawn = at(-1892, COURT_FLOOR + 3, -3120, 180),
		PartnerSpawn = at(-1908, COURT_FLOOR + 3, -3120, 180),
		Gate = {
			Id = "Gate_TwinSentinels",
			Boss = "TwinSentinels",
			Requires = "GrandmasterShen",
			Court = true,
			-- The door fills the wall's aperture up to the lintel (34 tall), so no jump clears it.
			Placement = at(-1900, COURT_FLOOR + 17, -3000, 0),
			Size = v(26, 34, 1.5),
			Trigger = { Center = v(-1900, COURT_FLOOR + 10, -3011), Size = v(30, 20, 14) },
			Inside = at(-1900, COURT_FLOOR + 3, -3019, 0),
			Outside = at(-1900, COURT_FLOOR + 3, -2976, 0),
			-- The forecourt before the door, between the piers: every player here who may enter goes in with whoever opens
			-- the gate, so a party fights together. Outside stands in it.
			Muster = { Center = v(-1900, COURT_FLOOR + 10, -2984), Size = v(46, 20, 32) },
			-- The court's grounds, out to the backs of the broken outer walls (fight box + CourtRing + 6 a side). Anyone in
			-- them but outside the Muster who is not fighting is put back at the gate.
			Grounds = { Center = v(-1900, COURT_FLOOR + 20, -3140), Size = v(268, 100, 308) },
		},
		-- Terrain: rectangles (half extents) at PadY, eased over Blend. The arena pad runs 2 past the outer walls' backs
		-- (half size + CourtRing + 6 + 2), so their feet stand on the terrace. The west side is built up over a valley that
		-- falls to about 55 at X -2200, so the arena and forecourt pads ease out over 150 and 120 studs: a narrower blend
		-- steps more than 6 studs per 4 (test_overworld_terrain). The way keeps to the shelf east of the valley's lip.
		Pads = {
			{ Id = "Arena", X = -1900, Z = -3140, HX = 136, HZ = 156, Blend = 150 },
			{ Id = "Forecourt", X = -1860, Z = -2966, HX = 60, HZ = 24, Blend = 120 },
			{ Id = "Way", X = -1790, Z = -2850, HX = 15, HZ = 92, Blend = 40 },
		},
		-- Bamboo Shrine route marker at the turn along the west wall.
		Clue = at(-2050, 178, -3210, 0),
		Lines = {
			Sealed = "The gate is barred from the far side. Scratched under the bar: not until the Abbot has fallen.",
			Settling = "The court is still settling. Try the gate again shortly.",
		},
		-- Owed (later slice): authored meshes for the domes, arcades and statues (Opus, blender-director, heavy lock).
		-- Until then the dressing is primitives in the AR02 palette, all outside the fight box but the flush inlays.
		Palette = { Masonry = { 176, 162, 136 }, Soot = { 92, 84, 74 }, Floor = { 150, 142, 126 }, Inlay = { 104, 98, 88 },
			Bronze = { 122, 92, 54 }, Cloth = { 150, 112, 64 } },
	},
	-- The Storm Crown (Wyrm apex, 4 Dec 2026; outputs/boss-integration-2026-12-03/wyrm-apex/): the Azure Wyrm's summit, the flat top
	-- of TerrainDef.WyrmApex, reached by the Storm Trail (M6_ nodes) that leaves the White Pass road at the viewpoint saddle and climbs
	-- the crown's south face in four ledges to a stair cut up to the rim. Open to the sky and walled by nothing: OpenRim courts get
	-- no perimeter walls, and a fighter who goes over the edge and falls past FallBelow under the floor is knocked out (WorldService).
	-- The fight box (440 square) runs to within 42 studs of the rim on every side; the broken pillar ring stands in that margin.
	AzureWyrm = {
		Id = "AzureWyrm",
		Name = "The Storm Crown",
		Region = "MountainAscent",
		Requires = "GrandmasterShen",
		Floor = CROWN_FLOOR,
		PadY = CROWN_FLOOR - 2,
		OpenRim = true,
		FallBelow = 25,
		-- Open sky: no fill lanterns (ArenaLightPlan); the storm and the day light it.
		Arena = { Center = v(-6400, CROWN_FLOOR + 20, -8250), Size = v(440, 100, 440), OpenSky = true },
		-- Skarn lies coiled at the centre, facing the stair (+Z).
		Spawn = at(-6400, CROWN_FLOOR + 3, -8250, 180),
		Gate = {
			Id = "Gate_AzureWyrm",
			Boss = "AzureWyrm",
			Requires = "GrandmasterShen",
			Court = true,
			OpenRim = true,
			-- The storm veil hangs in the ruined arch at the head of the crown stair, on the fight box's south face.
			Placement = at(-6400, CROWN_FLOOR + 17, -8030, 0),
			Size = v(26, 34, 1.5),
			Trigger = { Center = v(-6400, CROWN_FLOOR + 10, -8041), Size = v(30, 20, 14) },
			Inside = at(-6400, CROWN_FLOOR + 3, -8049, 0),
			-- On open court floor on the passage's centre line, 5 studs out from the foot of the gate's six-riser
			-- outer flight (kit_03 stair, bottom tread's nose at z -7998), facing the gate (yaw 0 looks toward -Z).
			Outside = at(-6400, CROWN_FLOOR + 3, -7993, 0),
			-- The landing between the arch and the rim, where the stair arrives.
			Muster = { Center = v(-6400, CROWN_FLOOR + 10, -8010), Size = v(46, 20, 40) },
			-- The whole crown top: anyone on it outside the Muster who is not fighting is put back at the gate.
			Grounds = { Center = v(-6400, CROWN_FLOOR + 20, -8250), Size = v(524, 100, 524) },
		},
		Pads = {
			{ Id = "Crown", X = -6400, Z = -8250, HX = 240, HZ = 240, Blend = 30 },
		},
		Lines = {
			Sealed = "A veil of storm fills the arch. Cut in the lintel: the stair answers only one who has felled Shen.",
			Settling = "The storm has not yet settled on the crown. Try the arch again shortly.",
		},
		-- Owed: the authored crown kit (colossal broken pillars, rim lip, arch, stair balustrades; Opus, blender-director, heavy lock).
		-- Until then the dressing is a primitive blockout, all outside the fight box.
		Palette = { Masonry = { 112, 114, 118 }, Soot = { 58, 60, 66 }, Floor = { 92, 94, 98 }, Inlay = { 70, 84, 104 },
			Bronze = { 96, 104, 112 }, Cloth = { 54, 92, 148 } },
	},
	SovereignWu = {
		Id = "SovereignWu",
		Name = "The Starless Observatory",
		Region = "GoldenRavine",
		Requires = "GrandmasterShen",
		Floor = OBS_FLOOR,
		PadY = OBS_FLOOR - 2,
		Arena = { Center = v(-7100, OBS_FLOOR + 20, -1830), Size = v(240, 100, 240), Entrance = "-X", FillSpacing = 70 },
		Spawn = at(-7100, OBS_FLOOR + 3, -1830, 90),
		Gate = {
			Id = "Gate_SovereignWu",
			Boss = "SovereignWu",
			Requires = "GrandmasterShen",
			Court = true,
			Placement = at(-7220, OBS_FLOOR + 17, -1830, -90),
			Size = v(26, 34, 1.5),
			Trigger = { Center = v(-7209, OBS_FLOOR + 10, -1830), Size = v(14, 20, 30) },
			Inside = at(-7201, OBS_FLOOR + 3, -1830, -90),
			Outside = at(-7244, OBS_FLOOR + 3, -1830, -90),
			Muster = { Center = v(-7236, OBS_FLOOR + 10, -1830), Size = v(32, 20, 46) },
			Grounds = { Center = v(-7100, OBS_FLOOR + 20, -1830), Size = v(268, 100, 268) },
		},
		Pads = {
			{ Id = "Arena", X = -7100, Z = -1830, HX = 136, HZ = 136, Blend = 120 },
			{ Id = "Forecourt", X = -7262, Z = -1830, HX = 42, HZ = 40, Blend = 60 },
			{ Id = "ShelfLanding", X = -7500, Z = -1925, HX = 30, HZ = 30, Y = 210, Blend = 40 },
		},
		Lines = {
			Sealed = "A star-chart lock holds the observatory door. Cut under it: the sky here opens only for one who has felled Shen.",
			Settling = "The stars over the observatory have not settled yet. Try the door again shortly.",
		},
		-- The kit in tools/blender/landmarks/starless_observatory.py replaces this blockout once uploaded.
		Palette = { Masonry = { 58, 56, 62 }, Soot = { 34, 32, 38 }, Floor = { 70, 68, 76 }, Inlay = { 118, 90, 54 },
			Bronze = { 92, 70, 44 }, Cloth = { 72, 44, 104 } },
	},
}

-- Drust's place under a far sky (plan: evidence/cloud-gpu/ARENAS_APART.md). FAR_DRUST is the one number that moves all of it. `Away` sits on the
-- gate, so shared code asks only the gate: Placement and Outside stay in the world, everything else lies in the far Place. Threshold is where a
-- group arrives, a short walk before the arena; the first to step into the arena starts the fight.
if Overworld.FarArenas then
	-- The floor the blows are measured from; the stone lies 1 over it, as in every court. High up, not beside the map: the land will grow
	-- to 12,600 studs on every side, and no arena may stand in it (tools/test_far_arena.luau: Place wholly outside that, or above 4,000).
	local FAR_DRUST = v(3750, 8000, -3750)
	local X, F, Z, HALF = FAR_DRUST.X, FAR_DRUST.Y, FAR_DRUST.Z, 160
	Overworld.Courts.VenerableBaize = {
		Id = "VenerableBaize",
		Name = "The Silent Sea",
		Look = "FrostSea", -- EnvironmentProfiles: the place's own light, in the fight and out of it
		Region = "Snowfields",
		Requires = "GrandmasterShen",
		Floor = F,
		PadY = F - 2,
		Pads = {}, -- no terrain out there
		Arena = { Center = v(X, F + 20, Z), Size = v(HALF * 2, 100, HALF * 2), OpenSky = true },
		Spawn = at(X, F + 3, Z + HALF - 130, 180),
		Sister = { X = 0, Z = 0 }, -- where the sister he guards lies, from the arena's centre; his fight reads it here
		Gate = {
			Id = "Gate_VenerableBaize",
			Boss = "VenerableBaize",
			Requires = "GrandmasterShen",
			Court = true,
			Away = true,
			Placement = at(-2110, 390, -4720, -90), -- on the pad at 373, where the forecourt altar and the gravedigger's line already expect his door
			Size = v(26, 34, 1.5),
			Outside = at(-2134, 376, -4720, -90),
			Threshold = at(X, F + 3, Z + HALF + 30, 0),
			Inside = at(X, F + 3, Z + HALF - 14, 0),
			-- The whole arena, to its edge: a runner covers 2.4 studs between two checks, and one seen between edge and trigger never starts it.
			Trigger = { Center = v(X, F + 20, Z), Size = v(HALF * 2, 100, HALF * 2) },
			Muster = { Center = v(X, F + 15, Z + HALF + 32), Size = v(70, 40, 60) },
			Place = { Center = v(X, F + 200, Z), Size = v(1600, 900, 1600) },
		},
		Lines = {
			Sealed = "The mist does not part. Cut in the ice before it: only for one who has laid the Abbot to rest.",
			Settling = "The mist is still closing over the ice. Try again shortly.",
		},
		Palette = { Masonry = { 118, 132, 144 }, Soot = { 62, 72, 84 }, Floor = { 132, 150, 164 }, Inlay = { 96, 116, 134 },
			Bronze = { 92, 84, 70 }, Cloth = { 206, 212, 220 } },
	}
end
-- The far court whose place holds this point, or nil. Everybody inside belongs to that court's region, though the map ends long before.
function Overworld.awayAt(x: number, y: number, z: number): any?
	if not Overworld.FarArenas then return nil end
	for _, court in Overworld.Courts do
		local place = court.Gate.Away and court.Gate.Place
		if place and math.abs(x - place.Center.X) <= place.Size.X / 2 and math.abs(y - place.Center.Y) <= place.Size.Y / 2
			and math.abs(z - place.Center.Z) <= place.Size.Z / 2 then
			return court
		end
	end
	return nil
end

-- The court's dressing as data: { Name, Size {x, y, z}, At {X, Y, Z, Yaw}, Material, Color, Solid, Inlay, Light, Shape, Roll, Kit }.
-- Solid pieces collide and block the camera; they all stand at least Ring studs outside the fight box, so no body, lunge
-- or camera boom inside the court meets them. Inlays are flush lines on the floor slab: no collision, query or touch.
-- Deterministic: the same list every call (tools/test_twins_court.luau checks it).
Overworld.CourtRing = 8

-- The Storm Crown's blockout (an OpenRim court): a ring of colossal broken pillars in the margin between the fight box and the
-- rim, and the two arch piers flanking the storm veil. Every piece stands at least CourtRing outside the box.
function Overworld.crownDressing(court: any): { any }
	local c, s, F, pal = court.Arena.Center, court.Arena.Size, court.Floor, court.Palette
	local half, ring = s.X / 2, Overworld.CourtRing
	local list = {}
	local function add(name: string, size: { number }, x: number, z: number, material: string, color: { number }, shape: string?)
		table.insert(list, { Name = name, Size = size, At = at(x, F + size[2] / 2 - 1, z, 0), Material = material, Color = color,
			Solid = true, Shape = shape })
	end
	local r = half + ring + 10 -- pillar centres; each pillar is 14 across, so its inner face is ring + 3 outside the box
	for k = 0, 11 do
		local a = (k + 0.5) * math.pi / 6
		local px, pz = c.X + math.sin(a) * r * 1.12, c.Z + math.cos(a) * r * 1.12
		local lim = half + ring + 7
		px, pz = math.clamp(px, c.X - lim - 12, c.X + lim + 12), math.clamp(pz, c.Z - lim - 12, c.Z + lim + 12)
		if math.abs(px - c.X) < lim and math.abs(pz - c.Z) < lim then
			if math.abs(px - c.X) > math.abs(pz - c.Z) then px = c.X + math.sign(px - c.X) * lim else pz = c.Z + math.sign(pz - c.Z) * lim end
		end
		local h = 46 + ((k * 37) % 5) * 11 -- 46..90: broken off at different heights
		add("CrownPillar", { 14, h, 14 }, px, pz, "Slate", if k % 3 == 0 then pal.Soot else pal.Masonry)
	end
	for _, side in { -1, 1 } do
		add("CrownArchPier", { 8, 40, 8 }, c.X + side * 21, c.Z + half + ring + 4, "Slate", pal.Masonry)
	end
	return list
end
-- The Starless Observatory kit as VesperholdKit.place stands it, measured in Studio on 8 Dec (queue item 24a,
-- work/wu_anim/probe_obs.luau). place centres each piece's footprint on its foot, and the import mirrors Blender X. In the
-- placed model the snapped pier's shaft stands at OBS_STUMP, with its fallen drum lying toward OBS_SPILL_YAW. The broken rib
-- springs from OBS_SPRING and runs toward OBS_RIB_YAW. Yaws are degrees about +Y; 0 is +X.
local OBS_STUMP, OBS_SPILL_YAW = { 8.85, -7.54 }, -139.6
local OBS_SPRING, OBS_RIB_YAW = { 16.17, -0.69 }, -177.6
function Overworld.observatoryDressing(court: any): { any }
	local c, s, F, pal = court.Arena.Center, court.Arena.Size, court.Floor, court.Palette
	local hx, hz, ring = s.X / 2, s.Z / 2, Overworld.CourtRing
	local list = {}
	local function add(name: string, size: { number }, x: number, y: number, z: number, yaw: number, material: string, color: { number }, extra: any?)
		local piece = { Name = name, Size = size, At = at(x, y, z, yaw), Material = material, Color = color, Solid = true }
		for k, value in extra or {} do piece[k] = value end
		table.insert(list, piece)
	end

	local px, pz = hx + ring + 7, hz + ring + 7
	for _, pier in {
		{ -px, -78, 64 }, { -px, 78, 32 },
		{ -86, -pz, 28 }, { -27, -pz, 64 }, { 61, -pz, 64 },
		{ px, -83, 64 }, { px, -26, 36 }, { px, 89, 64 },
		{ 79, pz, 24 }, { 19, pz, 64 }, { -42, pz, 64 }, { -102, pz, 64 },
	} do
		local x, z, h = c.X + pier[1], c.Z + pier[2], pier[3]
		local ground, whole = Overworld.heightAt(x, z) + 1, h == 64
		-- A whole pier stands the kit's Observatory_Pier; a short one its snapped stump, turned so the fallen drum spills away from the court.
		local out = math.deg(math.atan2(-pier[2], pier[1]))
		add("ObservatoryPier", { 14, h, 14 }, x, ground + h / 2, z, 0, "Slate", if whole then pal.Masonry else pal.Soot, {
			Landmark = if whole then "Observatory_Pier" else "Observatory_PierSnapped",
			LandmarkScale = h / (if whole then 65.4 else 40.3), LandmarkYaw = if whole then 0 else out - OBS_SPILL_YAW,
			LandmarkAnchor = if whole then nil else OBS_STUMP,
		})
		if whole then -- a broken dome rib springs from each whole pier's crown toward the court's middle
			add("ObservatoryRib", { 1, 0.2, 1 }, x, ground + h + 0.1, z, 0, "Slate", pal.Masonry,
				{ Solid = false, Landmark = "Observatory_RibBroken", LandmarkYaw = out + 180 - OBS_RIB_YAW, LandmarkAnchor = OBS_SPRING })
		end
	end

	local door = court.Gate.Placement
	for _, side in { -1, 1 } do
		local x, z = door.X - ring - 7, door.Z + side * 24
		add("ObservatoryGatePier", { 14, 76, 14 }, x, F + 37, z, 0, "Slate", pal.Masonry,
			{ Landmark = "Observatory_Pier", LandmarkScale = 76 / 65.4 })
		add("ObservatoryBanner", { 0.2, 20, 8 }, x - 8.9, F + 48, z, 0, "Fabric", pal.Cloth, { Solid = false })
	end

	local function inlay(name: string, ax: number, az: number, bx: number, bz: number, width: number)
		local dx, dz = bx - ax, bz - az
		add(name, { math.sqrt(dx * dx + dz * dz) + 0.2, 0.1, width }, (ax + bx) / 2, F + 1.04, (az + bz) / 2,
			-math.deg(math.atan2(dz, dx)), "Slate", pal.Inlay, { Solid = false, Inlay = true })
	end
	for _, radius in { 48, 92 } do
		for k = 0, 23 do
			local a, b = k * math.pi / 12, (k + 1) * math.pi / 12
			inlay("StarChartCircle", c.X + radius * math.cos(a), c.Z + radius * math.sin(a),
				c.X + radius * math.cos(b), c.Z + radius * math.sin(b), 1.1)
		end
	end
	for k = 0, 7 do
		local a = k * math.pi / 4
		local dx, dz = math.cos(a), math.sin(a)
		inlay("StarChartRay", c.X + 10 * dx, c.Z + 10 * dz, c.X + 92 * dx, c.Z + 92 * dz, 0.7)
	end

	local x, z = c.X + hx + ring + 30, c.Z + 24
	local y = Overworld.heightAt(x, z) + 1
	add("ArmillaryPlinth", { 4, 40, 40 }, x, y + 2, z, 0, "Slate", pal.Soot, { Shape = "Cylinder", Roll = 90 })
	add("ArmillaryPlinth", { 5, 30, 30 }, x, y + 6.5, z, 0, "Slate", pal.Masonry, { Shape = "Cylinder", Roll = 90 })
	add("ArmillaryPlinth", { 2, 24, 24 }, x, y + 10, z, 0, "Metal", pal.Bronze, { Shape = "Cylinder", Roll = 90 })
	local ballZ = z + 34
	add("FallenArmillary", { 24, 24, 24 }, x + 5, Overworld.heightAt(x + 5, ballZ) + 13, ballZ, 0, "Metal", pal.Bronze,
		{ Shape = "Ball", Landmark = "Observatory_Armillary" })
	return list
end

function Overworld.courtDressing(id: string): { any }
	local court = Overworld.Courts[id]
	assert(court, "No court " .. id)
	if id == "SovereignWu" then
		return Overworld.observatoryDressing(court)
	end
	if court.Gate.Away then -- version one: one plate of ice without a shore, half a stud under the arena's stone
		local c = court.Arena.Center
		return { { Name = "FarIce", Size = { 1400, 8, 1400 }, At = at(c.X, court.Floor + 0.5 - 4, c.Z, 0), Material = "Glacier", Color = court.Palette.Floor, Solid = true } }
	end
	if court.OpenRim then
		return Overworld.crownDressing(court)
	end
	local c, s, F, pal = court.Arena.Center, court.Arena.Size, court.Floor, court.Palette
	local hx, hz, ring = s.X / 2, s.Z / 2, Overworld.CourtRing
	local list = {}
	local function add(name: string, size: { number }, x: number, y: number, z: number, yaw: number, material: string, color: { number }, extra: any?)
		local piece = { Name = name, Size = size, At = at(x, y, z, yaw), Material = material, Color = color, Solid = true }
		for k, val in extra or {} do piece[k] = val end
		table.insert(list, piece)
	end
	-- Broken masonry on all four sides, 6 thick, inner face Ring outside the walls; heights 9..15 (never jumpable).
	local function wallRun(axis: string, fixed: number, from: number, to: number, seed: number)
		local n = math.floor((to - from) / 20 + 0.5)
		local len = (to - from) / n
		for k = 0, n - 1 do
			local h = 9 + ((k * 37 + seed) % 7)
			local mid = from + (k + 0.5) * len
			local color = if (k + seed) % 3 == 0 then pal.Soot else pal.Masonry
			if axis == "X" then
				add("CourtWall", { len - 0.4, h, 6 }, mid, F + h / 2 - 1, fixed, 0, "Limestone", color)
			else
				add("CourtWall", { 6, h, len - 0.4 }, fixed, F + h / 2 - 1, mid, 0, "Limestone", color)
			end
		end
	end
	local west, east = c.X - hx - ring - 3, c.X + hx + ring + 3
	local south, north = c.Z - hz - ring - 3, c.Z + hz + ring + 3
	wallRun("Z", west, south - 3, north + 3, 1)
	wallRun("Z", east, south - 3, north + 3, 4)
	-- North: open 22 either side of the gate axis for the piers.
	wallRun("X", north, c.X - hx - ring, c.X - 22, 2)
	wallRun("X", north, c.X + 22, c.X + hx + ring, 5)
	-- South: the far stair fills the middle 120.
	wallRun("X", south, c.X - hx - ring, c.X - 60, 3)
	wallRun("X", south, c.X + 60, c.X + hx + ring, 6)
	-- The far stair: three worn tiers climbing away from the court, against the cut slope.
	-- Each tier's top stands 6 over the last (the cut slope behind rises about that much per tier).
	-- It faces the approach leg and is no way in (ROUTE_STUDY 7.2, canon-world Studio item 14: the fight's AshPerimeter stops a
	-- player 23 studs short of it), so its top tier is broken through off centre and one block lies fallen on the tier below:
	-- a dead end from where the leg starts.
	for k = 1, 2 do
		add("FarStair", { 120 - (k - 1) * 12, 6 * k + 1, 10 }, c.X, F - 1 + (6 * k + 1) / 2, c.Z - hz - ring - 5 - (k - 1) * 10, 0, "Limestone", pal.Masonry)
	end
	local topZ = c.Z - hz - ring - 25
	for _, run in { { -48, -10 }, { 18, 48 } } do
		add("FarStair", { run[2] - run[1], 19, 10 }, c.X + (run[1] + run[2]) / 2, F - 1 + 19 / 2, topZ, 0, "Limestone", pal.Masonry)
	end
	add("FarStairFallen", { 15, 6, 9 }, c.X + 3, F + 11 + 3, topZ + 10, 17, "Limestone", pal.Soot, { Solid = false }) -- rests on the tier, out of reach
	-- Gate piers either side of the gate, a lintel over it (no collision: the camera passes), braziers on the piers. The
	-- walls hide the fires themselves from the clue standards (Studio item 14), so each brazier also sends up a smoke column
	-- that clears the walls and marks the gate from the turn (ROUTE_STUDY 7.2); it goes out with the fire (CourtAftermath).
	local gz = court.Gate.Placement.Z + ring + 5 -- the piers' inner faces stand Ring outside the north wall
	for _, side in { -1, 1 } do
		add("GatePier", { 8, 34, 10 }, c.X + side * 19, F + 16, gz, 0, "Limestone", pal.Masonry, { Kit = "Ruin_Pillar" })
		add("PierBrazier", { 4, 1.2, 4 }, c.X + side * 19, F + 37.6, gz, 0, "Metal", pal.Bronze,
			{ Solid = false, Light = { Range = 40, Brightness = 2.2, Color = { 255, 176, 96 } },
				Smoke = { Size = 3.5, RiseVelocity = 16, Opacity = 0.3, Color = { 92, 88, 84 } } })
		-- Empty guard plinths framing the entrance on the forecourt.
		add("GuardPlinth", { 10, 6, 10 }, c.X + side * 32, F + 2, court.Gate.Placement.Z + 16, 0, "Limestone", pal.Soot)
		if id == "TwinSentinels" and side == -1 then
			-- The pair's clue (M4-05): a slate face set into the west plinth's side toward the approach, its line carved by
			-- BossArenas from NarrativeCatalog.Carvings. Decorative: no collision, no reward.
			add("OathTablet", { 7, 4, 0.4 }, c.X + side * 32, F + 2.5, court.Gate.Placement.Z + 16 + 5 + 0.2, 0, "Slate", pal.Masonry,
				{ Solid = false, Carving = "TwinOath" })
		end
	end
	add("GateLintel", { 46, 4, 10 }, c.X, F + 35, gz, 0, "Limestone", pal.Soot, { Solid = false })
	-- Cheeks either side of the door, from its edge to the piers, across the Ring: they close the walk between the fight
	-- box's wall and the outer walls, which otherwise opened off the forecourt behind the piers.
	local gp = court.Gate.Placement
	for _, side in { -1, 1 } do
		add("GateCheek", { 10, 34, ring }, gp.X + side * 18, F + 16, gp.Z + ring / 2, 0, "Limestone", pal.Masonry)
	end
	-- Braziers on the broken top tier of the far stair, cold long before the pair: fire marks only the gate (ROUTE_STUDY 7.2).
	for _, side in { -1, 1 } do
		add("StairBrazier", { 4, 1.2, 4 }, c.X + side * 40, F + 18.6, topZ, 0, "Metal", pal.Bronze, { Solid = false })
	end
	-- Processional inlays: the axis line, two side lines and a band across the court, flush on the slab top (F + 1).
	local top = F + 1
	local function inlay(name: string, sx: number, sz: number, x: number, z: number)
		add(name, { sx, 0.1, sz }, x, top + 0.04, z, 0, "Slate", pal.Inlay, { Solid = false, Inlay = true })
	end
	inlay("ProcessionLine", 3, s.Z - 24, c.X, c.Z)
	inlay("ProcessionLine", 1.5, s.Z - 40, c.X - 40, c.Z)
	inlay("ProcessionLine", 1.5, s.Z - 40, c.X + 40, c.Z)
	inlay("ProcessionBand", s.X - 40, 2, c.X, c.Z - 40)
	-- Both standards and the wheel stone stand on the west verge.
	local clue = court.Clue
	local vergeX = clue.X - 11
	for _, side in { -1, 1 } do
		local z = clue.Z + side * 7
		local foot = Overworld.heightAt(vergeX, z) + 2 - 0.15
		add("ClueStandard", { 1.4, 24, 1.4 }, vergeX, foot + 12, z, 0, "Wood", pal.Soot)
		add("ClueCloth", { 0.2, 9, 4 }, vergeX + 0.7, foot + 18, z, 0, "Fabric", pal.Cloth, { Solid = false })
	end
	local wheelX = vergeX - 2
	local wheelFoot = Overworld.heightAt(wheelX, clue.Z) + 2 - 0.15
	add("WheelStone", { 1.6, 9, 9 }, wheelX, wheelFoot + 4.5, clue.Z, 20, "Limestone", pal.Masonry, { Shape = "Cylinder" })
	if id == "TwinSentinels" then
		-- The made line (PBZ section 7 comparison, item 3a; ROUTE_STUDY 7.2): toppled column drums at the foot of the outer
		-- wall, about every 25 studs from the clue standards to the corner and on along the gate side to the forecourt, so a
		-- retry follows a laid line instead of reading the far-stair turn again. Each lies against the wall's back, its
		-- axis along the wall, out of the walking line.
		local off = 3 + 2.5 -- the wall's half thickness, then the drum's radius
		local function drum(k: number, x: number, z: number, yaw: number)
			local foot = Overworld.heightAt(x, z) + 2 - 0.15
			add("WayDrum", { 3.5, 5, 5 }, x, foot + 2.5 - 0.6, z, yaw + ((k * 23) % 30) - 15, "Limestone",
				if k % 3 == 0 then pal.Soot else pal.Masonry, { Shape = "Cylinder" })
		end
		local x0, z1 = west - off, north + off
		local z0 = clue.Z + 15
		local n = math.max(1, math.floor((z1 - z0) / 25 + 0.5))
		for k = 0, n do
			drum(k, x0, z0 + (z1 - z0) * k / n, 90)
		end
		local x1 = court.Gate.Muster.Center.X - court.Gate.Muster.Size.X / 2 - 12
		local m = math.max(1, math.floor((x1 - x0) / 25 + 0.5))
		for k = 1, m do
			drum(n + k, x0 + (x1 - x0) * k / m, z1, 0)
		end
	end
	return list
end

-------------------------------------------------------------------------------------------------
-- Landmarks (long-distance silhouettes, Persistent under streaming) and POIs
-------------------------------------------------------------------------------------------------

-- Silhouette: few big boxes {dx, dy, dz, sx, sy, sz}; dy is the box centre above the base (terrain - 3), same massing
-- as the detailed model. The service builds them as "<Id>_Far" (tag OverworldLandmarkFar, attr FarBeyond studs).
local function landmark(id: string, region: string, node: string, x: number, y: number, z: number, height: number, silhouette: { { number } })
	return { Id = id, Region = region, Node = node, Position = v(x, y, z), Height = height, Persistent = true, Silhouette = silhouette, FarBeyond = 700 }
end

Overworld.Landmarks = {
	BrokenBellTower = landmark("BrokenBellTower", "Forest", "Altar_DesecratedCloister", -5100, 300, -3950, 90, {
		{ 0, 35, 0, 16, 70, 16 }, { 0, 77, 0, 16, 14, 14 },
	}),
	-- The far side's goal on the map (8 Dec: replaces the dropped aqueduct). Its kit is LandmarkLayout.AmberfallMonastery, so no
	-- Part massing is built for it (OverworldService has no builder for this id); the entry only names it on the map once sighted.
	-- Kit names the layout entry whose own terrain box is its keep-out.
	CliffMonastery = (function()
		local l = landmark("CliffMonastery", "GoldenRavine", "G5_MonasteryRim", -6160, 196, -3720, 140, {})
		l.Kit = "AmberfallMonastery"
		return l
	end)(),
	GateStatue = landmark("GateStatue", "AridBasin", "B4_SaltPan", -9500, 60, -3000, 140, {
		{ 0, 35, 0, 74, 70, 26 }, { 0, 105, 0, 56, 70, 30 }, { 36, 91, 0, 14, 42, 14 },
	}),
	WatchBeacon = landmark("WatchBeacon", "Snowfields", "S3_Watchpost", -3500, 880, -7300, 100, {
		{ 0, 36, 0, 18, 72, 18 }, { 0, 78, 0, 28, 12, 28 },
	}),
	ThousandSteps = landmark("ThousandSteps", "MountainAscent", "M4_ThousandSteps", -7400, 1300, -7300, 120, {
		{ 0, 20, 0, 70, 40, 70 }, { 0, 60, 0, 50, 40, 50 }, { 0, 100, 0, 25, 40, 25 },
	}),
	SummitTemple = landmark("SummitTemple", "MountainAscent", "Altar_ColosseumAntechamber", -7200, 1650, -8100, 160, {
		{ 0, 24, 0, 74, 48, 90 }, { 0, 51.5, 0, 92, 3, 100 }, { 0, 67, 0, 70, 3, 80 }, { 0, 82, 0, 48, 3, 60 }, { 0, 101, 0, 6, 34, 6 },
	}),
}
Overworld.SummitId = "SummitTemple"

local function poi(id: string, kind: string, region: string, x: number, y: number, z: number, level: string, hidden: boolean)
	return { Id = id, Kind = kind, Region = region, Position = v(x, y, z), Level = level, Hidden = hidden }
end

Overworld.POIs = {
	poi("ReturnGate", "Gate", "Forest", -2170, 60, -1380, "Surface", false),
	poi("BellGraves", "Encounter", "Forest", -3060, 140, -2060, "Surface", false),
	poi("RopeBridge", "Bridge", "Forest", -2800, 190, -2800, "Surface", false),
	poi("HermitHut", "Hut", "Forest", -3400, 160, -2700, "Surface", false),
	poi("GullyCave", "Cave", "Forest", -4950, 150, -3500, "Underground", false),
	poi("AmberCave", "Cave", "GoldenRavine", -5300, 250, -3350, "Underground", false),
	poi("ChainLift", "Lift", "GoldenRavine", -5950, 290, -3180, "Surface", false),
	poi("GrottoLift", "Lift", "GoldenRavine", -5810, 120, -2990, "Surface", false),
	poi("FallsLift", "Lift", "GoldenRavine", -6178, 190, -3815, "Surface", false),
	poi("UnderCrossingGrotto", "Cave", "GoldenRavine", -5900, -60, -3000, "Underground", true),
	poi("CisternCavern", "Cave", "AridBasin", -8080, 30, -2260, "Underground", false),
	poi("CisternStair", "Stair", "AridBasin", -8000, 60, -2400, "Surface", false),
	poi("CanyonNarrows", "Canyon", "AridBasin", -9000, 150, -4000, "Surface", false),
	poi("DuneRuin", "Ruin", "AridBasin", -9500, 50, -1400, "Surface", false),
	poi("FrozenLake", "Lake", "Snowfields", -4400, 540, -5800, "Surface", false),
	poi("WatchpostRuins", "Ruin", "Snowfields", -3500, 820, -7300, "Surface", false),
	poi("Vesperhold", "Temple", "Snowfields", Overworld.Vesperhold.X, Overworld.Vesperhold.Y, Overworld.Vesperhold.Z, "Surface", false),
	poi("WhitePass", "Pass", "Snowfields", -5500, 900, -6800, "Surface", false),
	poi("CliffGalleries", "Gallery", "MountainAscent", -8300, 820, -6400, "Surface", false),
	poi("TempleLift", "Lift", "MountainAscent", -7000, 1560, -7900, "Surface", false),
	poi("SummitTempleDoor", "Temple", "MountainAscent", -7200, 1650, -8100, "Surface", false),
}
-- Every cache is a hidden POI: the map never reveals it before the player finds it.
for id, cache in Overworld.Caches do
	local p = cache.Chest or cache.Position
	table.insert(Overworld.POIs, poi("Cache_" .. id, "Cache", cache.Region, p.X, p.Y, p.Z, "Surface", true))
end

-------------------------------------------------------------------------------------------------
-- Route graph. Edge Length is planned path length in studs (never shorter than the straight line).
-------------------------------------------------------------------------------------------------

local function node(kind: string, region: string, subarea: string?, x: number, y: number, z: number)
	return { Kind = kind, Region = region, Subarea = subarea, Position = v(x, y, z) }
end

Overworld.Nodes = {
	Altar_MonasteryGate = node("altar", "Forest", "F1", -2200, 60, -1400),
	Altar_BellTerrace = node("altar", "Forest", "F2", -3000, 140, -2000),
	F3_RiverRavine = node("subarea", "Forest", "F3", -2700, 100, -2800),
	F3_Falls = node("junction", "Forest", nil, -2820, 100, -2850),
	F2_HermitHut = node("junction", "Forest", nil, -3400, 160, -2700),
	Altar_BambooShrine = node("altar", "Forest", "F4", -2600, 220, -3600),
	Altar_DesecratedCloister = node("altar", "Forest", "F5", -4400, 200, -3900),
	F6_GullyCave = node("subarea", "Forest", "F6", -4950, 150, -3500),
	-- 8 Dec: an optional open road over the divide crest above the gully mouth, beside the main cave approach (the creator's brief
	-- keeps the shaded cave reveal as main; moving the main route here needs the creator's yes). Road-only (TerrainDef.RoadOnly).
	G0_DivideRim = node("junction", "Forest", nil, -5080, 332, -3260),
	G1_AmberCave = node("subarea", "GoldenRavine", "G1", -5300, 250, -3350),
	G1_MouthSurface = node("junction", "GoldenRavine", nil, -5330, 299, -3320), -- win-129: the cave mouth on the surface, where the market road starts
	Altar_RavineOverlook = node("altar", "GoldenRavine", "G2", -5550, 300, -3150),
	G3_Crossing = node("subarea", "GoldenRavine", "G3", -5900, 280, -3150),
	G3_Grotto = node("junction", "GoldenRavine", nil, -5900, -60, -3000),
	G4_FarSide = node("subarea", "GoldenRavine", "G4", -6350, 290, -3150),
	G4_NorthRim = node("junction", "GoldenRavine", nil, -6700, 330, -4150),
	-- win-134: the Cliff Monastery's rim gate, where the kit's own stair starts down to the hall. Road-only (TerrainDef.RoadOnly).
	G5_MonasteryRim = node("junction", "GoldenRavine", nil, -6159, 313.7, -3526),
	-- The rim road leaves G4 south-west of the ChainLift's station A, which stands on the straight line to the gate (Play, 3 Dec).
	G5_MonasteryRoad = node("junction", "GoldenRavine", nil, -6372, 291.9, -3222),
	-- win-134: the grotto lift's rim station on the east rim, straight above the grotto. Road-only (TerrainDef.RoadOnly).
	G3_GrottoRim = node("junction", "GoldenRavine", nil, -5725, 299, -3000),
	-- win-134: the monastery's service lift beside the falls, from the lower ledge (the falls' foot) up to the west rim south of
	-- the pagoda tower; a rim lane forks to it from the rim road. Both road-only (TerrainDef.RoadOnly).
	G10_FallsFoot = node("junction", "GoldenRavine", nil, -6115, 45, -3815),
	G5_FallsHead = node("junction", "GoldenRavine", nil, -6240, 332, -3815),
	-- win-134: the cliff dwellings' terrace on the west wall (the chasm's 0.62 shelf, 158 to 185), at the foot of the dwelling stair
	-- cut down the wall from the rim beside the monastery gate. Road-only (TerrainDef.RoadOnly).
	G6_WestShelf = node("junction", "GoldenRavine", nil, -6125, 162.5, -3330),
	G11_ObservatoryShelf = node("junction", "GoldenRavine", nil, -7500, 212, -1925),
	G11_ObservatoryGate = node("junction", "GoldenRavine", nil, -7280, OBS_FLOOR, -1830),
	B1_CaravanDescent = node("subarea", "AridBasin", "B1", -7700, 150, -3000),
	Altar_BasinCistern = node("altar", "AridBasin", "B2", -8100, 40, -2300),
	B3_KilnWorks = node("subarea", "AridBasin", "B3", -8500, 120, -3300),
	B4_SaltPan = node("subarea", "AridBasin", "B4", -9500, 60, -3000),
	B5_Canyon = node("subarea", "AridBasin", "B5", -9000, 150, -4000),
	B6_DuneRuin = node("subarea", "AridBasin", "B6", -9500, 50, -1400),
	S1_HeadwaterGorge = node("subarea", "Snowfields", "S1", -2800, 480, -5100),
	Altar_SnowRefuge = node("altar", "Snowfields", "S2", -3400, 620, -6400),
	-- The gate terrace, where the S1 road passes the head of the processional way, and the forecourt altar at its foot.
	S1_GateTerrace = node("junction", "Snowfields", "S1", -2600, 410, -4690),
	Altar_OssuaryForecourt = node("altar", "Snowfields", "S1", -2190, 373, -4766),
	Altar_CanyonShoulder = node("altar", "MountainAscent", "M1", -8710, 266.5, -4360),
	S3_Watchpost = node("subarea", "Snowfields", "S3", -3500, 820, -7300),
	S4_LakeMargin = node("subarea", "Snowfields", "S4", -4400, 540, -5800),
	S5_WhitePass = node("subarea", "Snowfields", "S5", -5500, 900, -6800),
	M1_PassFoot = node("subarea", "MountainAscent", "M1", -8300, 280, -4700),
	-- Y 800 (win-133): the pass road fell 200 studs over 450, which is the grade limit. GroundLifts adds 100 back, so only the pass moves.
	M1_WhitePassFoot = node("subarea", "MountainAscent", "M1", -5800, 800, -6700),
	M2_RockSteps = node("subarea", "MountainAscent", "M2", -8050, 620, -5600),
	M2_Gallery = node("junction", "MountainAscent", "M2", -8300, 820, -6400),
	Altar_MountainRefuge = node("altar", "MountainAscent", "M3", -7750, 1000, -6500),
	M3_Viewpoint = node("junction", "MountainAscent", nil, -6800, 1100, -6600),
	M4_ThousandSteps = node("subarea", "MountainAscent", "M4", -7400, 1300, -7300),
	Altar_ColosseumAntechamber = node("altar", "MountainAscent", "M5", -7200, 1550, -8000),
	Gate_AshColosseum = node("barrier", "MountainAscent", nil, -7200, 1583, -8140),
	-- The Storm Trail (Wyrm apex, 4 Dec 2026), all road-only (TerrainDef.RoadOnly): it leaves the White Pass road at the viewpoint
	-- saddle and follows a glen north to the foot of the Storm Crown's south face. The face is climbed in four cut stairs
	-- (Blockout.Ramps StormLedge1-4) that turn on level landings (TerrainDef.WyrmApex.Landings, one per Ledge node), then the
	-- crown stair goes up to the arch at the rim (CrownGate).
	M6_StormTrail = node("junction", "MountainAscent", "M6", -6643, 1028, -6469),
	M6_StormGlen = node("junction", "MountainAscent", "M6", -6545, 1090, -7490),
	M6_Ledge1 = node("junction", "MountainAscent", "M6", -6563, 1145, -7604),
	M6_Ledge2 = node("junction", "MountainAscent", "M6", -6220, 1285, -7712),
	M6_Ledge3 = node("junction", "MountainAscent", "M6", -6580, 1405, -7812),
	M6_Ledge4 = node("junction", "MountainAscent", "M6", -6220, 1535, -7912),
	M6_CrownGate = node("junction", "MountainAscent", "M6", -6400, 1638, -7992),
}

local function edge(a: string, b: string, kind: string, length: number, region: string, lock: string?)
	return { A = a, B = b, Kind = kind, Length = length, Region = region, Lock = lock }
end

Overworld.Edges = {
	-- Forest: road F1 > F2 > F4 > F5 > gully; riverbed alternate; falls and hermit; BambooRidge rope bridge
	edge("Altar_MonasteryGate", "Altar_BellTerrace", "main", 1100, "Forest"),
	edge("Altar_BellTerrace", "Altar_BambooShrine", "main", 1800, "Forest"),
	edge("Altar_BambooShrine", "Altar_DesecratedCloister", "main", 1900, "Forest"),
	edge("Altar_DesecratedCloister", "F6_GullyCave", "main", 750, "Forest"),
	edge("Altar_MonasteryGate", "F3_RiverRavine", "alternate", 2000, "Forest"),
	edge("F3_RiverRavine", "Altar_BambooShrine", "alternate", 1100, "Forest"),
	edge("F3_RiverRavine", "F3_Falls", "optional", 150, "Forest"),
	edge("Altar_BellTerrace", "F2_HermitHut", "optional", 950, "Forest"),
	edge("Altar_BambooShrine", "Altar_BellTerrace", "shortcut", 1700, "Forest", "BambooRidge"),
	-- GoldenRavine
	edge("F6_GullyCave", "G1_AmberCave", "main", 420, "GoldenRavine"),
	edge("G1_AmberCave", "Altar_RavineOverlook", "main", 360, "GoldenRavine"),
	edge("F6_GullyCave", "G0_DivideRim", "optional", 280, "GoldenRavine"), -- up from the gully mouth onto the open divide crest
	edge("G0_DivideRim", "Altar_RavineOverlook", "optional", 500, "GoldenRavine"), -- the crest road down to the Overlook
	edge("G1_MouthSurface", "Altar_RavineOverlook", "optional", 330, "GoldenRavine"), -- the market street from the cave mouth to the Overlook
	edge("Altar_RavineOverlook", "G3_Crossing", "main", 400, "GoldenRavine"),
	edge("G3_Crossing", "G4_FarSide", "main", 500, "GoldenRavine"),
	edge("Altar_RavineOverlook", "G4_FarSide", "alternate", 1200, "GoldenRavine"),
	edge("G3_Crossing", "G3_Grotto", "optional", 350, "GoldenRavine"),
	edge("G4_FarSide", "G4_NorthRim", "optional", 1200, "GoldenRavine"),
	edge("G4_FarSide", "G5_MonasteryRoad", "optional", 80, "GoldenRavine"), -- the rim road to the monastery gate, round the lift station
	edge("G5_MonasteryRoad", "G5_MonasteryRim", "optional", 395, "GoldenRavine"),
	edge("Altar_RavineOverlook", "G3_GrottoRim", "optional", 250, "GoldenRavine"), -- the rim lane to the grotto lift
	edge("G3_GrottoRim", "G3_Grotto", "shortcut", 180, "GoldenRavine"), -- carried by the GrottoLift
	edge("G5_MonasteryRoad", "G5_FallsHead", "optional", 640, "GoldenRavine"), -- the rim lane to the falls lift, forking at the via node: kept off the gate and the stair notch
	edge("G5_FallsHead", "G10_FallsFoot", "shortcut", 290, "GoldenRavine"), -- carried by the FallsLift
	edge("G5_MonasteryRim", "G6_WestShelf", "shortcut", 260, "GoldenRavine"), -- the dwelling stair (Blockout.Ramps DwellingStair)
	edge("G4_FarSide", "Altar_RavineOverlook", "shortcut", 800, "GoldenRavine"),
	edge("B1_CaravanDescent", "G11_ObservatoryShelf", "optional", 1096, "GoldenRavine"),
	edge("G11_ObservatoryShelf", "G11_ObservatoryGate", "shortcut", 242, "GoldenRavine"),
	-- AridBasin: caravan road to the cistern and kiln, canyon alternate, salt pan loop, dune ruin
	edge("G4_FarSide", "B1_CaravanDescent", "main", 1500, "AridBasin"),
	edge("B1_CaravanDescent", "Altar_BasinCistern", "main", 900, "AridBasin"),
	edge("Altar_BasinCistern", "B3_KilnWorks", "main", 1150, "AridBasin"),
	edge("B3_KilnWorks", "M1_PassFoot", "main", 1450, "AridBasin"),
	edge("Altar_BasinCistern", "B5_Canyon", "alternate", 2200, "AridBasin"),
	edge("B5_Canyon", "M1_PassFoot", "alternate", 1200, "AridBasin"),
	edge("B3_KilnWorks", "B4_SaltPan", "optional", 1300, "AridBasin"),
	edge("B4_SaltPan", "B5_Canyon", "optional", 1400, "AridBasin"),
	edge("Altar_BasinCistern", "B6_DuneRuin", "optional", 2100, "AridBasin"),
	edge("Altar_BasinCistern", "B1_CaravanDescent", "shortcut", 850, "AridBasin"),
	-- Snowfields: gorge > refuge > White Pass saddle; exposed ridge alternate; watchposts; ice path home
	edge("Altar_BambooShrine", "S1_HeadwaterGorge", "main", 1700, "Snowfields"),
	-- The terrace sits on that road and the way runs down from it; their ground is built already (TerrainDef.Overlaid).
	edge("Altar_BambooShrine", "S1_GateTerrace", "optional", 1250, "Snowfields"),
	edge("S1_GateTerrace", "S1_HeadwaterGorge", "optional", 460, "Snowfields"),
	edge("S1_GateTerrace", "Altar_OssuaryForecourt", "optional", 420, "Snowfields"),
	-- M1-08: a graph stub with no road of its own; the walk runs on the canyon road (B5_Canyon>M1_PassFoot), 549 studs from
	-- B5_Canyon to the point 47 studs below the altar, so the edge is overlaid.
	edge("B5_Canyon", "Altar_CanyonShoulder", "optional", 600, "MountainAscent"),
	edge("S1_HeadwaterGorge", "Altar_SnowRefuge", "main", 1550, "Snowfields"),
	edge("Altar_SnowRefuge", "S5_WhitePass", "main", 2400, "Snowfields"),
	edge("S5_WhitePass", "M1_WhitePassFoot", "main", 450, "Snowfields"),
	edge("S1_HeadwaterGorge", "S3_Watchpost", "alternate", 2700, "Snowfields"),
	edge("S3_Watchpost", "S5_WhitePass", "alternate", 2400, "Snowfields"),
	edge("Altar_SnowRefuge", "S3_Watchpost", "optional", 1100, "Snowfields"),
	edge("Altar_SnowRefuge", "S4_LakeMargin", "optional", 1300, "Snowfields"),
	edge("S4_LakeMargin", "S1_HeadwaterGorge", "shortcut", 1800, "Snowfields"),
	-- MountainAscent: pass foot > rock steps > refuge > Thousand Steps > antechamber > barrier
	edge("M1_PassFoot", "M2_RockSteps", "main", 1000, "MountainAscent"),
	edge("M2_RockSteps", "Altar_MountainRefuge", "main", 1000, "MountainAscent"),
	edge("M1_WhitePassFoot", "Altar_MountainRefuge", "main", 2250, "MountainAscent"),
	edge("Altar_MountainRefuge", "M4_ThousandSteps", "main", 950, "MountainAscent"),
	edge("M4_ThousandSteps", "Altar_ColosseumAntechamber", "main", 750, "MountainAscent"),
	edge("Altar_ColosseumAntechamber", "Gate_AshColosseum", "main", 180, "MountainAscent"),
	edge("M2_RockSteps", "M2_Gallery", "alternate", 950, "MountainAscent"),
	edge("M2_Gallery", "Altar_MountainRefuge", "alternate", 700, "MountainAscent"),
	edge("Altar_MountainRefuge", "M3_Viewpoint", "optional", 1100, "MountainAscent"),
	edge("G4_NorthRim", "M1_PassFoot", "optional", 2000, "MountainAscent"),
	edge("Altar_ColosseumAntechamber", "Altar_MountainRefuge", "shortcut", 1650, "MountainAscent"), -- temple lift
	-- The Storm Trail to the Wyrm's crown (M6_ nodes). The viewpoint is a scramble node, so its link to the trailhead is a trail;
	-- the trailhead itself stands on the White Pass road.
	edge("M3_Viewpoint", "M6_StormTrail", "optional", 220, "MountainAscent"),
	edge("M6_StormTrail", "M6_StormGlen", "optional", 1100, "MountainAscent"),
	-- The face itself is climbed on stairs, not roads (shortcut edges, like the dwelling stair): a road levels a bench up to
	-- 148 studs wide on a 1.25 face, and stacked ledges 80 apart fought over the ground between them.
	edge("M6_StormGlen", "M6_Ledge1", "shortcut", 470, "MountainAscent"), -- Blockout.Ramps StormLedge1
	edge("M6_Ledge1", "M6_Ledge2", "shortcut", 470, "MountainAscent"), -- StormLedge2
	edge("M6_Ledge2", "M6_Ledge3", "shortcut", 470, "MountainAscent"), -- StormLedge3
	edge("M6_Ledge3", "M6_Ledge4", "shortcut", 470, "MountainAscent"), -- StormLedge4
	edge("M6_Ledge4", "M6_CrownGate", "shortcut", 250, "MountainAscent"), -- the crown stair (Blockout.Ramps CrownStair)
}

-- The full tour without fast travel (plan target ~15,700 studs, 15-25 minutes of play).
Overworld.LongRoute = {
	"Altar_MonasteryGate", "Altar_BellTerrace", "Altar_BambooShrine", "Altar_DesecratedCloister", "F6_GullyCave",
	"G1_AmberCave", "Altar_RavineOverlook", "G3_Crossing", "G4_FarSide", "B1_CaravanDescent", "Altar_BasinCistern",
	"B3_KilnWorks", "M1_PassFoot", "M2_RockSteps", "Altar_MountainRefuge", "M4_ThousandSteps",
	"Altar_ColosseumAntechamber", "Gate_AshColosseum",
}
Overworld.Gateway = "Altar_MonasteryGate"
Overworld.BarrierNode = "Gate_AshColosseum"

-------------------------------------------------------------------------------------------------
-- Blockout (ticket 03): greybox structures. Only X, Z (and deck ends / ramp ends, which are not on
-- natural ground) are authored; everything else stands on heightAt. Edges lists the route edges ("A>B",
-- either direction) a structure carries, which are exempt from the 30 degree ground-grade rule.
-------------------------------------------------------------------------------------------------

Overworld.Blockout = {
	-- Decks run A to B. stone = arched causeway with piers to the chasm floor; rope = planks and hand ropes.
	Bridges = {
		{ Id = "AmberfallCrossing", Kind = "stone", Region = "GoldenRavine", A = v(-5700, 296, -3150), B = v(-6200, 290, -3150), Width = 18,
			Edges = { "Altar_RavineOverlook>G3_Crossing", "G3_Crossing>G4_FarSide" } },
		{ Id = "ShelfBridge", Kind = "rope", Region = "GoldenRavine", A = v(-5775, 21, -3560), B = v(-6040, 26, -3560), Width = 6,
			Edges = { "Altar_RavineOverlook>G4_FarSide" } },
		{ Id = "BambooRidgeBridge", Kind = "rope", Region = "Forest", A = v(-2880, 106, -2800), B = v(-2730, 100, -2800), Width = 6, Edges = {} },
	},
	-- Ramps stand in for stairs where a route climbs more than 30 degrees (one slab, Humanoid slope is 89).
	Ramps = {
		{ Id = "ShelfEast", Region = "GoldenRavine", A = v(-5700, 296, -3200), B = v(-5775, 21, -3560), Width = 8, Edges = { "Altar_RavineOverlook>G4_FarSide" } },
		-- Cut (fractions along A to B): no slab, rails or flights there. win-134: the dwelling stair crosses the west wall at 0.42, where the
		-- carve left this slab standing 8 studs proud of its bed (Play, 3 Dec).
		{ Id = "ShelfWest", Region = "GoldenRavine", A = v(-6190, 288, -3200), B = v(-6040, 26, -3560), Width = 8, Cut = { 0.35, 0.5 },
			Edges = { "Altar_RavineOverlook>G4_FarSide" } },
		{ Id = "ViewpointScramble", Region = "MountainAscent", A = v(-6960, 1047, -6583), B = v(-6850, 1094, -6595), Width = 6, Edges = { "Altar_MountainRefuge>M3_Viewpoint" } },
		-- win-132: the flight starts on the road's own grade (road point 24 of the edge) and ends at the antechamber pad's
		-- edge (radius 22), 32 degrees; Bed = the ground under it follows the slab (cut or filled, bank 10 studs). It was a
		-- straight slab into the pad centre and the pad's bank buried its middle 11 studs, so the stairs sank into the slope.
		{ Id = "SummitSteps", Region = "MountainAscent", A = v(-7200, 1509.5, -7913), B = v(-7200.5, 1550, -7978), Width = 10, Bed = 10,
			Edges = { "M4_ThousandSteps>Altar_ColosseumAntechamber" } },
		-- The Storm Trail (Wyrm apex): a stair up the glen's spur to the first landing (25 degrees, its foot on the road's end), then three across the Storm Crown's south face
		-- (about 19 degrees, on its own contours), each from one
		-- level landing (TerrainDef.WyrmApex.Landings) to the next. A stair leaves a landing 24 studs uphill of where the one
		-- below arrives, so neither the flights nor their beds touch. Late (all but the spur stair): laid after the landings, so the cut (uphill) and fill stay.
		-- The Storm Trail leaves the viewpoint (a scramble node, so no road) down a cut stair onto the trail's head.
		{ Id = "StormScramble", Region = "MountainAscent", A = v(-6788, 1101.6, -6590), B = v(-6650, 1028.5, -6475), Width = 8, Bed = 12, Late = true,
			Edges = { "M3_Viewpoint>M6_StormTrail" } },
		{ Id = "StormLedge1", Region = "MountainAscent", A = v(-6545, 1089.3, -7490), B = v(-6575, 1145, -7598), Width = 12, Bed = 12,
			Edges = { "M6_StormGlen>M6_Ledge1" } },
		{ Id = "StormLedge2", Region = "MountainAscent", A = v(-6551, 1145, -7605), B = v(-6220, 1285, -7700), Width = 12, Bed = 12, Late = true,
			Edges = { "M6_Ledge1>M6_Ledge2" } },
		{ Id = "StormLedge3", Region = "MountainAscent", A = v(-6220, 1285, -7724), B = v(-6580, 1405, -7800), Width = 12, Bed = 12, Late = true,
			Edges = { "M6_Ledge2>M6_Ledge3" } },
		{ Id = "StormLedge4", Region = "MountainAscent", A = v(-6580, 1405, -7824), B = v(-6220, 1535, -7900), Width = 12, Bed = 12, Late = true,
			Edges = { "M6_Ledge3>M6_Ledge4" } },
		-- The crown stair, the grand flight: from the last landing diagonally up to the rim (28 degrees), its head on the crown's
		-- flat top by the arch.
		{ Id = "CrownStair", Region = "MountainAscent", A = v(-6220, 1535, -7924), B = v(-6400, 1638, -7992), Width = 12, Bed = 12, Late = true,
			Edges = { "M6_Ledge4>M6_CrownGate" } },
		-- win-134: the dwelling stair, cut down the west wall from the rim lip 30 studs north of the monastery gate to the cliff
		-- dwellings' terrace (39 degrees, gentler than the monastery's own 52-degree flight). Late: its bed is laid after the chasm
		-- carve, which made the wall and the terrace, so the cut (up to 27 deep at the lip) and the fill stay.
		{ Id = "DwellingStair", Region = "GoldenRavine", A = v(-6138, 310.7, -3510), B = v(-6125, 161.9, -3330), Width = 8, Bed = 20, Late = true,
			Edges = { "G5_MonasteryRim>G6_WestShelf" } },
		{ Id = "ObservatoryStair", Region = "GoldenRavine", A = v(-7500, 210, -1925), B = v(-7280, OBS_FLOOR - 2, -1830),
			Width = 12, Bed = 12, Shoulder = 3, Late = true,
			Edges = { "G11_ObservatoryShelf>G11_ObservatoryGate" } },
	},
	-- Lifts: a station at each end (Y 0 = on the ground there), the rider is carried A to B or back with the portal fade.
	Lifts = {
		{ Id = "ChainLift", Region = "GoldenRavine", A = v(-6330, 0, -3180), B = v(-5590, 0, -3180), Edges = { "G4_FarSide>Altar_RavineOverlook" } },
		-- win-134: rim to the grotto. Station B stands on TerrainDef.Pad.GrottoSeat, beside the landing at the grotto floor (-60).
		-- No pylons: the line drops down the east wall. Exit -15: riders step off on the station's left, toward the landing.
		{ Id = "GrottoLift", Region = "GoldenRavine", A = v(-5725, 0, -3000), B = v(-5877, 0, -2974), Pylons = 0, ShelfB = true, Exit = -15, Edges = { "G3_GrottoRim>G3_Grotto" } },
		-- win-134: the rim (332) down beside the falls to the lower ledge (40 to 52), 24 studs south of the tower gallery and 40
		-- north of the falls. The rope bridge crosses its line at about 245, where the cable is near 52. No pylons. Station B stands
		-- on TerrainDef.Pad.FallsSeat.
		{ Id = "FallsLift", Region = "GoldenRavine", A = v(-6240, 0, -3815), B = v(-6115, 0, -3815), Pylons = 0, ShelfB = true, Edges = { "G5_FallsHead>G10_FallsFoot" } },
		{ Id = "TempleLift", Region = "MountainAscent", A = v(-7765, 0, -6480), B = v(-7175, 0, -8010), Edges = { "Altar_ColosseumAntechamber>Altar_MountainRefuge" } },
	},
	-- Roofed shelters: W across, D deep, Yaw degrees. Roofs carry the AsuraShelter tag.
	Shelters = {
		{ Id = "GladeShed", Region = "Forest", X = -2240, Z = -1400, Yaw = 0, W = 16, D = 12 },
		{ Id = "BellTerraceShed", Region = "Forest", X = -2965, Z = -2005, Yaw = 90, W = 18, D = 12 },
		{ Id = "HermitHut", Region = "Forest", X = -3400, Z = -2700, Yaw = 0, W = 12, D = 10 },
		{ Id = "SnowRefuge", Region = "Snowfields", X = -3430, Z = -6400, Yaw = 90, W = 24, D = 18 },
		{ Id = "MountainRefuge", Region = "MountainAscent", X = -7780, Z = -6500, Yaw = 90, W = 24, D = 18 },
		{ Id = "CliffGallery", Region = "MountainAscent", X = -8300, Z = -6400, Yaw = 0, W = 60, D = 14 },
		{ Id = "CisternPavilion", Region = "AridBasin", X = -8130, Z = -2300, Yaw = 90, W = 22, D = 16 },
		{ Id = "KilnShed", Region = "AridBasin", X = -8500, Z = -3300, Yaw = 0, W = 30, D = 20 },
	},
	-- Cave mouths on the surface: an arch facing a node. The caves' interiors are not built.
	Portals = {
		{ Id = "GullyCaveMouth", Region = "Forest", X = -4950, Z = -3500, Faces = "Altar_DesecratedCloister" },
		{ Id = "AmberCaveMouth", Region = "GoldenRavine", X = -5300, Z = -3350, Faces = "Altar_RavineOverlook" },
		{ Id = "CisternCaveMouth", Region = "AridBasin", X = -8080, Z = -2260, Faces = "Altar_BasinCistern" },
	},
	-- The way home: an arch near the glade altar; its prompt carries the player to the lobby bonfire.
	ReturnGate = { Id = "ReturnGate", Region = "Forest", X = -2170, Z = -1380, Faces = "Altar_MonasteryGate" },
}

-------------------------------------------------------------------------------------------------
-- Queries
-------------------------------------------------------------------------------------------------

local function contains(bounds: any, x: number, y: number, z: number): boolean
	local c, s = bounds.Center, bounds.Size
	return math.abs(x - c.X) <= s.X * 0.5 and math.abs(y - c.Y) <= s.Y * 0.5 and math.abs(z - c.Z) <= s.Z * 0.5
		and (not bounds.Radius or (x - c.X) ^ 2 + (z - c.Z) ^ 2 <= bounds.Radius ^ 2)
end
Overworld.contains = contains

-- Overworld region at a point, or nil. The domain wins over the mountain that encloses it.
function Overworld.regionAt(x: number, y: number, z: number): string?
	local away = Overworld.awayAt(x, y, z)
	if away then return away.Region end
	if contains(Overworld.Regions.AshColosseum.Bounds, x, y, z) then
		return "AshColosseum"
	end
	for _, id in Overworld.RegionIds do
		if contains(Overworld.Regions[id].Bounds, x, y, z) then
			return id
		end
	end
	return nil
end

-- Signed XZ distance to a region box: negative inside, positive outside.
local function signedDistance(bounds: any, x: number, z: number): number
	local dx = math.abs(x - bounds.Center.X) - bounds.Size.X * 0.5
	local dz = math.abs(z - bounds.Center.Z) - bounds.Size.Z * 0.5
	if dx <= 0 and dz <= 0 then
		return math.max(dx, dz)
	end
	return math.sqrt(math.max(dx, 0) ^ 2 + math.max(dz, 0) ^ 2)
end

local function blendRaw(x: number, z: number, y: number?): ({ [string]: number }, number, string)
	local raw: { [string]: number } = {}
	local total, nearest, nearestDistance = 0, "", math.huge
	for _, id in Overworld.RegionIds do
		local bounds = Overworld.Regions[id].Bounds
		if y == nil or math.abs(y - bounds.Center.Y) <= bounds.Size.Y * 0.5 then
			local d = signedDistance(bounds, x, z)
			if d < nearestDistance then
				nearest, nearestDistance = id, d
			end
			local w = math.clamp(0.5 - d / Overworld.Blend, 0, 1)
			if w > 0 then
				raw[id] = w
				total += w
			end
		end
	end
	return raw, total, nearest
end

-- Environment/weather weights per overworld region (the domain never blends). Linear over Blend studs
-- centred on each border; weights sum to 1 and are exactly 1 deeper than Blend/2 inside a region.
-- With y, regions whose height band excludes it are skipped (AridBasin under MountainAscent); a
-- point no band admits falls back to XZ alone, and a point outside every region to the nearest one.
function Overworld.blendAt(x: number, z: number, y: number?): { [string]: number }
	local away = Overworld.FarArenas and Overworld.awayAt(x, y or 400, z) -- the nearest land would answer otherwise
	if away then return { [away.Region] = 1 } end
	local raw, total, nearest = blendRaw(x, z, y)
	if nearest == "" then
		raw, total, nearest = blendRaw(x, z, nil)
	end
	if total == 0 then
		return { [nearest] = 1 }
	end
	local result: { [string]: number } = {}
	for id, w in raw do
		result[id] = w / total
	end
	return result
end

-- World XZ <-> map UV over the Frame. u grows east, v grows south, so north is the top of the map.
function Overworld.toMap(x: number, z: number): (number, number)
	local f = Overworld.Frame
	return (x - f.MinX) / (f.MaxX - f.MinX), (z - f.MinZ) / (f.MaxZ - f.MinZ)
end

function Overworld.fromMap(u: number, vv: number): (number, number)
	local f = Overworld.Frame
	return f.MinX + u * (f.MaxX - f.MinX), f.MinZ + vv * (f.MaxZ - f.MinZ)
end

-------------------------------------------------------------------------------------------------
-- Terrain: heightAt / surfaceAt are the one surface definition (writer, map renderer, tests).
-- Pure and deterministic (fixed math.noise offsets). Composition, in order: node-pinned base surface
-- (inverse-distance over the route nodes) -> summit massif -> divide ridge -> region relief noise
-- (weighted by blendAt, so relief crosses borders through the bands) -> roads toward their grade ->
-- flat pads -> river and dry channels -> the Amberfall chasm. Every term is continuous except the
-- chasm cliffs, so no biome or height ends on a box edge.
-------------------------------------------------------------------------------------------------

Overworld.TerrainDef = {
	Resolution = 4,
	-- Route nodes that are cave mouths or under-crossings do not pin the surface.
	Underground = { F6_GullyCave = true, G1_AmberCave = true, G3_Grotto = true },
	-- Surface nodes that only pin their roads' ends: they are not terrain control points, so adding one leaves the land as it was.
	RoadOnly = { G0_DivideRim = true, G1_MouthSurface = true, G5_MonasteryRim = true, G5_MonasteryRoad = true, G3_GrottoRim = true, G5_FallsHead = true, G10_FallsFoot = true, G6_WestShelf = true,
		M6_StormTrail = true, M6_StormGlen = true, M6_Ledge1 = true, M6_Ledge2 = true, M6_Ledge3 = true, M6_Ledge4 = true,
		M6_CrownGate = true, G11_ObservatoryShelf = true, G11_ObservatoryGate = true, S1_GateTerrace = true, Altar_OssuaryForecourt = true },
	-- Edges over ground built by something else: no road is graded and no trail calms the hills. The terrace edges run on the
	-- S1 road (which passes through the terrace), and the way edge on Frostmere's processional way. The forecourt altar stands
	-- on the Forecourt pad, so it gets no altar pad of its own.
	Overlaid = { ["Altar_BambooShrine>S1_GateTerrace"] = true, ["S1_GateTerrace>S1_HeadwaterGorge"] = true, ["S1_GateTerrace>Altar_OssuaryForecourt"] = true,
		["B5_Canyon>Altar_CanyonShoulder"] = true },
	-- Nodes that keep their altar pad but pin no terrain: a pin moves the whole inverse-distance surface, and with it every
	-- written Y in the world. The pad alone flattens the altar's ground.
	Unpinned = { Altar_CanyonShoulder = true },
	-- Nodes reached by scramble, not road: the viewpoint is 250 studs above the main road 100 studs away.
	Scramble = { M3_Viewpoint = true },
	-- Pseudo-nodes pinning the lake basin by the gateway glade (the only open water on the surface).
	-- Moved 100 studs in from the south-east corner so the lake sits inside the cliff ring of Edge, not on it.
	Anchors = { v(-1850, -14, -1060), v(-1740, -14, -1010), v(-1790, -10, -1170), v(-1930, -8, -970) },
	-- X, Z centre the massif noise (spurs, crown); the cone itself peaks at Peak, behind the arena, so the arena
	-- floor (a flat pad) is not under the summit and stays open to the sky.
	Summit = { X = -7200, Z = -8250, Y = 1650, Slope = 0.55, Peak = { X = -7200, Z = -8440 } },
	-- The Storm Crown (Wyrm apex, 4 Dec 2026): the Azure Wyrm's summit, the second crown of the range east of Shen's peak across a
	-- saddle. A flat rounded-square top (Half from the centre to the rim, corners rounded over Corner) at Y, falling at Slope
	-- outside it to meet the mountain; Crag roughens only the faces. The region relief noise and the massif terraces fade out
	-- inside Calm (+ CalmFade) of the rim (Overworld.apexCalm), so they do not steepen the faces past the 6-per-4 continuity limit. Kept under the summit (test_overworld_terrain section 5).
	-- Centre (X, Z) is the Wyrm court's (Overworld.Courts.AzureWyrm); the court pad flattens the top to its floor.
	-- Landings: the Storm Trail's hairpins, one level shelf per Ledge node (X, Z, Y = the node), cut into the south face after the
	-- carves (Late, like the chasm seats). A stair arrives 12 studs downhill of the centre and the next leaves 12 uphill
	-- (the first is a corner: the spur stair arrives from the south and the face stair leaves east, 25 apart).
	-- Late = false: the first landing and the spur stair are laid with the pads (the spur stair climbs out of the road's end,
	-- banked both sides, not cut into the face), so the stair's bed still wins over the landing at its head.
	-- Y is 5 above the face where the stair arrives, so the shelf is cut into the face, not built out on a fill. The first
	-- stair starts on the road's end at the glen, on a spur west of the face's toe, so the road ends on gentle ground.
	WyrmApex = { X = -6400, Z = -8250, Y = 1638, Half = 262, Corner = 90, Slope = 1.25, Crag = 8, Blend = 30, Calm = 470, CalmFade = 160,
		Landings = { { Node = "M6_Ledge1", HX = 16, HZ = 12, Blend = 10, Late = false }, { Node = "M6_Ledge2", HX = 14, HZ = 20, Blend = 10 },
			{ Node = "M6_Ledge3", HX = 14, HZ = 20, Blend = 10 }, { Node = "M6_Ledge4", HX = 14, HZ = 20, Blend = 10 } } },
	DivideRaise = 35, -- crest sits this far above the Divide polyline's Y
	DivideSlope = 0.35,
	-- Ground lifts (win-133). Moving one node's Y changes the ground everywhere (the 1/d^2 blend), so a lift raises a local strip instead.
	-- The To node keeps its pin at Y - Rise, and the lift adds Rise back. Along From to To it ramps from Start to End (fractions of the
	-- way) and holds Rise past End. Across the line it is full within Core studs and fades out over Fade more.
	GroundLifts = { { From = "S5_WhitePass", To = "M1_WhitePassFoot", Rise = 100, Start = 0.25, End = 0.75, Core = 110, Fade = 300 } },
	-- The Frostmere basin (win-134): Baize's court under the frozen falls. The creator approved the colossal massing on 4 Dec 2026
	-- (tools/blender/landmarks/frostmere_colossal_massing.py, captures/frostmere-colossal).
	-- The cirque (frostmereLift): scree slopes round the court, open to the west.
	--   - The ground climbs from Floor at Inner studs from X, Z to Floor + Rise at Inner + Ramp, holds to Crest, then eases back
	--     to the land over Fall.
	--   - Round the arc it fades out past Arc degrees (0 = east, the falls; -90 = north) over ArcFade.
	--   - Rise is up to 18% higher on the north shoulder and wanders 15% round the arc.
	--   - It only ever adds ground. The rock crags and the icefall stand on it as meshes.
	-- Pads are boxes at heightAt Y; the written surface is 2 over.
	--   - Court: the 220 ring and its margin at 373, under the reserved slab top at 376 (ReservedArenas.VenerableBaize).
	--   - TowerFoot: the bell tower's plinth east of the ring, level with it. It covers the tower's footprint (x -1864..-1652,
	--     z -4808..-4633) with 8 to spare; the old 80 by 140 pad covered under half of it. HZ stays under the court's 116,
	--     so the court's corners keep off the rim wall (a full-width pad there made the steepest 4-stud steps of the basin, up to 7.0).
	--   - Forecourt: level with the court, under the approach slab (x -2150..-2110).
	--   - GateTerrace: at 410, where the S1 road passes at 412. It stops 49 short of Sn01's spawn, so the road and the spawn keep
	--     their ground.
	-- Way: the processional way from the gate terrace down to the forecourt, a bed like a ramp's (no slab), 40 wide and
	-- 7 degrees. Its ends sit 6 inside the two pads, where the bed fades in. Landings and flights stand on it as meshes.
	-- Stepped landing pads were tried first: their blends spilled 2.3 onto the forecourt and put rises in the way.
	Frostmere = { X = -2010, Z = -4720, Floor = 373, Rise = 150, Inner = 120, Ramp = 300, Crest = 420, Fall = 340, Arc = 100, ArcFade = 40,
		Pads = {
			{ Id = "Court", X = -1990, Z = -4720, HX = 126, HZ = 116, Y = 373, Blend = 120 },
			{ Id = "TowerFoot", X = -1758, Z = -4720, HX = 114, HZ = 96, Y = 373, Blend = 90 },
			{ Id = "Forecourt", X = -2178, Z = -4720, HX = 62, HZ = 70, Y = 373, Blend = 60 },
			{ Id = "GateTerrace", X = -2600, Z = -4690, HX = 50, HZ = 35, Y = 410, Blend = 30 },
			-- the lookout's ledge (Lookout below)
			{ Id = "LookoutLedge", X = -2015, Z = -4440, HX = 20, HZ = 12, Y = 459, Blend = 16 },
		},
		Way = { A = v(-2556, 410, -4720), B = v(-2234, 373, -4720), Width = 40, Bed = 44 },
		-- The south shoulder lookout (ROUTE_STUDY 7.1, 8 Dec): a path that leaves the ground south of the forecourt and climbs
		-- the cirque's south arm in three legs (grades 0.22, 0.25, 0.34) to a ledge 86 over the court floor. Each segment is a
		-- bed like the way's.
		--   - At each hairpin a level landing runs 14 studs up the slope, so the next leg's core starts clear of the last one's. On a
		--     bare sharp turn the upper bed pulled the lower up to 6 studs off its grade.
		--   - A bed fades out over its last 6 studs, so every segment runs 6 on past an inner joint on its own grade.
		--   - Landing pads lose to the court pad's 120-stud blend (the first sat 4 low), so the landings are beds too.
		--   - The first leg starts on the open ground at 366, 10 studs clear of the court's and the forecourt's flats. The last
		--     ends on the ledge pad's west edge.
		-- Approach: the loop's other arm (orchestrator, 09:55: a loop with no gate). It leaves the gate terrace's south-east corner,
		-- runs south along the contour, bends east in two turns, then goes down into the hollow south of the way (330) and up to the climb's foot. The
		-- foot is a junction: the ledge up the arm, the forecourt 60 studs north on open ground, the terrace back west.
		Lookout = { Path = { v(-2140, 366, -4590), v(-2015, 397, -4524), v(-2015, 397, -4510), v(-2125, 428, -4452), v(-2125, 428, -4438),
			v(-2035, 459, -4442) },
			Approach = { v(-2570, 410, -4650), v(-2480, 389, -4600), v(-2466, 378, -4550), v(-2440, 369, -4530), v(-2340, 337, -4560),
				v(-2240, 330, -4570), v(-2140, 366, -4590) }, Width = 10, Bed = 12 } },
	Relief = { Forest = 14, GoldenRavine = 10, AridBasin = 12, Snowfields = 22, MountainAscent = 34 },
	-- Rolling hills (win-87, creator: "elevation changes throughout"): kilometre swells Amp studs high per region (Amberfall
	-- keeps its chasm and flat ravine floor; the Ashen Stair its massif), calm over
	-- the salt pan, the frozen lake and the Vesperhold ridge (which is shaped on its own), clear of the glade-to-summit lane.
	Hills = { Scale = 760, Detail = 260, Amp = { Forest = 95, GoldenRavine = 0, AridBasin = 95, Snowfields = 90, MountainAscent = 0 },
		Calm = { { X = -9500, Z = -3000, R = 650 }, { X = -4400, Z = -5800, R = 300 }, { X = -2800, Z = -6400, R = 650 },
			{ X = -3000, Z = -2000, R = 480 }, { X = -2750, Z = -1645, R = 380 }, -- + the Bellwood slice's authored ridge and terrace
			{ X = -4178, Z = -2298, R = 760 }, { X = -3430, Z = -2350, R = 260 } }, -- + the Bellwood temple basin and its face
		CalmFade = 300, LaneHalf = 150, LaneFade = 300 }, -- also calm past the world edge, by the divide crest and the gorge
	Pad = { AltarRadius = 22, RingRadius = 34, AltarBlend = 36, CacheRadius = 9, CacheBlend = 20, GateRadius = 18, GateBlend = 56, GateStep = 16, ArenaMargin = 6, ArenaBlend = 56, SkipCaches = { WaterfallAlcove = true, PagodaRafters = true },
		-- Blend 100 (win-132, Qasr courts plan): the terrace shoulders rose 10 studs within 32 of the pad edge at d 300 (slope 0.61);
		-- the wider feather spreads that bank over 40 more studs.
		Town = { A = "B3_KilnWorks", B = "B4_SaltPan", From = 270, To = 690, Step = 30, R = 58, Blend = 100 },
		-- Qasr Melh's cistern court (win-132): its pool and stair sink into the ground. A box in the court's own frame (Yaw as placed,
		-- local X across the pool, local Z along it), cut Depth under the ground with a Blend-stud ease. The flat floor spans HX x HZ.
		-- Depth 4.5 is the pool slab's Sink (3.85, BiomeDressing Qasr_Cistern_Court) plus 0.65 of clearance, so no 4-stud voxel column
		-- of the pit reaches up into the slab (test_overworld_terrain section 18). The slab covers the pit, so the gap does not show.
		-- The ease ends inside the court's 30 x 30 paving.
		Cistern = { X = -9034.62145, Z = -3010.93917, Yaw = -192.38711, HX = 11.5, HZ = 11.5, Depth = 4.5, Blend = 3 },
		-- the Colossal Sword's shrine platform (win-122): one level pad beside the salt-pan-to-canyon road, D studs along it, Off to its side
		Sword = { A = "B4_SaltPan", B = "B5_Canyon", D = 380, Off = 82, R = 50, Blend = 55 },
		-- the Canyon Tomb's forecourt (win-124): cut level into the rising canyon side, left of the same road near its canyon end
		Tomb = { A = "B4_SaltPan", B = "B5_Canyon", D = 1300, Off = -112, R = 66, Blend = 60 },
		-- the grotto lift's lower seat (win-134): a level rock shelf on the east wall at the grotto floor (-60), beside its landing.
		-- The wall there falls from about 1 (x -5860) to -105 (x -5879), so the pad builds the shelf out of the face. A box (HX x HZ,
		-- world axes) under the station (z -2988..-2960) and the landing (z -3010..-2990).
		GrottoSeat = { X = -5877, Z = -2984, Y = -60, HX = 12, HZ = 22, Blend = 10 },
		-- the falls lift's lower seat (win-134): the lower ledge falls from 52 (x -6130) to 40 (x -6100) across the station, which would
		-- float 5 studs on its chasm side; a level box at 46 under the station and both its side exits (z -3830..-3800).
		FallsSeat = { X = -6115, Z = -3815, Y = 46, HX = 14, HZ = 16, Blend = 8 } },
	-- TownPaint* (win-132): along Qasr Melh's street (d TownPaintFrom..To on the kiln road, faded over TownPaintEndBlend past each end)
	-- the limestone paving is full to TownPaintCore studs from the centreline and gives way to the basin paint over TownPaintBlend more,
	-- in place of the hard roadW > 0.5 edge.
	Road = { Half = 8, Blend = 26, MaxBlend = 140, MaxGrade = 0.46, TownPaintCore = 8, TownPaintBlend = 18, TownPaintEndBlend = 24, TownPaintFrom = 226, TownPaintTo = 744 },
	-- Channels: Points are { X, Z, depth below the surrounding ground }. Wet channels fill with Water
	-- where their bed falls below Frame.WaterY; the dry one is Amberfall's seasonal stream.
	Rivers = {
		-- The Bellwood's river gorge: the Headwater cuts 26..40 studs deep through the middle reach (falls, rope bridge).
		{ Id = "Headwater", Wet = true, Width = 22, Bank = 48, Points = {
			{ -2800, -5100, 6 }, { -2650, -4500, 12 }, { -2300, -4000, 20 }, { -2250, -3500, 26 }, { -2500, -3100, 32 },
			{ -2820, -2850, 38 }, { -2600, -2500, 40 }, { -2400, -2100, 36 }, { -2050, -1750, 28 }, { -1850, -1350, 20 }, { -1760, -1050, 12 } } },
		{ Id = "AmberfallStream", Wet = false, Width = 30, Bank = 45, Points = {
			{ -5950, -1350, 6 }, { -6700, -1300, 8 }, { -7500, -1700, 8 }, { -8300, -2000, 10 }, { -9000, -2500, 10 }, { -9500, -3000, 10 } } },
	},
	-- Layered chasm: Depth below the rim along Points; Shelf is { t, fraction of Depth } with t = distance
	-- from the centreline over HalfWidth (ledges, then cliffs up to the rim).
	Chasm = { HalfWidth = 225, Depth = 450, Points = {
		{ -6000, -3900 }, { -5900, -3500 }, { -5950, -3150 }, { -6050, -2600 }, { -5950, -2000 }, { -5900, -1600 } },
		Shelf = { { 0, 1 }, { 0.4, 1 }, { 0.5, 0.65 }, { 0.68, 0.62 }, { 0.78, 0.3 }, { 0.9, 0.28 }, { 1, 0 } } },
	-- Materials: salt pan and frozen lake centres.
	-- The salt pan's edge is a band, not a line (win-132): salt thins out over EdgeBlend studs around the wobbling radius and over
	-- slopes SlopeFrom..SlopeTo, picked per 4-stud voxel column by a fixed dither. AridPaint does the same for the limestone/sand score.
	SaltPan = { X = -9500, Z = -3000, R = 650, EdgeBlend = 36, SlopeFrom = 0.11, SlopeTo = 0.19 },
	AridPaint = { LimestoneCenter = 0.36, LimestoneBlend = 0.14 },
	FrozenLake = { X = -4400, Z = -5800, R = 300 },
	-- World edge (C2 art a): the walkable land ends at a wobbling foot line about Foot studs inside the Frame
	-- (Scale divides that on a side: the south and east edges sit close to the lake and a reserved arena, so their
	-- ring is narrower). Beyond the foot the ground climbs a cliff to an outer range Rise..Rise+RiseVar above it
	-- (kept under its region's height band) and falls away behind the crest; inside the Coast arc round the
	-- south-west corner it drops over a sea cliff to Sea, under Frame.WaterY. Nothing walkable reaches the Frame edge.
	Edge = { Foot = 300, Wobble = 60, CornerK = 200, Rise = 370, RiseVar = 190, Sea = -90,
		Scale = { W = 1, E = 2.2, N = 1, S = 2.2 }, Coast = { X = -10000, Z = -800, R = 3500, Wobble = 600, Fuzz = 500 } },
	-- Forest ridges: long crests Amp studs high; the view lane (glade -> summit temple) stays open.
	Ridges = { Amp = 60, Scale = 820, LaneHalf = 120, LaneFade = 380 },
	-- Meadow bowls: ridges and base relief fade out between 1.5 R and 0.6 R, the floor dips ClearingDip studs.
	ClearingDip = 7,
	Clearings = { { X = -2200, Z = -1400, R = 170 }, { X = -3000, Z = -2000, R = 140 }, { X = -3400, Z = -2700, R = 100 },
		{ X = -2600, Z = -3600, R = 130 }, { X = -4400, Z = -3900, R = 170 } },
	-- Bellwood slice relief (C3 fault B): a ridge the glade road must cross (Height studs, Half its half width) and a swale
	-- ring round Bell Terrace (Drop studs below the surrounding ground from Inner studs out, easing back by Outer) so the
	-- terrace stands on a rise. Both give way to the view lane, the keep-outs (encounter homes, hero sites) and the pads.
	Slice = {
		Ridge = { X0 = -2992, Z0 = -1410, X1 = -2503, Z1 = -1879, Height = 50, Half = 130 },
		Terrace = { X = -3000, Z = -2000, Inner = 165, Fade = 70, Drop = 36, Outer = 320, OuterFade = 140 },
	},
	-- Forest floor round the gateway altar (C3 fault D): LeafyGrass and Grass within Radius studs (ragged by Wobble).
	GladeFloor = { Radius = 40, Wobble = 0.15 },
	-- Where one of Regions dominates a column, another region weighs in on its material only above Share, so no distant
	-- biome leaks patches (Slate on the Bellwood road, C3 fault E); inside the transition bands the shares are well above it.
	-- Every biome since win-119: with photo ground textures the leaked Bellwood Mud and Grass read as black and green blotches in the
	-- Saltreach sand (2% of its columns), so the floor now guards all five; the dressing budgets were retuned against it.
	MaterialFloor = { Share = 0.08, Regions = { Forest = true, GoldenRavine = true, AridBasin = true, Snowfields = true, MountainAscent = true } },
	-- Ashen Stair massif: terraces (Cut share of the way to a stepped profile, treads/risers every Terrace studs),
	-- radial spurs and gullies, and a crag crown that only adds height, clear of the arena and gate.
	Massif = { Terrace = 70, Riser = 0.5, Cut = 0.25, Spur = 90, Crown = 38, CrownReach = 560 },
}
for _, c in Overworld.TerrainDef.Clearings do
	c.Far2 = (c.R * 1.5) ^ 2
end

@native
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

@native
local function smax(a: number, b: number, k: number): number
	return (a + b + math.sqrt((a - b) ^ 2 + k * k)) * 0.5
end

@native
local function smin(a: number, b: number, k: number): number
	return a + b - smax(a, b, k)
end

local CELL = 256
local EMPTY: { any } = {}

local function segment(x0: number, z0: number, x1: number, z1: number, a: number, b: number): any
	return { x0 = x0, z0 = z0, x1 = x1, z1 = z1, len2 = math.max((x1 - x0) ^ 2 + (z1 - z0) ^ 2, 1e-6), a = a, b = b }
end

local function buildIndex(segs: { any }, reach: number): { [number]: { any } }
	local index: { [number]: { any } } = {}
	for _, s in segs do
		for cx = math.floor((math.min(s.x0, s.x1) - reach) / CELL), math.floor((math.max(s.x0, s.x1) + reach) / CELL) do
			for cz = math.floor((math.min(s.z0, s.z1) - reach) / CELL), math.floor((math.max(s.z0, s.z1) + reach) / CELL) do
				local key = cx * 65536 + cz
				local list = index[key]
				if not list then
					list = {}
					index[key] = list
				end
				table.insert(list, s)
			end
		end
	end
	return index
end

@native
local function near(index: { [number]: { any } }, x: number, z: number): { any }
	return index[math.floor(x / CELL) * 65536 + math.floor(z / CELL)] or EMPTY
end

@native
local function segDist(s: any, x: number, z: number): (number, number)
	local dx, dz = s.x1 - s.x0, s.z1 - s.z0
	local t = math.clamp(((x - s.x0) * dx + (z - s.z0) * dz) / s.len2, 0, 1)
	local px, pz = s.x0 + dx * t, s.z0 + dz * t
	return math.sqrt((x - px) ^ 2 + (z - pz) ^ 2), t
end

-- Meandering road centreline from node A to node B whose arc length is Length (never under 1.06x the
-- straight line), found by bisecting the sine amplitude. Returns points { x, z, y } with y on the grade.
local function roadPoints(a: any, b: any, length: number, straight: boolean?): { any }
	local dx, dz = b.X - a.X, b.Z - a.Z
	local d = math.sqrt(dx * dx + dz * dz)
	-- A road carried by a deck runs straight along it; a meander would leave the deck and hang over the chasm.
	local target = if straight then d else math.max(length, d * 1.06)
	local nx, nz = -dz / d, dx / d
	local steps = math.max(8, math.ceil(target / 30))
	local function build(amp: number): ({ any }, number)
		local pts, total = {}, 0
		for k = 0, steps do
			local t = k / steps
			local off = amp * math.sin(3 * math.pi * t) * math.min(1, t * 6, (1 - t) * 6)
			pts[k + 1] = { a.X + dx * t + nx * off, a.Z + dz * t + nz * off }
			if k > 0 then
				total += math.sqrt((pts[k + 1][1] - pts[k][1]) ^ 2 + (pts[k + 1][2] - pts[k][2]) ^ 2)
			end
		end
		return pts, total
	end
	local lo, hi = 0, d * 0.6
	for _ = 1, 16 do
		local mid = (lo + hi) / 2
		local _, total = build(mid)
		if total < target then lo = mid else hi = mid end
	end
	local pts, total = build((lo + hi) / 2)
	-- Grade follows the base ground (smoothed, pinned to both node heights, never steeper than MaxGrade):
	-- roads that cross then agree on one elevation instead of averaging two interpolated lines.
	local n, grade = #pts, Overworld.TerrainDef.Road.MaxGrade
	local y, s, fromStart = {}, { 0 }, { 0 }
	for k, p in pts do
		y[k] = Overworld.baseAt(p[1], p[2])
		if k > 1 then
			s[k] = math.sqrt((p[1] - pts[k - 1][1]) ^ 2 + (p[2] - pts[k - 1][2]) ^ 2)
			fromStart[k] = fromStart[k - 1] + s[k]
		end
	end
	local e0, e1 = a.Y - y[1], b.Y - y[n]
	for k = 1, n do
		local t = fromStart[k] / total
		y[k] += e0 * (1 - t) + e1 * t
	end
	for _ = 1, 30 do
		local prev = y[1]
		for k = 2, n - 1 do
			local cur = y[k]
			y[k] = (prev + 2 * cur + y[k + 1]) / 4
			prev = cur
		end
	end
	-- Reachable cone from both pinned ends, so the slope limit below cannot move an end.
	local function clampAt(k: number, v: number): number
		local sa, sb = fromStart[k], total - fromStart[k]
		return math.clamp(v, math.max(a.Y - grade * sa, b.Y - grade * sb), math.min(a.Y + grade * sa, b.Y + grade * sb))
	end
	y[1], y[n] = a.Y, b.Y
	for k = 2, n do y[k] = clampAt(k, math.clamp(y[k], y[k - 1] - grade * s[k], y[k - 1] + grade * s[k])) end
	for k = n - 1, 1, -1 do y[k] = clampAt(k, math.clamp(y[k], y[k + 1] - grade * s[k + 1], y[k + 1] + grade * s[k + 1])) end
	for k, p in pts do p[3] = y[k] end
	return pts
end

local built: any = nil
local function data(): any
	if built then
		return built
	end
	local def = Overworld.TerrainDef
	local px, pz, py = {}, {}, {}
	local liftOf: { [string]: number } = {}
	for _, l in def.GroundLifts do liftOf[l.To] = l.Rise end
	for id, n in Overworld.Nodes do
		if not def.Underground[id] and not def.RoadOnly[id] and not def.Unpinned[id] then
			table.insert(px, n.Position.X); table.insert(pz, n.Position.Z); table.insert(py, n.Position.Y - (liftOf[id] or 0))
		end
	end
	for _, p in def.Anchors do
		table.insert(px, p.X); table.insert(pz, p.Z); table.insert(py, p.Y)
	end

	local pads = {}
	for _, a in Overworld.Altars do
		if def.RoadOnly[a.Id] then continue end
		table.insert(pads, { X = a.Placement.X, Z = a.Placement.Z, Y = a.Placement.Y, R = def.Pad.AltarRadius, Blend = def.Pad.AltarBlend, Id = a.Id })
	end
	for id, r in Overworld.Rings do
		table.insert(pads, { X = r.X, Z = r.Z, Y = r.Y - 2, R = def.Pad.RingRadius, Blend = def.Pad.AltarBlend, Id = id })
	end
	-- Gate corridor: a chain of pads at the gate's floor (wall bottom; voxels surface 2 above heightAt) from the
	-- temple-side Outside point through the wall to the arena's Inside point, so no terrain lip hides the gate.
	local gate = Overworld.Barrier.Gate
	local gateFloor = gate.Placement.Y - gate.Size.Y / 2 - 2
	for k = 0, math.floor((gate.Outside.Z - gate.Inside.Z) / def.Pad.GateStep) do
		table.insert(pads, { X = gate.Outside.X, Z = gate.Outside.Z - k * def.Pad.GateStep, Y = gateFloor, R = def.Pad.GateRadius,
			Blend = def.Pad.GateBlend, Id = if k == 0 then "Gate_AshColosseum" else "Gate_AshColosseum_" .. k })
	end
	-- Arena: one rectangular pad (HX, HZ half extents, R 0) over the whole footprint at the same floor, so the
	-- corridor, gate and arena are one flat walkable surface open to the sky (nothing above floor + 1).
	local arena = Overworld.Barrier.Arena
	table.insert(pads, { X = arena.Center.X, Z = arena.Center.Z, Y = gateFloor, R = 0, HX = arena.Size.X / 2 + def.Pad.ArenaMargin,
		HZ = arena.Size.Z / 2 + def.Pad.ArenaMargin, Blend = def.Pad.ArenaBlend, Id = "Arena_AshColosseum" })
	-- Court pads share the terrace height unless a landing has its own elevation.
	for _, id in { "TwinSentinels", "AzureWyrm", "SovereignWu" } do
		local court = Overworld.Courts[id]
		for _, p in court.Pads do
			table.insert(pads, { X = p.X, Z = p.Z, Y = p.Y or court.PadY, R = 0, HX = p.HX, HZ = p.HZ, Blend = p.Blend, Yaw = p.Yaw, Id = "Court_" .. id .. "_" .. p.Id })
		end
	end
	-- The Frostmere basin (TerrainDef.Frostmere): Baize's court, its forecourt, the landings and the gate terrace.
	for _, p in def.Frostmere.Pads do
		table.insert(pads, { X = p.X, Z = p.Z, Y = p.Y, R = 0, HX = p.HX, HZ = p.HZ, Blend = p.Blend, Id = "Frostmere_" .. p.Id })
	end
	-- The frozen lake: flat at the lake POI height so the Ice Dragon bones stand level. Blend 140: the shore rises ~40 within 80 studs.
	table.insert(pads, { X = def.FrozenLake.X, Z = def.FrozenLake.Z, Y = 540, R = def.FrozenLake.R, Blend = 140, Id = "FrozenLake" })
	table.insert(pads, { X = -4230, Z = -7410, Y = 707, R = 165, Blend = 251, Id = "FrostObservatory" })
	for id, c in Overworld.Caches do
		if not def.Pad.SkipCaches[id] then
			table.insert(pads, { X = c.Position.X, Z = c.Position.Z, Y = c.Position.Y, R = def.Pad.CacheRadius, Blend = def.Pad.CacheBlend, Id = id })
		end
	end

	local crest = {}
	for k = 2, #Overworld.Divide do
		local p, q = Overworld.Divide[k - 1], Overworld.Divide[k]
		table.insert(crest, segment(p.X, p.Z, q.X, q.Z, p.Y + def.DivideRaise, q.Y + def.DivideRaise))
	end
	-- baseAt (used by roadPoints) only needs the nodes and the crest, so it is usable before the roads exist.
	local lifts = {}
	for _, l in def.GroundLifts do
		local a, b = Overworld.Nodes[l.From].Position, Overworld.Nodes[l.To].Position
		local reach = l.Core + l.Fade
		table.insert(lifts, { ax = a.X, az = a.Z, ux = b.X - a.X, uz = b.Z - a.Z, len2 = (b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2, rise = l.Rise,
			start = l.Start, stop = l.End, core = l.Core, fade = l.Fade, minX = math.min(a.X, b.X) - reach, maxX = math.max(a.X, b.X) + reach,
			minZ = math.min(a.Z, b.Z) - reach, maxZ = math.max(a.Z, b.Z) + reach })
	end
	built = { n = #px, px = px, pz = pz, py = py, lifts = lifts, crestIndex = buildIndex(crest, 700) }
	-- The view lane: glade altar to the summit temple.
	local glade, temple = Overworld.Altars[Overworld.Gateway].Placement, Overworld.Landmarks.SummitTemple.Position
	built.lane = segment(glade.X, glade.Z, temple.X, temple.Z, 0, 0)
	local rd = def.Slice.Ridge
	built.ridge = segment(rd.X0, rd.Z0, rd.X1, rd.Z1, 0, 0)
	-- Ground that stays as the base surface: fighting ground, the scramble, bridge and ramp ends (a = inner radius, b = fade).
	local keep = {}
	local function hold(p: any, inner: number, fade: number)
		table.insert(keep, segment(p.X, p.Z, p.X, p.Z, inner, fade))
	end
	for _, s in Overworld.EncounterSpots do hold(s.Placement, 25, 70) end
	hold(Overworld.Minibosses.HollowBellWarden.Placement, 25, 70)
	for id in def.Scramble do hold(Overworld.Nodes[id].Position, 180, 220) end
	hold({ X = -2667, Z = -1588 }, 30, 60) -- the broken bell tower keeps its authored footing
	for _, b in Overworld.Blockout.Bridges do hold(b.A, 60, 140); hold(b.B, 60, 140) end
	for _, r in Overworld.Blockout.Ramps do hold(r.A, 60, 140); hold(r.B, 60, 140) end
	built.keepIndex = buildIndex(keep, 400)
	-- Ramp beds: a ramp with Bed lays the ground along its slab (sampleAt, after the pads). half = slab half-width + 1;
	-- the bed fades in over cap studs from each end and stops there (no flat end caps), so the ground meets the road's
	-- grade at the foot and the pad at the top without a step.
	local beds = {}
	for _, r in Overworld.Blockout.Ramps do
		local dx, dz = r.B.X - r.A.X, r.B.Z - r.A.Z
		if r.Bed and dx * dx + dz * dz >= 1e-6 then -- a ramp with A at B has no direction: no bed, so no division by its length
			local s = segment(r.A.X, r.A.Z, r.B.X, r.B.Z, r.A.Y, r.B.Y)
			-- A level shoulder supports the stair edges where the bed crosses fill.
			local shoulder = r.Shoulder or 0
			s.half, s.bank, s.len, s.cap = r.Width / 2 + 1 + shoulder, r.Bed - shoulder, math.sqrt(s.len2), 6
			s.late = r.Late == true -- laid after the chasm carve (a stair cut down the chasm wall)
			local reach = s.half + s.bank
			s.minX, s.maxX = math.min(s.x0, s.x1) - reach, math.max(s.x0, s.x1) + reach
			s.minZ, s.maxZ = math.min(s.z0, s.z1) - reach, math.max(s.z0, s.z1) + reach
			table.insert(beds, s)
		end
	end
	-- Frostmere's processional way and the lookout path's legs (TerrainDef.Frostmere.Way, .Lookout): beds with no slab
	local function wayBed(a: { X: number, Y: number, Z: number }, b: { X: number, Y: number, Z: number }, width: number, bank: number, paint: boolean)
		local s = segment(a.X, a.Z, b.X, b.Z, a.Y, b.Y)
		s.half, s.bank, s.len, s.cap, s.late, s.paint = width / 2 + 1, bank, math.sqrt(s.len2), 6, false, paint
		local reach = s.half + s.bank
		s.minX, s.maxX = math.min(s.x0, s.x1) - reach, math.max(s.x0, s.x1) + reach
		s.minZ, s.maxZ = math.min(s.z0, s.z1) - reach, math.max(s.z0, s.z1) + reach
		table.insert(beds, s)
	end
	local way, look = def.Frostmere.Way, def.Frostmere.Lookout
	wayBed(way.A, way.B, way.Width, way.Bed, false) -- the way's flights and landings are meshes
	for _, line in { look.Path, look.Approach } do
		for k = 2, #line do
			local a, b = line[k - 1], line[k]
			local f = 6 / math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2) -- 6 studs of plan, on the leg's grade
			local dx, dy, dz = (b.X - a.X) * f, (b.Y - a.Y) * f, (b.Z - a.Z) * f
			-- the two lines meet at the climb's foot, so both run on past it too
			local runBack, runOn = k > 2 or line == look.Path, k < #line or line == look.Approach
			wayBed(if runBack then v(a.X - dx, a.Y - dy, a.Z - dz) else a, if runOn then v(b.X + dx, b.Y + dy, b.Z + dz) else b,
				look.Width, look.Bed, true) -- a bare path: painted as the region's road, so it reads on the scree and dressing keeps off it
		end
	end
	built.beds = beds

	-- Roads: walkable edges (not shortcuts, caves, lifts or edges steeper than MaxGrade after meander).
	-- Decked edges: a stone deck carries a straight road; a rope bridge is a footpath down ramps, so it gets no graded
	-- road (the straight node-to-node road crossed the open chasm 450 studs up).
	local deck: { [string]: string } = {}
	for _, br in Overworld.Blockout.Bridges do
		for _, key in br.Edges do
			local p, q = key:match("^(.-)>(.+)$")
			deck[key], deck[q .. ">" .. p] = br.Kind, br.Kind
		end
	end
	local roads, roadSegs, trailSegs = {}, {}, {}
	for _, e in Overworld.Edges do
		local a, b = Overworld.Nodes[e.A], Overworld.Nodes[e.B]
		if def.Overlaid[e.A .. ">" .. e.B] then continue end
		local carried = deck[e.A .. ">" .. e.B]
		if e.Kind ~= "shortcut" and carried ~= "rope" and not def.Underground[e.A] and not def.Underground[e.B] and not def.Scramble[e.A] and not def.Scramble[e.B] then
			local pts = roadPoints(a.Position, b.Position, e.Length, carried == "stone")
			local run = 0
			for k = 2, #pts do run += math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2) end
			if math.abs(b.Position.Y - a.Position.Y) / run <= def.Road.MaxGrade then
				table.insert(roads, { A = e.A, B = e.B, Kind = e.Kind, Points = pts, Length = run })
				local along = 0
				for k = 2, #pts do
					local s = segment(pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2], pts[k - 1][3], pts[k][3])
					s.along = along
					along += math.sqrt(s.len2)
					table.insert(roadSegs, s)
				end
				continue
			end
		end
		-- no road graded: the straight trail between the nodes keeps the hills off it (relief)
		table.insert(trailSegs, segment(a.Position.X, a.Position.Z, b.Position.X, b.Position.Z, 0, 0))
	end

	local channelSegs, chasmSegs = {}, {}
	for _, r in def.Rivers do
		for k = 2, #r.Points do
			local p, q = r.Points[k - 1], r.Points[k]
			local s = segment(p[1], p[2], q[1], q[2], p[3], q[3])
			s.wet = r.Wet
			table.insert(channelSegs, s)
		end
	end
	for k = 2, #def.Chasm.Points do
		local p, q = def.Chasm.Points[k - 1], def.Chasm.Points[k]
		table.insert(chasmSegs, segment(p[1], p[2], q[1], q[2], 0, 0))
	end

	-- Qasr Melh, the Saltreach bazaar town (win-120): its street sits on one level terrace, a chain of pads along the kiln road at the
	-- road's mean grade over that stretch, so the houses, gates and plaza (BiomeDressing basinHeroes) stand on flat ground.
	local town = def.Pad.Town
	for _, r in roads do
		if r.A == town.A and r.B == town.B then
			local stops, run, sum, n = {}, 0, 0, 0
			-- the street's centreline with distances along it, for its paving's paint edge (townPaint); the box reaches the widest road bank
			local street = { segs = {}, minX = math.huge, maxX = -math.huge, minZ = math.huge, maxZ = -math.huge }
			for k = 2, #r.Points do
				local p, q = r.Points[k - 1], r.Points[k]
				local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
				local s = segment(p[1], p[2], q[1], q[2], 0, 0)
				s.d0, s.len = run, seg
				table.insert(street.segs, s)
				if run + seg >= def.Road.TownPaintFrom - def.Road.TownPaintEndBlend and run <= def.Road.TownPaintTo + def.Road.TownPaintEndBlend then
					local reach = def.Road.Half + def.Road.MaxBlend
					street.minX, street.maxX = math.min(street.minX, p[1] - reach, q[1] - reach), math.max(street.maxX, p[1] + reach, q[1] + reach)
					street.minZ, street.maxZ = math.min(street.minZ, p[2] - reach, q[2] - reach), math.max(street.maxZ, p[2] + reach, q[2] + reach)
				end
				for d = math.ceil(run / town.Step) * town.Step, run + seg - 1e-6, town.Step do
					if d >= town.From and d <= town.To then
						local t = (d - run) / seg
						table.insert(stops, { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t })
						sum, n = sum + p[3] + (q[3] - p[3]) * t, n + 1
					end
				end
				run += seg
			end
			for k, s in stops do
				table.insert(pads, { X = s[1], Z = s[2], Y = sum / n, R = town.R, Blend = town.Blend, Id = "Town_QasrMelh_" .. k })
			end
			built.street = street
		end
	end
	-- The Colossal Sword platform and the Canyon Tomb forecourt: pads at the road's grade, set off to the side (positive Off is to the
	-- road's right going A to B, as BiomeDressing edge()).
	for _, site in { { def.Pad.Sword, "ColossalSword" }, { def.Pad.Tomb, "CanyonTomb" } } do
		local pad = site[1]
		for _, r in roads do
			if r.A == pad.A and r.B == pad.B then
				local run = 0
				for k = 2, #r.Points do
					local p, q = r.Points[k - 1], r.Points[k]
					local seg = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
					if run + seg >= pad.D then
						local t = (pad.D - run) / seg
						local dx, dz = (q[1] - p[1]) / seg, (q[2] - p[2]) / seg
						table.insert(pads, { X = p[1] + (q[1] - p[1]) * t - dz * pad.Off, Z = p[2] + (q[2] - p[2]) * t + dx * pad.Off,
							Y = p[3] + (q[3] - p[3]) * t, R = pad.R, Blend = pad.Blend, Id = site[2] })
						break
					end
					run += seg
				end
			end
		end
	end

	-- Late: seats inside the chasm, levelled after the chasm carve (sampleAt), since their Y is the finished ground.
	local late = {}
	for _, id in { "GrottoSeat", "FallsSeat" } do
		local seat = def.Pad[id]
		local p = { X = seat.X, Z = seat.Z, Y = seat.Y, R = 0, HX = seat.HX, HZ = seat.HZ, Blend = seat.Blend, Yaw = seat.Yaw, Id = id, Late = true }
		table.insert(late, p)
		table.insert(pads, p)
	end
	for _, l in def.WyrmApex.Landings do -- the Storm Trail's hairpin landings, level at their node's height
		local at = Overworld.Nodes[l.Node].Position
		local p = { X = at.X, Z = at.Z, Y = at.Y, R = 0, HX = l.HX, HZ = l.HZ, Blend = l.Blend, Id = "Landing_" .. l.Node, Late = l.Late ~= false }
		if p.Late then table.insert(late, p) end
		table.insert(pads, p)
	end

	local D = built
	for _, p in pads do
		if p.HX and p.Yaw then
			local r = math.rad(p.Yaw)
			p.C, p.S = math.cos(r), math.sin(r)
		end
	end
	D.Pads, D.Roads, D.latePads = pads, roads, late
	D.roadIndex = buildIndex(roadSegs, def.Road.Half + def.Road.MaxBlend)
	D.channelIndex = buildIndex(channelSegs, 80)
	local wet = {}
	for _, sg in channelSegs do if sg.wet then table.insert(wet, sg) end end
	D.gorgeIndex = buildIndex(wet, 320) -- the hills stay out of the Headwater gorge (relief)
	D.trailIndex = buildIndex(trailSegs, 200)
	D.roadCalmIndex = buildIndex(roadSegs, 300)
	D.chasmIndex = buildIndex(chasmSegs, def.Chasm.HalfWidth + 1)
	-- Road correction: where the node-pinned base differs from a road's grade, the base is eased toward
	-- it over 3x the mismatch (160..700 studs) so the road sits in the ground instead of a cut with cliff banks.
	local corr = {}
	for _, r in roads do
		for k = 1, #r.Points, 5 do
			local p = r.Points[k]
			local miss = p[3] - Overworld.baseAt(p[1], p[2])
			table.insert(corr, segment(p[1], p[2], p[1], p[2], miss, math.clamp(3 * math.abs(miss), 160, 700)))
		end
	end
	built.corrIndex = buildIndex(corr, 700)
	-- Sunken lanes: the road's polyline segments near the stretch, their arc lengths, and the box the lane can touch.
	built.lanes = {}
	for _, L in Overworld.Lanes do
		for _, r in roads do
			if r.A .. ">" .. r.B ~= L.Road then continue end
			local P, cum = r.Points, { 0 }
			for k = 2, #P do cum[k] = cum[k - 1] + math.sqrt((P[k][1] - P[k - 1][1]) ^ 2 + (P[k][2] - P[k - 1][2]) ^ 2) end
			local ln = { L = L, P = P, cum = cum, k0 = #P, k1 = 1, x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
			local R = Overworld.LaneReach
			for k = 1, #P - 1 do
				if cum[k + 1] >= L.S0 - R and cum[k] <= L.S1 + R then
					ln.k0, ln.k1 = math.min(ln.k0, k), math.max(ln.k1, k)
					for _, p in { P[k], P[k + 1] } do
						ln.x0, ln.x1, ln.z0, ln.z1 = math.min(ln.x0, p[1] - R), math.max(ln.x1, p[1] + R), math.min(ln.z0, p[2] - R), math.max(ln.z1, p[2] + R)
					end
				end
			end
			for _, kn in L.Knolls do
				ln.x0, ln.x1, ln.z0, ln.z1 = math.min(ln.x0, kn[1] - kn[4]), math.max(ln.x1, kn[1] + kn[4]), math.min(ln.z0, kn[2] - kn[4]), math.max(ln.z1, kn[2] + kn[4])
			end
			assert(ln.k0 <= ln.k1, "Overworld.Lanes: no road points near " .. L.Road)
			table.insert(built.lanes, ln)
		end
	end
	return built
end

-- Pads and roads (centrelines with grade Y) for tests and the map; built once on first use.
function Overworld.terrainData(): any
	return data()
end

-- Region weights that never switch (blendAt falls back to the nearest box where none covers a point,
-- which would step the relief): each region's weight decays smoothly with distance outside its box.
-- With h, AridBasin and MountainAscent are told apart by height where their boxes overlap.
-- Fills and returns out (the caller's reusable table: no allocation per call); boxes are read once.
local regionBoxes: { { Id: string, X: number, Z: number, HX: number, HZ: number } } = {}
@native
local function softWeights(out: { [string]: number }, x: number, z: number, h: number?): { [string]: number }
	if #regionBoxes == 0 then
		for _, id in Overworld.RegionIds do
			local b = Overworld.Regions[id].Bounds
			table.insert(regionBoxes, { Id = id, X = b.Center.X, Z = b.Center.Z, HX = b.Size.X * 0.5, HZ = b.Size.Z * 0.5 })
		end
	end
	local total, blend = 0, Overworld.Blend
	for _, r in regionBoxes do
		-- same distance as signedDistance: negative inside, positive outside
		local dx, dz = math.abs(x - r.X) - r.HX, math.abs(z - r.Z) - r.HZ
		local d: number
		if dx <= 0 and dz <= 0 then
			d = math.max(dx, dz)
		else
			d = math.sqrt(math.max(dx, 0) ^ 2 + math.max(dz, 0) ^ 2)
		end
		local w = 1 / (1 + math.max(d, 0) / blend) ^ 2
		if h and ((r.Id == "AridBasin" and h > 245) or (r.Id == "MountainAscent" and h <= 245)) then
			w *= 0.01
		end
		out[r.Id] = w
		total += w
	end
	for _, r in regionBoxes do
		out[r.Id] /= total
	end
	return out
end
local weightsSample: { [string]: number } = {} -- sampleAt's scratch (relief reads it)
local weightsMaterial: { [string]: number } = {} -- materialAt's scratch

@native
local function shelf(t: number): number
	local knots = Overworld.TerrainDef.Chasm.Shelf
	for k = 2, #knots do
		if t <= knots[k][1] then
			local p, q = knots[k - 1], knots[k]
			return p[2] + (q[2] - p[2]) * (t - p[1]) / (q[1] - p[1])
		end
	end
	return 0
end

-- World edge. Returns u (0 at the foot line, 1 at the Frame edge, 0 inside), the sea share c (0 range .. 1 sea cliff)
-- and the walkable inset in studs (positive on the walkable side of the foot line; scaled on the south and east sides).
@native
local function edgeAt(x: number, z: number): (number, number, number)
	local E, F = Overworld.TerrainDef.Edge, Overworld.Frame
	local k, sc = E.CornerK, E.Scale
	local dm = math.min((x - F.MinX) * sc.W, (F.MaxX - x) * sc.E, (z - F.MinZ) * sc.N, (F.MaxZ - z) * sc.S)
	if dm > E.Foot + 1.5 * E.Wobble + k then -- the rounded corners (smin) pull e down by at most k
		return 0, 0, dm - E.Foot
	end
	local e = smin(smin((x - F.MinX) * sc.W, (F.MaxX - x) * sc.E, k), smin((z - F.MinZ) * sc.N, (F.MaxZ - z) * sc.S, k), k)
	if e > E.Foot + 1.5 * E.Wobble then
		return 0, 0, e - E.Foot
	end
	e += E.Wobble * (math.noise(x / 430 + 2.7, z / 430 - 5.9) + 0.4 * math.noise(x / 140 - 8.1, z / 140 + 3.3))
	local u = math.clamp(1 - e / E.Foot, 0, 1)
	if u <= 0 then
		return 0, 0, e - E.Foot
	end
	local C = E.Coast
	local cd = math.sqrt((x - C.X) ^ 2 + (z - C.Z) ^ 2)
	return u, smooth(0.5 + (C.R + C.Wobble * math.noise(x / 1700 + 3.3, z / 1700 - 6.1) - cd) / C.Fuzz), e - E.Foot
end

function Overworld.edgeInset(x: number, z: number): number
	local _, _, inset = edgeAt(x, z)
	return inset
end

-- Height added by the edge to ground at h. The crest is held under its region's height band (Y top - 8).
@native
local function edgeDelta(x: number, z: number, h: number): number
	local u, c = edgeAt(x, z)
	if u <= 0 then
		return 0
	end
	local E, d = Overworld.TerrainDef.Edge, 0
	if c < 1 then
		-- Height cap: no region's band top, plus 2 studs per stud of distance outside its box, is exceeded (so the crest
		-- stays inside the band of the box it stands in and steps smoothly where the bands differ); the summit stays highest.
		local top = Overworld.TerrainDef.Summit.Y - 120
		for _, id in Overworld.RegionIds do
			local b = Overworld.Regions[id].Bounds
			top = math.min(top, b.Center.Y + b.Size.Y * 0.5 - 8 + 2 * math.max(signedDistance(b, x, z), 0))
		end
		local jag = 1 - math.abs(math.noise(x / 150 + 9.4, z / 150 - 4.8))
		local rise = E.Rise + E.RiseVar * (0.5 + 0.5 * math.noise(x / 700 + 1.3, z / 700 - 2.1)) + 60 * jag * jag
		-- The range is measured from the ground inland at the foot (the ground often falls away outward on a flank).
		local F = Overworld.Frame
		local cx, cz = (F.MinX + F.MaxX) * 0.5 - x, (F.MinZ + F.MaxZ) * 0.5 - z
		local cl = math.sqrt(cx * cx + cz * cz)
		local from = smax(h, Overworld.baseAt(x + cx / cl * E.Foot, z + cz / cl * E.Foot), 20)
		d += (1 - c) * (smin(from + rise, top - 60 * jag - 160 * math.clamp(0.5 + 0.7 * math.noise(x / 650 + 7.7, z / 650 - 3.1), 0, 1), 40) - h) * smooth(u / 0.6) * (1 - 0.15 * smooth((u - 0.75) / 0.25))
	end
	if c > 0 then
		-- The sea floor stays above every band bottom it stands in (same distance-field rule as the cap).
		local sea = E.Sea
		for _, id in Overworld.RegionIds do
			local b = Overworld.Regions[id].Bounds
			sea = math.max(sea, b.Center.Y - b.Size.Y * 0.5 + 6 - 2 * math.max(signedDistance(b, x, z), 0))
		end
		d += c * math.min(sea - h, 0) * smooth((u - 0.12) / 0.38)
	end
	return d
end

-- Share (0..1) of a meadow bowl at x, z.
@native
local function clearingAt(x: number, z: number): number
	local best = 0
	for _, c in Overworld.TerrainDef.Clearings do
		local d2 = (x - c.X) ^ 2 + (z - c.Z) ^ 2
		if d2 < c.Far2 then
			best = math.max(best, smooth((c.R * 1.5 - math.sqrt(d2)) / (c.R * 0.9)))
		end
	end
	return best
end

@native
local function keepWeight(D: any, x: number, z: number, margin: number?): number
	local ko = 1
	for _, k in near(D.keepIndex, x, z) do
		ko = math.min(ko, smooth((math.sqrt((x - k.x0) ^ 2 + (z - k.z0) ^ 2) - k.a - (margin or 0)) / k.b))
	end
	return ko
end

local startSites = {
	{ -2484.1, -1946.7 }, { -2432.2, -1824.5 }, { -2540, -1606 }, { -2546, -1616 }, { -2667, -1588 },
}

@native
local function siteWeight(x: number, z: number, margin: number): number
	local w = 1
	for _, p in startSites do
		w = math.min(w, smooth((math.sqrt((x - p[1])^2 + (z - p[2])^2) - 40 - margin) / 60))
	end
	return w
end

@native
local function startRelief(x: number, z: number, clr: number?): number
	local g = Overworld.Altars[Overworld.Gateway].Placement
	local dx, dz = x - g.X, z - g.Z
	local r2 = dx * dx + dz * dz
	if r2 <= 190^2 or r2 >= 680^2 then return 0 end
	local D, road = built or data(), Overworld.TerrainDef.Road
	local bank = road.Half + road.MaxBlend
	local r = math.sqrt(r2)
	local fade = smooth((r - 190) / 110) * smooth((680 - r) / 80)
	local sites = siteWeight(x, z, 0)
	local hold = (1 - (clr or clearingAt(x, z))) * keepWeight(D, x, z)
	local distance, run, weights = math.huge, 0, 0
	local cx, cz = 0, 0
	for _, sg in near(D.roadCalmIndex, x, z) do
		local d = segDist(sg, x, z)
		distance = math.min(distance, d)
		if d < 120 then
			-- Blend unclamped projections so the wave keeps moving through bends.
			local vx, vz = sg.x1 - sg.x0, sg.z1 - sg.z0
			local t = ((x - sg.x0) * vx + (z - sg.z0) * vz) / sg.len2
			local w = math.exp(-d * d / 256)
			run += w * (sg.along + t * math.sqrt(sg.len2))
			cx += w * (sg.x0 + t * vx)
			cz += w * (sg.z0 + t * vz)
			weights += w
		end
	end
	local edge = distance - road.Half
	if edge < 22 then
		cx, cz = cx / weights, cz / weights
		-- Fade the whole carriageway together when one edge approaches a hold.
		local margin = road.Half + 2
		local mask = math.min(sites, siteWeight(cx, cz, margin)) * math.min(hold, keepWeight(D, cx, cz, margin))
		local swell = 3.4 * math.cos(2 * math.pi * (run / weights - 324) / 100)
		return fade * mask * swell * (1 - smooth(edge / 22))
	end
	fade = math.min(fade * smooth((segDist(D.lane, x, z) - 150) / 90), smooth((distance - bank) / 60), sites)
	local hills = Overworld.TerrainDef.Hills
	for _, c in hills.Calm do
		fade = math.min(fade, smooth((math.sqrt((x - c.X)^2 + (z - c.Z)^2) - c.R) / hills.CalmFade))
	end
	if fade == 0 then return 0 end
	local mound = math.noise(dx / 118 + 5.3, dz / 118 - 7.1)
	local root = math.noise((0.8 * dx + 0.6 * dz) / 28, (0.8 * dz - 0.6 * dx) / 92)
	return fade * hold * (10.5 * mound + 2.4 * (0.25 - math.abs(root)))
end
Overworld.startRelief = startRelief

-- Relief: Bellwood ridges and
-- meadow bowls, and the Ashen Stair terraces, spurs and crown. W = softWeights, clr = clearingAt, h = ground so far.
@native
local function relief(D: any, x: number, z: number, h: number, W: { [string]: number }, clr: number): number
	local def, e = Overworld.TerrainDef, 0
	local wF = W.Forest
	if wF > 0.02 then
		local R = def.Ridges
		local rg = 1 - math.abs(math.noise(x / R.Scale + 31.1, z / R.Scale - 12.7))
		local lane = smooth((segDist(D.lane, x, z) - R.LaneHalf) / R.LaneFade)
		local dd = 700 -- ridges give way to the divide crest (and the cave mouths on its flank)
		for _, sg in near(D.crestIndex, x, z) do
			dd = math.min(dd, (segDist(sg, x, z)))
		end
		lane *= smooth((dd - 120) / 380)
		e += wF * R.Amp * (rg * rg * rg - 0.25) * lane * (1 - clr) - wF * def.ClearingDip * clr
		local S = def.Slice
		local crest = (1 - smooth(segDist(D.ridge, x, z) / S.Ridge.Half)) * (0.8 + 0.4 * math.noise(x / 160 + 3.9, z / 160 - 8.8))
		local tr = math.sqrt((x - S.Terrace.X) ^ 2 + (z - S.Terrace.Z) ^ 2)
		local ring = smooth((tr - S.Terrace.Inner) / S.Terrace.Fade) * (1 - smooth((tr - S.Terrace.Outer) / S.Terrace.OuterFade))
			* (0.8 + 0.4 * math.noise(x / 230 - 6.1, z / 230 + 2.2))
		-- Only the lane's own corridor (150 studs, fading over 90) stays clear: the road runs close beside the lane.
		local mask = smooth((segDist(D.lane, x, z) - 150) / 90) * smooth((dd - 120) / 380)
		e += wF * mask * ((1 - clr) * S.Ridge.Height * crest - S.Terrace.Drop * ring)
	end
	local wM = W.MountainAscent
	if wM > 0.02 and h > 380 then
		local M, S = def.Massif, def.Summit
		local dx, dz = x - S.X, z - S.Z
		local r = math.max(math.sqrt(dx * dx + dz * dz), 1)
		local mh = wM * smooth((h - 380) / 260) * Overworld.apexCalm(x, z)
		local q = (h + 45 * math.noise(x / 310 + 4.7, z / 310 - 8.3)) / M.Terrace
		local step = (math.floor(q) + smooth((q - math.floor(q) - (1 - M.Riser)) / M.Riser)) * M.Terrace
		e += mh * M.Cut * (step - q * M.Terrace)
		local sp = 1 - math.abs(math.noise(dx / r * 1.6 + 5.1, dz / r * 1.6 - 3.7, r / 1500))
		e += mh * M.Spur * (sp * sp * sp - 0.25) * smooth((r - 200) / 250) * (1 - smooth((r - 1800) / 1700))
		local crown = smooth((M.CrownReach - r) / 300) * smooth((r - 70) / 90)
		if crown > 0 then
			local g = 1 - math.abs(math.noise(x / 115 + 12.9, z / 115 - 6.2))
			e += mh * M.Crown * crown * g * g * g
		end
	end
	local Hl, hillAmp = def.Hills, 0
	for id, w in W do hillAmp += smooth(w) * (Hl.Amp[id] or 0) end -- smoothstep: no faint swell leaks past a border band
	if hillAmp > 0.5 and clr < 1 then
		-- clear of the edge cliffs; the raw frame distance, since edgeAt's inset steps at its fast-path thresholds
		local E, F = def.Edge, Overworld.Frame
		local dm = math.min((x - F.MinX) * E.Scale.W, (F.MaxX - x) * E.Scale.E, (z - F.MinZ) * E.Scale.N, (F.MaxZ - z) * E.Scale.S)
		local calm = smooth((segDist(D.lane, x, z) - Hl.LaneHalf) / Hl.LaneFade) * smooth((dm - E.Foot - 150) / 300)
		for _, sg in near(D.crestIndex, x, z) do calm = math.min(calm, smooth(((segDist(sg, x, z)) - 150) / 350)) end
		for _, sg in near(D.gorgeIndex, x, z) do calm = math.min(calm, smooth(((segDist(sg, x, z)) - 40) / 260)) end
		for _, sg in near(D.trailIndex, x, z) do calm = math.min(calm, smooth(((segDist(sg, x, z)) - 30) / 160)) end
		-- roads keep their banks gentle: the swells ease in beyond the road's own bank (up to 148 studs)
		for _, sg in near(D.roadCalmIndex, x, z) do calm = math.min(calm, smooth(((segDist(sg, x, z)) - 40) / 250)) end
		-- the Amberfall chasm floor sits at its band's bottom; fades inside the chasm index's 226 stud reach
		for _, sg in near(D.chasmIndex, x, z) do calm = math.min(calm, smooth(((segDist(sg, x, z)) - 120) / 100)) end
		for _, c in Hl.Calm do
			calm = math.min(calm, smooth((math.sqrt((x - c.X) ^ 2 + (z - c.Z) ^ 2) - c.R) / Hl.CalmFade))
		end
		-- math.noise mostly stays within +-0.5, so the octaves are doubled to make Amp the swell's real half-height
		local n = 2 * (math.noise(x / Hl.Scale + 51.3, z / Hl.Scale - 27.9) + 0.5 * math.noise(x / Hl.Detail - 13.7, z / Hl.Detail + 8.1))
		if n < 0 then n *= 1 - 0.75 * (W.Snowfields or 0) end -- Frostmere rolls upward: its band floor (250) sits just under the border ground
		e += hillAmp * n * calm * (1 - clr)
	end
	return e * keepWeight(D, x, z)
end

-- Ground the Frostmere cirque adds at x, z over h (TerrainDef.Frostmere): scree slopes round Baize's court, open to the west.
@native
local function frostmereLift(x: number, z: number, h: number): number
	local fm = Overworld.TerrainDef.Frostmere
	local dx, dz = x - fm.X, z - fm.Z
	local reach = fm.Crest + fm.Fall
	if dx * dx + dz * dz >= reach * reach then
		return 0
	end
	local r = math.sqrt(dx * dx + dz * dz)
	local a = math.deg(math.atan2(dz, dx))
	local w = (1 - smooth((math.abs(a) - fm.Arc) / fm.ArcFade)) * (1 - smooth((r - fm.Crest) / fm.Fall))
	if w <= 0 then
		return 0
	end
	local rise = fm.Rise * (1 + 0.18 * smooth(-a / 60)) * (1 + 0.15 * math.noise(a / 23 + 5.13, 2.71))
	return math.max(0, w * (fm.Floor + rise * smooth((r - fm.Inner) / fm.Ramp) - h))
end

-- Height a ground lift adds at x, z. Zero outside its box and before Start along its line.
@native
local function liftAt(L: any, x: number, z: number): number
	if x < L.minX or x > L.maxX or z < L.minZ or z > L.maxZ then
		return 0
	end
	local t = ((x - L.ax) * L.ux + (z - L.az) * L.uz) / L.len2
	if t <= L.start then
		return 0
	end
	local tc = math.min(t, 1)
	local d = math.sqrt((x - L.ax - L.ux * tc) ^ 2 + (z - L.az - L.uz * tc) ^ 2) -- to the From-To line, rounded off past To
	return L.rise * smooth((tc - L.start) / (L.stop - L.start)) * (1 - smooth((d - L.core) / L.fade))
end

-- Distance outside the Storm Crown's flat top (TerrainDef.WyrmApex): 0 on the top, else studs past its rounded-square rim,
-- plus a slow crag wobble that grows in over the first 40 studs so the rim line itself stays clean.
@native
function Overworld.apexRim(x: number, z: number): number
	local A = Overworld.TerrainDef.WyrmApex
	local inner = A.Half - A.Corner
	local qx, qz = math.max(math.abs(x - A.X) - inner, 0), math.max(math.abs(z - A.Z) - inner, 0)
	local d = math.sqrt(qx * qx + qz * qz) - A.Corner
	if d <= 0 then
		return 0
	end
	local crag = A.Crag * (math.noise(x / 140 + 21.7, z / 140 - 14.3) + 0.3 * math.noise(x / 70 - 6.6, z / 70 + 30.1))
	return math.max(d + crag * smooth(d / 40), 0)
end

-- 0 over the Storm Crown and its faces, easing to 1 past Calm + CalmFade studs from the rim: scales the relief noise and massif
-- terraces there (sampleAt, relief), which would otherwise stack on the crown's slope.
@native
function Overworld.apexCalm(x: number, z: number): number
	local A = Overworld.TerrainDef.WyrmApex
	local inner = A.Half - A.Corner
	local qx, qz = math.max(math.abs(x - A.X) - inner, 0), math.max(math.abs(z - A.Z) - inner, 0)
	return smooth((math.sqrt(qx * qx + qz * qz) - A.Corner - A.Calm) / A.CalmFade)
end

-- Node-pinned surface with the summit massif and divide ridge, before road correction and relief.
@native
function Overworld.baseAt(x: number, z: number): number
	local D, def = built or data(), Overworld.TerrainDef
	local num, den = 0, 0
	for i = 1, D.n do
		local dx, dz = x - D.px[i], z - D.pz[i]
		local d2 = dx * dx + dz * dz
		if d2 < 1 then
			num, den = D.py[i], 1
			break
		end
		local w = 1 / d2
		num += w * D.py[i]
		den += w
	end
	local h = num / den

	local S = def.Summit
	h = smax(h, S.Y - S.Slope * math.sqrt((x - S.Peak.X) ^ 2 + (z - S.Peak.Z) ^ 2), 40)
	local A = def.WyrmApex
	-- A blend that is exactly max(h, cone) once the two differ by Blend: the sqrt smax lifts every height a little,
	-- so far from the crown it moved written ground (the bowls and hooks of Frostmere).
	local cone = A.Y - A.Slope * Overworld.apexRim(x, z)
	local gap = math.abs(h - cone)
	h = math.max(h, cone) + (if gap < A.Blend then (A.Blend - gap) ^ 2 / (4 * A.Blend) else 0)

	local top = -math.huge
	for _, s in near(D.crestIndex, x, z) do
		local d, t = segDist(s, x, z)
		top = math.max(top, s.a + (s.b - s.a) * t - d * def.DivideSlope)
	end
	if top > -math.huge then
		h = smax(h, top, 24)
	end
	-- Added last, so the road end tilt from roadPoints is unchanged.
	for _, L in D.lifts do
		h += liftAt(L, x, z)
	end
	return h
end

-- The Qasr cistern's pit (TerrainDef.Pad.Cistern): how far the ground is cut at (x, z); 0 outside its eased box.
@native
function Overworld.sunkAt(x: number, z: number): number
	local c = Overworld.TerrainDef.Pad.Cistern
	local dx, dz = x - c.X, z - c.Z
	local reach = 1.5 * (math.max(c.HX, c.HZ) + c.Blend) -- past the rotated box's corners
	if math.abs(dx) > reach or math.abs(dz) > reach then
		return 0
	end
	local r = math.rad(c.Yaw)
	local cs, sn = math.cos(r), math.sin(r)
	local lx, lz = dx * cs - dz * sn, dx * sn + dz * cs -- world to the court's frame (CFrame.Angles(0, Yaw, 0))
	local ex, ez = math.max(math.abs(lx) - c.HX, 0), math.max(math.abs(lz) - c.HZ, 0)
	return c.Depth * (1 - smooth(math.sqrt(ex * ex + ez * ez) / c.Blend))
end

-- Sunken lanes (forest-look ground stage 1, orchestrator 15 Dec 2026): a stretch of road sunk between broken banks, its
-- long profile one crest and one dip (the road drops out of sight over the crest), knolls off to the sides so trees stand at
-- different heights, and the painted road pinched to a narrow worn path with a ragged edge. Proved in Play on this stretch
-- first (agy blind 7/10 against 2/10 flat). S0..S1 = distance along the road from A, clear of every pinned area; Half = the
-- road's painted half width (the paint is pinched to a ~15-stud worn path); Amp keeps the long grade under 0.2; Knolls = { x, z, height, radius }, height at most radius / 1.8 (no knoll face over ~0.9).
Overworld.Lanes = {
	{ Road = "Altar_BellTerrace>F2_HermitHut", S0 = 300, S1 = 650, Fade = 60, Cut = 2, Crest = 390, Dip = 520, Width = 70, Amp = 8.35, Half = 25,
		Knolls = { { -3142.7, -2495.6, 16.1, 29.0 }, { -3165.1, -2362.4, 27.4, 49.4 }, { -3135.3, -2521.2, 15.2, 27.3 },
			{ -3408.6, -2455.7, 23.6, 44.3 }, { -3445.8, -2440.4, 26.9, 53.1 }, { -3114.0, -2448.6, 31.9, 57.4 },
			{ -3369.1, -2495.1, 26.3, 47.4 }, { -3094.7, -2435.5, 20.7, 42.2 }, { -3385.7, -2430.9, 21.4, 38.6 },
			{ -3131.7, -2353.2, 22.9, 41.2 }, { -3097.9, -2380.4, 24.9, 44.8 }, { -3235.9, -2135.5, 28.4, 53.4 } } }, -- S1 650: the lane has faded out before the Terrace road crow's post at s 660 (WitnessBirds)
	-- Plant scales the extra trees and bank dressing only. Keep the litter and haze at full strength.
	-- Past the pavilion camera, before the terrace gate.
	{ Road = "Altar_MonasteryGate>Altar_BellTerrace", S0 = 795, S1 = 935, Fade = 35, Cut = 0.5, Crest = 892, Dip = 925, Width = 32, Amp = 3.4, Plant = 0.4, Half = 25, Bend = 50, -- Bend: the floor reaches round the inside of the Terrace bend
		Knolls = { { -2722, -1952, 16, 35 }, { -2752, -1972, 16, 36 }, { -2828, -1889, 8, 22 } } },
	-- Above the channel and short of the broken crossing.
	{ Road = "Altar_MonasteryGate>F3_RiverRavine", S0 = 710, S1 = 935, Fade = 50, Cut = 1, Crest = 794, Dip = 854, Width = 46, Amp = 2, Plant = 0.4, Half = 25, Sites = true, -- Sites: the sandal rack and notice board keep their footing
		Knolls = { { -2454, -1965, 16, 30 }, { -2510, -1804, 22, 46 }, { -2572, -1840, 18, 36 } } },
}
Overworld.LaneReach = 90 -- the banks end inside Half + 2 + 12 + 10 + 36 studs of the centreline
local LANE_FLOOR = 170 -- studs off a lane's road its floor stays litter and grass (the mud patches seen from the road lay 100-160 out)

-- Arc length along a lane's road and signed distance off it at x, z (nearest of the lane's segments).
@native
local function laneProject(ln: any, x: number, z: number): (number, number)
	local P, cum = ln.P, ln.cum
	local best, s, t = math.huge, 0, 0
	for k = ln.k0, ln.k1 do
		local ax, az = P[k][1], P[k][2]
		local dx, dz = P[k + 1][1] - ax, P[k + 1][2] - az
		local L2 = dx * dx + dz * dz
		local u = math.clamp(((x - ax) * dx + (z - az) * dz) / L2, 0, 1)
		local d = math.sqrt((x - ax - dx * u) ^ 2 + (z - az - dz * u) ^ 2)
		if d < best then
			best, s = d, cum[k] + u * math.sqrt(L2)
			t = if (x - ax) * dz - (z - az) * dx >= 0 then d else -d
		end
	end
	return s, t
end

-- Height change at x, z from the sunken lanes, the road paint weight cap there (1 = no pinch), the lane-and-banks weight
-- and the bank-foot weight (0..1 each).
@native
local function laneAt(D: any, x: number, z: number): (number, number, number, number)
	for _, ln in D.lanes do
		if x < ln.x0 or x > ln.x1 or z < ln.z0 or z > ln.z1 then continue end
		local L = ln.L
		local s, t = laneProject(ln, x, z)
		local f = smooth((s - L.S0) / L.Fade) * smooth((L.S1 - s) / L.Fade)
		local fp = smooth((s - L.S0 + L.Fade) / L.Fade) * smooth((L.S1 - s) / L.Fade) -- the paint pinches one fade earlier, so it reads from S0 on
		local dh, cap, band, foot = 0, 1, 0, 0
		if fp > 0 then
			local a, side = math.abs(t), if t >= 0 then 1 else -1
			if L.Sites and a > 10 then -- the banks yield to sites beside the road (they keep their original footing)
				f *= 1 - smooth((a - 10) / 10) * (1 - math.min(1, siteWeight(x, z, -25) * 3))
			end
			local prof = L.Amp * (math.exp(-((s - L.Crest) / L.Width) ^ 2) - math.exp(-((s - L.Dip) / L.Width) ^ 2))
			local crest = 8 + 6 * math.clamp(0.5 + math.noise(s / 28, side * 3.1, 0.4), 0, 1) + 1.5 * math.noise(s / 9, side * 5.7, 2.2)
			local gap = 0.12 + 0.88 * smooth((math.noise(s / 45, side * 7.3, 1.1) + 0.3) / 0.45) -- low breaks in the banks to leave by, their ends sloped
			local inner = L.Half + 2 + 2 * math.noise(s / 14, side, 3.3)
			local rise = math.max(9 + 3 * math.noise(s / 20, side, 4.4), crest * 1.5) -- faces top out near slope 1 (earth and rock, not a sheer rock wall)
			local top = 6 + 4 * math.clamp(0.5 + math.noise(s / 30, side, 5.5), 0, 1)
			local out = 26 + 10 * math.clamp(0.5 + math.noise(s / 35, side, 6.6), 0, 1)
			local keep = 1 - smooth((a - inner - rise - top) / out)
			dh = (prof - L.Cut) * f * keep + crest * gap * smooth((a - inner) / rise) * keep * f
			-- a worn path about 15 wide with a ragged edge (26 still filled the frame from eye height); never closes over the middle
			local edge = math.max(4, L.Half * 0.3 * (1 + 0.35 * math.noise(s / 7, side * 2.3, 8.8)) + 2.5 * math.noise(x / 3.1, z / 3.1, 4.2)
				+ 1.5 * math.noise(x / 9, z / 9, 6.2))
			cap = 1 - fp * smooth((a - edge) / 1.5)
			band = f * keep * (L.Plant or 1)
			foot = band * (1 - smooth(math.abs(a - inner + 9) / 11)) -- the verge from the pinched paint to where the bank starts to rise
		end
		local knoll = 0 -- overlapping knolls take the higher; the knoll then stands on the lane's ground (added, so a dip has no rim step)
		for _, kn in L.Knolls do
			local q = math.sqrt((x - kn[1]) ^ 2 + (z - kn[2]) ^ 2) / kn[4]
			if q < 1 then
				knoll = math.max(knoll, kn[3] * (0.5 + 0.5 * math.cos(q * math.pi)) * (1 + 0.08 * math.noise(x / 9, z / 9, 7.7)))
			end
		end
		if dh ~= 0 or band > 0 or knoll > 0 or cap < 1 then return dh + knoll, cap, band, foot end
	end
	return 0, 1, 0, 0
end

-- Height of the ground at x, z, plus the road, channel and chasm weights (0..1) that shaped it.
@native
function Overworld.sampleAt(x: number, z: number, pads: any?): (number, number, number, number)
	local D, def = built or data(), Overworld.TerrainDef
	local h = Overworld.baseAt(x, z)
	local csum, cw = 0, 0
	for _, s in near(D.corrIndex, x, z) do
		local d = math.sqrt((x - s.x0) ^ 2 + (z - s.z0) ^ 2)
		if d < s.b then
			local w = (1 - d / s.b) ^ 2
			csum += w
			cw += w * s.a
		end
	end
	h += cw / math.max(csum, 1)

	local W, amp = softWeights(weightsSample, x, z, nil), 0
	for id, w in W do
		amp += w * def.Relief[id]
	end
	local clr = clearingAt(x, z)
	amp *= (1 - 0.8 * clr) * Overworld.apexCalm(x, z)
	h += amp * (math.noise(x / 260 + 17.31, z / 260 - 9.77) + 0.35 * math.noise(x / 90 - 3.17, z / 90 + 41.13)
		+ 0.1 * math.noise(x / 33 + 7.91, z / 33 - 23.57) + 0.03 * math.noise(x / 13 - 11.43, z / 13 + 5.29))
	h += edgeDelta(x, z, h)
	h += relief(D, x, z, h, W, clr) -- before the roads and pads, so they ease into it over their own banks
	h += frostmereLift(x, z, h) -- the Frostmere cirque, also before the pads that cut Baize's court into it
	local gate = Overworld.Vesperhold
	local side, along = z - gate.Z, gate.X - x
	if math.abs(side) < 340 and along > -480 and along < 590 then
		-- A weather-cut ridge under the curtain wall, tapering down behind the apse.
		local crag = math.noise(side / 76, along / 88)
		local spur = 1 - smooth((math.abs(side + 0.09 * along) - 58 - 22 * crag) / 135)
		spur *= smooth((22 - along) / 78) * smooth((along + 480) / 260)
		h += spur * math.max(0, gate.Y - 21 + crag * 12 - h)
		-- Scour across the viaduct, with two uneven shoulders framing the approach.
		local gully = 1 - smooth(math.abs(along - 89 - 0.23 * side - 16 * crag) / 80)
		h -= 34 * gully * (1 - smooth((math.abs(side) - 155) / 185))
		local shoulder = 1 - smooth(math.abs(math.abs(side) - 170 - crag * 58) / 112)
		h += (67 + 30 * crag) * shoulder * smooth((along - 170) / 100) * smooth((590 - along) / 148)
		-- Bastion gorge: the T0 faces drop >= 150 studs either side of the gate, and the viaduct crosses a deeper scour.
		-- Confined to |side| < 255 and along -115..170 (the long ramps keep every 4-stud step under 6), inside vesperholdWeight's support, so no other height moves.
		local bite = smooth((math.abs(side) - 40) / 100) * (1 - smooth((math.abs(side) - 150) / 105))
			* smooth((along + 115) / 105) * (1 - smooth((along - 20) / 150))
		local scour = (1 - smooth(math.abs(side) / 70)) * smooth((along - 10) / 60) * (1 - smooth((along - 100) / 70))
		h -= (95 + 10 * crag) * bite + 45 * scour
	end

	-- Target grade: centrelines weighted by exp(-(d - nearest)/10), so the nearest one dominates and the
	-- target is continuous where parts of one road, or two roads, lie close together. The bank widens with
	-- the mismatch between that grade and the ground, so a road crossing higher or lower ground eases in.
	local roadW = 0
	local nearRoads = near(D.roadIndex, x, z)
	local dmin = math.huge
	for _, s in nearRoads do
		dmin = math.min(dmin, (segDist(s, x, z)))
	end
	if dmin < def.Road.Half + def.Road.MaxBlend then
		local wsum, wt = 0, 0
		for _, s in nearRoads do
			local d, t = segDist(s, x, z)
			local k = math.exp(-(d - dmin) / 10)
			wsum += k
			wt += k * (s.a + (s.b - s.a) * t)
		end
		local grade = wt / wsum
		roadW = 1 - smooth((dmin - def.Road.Half) / math.clamp(2 * math.abs(grade - h), def.Road.Blend, def.Road.MaxBlend))
		if roadW > 0 then
			h += roadW * (grade - h)
		end
	end
	h += startRelief(x, z, clr)

	local padW = 0
	local wsum, wt = 0, 0
	-- Optional Yaw is in degrees, in the CFrame.Angles(0, Yaw, 0) frame used by sunkAt.
	for _, p in (pads or D.Pads) do
		if p.Late then continue end
		local dx, dz = x - p.X, z - p.Z
		if p.HX then -- rectangular pad: distance to the box
			if p.C then
				local cs, sn = p.C, p.S
				dx, dz = dx * cs - dz * sn, dx * sn + dz * cs
			end
			dx, dz = math.max(math.abs(dx) - p.HX, 0), math.max(math.abs(dz) - p.HZ, 0)
		end
		local d = math.sqrt(dx * dx + dz * dz)
		local w = 1 - smooth((d - p.R) / p.Blend)
		if w > 0 then
			wsum += w
			wt += w * p.Y
			padW = math.max(padW, w)
		end
	end
	if padW > 0 then
		h += padW * (wt / wsum - h)
	end

	-- Ramp beds: the slab's own grade wins over the road and pad banks, so its stairs climb in a cutting or on a low fill.
	for _, s in D.beds or EMPTY do
		if not s.late and x > s.minX and x < s.maxX and z > s.minZ and z < s.maxZ then
			local d, t = segDist(s, x, z)
			local along = ((x - s.x0) * (s.x1 - s.x0) + (z - s.z0) * (s.z1 - s.z0)) / s.len
			local w = (1 - smooth((d - s.half) / s.bank)) * smooth(along / s.cap) * smooth((s.len - along) / s.cap)
			if w > 0 then
				h += w * (s.a + (s.b - s.a) * t - h)
				if s.paint then roadW = math.max(roadW, w * (1 - smooth((d - s.half + 1) / 2))) end
			end
		end
	end
	h -= Overworld.sunkAt(x, z) -- after the pads, so the town terrace does not fill the cistern's pit

	local carve, channelW = 0, 0
	for _, s in near(D.channelIndex, x, z) do
		local d, t = segDist(s, x, z)
		local r = if s.wet then def.Rivers[1] else def.Rivers[2]
		local w = 1 - smooth((d - r.Width / 2) / r.Bank)
		if w > 0 then
			carve = math.max(carve, w * (s.a + (s.b - s.a) * t))
			channelW = math.max(channelW, w)
		end
	end
	h -= carve * (1 - roadW) -- a road crosses the gorge on its own grade (a causeway), the cut stays either side

	local chasmW, chasmCarve = 0, 0
	for _, s in near(D.chasmIndex, x, z) do
		local d = segDist(s, x, z)
		local f = shelf(d / def.Chasm.HalfWidth)
		if f > 0 then
			chasmCarve = math.max(chasmCarve, f * def.Chasm.Depth)
			chasmW = math.max(chasmW, f)
		end
	end
	h -= chasmCarve
	for _, p in D.latePads do -- seats inside the chasm, level at their finished height
		local dx, dz = x - p.X, z - p.Z
		if p.C then
			local cs, sn = p.C, p.S
			dx, dz = dx * cs - dz * sn, dx * sn + dz * cs
		end
		local ex, ez = math.max(math.abs(dx) - p.HX, 0), math.max(math.abs(dz) - p.HZ, 0)
		local w = 1 - smooth(math.sqrt(ex * ex + ez * ez) / p.Blend)
		if w > 0 then h += w * (p.Y - h) end
	end
	for _, s in D.beds or EMPTY do -- Late beds: stairs cut down the chasm wall, laid on the carved ground
		if s.late and x > s.minX and x < s.maxX and z > s.minZ and z < s.maxZ then
			local d, t = segDist(s, x, z)
			local along = ((x - s.x0) * (s.x1 - s.x0) + (z - s.z0) * (s.z1 - s.z0)) / s.len
			local w = (1 - smooth((d - s.half) / s.bank)) * smooth(along / s.cap) * smooth((s.len - along) / s.cap)
			if w > 0 then
				h += w * (s.a + (s.b - s.a) * t - h)
			end
		end
	end
	local laneH, paintCap = laneAt(D, x, z)
	return h + laneH, math.min(roadW, paintCap), channelW, chasmW
end

-- Sunken-lane dressing weights at x, z: the lane and its banks (SliceDressing plants the understory there), and the bank foot
-- (planted denser).
function Overworld.laneDress(x: number, z: number): (number, number)
	local _, _, band, foot = laneAt(built or data(), x, z)
	return band, foot
end

-- Woodland weight 0..1 within `reach` studs of a sunken lane's road, over the painted stretch (S0 - Fade .. S1): the lane runs
-- through trees there and its floor has no mud or bare earth. Reaches past the lane's own box (its banks end inside LaneReach).
function Overworld.laneWood(x: number, z: number, reach: number, planting: boolean?): number
	local w = 0
	for _, ln in (built or data()).lanes do
		local m = reach + 20 - Overworld.LaneReach
		if x < ln.x0 - m or x > ln.x1 + m or z < ln.z0 - m or z > ln.z1 + m then continue end
		local L = ln.L
		local s, t = laneProject(ln, x, z)
		local bend = if reach == LANE_FLOOR and L.Bend then math.max(0, t - L.Bend) else 0 -- inside a bend the nearest segment can lie past S1
		local along = smooth((s - L.S0 + L.Fade) / L.Fade) * smooth((L.S1 + bend - s) / L.Fade)
		if planting and L.Plant then along *= L.Plant * siteWeight(x, z, 0) end
		w = math.max(w, along * (1 - smooth((math.abs(t) - reach) / 20)))
	end
	return w
end

@native
function Overworld.heightAt(x: number, z: number): number
	return (Overworld.sampleAt(x, z))
end

-- Route markers (win-132, route-markers-kit.md): BiomeDressing and SliceDressing stand each waystone, way-pillar and Colossus
-- fragment beside the road it marks. Returns the yaw that turns local +Z to the nearest point of road `key` (the dressing adds
-- ImportYaw's half turn, which puts the carved front there)
-- ("A>B"), and the ground's fall below (x, z) across the sx by sz footprint at that yaw (corners and edge midpoints). Sinking the
-- piece by that fall keeps its downhill side in the ground.
function Overworld.routeFace(key: string, x: number, z: number, sx: number, sz: number): (number, number)
	local pts
	for _, r in Overworld.terrainData().Roads do
		if r.A .. ">" .. r.B == key then pts = r.Points end
	end
	assert(pts, "Overworld.routeFace: no road " .. key)
	local best, bx, bz = math.huge, x, z
	for k = 2, #pts do
		local ax, az = pts[k - 1][1], pts[k - 1][2]
		local dx, dz = pts[k][1] - ax, pts[k][2] - az
		local t = math.clamp(((x - ax) * dx + (z - az) * dz) / math.max(dx * dx + dz * dz, 1e-9), 0, 1)
		local d = (ax + dx * t - x) ^ 2 + (az + dz * t - z) ^ 2
		if d < best then best, bx, bz = d, ax + dx * t, az + dz * t end
	end
	local yaw = math.deg(math.atan2(bx - x, bz - z))
	local cs, sn = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	local h0, fall = Overworld.heightAt(x, z), 0
	for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 }, { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } } do
		local lx, lz = c[1] * sx / 2, c[2] * sz / 2
		fall = math.max(fall, h0 - Overworld.heightAt(x + lx * cs + lz * sn, z - lx * sn + lz * cs))
	end
	return yaw, fall
end

-- What the terrain writer paints in place of a materialAt name. Only Enum.Material.Grass grows Terrain.Decoration blades
-- (creator, 2026-11-21: tall grass wherever it fits), so leafy forest floor and foothill meadows are painted Grass. The
-- dressing keeps reading materialAt, so no tree, fern or prop moves. Desert, snow and the Vesperhold ridge never return LeafyGrass.
-- Slate and Basalt ground is painted Pavement and Asphalt (win-119): no part uses those two, so their MaterialVariant overrides
-- (AsuraSlateScree, AsuraDarkRock) reskin only the terrain, while the 1,600+ Slate parts and the campaign Basalt keep their look.
Overworld.Paint = table.freeze({ LeafyGrass = "Grass", Slate = "Pavement", Basalt = "Asphalt" }) :: { [string]: string }

-- Ground textures (win-119; creator, 29 Nov 2026: the hills, mountains and grass "do not look realistic"). Base material ->
-- MaterialVariant in default.project.json MaterialService; OverworldService sets these overrides and tints at start. The grass and
-- gravel variants are the campaign's GitHub PBR set (assets/GITHUB_TERRAIN.json); the rest are tools/assets/overworld_terrain_maps.py,
-- uploaded by terrain_variant_pack.py (AsuraCrag reuses the strata maps of AsuraSlateScree: the campaign cliff tiled as a block grid). Overrides are global, so only bases few parts use are listed (Slate and Basalt are left alone:
-- their ground is painted Pavement and Asphalt above). Terrain colour multiplies the photo map, so tints stay near white.
Overworld.GroundVariants = table.freeze({
	LeafyGrass = "AsuraGrass", Grass = "AsuraMeadow", Rock = "AsuraCrag", Ground = "AsuraGravel",
	Sand = "AsuraSand", Sandstone = "AsuraSandstone", Limestone = "AsuraLimestone", Salt = "AsuraSalt", Snow = "AsuraSnow",
	Glacier = "AsuraGlacier", Mud = "AsuraMud", Pavement = "AsuraSlateScree", Asphalt = "AsuraDarkRock",
}) :: { [string]: string }
Overworld.GroundTints = table.freeze({
	LeafyGrass = { 176, 182, 150 }, Grass = { 168, 180, 140 }, Rock = { 204, 190, 170 }, Ground = { 176, 166, 152 },
	-- Saltreach (win-123): the old orange sand map against grey limestone read as hue blotches. The sand map is now buff
	-- (overworld_terrain_maps.py), and these near-neutral tints keep sand and limestone in one pale family.
	Sand = { 240, 234, 224 }, Sandstone = { 228, 216, 200 }, Limestone = { 236, 230, 218 }, Salt = { 242, 240, 236 },
	Snow = { 246, 248, 252 }, Glacier = { 226, 236, 244 }, Mud = { 236, 228, 218 }, Pavement = { 190, 186, 180 }, Asphalt = { 255, 252, 246 },
	Slate = { 92, 94, 96 }, -- the landmark fills keep plain Slate; its stock teal read as moss on every cliff
}) :: { [string]: { number } }

-- Terrain material name (an Enum.Material name) for a column. Regions pick by blendAt weight, dithered
-- by low-frequency noise so every border is a ragged band, not a line. slope = |grad h| (rise / run).
local ROAD_MATERIAL: { [string]: string } = { Forest = "Ground", GoldenRavine = "Ground", AridBasin = "Limestone", Snowfields = "Slate", MountainAscent = "Slate" }

-- A fixed pick in [0, 1) per 4-stud voxel column, so a paint band dithers the same way on every build.
@native
local function dither(x: number, z: number, seed: number): number
	local v = math.sin(math.floor(x / 4) * 12.9898 + math.floor(z / 4) * 78.233 + seed) * 43758.5453
	return v - math.floor(v)
end

-- Qasr Melh's street paint (TerrainDef.Road.TownPaint*): the limestone share by distance from the kiln road's centreline, and how
-- far the town rule holds by distance along it. (0, 0) off the street, or where another road is nearer (its own paint rule holds).
@native
local function townPaint(x: number, z: number): (number, number)
	local D, rd = built or data(), Overworld.TerrainDef.Road
	local st = D.street
	if not st or x < st.minX or x > st.maxX or z < st.minZ or z > st.maxZ then
		return 0, 0
	end
	local best, along = math.huge, 0
	for _, s in st.segs do
		local d, t = segDist(s, x, z)
		if d < best then
			best, along = d, s.d0 + t * s.len
		end
	end
	for _, s in near(D.roadIndex, x, z) do
		if (segDist(s, x, z)) < best - 1 then
			return 0, 0
		end
	end
	local e = rd.TownPaintEndBlend
	local hold = smooth((along - rd.TownPaintFrom + e) / e) * smooth((rd.TownPaintTo + e - along) / e)
	return 1 - smooth((best - rd.TownPaintCore) / rd.TownPaintBlend), hold
end

@native
local function regionMaterial(id: string, x: number, z: number, h: number, slope: number, roadW: number, channelW: number, chasmW: number, n1: number, n2: number, feather: number): string
	local def = Overworld.TerrainDef
	if chasmW > 0.02 then
		return if slope > 0.9 then "Sandstone" else "Limestone"
	end
	local roadEdge = 0.5
	if id == "Forest" and feather > 0 then
		roadEdge += 0.6 * feather * (dither(x, z, 2.4) - 0.5)
	end
	local paved, hold = 0, 0
	if id == "AridBasin" then
		paved, hold = townPaint(x, z)
	end
	if hold > dither(x, z, 7.1) then
		-- along Qasr Melh's street the paving frays into the basin paint by distance, in place of the hard roadW edge
		if paved > dither(x, z, 3.3) then
			return "Limestone"
		end
	elseif roadW > roadEdge then
		return ROAD_MATERIAL[id]
	end
	if id == "Forest" then
		if slope > 1.0 then return "Rock" end
		if channelW > 0.4 or h < 6 then return "Mud" end
		if slope > 0.6 then return if n1 > 0 then "Rock" elseif Overworld.laneWood(x, z, LANE_FLOOR) > 0.3 then "LeafyGrass" else "Ground" end
		local mudEdge = -0.22
		-- under the start forest the floor is mostly mossy mud and litter, with the tall grass in clumps (12 Dec reference)
		if feather > 0 then mudEdge += 0.34 * feather + 0.12 * feather * (dither(x, z, 6.1) - 0.5) end
		if n1 < mudEdge and Overworld.laneWood(x, z, LANE_FLOOR) > 0.3 then return "LeafyGrass" end -- no mud smear or bare earth in sight of a sunken lane
		return if n1 > 0.12 then "LeafyGrass" elseif n1 < mudEdge then "Mud" else "Grass"
	elseif id == "GoldenRavine" then
		if slope > 0.8 then return "Sandstone" end
		if channelW > 0.4 then return "Sand" end
		local dry = math.clamp((-5250 - x) / 2000, 0, 1) -- the lee of the divide dries westward
		local score = dry + 0.5 * n1
		return if score < 0.25 then "Grass" elseif score < 0.55 then "Sand" else "Sandstone"
	elseif id == "AridBasin" then
		-- Fine dither (9-stud noise) frays every edge into a band instead of a 4-stud step. Limestone pavement shows on
		-- rises and in broad 190-stud zones (n2) with sand drifted into the hollows, not as 47-stud blotches.
		local nf = math.noise(x / 9 + 1.3, z / 9 - 4.4)
		local p, a = def.SaltPan, def.AridPaint
		-- salt is solid on the flat pan and thins out over EdgeBlend studs round its wobbling rim and over slopes SlopeFrom..SlopeTo
		local rim = p.R * (1 + 0.25 * n1 + 0.08 * nf) - math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2)
		local salt = smooth(rim / p.EdgeBlend + 0.5) * (1 - smooth((slope - p.SlopeFrom) / (p.SlopeTo - p.SlopeFrom)))
		if salt > dither(x, z, 1.7) then return "Salt" end
		if slope + 0.12 * nf > 0.5 then return "Sandstone" end
		local score = n2 + 0.25 * nf + 0.15 * n1 + slope
		return if smooth((score - a.LimestoneCenter) / a.LimestoneBlend + 0.5) > dither(x, z, 5.9) then "Limestone" else "Sand"
	elseif id == "Snowfields" then
		local ridge = Overworld.vesperholdWeight(x, z)
		if ridge > 0 and n1 * 0.5 + slope * 0.6 + ridge * 0.6 > 0.59 then
			return if slope + n2 * 0.4 > 0.38 then "Rock" else "Slate"
		end
		local p = def.FrozenLake
		if math.sqrt((x - p.X) ^ 2 + (z - p.Z) ^ 2) < p.R * (1 + 0.15 * n1) and slope < 0.2 then return "Glacier" end
		if channelW > 0.3 then return "Glacier" end
		if slope > 0.75 or (h > 700 and n2 > 0.15) then return "Rock" end
		return if h < 600 and n1 < -0.2 then "Ground" else "Snow"
	end
	-- MountainAscent
	if h < 450 then
		if slope > 0.7 then return "Rock" end
		return if n1 > 0.1 then "LeafyGrass" else "Grass"
	elseif h < 900 then
		if slope > 0.6 then return "Rock" end
		return if n1 > 0 then "Slate" else "Ground"
	elseif h < 1100 then
		return if n1 > 0 then "Slate" else "Basalt"
	end
	-- Skarn's court (w49b, 20 Dec): no white Snow lip round the floor slab; Rock within 12 studs of it, 14 under its top to 1 over
	local lip = Overworld.Courts.AzureWyrm.Arena
	if h >= CROWN_FLOOR - 13 and h <= CROWN_FLOOR + 2 and math.abs(x - lip.Center.X) <= lip.Size.X / 2 + 12 and math.abs(z - lip.Center.Z) <= lip.Size.Z / 2 + 12 then
		return "Rock"
	end
	if slope < 0.7 and n2 > -0.1 then return "Snow" end
	return if slope > 1.0 then "Basalt" else "Rock"
end

@native
function Overworld.materialAt(x: number, z: number, h: number, slope: number, roadW: number?, channelW: number?, chasmW: number?, forTerrain: boolean?): string
	local n1 = math.noise(x / 47 + 5.5, z / 47 + 9.1)
	local n2 = math.noise(x / 190 - 2.3, z / 190 + 13.7)
	local u = math.clamp(0.5 + 1.2 * math.noise(x / 90 + 21.7, z / 90 - 6.3) + 0.6 * math.noise(x / 14 + 3.9, z / 14 + 8.2), 0, 1)
	local def = Overworld.TerrainDef
	local g = Overworld.Altars[Overworld.Gateway].Placement
	local distance = math.sqrt((x - g.X) ^ 2 + (z - g.Z) ^ 2)
	local feather = if forTerrain then 1 - smooth((distance - 440) / 120) else 0
	local floorRadius = def.GladeFloor.Radius * (1 + def.GladeFloor.Wobble * n1)
	if feather > 0 then floorRadius += 12 * feather * dither(x, z, 4.6) end
	if distance < floorRadius then
		-- start forest (12 Dec reference): the terrain paint breaks the glade lawn with mossy leaf-litter mud; dressing reads grass
		if feather > 0 and n1 < -0.2 + 0.2 * (dither(x, z, 3.7) - 0.5) then return "Mud" end
		return if n1 > -0.12 then "LeafyGrass" else "Grass" -- forest floor round the glade altar, never a bare Ground or Rock slab
	end
	local pick, cum = "Forest", 0
	local weights = softWeights(weightsMaterial, x, z, h)
	local floor, top, topId = 0, 0, "Forest"
	for _, id in Overworld.RegionIds do
		if weights[id] > top then top, topId = weights[id], id end
	end
	if def.MaterialFloor.Regions[topId] then floor = def.MaterialFloor.Share end
	local kept = 0
	for _, id in Overworld.RegionIds do
		if weights[id] >= floor then kept += weights[id] end
	end
	u *= kept
	for _, id in Overworld.RegionIds do
		local w = weights[id]
		if w and w >= floor then
			cum += w
			pick = id
			if u <= cum then break end
		end
	end
	return regionMaterial(pick, x, z, h, slope, roadW or 0, channelW or 0, chasmW or 0, n1, n2, feather)
end

-- Height, material name and slope hint (rise / run over 4 studs) at x, z.
@native
function Overworld.surfaceAt(x: number, z: number): (number, string, number)
	local h, roadW, channelW, chasmW = Overworld.sampleAt(x, z)
	local hx, hz = Overworld.heightAt(x + 4, z), Overworld.heightAt(x, z + 4)
	local slope = math.sqrt((hx - h) ^ 2 + (hz - h) ^ 2) / 4
	return h, Overworld.materialAt(x, z, h, slope, roadW, channelW, chasmW), slope
end

-- Bottom (stud Y) of the solid written under column (i, j) of a height grid hs[i][j] (margin index -1..n): the
-- shell below its own surface, or below its lowest 8-neighbour so steep faces leave no vertical gap between columns.
@native
function Overworld.shellBottom(hs: any, i: number, j: number, shell: number): number
	local low = hs[i][j]
	for di = -1, 1 do
		local col = hs[i + di]
		for dj = -1, 1 do
			local v = col[j + dj]
			if v < low then low = v end
		end
	end
	return low - shell
end

-- The pads (in their own order) that can change sampleAt anywhere in the box x0..x1, z0..z1: a pad's weight is exactly 0
-- beyond R + Blend of its shape, so passing this list as sampleAt's `pads` gives the same results with ~60 fewer pads.
function Overworld.padsNear(x0: number, z0: number, x1: number, z1: number): { any }
	local D = built or data()
	local cx, cz, qx, qz = (x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2
	local out = {}
	for _, p in D.Pads do
		local hx, hz = p.HX or 0, p.HZ or 0
		if p.C then
			local cs, sn = math.abs(p.C), math.abs(p.S)
			hx, hz = hx * cs + hz * sn, hx * sn + hz * cs
		end
		local dx, dz = math.max(math.abs(cx - p.X) - qx - hx, 0), math.max(math.abs(cz - p.Z) - qz - hz, 0)
		if math.sqrt(dx * dx + dz * dz) <= p.R + p.Blend then
			table.insert(out, p)
		end
	end
	return out
end

-------------------------------------------------------------------------------------------------
-- Integration (WorldDefinitions, only while Active)
-------------------------------------------------------------------------------------------------

local function shortName(id: string): string
	return (string.gsub(id, "^Altar_", ""))
end

-- Adds the overworld regions, altars, caches and summit barrier to the world and removes the retired
-- altars, so they are never fast-travel destinations or map markers. The old campaign regions stay
-- until ticket 08 retires them; BossRoster is untouched.
function Overworld.apply(world: any)
	for _, id in Overworld.RegionIds do
		local def = Overworld.Regions[id]
		world.Regions[id] = { Id = id, Name = def.Name, Bounds = def.Bounds, MapFolder = def.MapFolder, Greybox = def.Greybox,
			Ambience = def.Ambience, Altars = {} }
		table.insert(world.RegionOrder, id)
	end
	-- The domain keeps its old region id (Combat:AshColosseum, boss mapping) in a new place.
	local domain = Overworld.Regions.AshColosseum
	local existing = world.Regions.AshColosseum
	world.Regions.AshColosseum = { Id = "AshColosseum", Name = domain.Name, Bounds = domain.Bounds, MapFolder = domain.MapFolder,
		Greybox = if existing then existing.Greybox else domain.Greybox, Ambience = if existing then existing.Ambience else domain.Ambience, Altars = {} }
	if not table.find(world.RegionOrder, "AshColosseum") then
		table.insert(world.RegionOrder, "AshColosseum")
	end

	local function drop(id: string)
		local old = world.Altars[id]
		if old then
			local oldRegion = world.Regions[old.Region]
			if oldRegion then
				oldRegion.Altars[shortName(id)] = nil
			end
			world.Altars[id] = nil
		end
	end
	for id in Overworld.RetiredAltars do
		drop(id)
	end
	for id, entry in Overworld.Altars do
		drop(id)
		world.Altars[id] = entry
		world.Regions[entry.Region].Altars[shortName(id)] = entry
	end

	-- Shen fights on the Bellwood lake (Overworld.shenLake); the summit barrier's gate leaves the world.
	local lake = Overworld.shenLake()
	local shen = world.Bosses[lake.Boss]
	if shen then
		shen.Region, shen.Arena, shen.Spawn, shen.FogGate = lake.Region, lake.Arena, lake.BossSpawn, lake.Gate.Id
	end
	world.FogGates[Overworld.Barrier.Gate.Id] = nil
	world.FogGates[lake.Gate.Id] = lake.Gate
	world.Caches = Overworld.Caches

	-- Cutover: the old campaign leaves the world. Region keys and altar ids stay in saves; nothing here.
	for _, id in Overworld.RetiredRegions do
		world.Regions[id] = nil
		local index = table.find(world.RegionOrder, id)
		if index then
			table.remove(world.RegionOrder, index)
		end
	end
	for id, entry in world.Altars do
		if not world.Regions[entry.Region] then
			world.Altars[id] = nil
		end
	end
	-- Inactive bosses keep their ids, remembrance and endings but have no region, arena or fog gate
	-- in play: they sit on a reserved site (data only) and nothing spawns them. A boss with a court
	-- (expansion M4-01: the Twin Sentinels) is live there instead, behind the court's gate, which is
	-- registered with its trigger, bounds and spawn in world.CourtGates, never world.FogGates.
	for id, boss in world.Bosses do
		local court = Overworld.Courts[id]
		if court then
			world.FogGates[boss.FogGate] = nil -- the old monastery gate (BossRoster)
			boss.Region, boss.Arena, boss.Spawn, boss.FogGate, boss.Inactive = court.Region, court.Arena, court.Spawn, court.Gate.Id, nil
			boss.Away = court.Gate.Away
			world.CourtGates[court.Gate.Id] = court.Gate
		elseif id ~= lake.Boss then
			local site = Overworld.ReservedArenas[id]
			assert(site, "No reserved arena for inactive boss " .. id)
			local c = site.Arena.Center
			boss.Region, boss.Arena, boss.Inactive = site.Region, site.Arena, true
			boss.Spawn = { X = c.X, Y = c.Y, Z = c.Z, Yaw = 180 }
			world.FogGates[boss.FogGate] = nil
		end
	end
end

-- Discoveries: a POI is found by standing within POI studs of it (3D, so a cave interior is not found from
-- the surface), a landmark within Landmark studs on the ground plane. The server calls this once a second.
Overworld.RevealRadius = { POI = 40, Landmark = 150 }
function Overworld.revealedAt(x: number, y: number, z: number): { string }
	local ids: { string } = {}
	local r = Overworld.RevealRadius
	for _, p in Overworld.POIs do
		local d = p.Position
		if (d.X - x) ^ 2 + (d.Y - y) ^ 2 + (d.Z - z) ^ 2 <= r.POI ^ 2 then
			table.insert(ids, p.Id)
		end
	end
	for id, l in Overworld.Landmarks do
		if (l.Position.X - x) ^ 2 + (l.Position.Z - z) ^ 2 <= r.Landmark ^ 2 then
			table.insert(ids, id)
		end
	end
	return ids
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
for key, value in Overworld do
	if type(value) == "table" then
		deepFreeze(value)
	end
end

return table.freeze(Overworld)
