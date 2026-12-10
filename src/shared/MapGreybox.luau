--!strict
-- Map greybox fixes (creator, 9 Dec 2026: "Yes, all eight", then "Yes, keep both"). The ranked fix list of
-- outputs/claude-open-world-2026-11-14/MAP_GREYBOX_AUDIT_2026-12-09.md, section 5, built as grey blocks only: no art, so the
-- creator can judge silhouette, size and spacing before anything is modelled. Each fix stands beside the leg it serves and
-- is read from the leg's ends. Nothing here is a discovery, landmark or saved id, so removing a fix later leaves no player
-- data behind. OverworldService builds them through MapGreyboxBuild once the landmarks stand.
--
-- Boxes are { dx, dy, dz, sx, sy, sz, tilt? } in the fix's frame (CFrame.Angles(0, rad(Yaw), 0)): dy is the box centre
-- above the base, tilt degrees about the box's own X (shed scales, a slipped roof). The base is the lowest ground under the
-- fix's footprints less Sink, so nothing floats. A ground box (its bottom at the base) also keeps its height above the
-- highest ground under its own footprint, reaching down to the base, so a low step or wall on the uphill side still shows
-- (the 9 Dec Play check found 28 such boxes buried). Raised boxes (roofs, lintels, the beacon) move with the first box.

export type Box = { number }
export type Fix = {
	Id: string,
	Item: string, -- the report's fix (A1 ... C1)
	Region: string,
	Leg: string, -- the route edge it serves, A>B
	X: number,
	Z: number,
	Yaw: number,
	Sink: number,
	Tone: string, -- Stone, Dark (scorched or iron), Pale (snow, bone) or Grove (a forest canopy mass)
	Boxes: { Box },
	Straddles: boolean?, -- the road passes through it (a gate), so the road keep-out test skips it
	OnLandmark: boolean?, -- stands on a landmark (the summit beacon), not on open ground
	Note: string,
}

local MapGreybox = {}

MapGreybox.Enabled = true
MapGreybox.Tag = "AsuraMapGreybox"

local function fix(f: Fix): Fix
	return f
end

MapGreybox.Fixes = {
	-- A1: the Refuge > White Pass main leg ran 70 s with nothing to find. A pilgrim shelter and a bell cairn halfway, north
	-- of the road where the shelf looks back down to the frozen lake. The cairn (34) shows from both ends of the leg.
	fix({
		Id = "A1_PilgrimShelter", Item = "A1", Region = "Snowfields", Leg = "Altar_SnowRefuge>S5_WhitePass",
		X = -4478, Z = -6392, Yaw = 180, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 6, -7, 26, 12, 3 }, -- back wall
			{ -12, 5, 0, 3, 10, 14 }, { 12, 4, 0, 3, 8, 14 }, -- side walls, the east one broken low
			{ -2, 12.5, -1, 24, 2, 12, 12 }, -- the roof slab, slipped
			{ 22, 17, -4, 8, 34, 8 }, -- the bell cairn
			{ 22, 30, -4, 5, 5, 5 }, -- its bell
			{ 0, 0.5, 9, 30, 1, 6 }, -- the apron by the road
		},
		Note = "pilgrim shelter and bell cairn halfway up the White Pass road",
	}),
	-- A2: Glade > River Ravine, the first alternate a new player sees, 60 s with nothing on it. A mill at the leg's middle.
	fix({
		Id = "A2_RavineMill", Item = "A2", Region = "Forest", Leg = "Altar_MonasteryGate>F3_RiverRavine",
		X = -2690, Z = -2050, Yaw = 270, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 8, 0, 22, 16, 18 }, -- the mill house
			{ 0, 19, 0, 24, 6, 20 }, -- its roof block
			{ 13, 9, 0, 3, 18, 18 }, -- the wheel
			{ -6, 12, -12, 5, 24, 5 }, -- the chimney
			{ 18, 1, 14, 10, 2, 10 }, { 26, 1, 22, 8, 2, 8 }, -- the ford's stepping stones
		},
		Note = "water mill and ford on the River Ravine road",
	}),
	-- A3: Cistern > Dune Ruin, 58 s with nothing on it. A caravan wreck round a well at the midpoint, with one pillar of the
	-- ruin's colonnade carried here as the marker.
	fix({
		Id = "A3_CaravanWell", Item = "A3", Region = "AridBasin", Leg = "Altar_BasinCistern>B6_DuneRuin",
		X = -8700, Z = -1640, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 2, 0, 12, 4, 12 }, -- the well head
			{ 0, 8, 0, 2, 8, 12 }, -- its frame
			{ 16, 3, 6, 6, 5, 14, 18 }, -- the overturned wagon
			{ 10, 2, 16, 8, 4, 6 }, { 22, 1.5, -4, 5, 3, 5 }, -- spilled cargo
			{ -16, 13, -6, 6, 26, 6 }, -- the pillar
		},
		Note = "caravan wreck and well halfway to the Dune Ruin",
	}),
	-- A4 and B1: the Saltreach to Ashen Stair foothills (79 empty cells). A broken toll gate on the Kiln Works > Pass Foot
	-- road, the road passing between its towers, 70 tall so the Kiln Works and the Pass Foot both see it.
	fix({
		Id = "A4_TollFort", Item = "A4", Region = "AridBasin", Leg = "B3_KilnWorks>M1_PassFoot",
		X = -8474, Z = -4011, Yaw = 0, Sink = 2, Tone = "Stone", Straddles = true,
		Boxes = {
			{ -24, 35, 0, 16, 70, 16 }, { 24, 29, 0, 16, 58, 16 }, -- the gate towers, the east one fallen short
			{ 0, 44, 0, 34, 8, 10 }, -- the lintel over the road (clear height 40)
			{ -42, 9, 0, 20, 18, 6 }, { 40, 7, 0, 16, 14, 6 }, -- curtain wall stubs
			{ 30, 2, 14, 12, 4, 8 }, -- rubble off the fallen tower
		},
		Note = "broken toll gate across the Kiln Works to Pass Foot road",
	}),
	fix({
		Id = "B1_NorthRimShrine", Item = "A4", Region = "MountainAscent", Leg = "G4_NorthRim>M1_PassFoot",
		X = -7550, Z = -4228, Yaw = 180, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 3, 0, 24, 6, 24 }, -- the plinth
			{ 0, 20, 0, 12, 28, 12 }, -- the shrine tower
			{ 0, 38, 0, 16, 8, 16 }, -- its cap
			{ 18, 7, 10, 4, 14, 4 }, { -18, 6, 10, 4, 12, 4 }, -- pilgrim posts
		},
		Note = "a shrine tower halfway along the North Rim road, its destination",
	}),
	-- A5: Watchpost > White Pass, 47 s. A herdsman's byre south of the road at its middle.
	fix({
		Id = "A5_HerdsmanByre", Item = "A5", Region = "Snowfields", Leg = "S3_Watchpost>S5_WhitePass",
		X = -4460, Z = -6910, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 5, 0, 20, 10, 14 }, -- the byre
			{ 0, 11, 0, 22, 3, 16, 8 }, -- its sagging roof
			{ -18, 2, 6, 14, 4, 2 }, { -24, 2, -2, 2, 4, 16 }, -- the pen's walls
			{ 14, 9, 8, 3, 18, 3 }, -- a lantern post on the road side
		},
		Note = "herdsman's byre on the Watchpost to White Pass road",
	}),
	-- A5, the alternate's other half: Headwater Gorge > Watchpost sat at the 45 s line with its gap in the first half. A
	-- stone waymark and a woodcutter's lean-to at the gap's middle.
	fix({
		Id = "A5_GorgeWaymark", Item = "A5", Region = "Snowfields", Leg = "S1_HeadwaterGorge>S3_Watchpost",
		X = -2934, Z = -5818, Yaw = 30, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 13, 0, 7, 26, 7 }, -- the waymark
			{ 0, 27.5, 0, 10, 3, 4 }, -- its cross-stone
			{ 14, 4, -6, 14, 8, 10, 10 }, -- the lean-to
			{ 14, 1.5, 6, 10, 3, 4 }, -- the woodpile
		},
		Note = "waymark and lean-to on the Headwater Gorge to Watchpost road",
	}),
	-- A6: the Lake Margin > Headwater Gorge shortcut (45 s). Shore cairns pull the walk to the water's edge so the frozen lake is
	-- the sight. Moving the shortcut onto the shore is a route change (Overworld.Nodes), kept for after the creator sees these.
	fix({
		Id = "A6_ShoreCairnWest", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3920, Z = -5590, Yaw = 0, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 7, 0, 6, 14, 6 }, { 0, 15, 0, 3, 4, 3 }, { 5, 1.5, 3, 5, 3, 4 } },
		Note = "shore cairn, west third of the lake shortcut",
	}),
	fix({
		Id = "A6_ShoreCairnMid", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3600, Z = -5450, Yaw = 30, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 9, 0, 7, 18, 7 }, { 0, 19.5, 0, 4, 3, 4 }, { -6, 1.5, 4, 6, 3, 5 } },
		Note = "shore cairn, middle of the lake shortcut",
	}),
	fix({
		Id = "A6_ShoreCairnEast", Item = "A6", Region = "Snowfields", Leg = "S4_LakeMargin>S1_HeadwaterGorge",
		X = -3280, Z = -5310, Yaw = 60, Sink = 1, Tone = "Pale",
		Boxes = { { 0, 7, 0, 6, 14, 6 }, { 0, 15, 0, 3, 4, 3 } },
		Note = "shore cairn, east third of the lake shortcut",
	}),
	-- B3: the Storm glen (1,100 studs) shows nothing of the Wyrm before the face climb. Three signs along it: a shed scale,
	-- a scorched outcrop, then a wrecked camp near the glen's head.
	fix({
		Id = "B3_ShedScale", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6604, Z = -6870, Yaw = 20, Sink = 2, Tone = "Pale",
		Boxes = { { 0, 4, 0, 16, 2, 12, 28 }, { 7, 1.5, 5, 9, 1.5, 7, 12 } },
		Note = "a shed Wyrm scale on the glen floor",
	}),
	fix({
		Id = "B3_ScorchedRock", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6594, Z = -6970, Yaw = 0, Sink = 2, Tone = "Dark",
		Boxes = { { 0, 6, 0, 18, 12, 14 }, { 9, 3, 9, 10, 6, 8 }, { -8, 10, -2, 6, 8, 6 } },
		Note = "a scorched outcrop",
	}),
	fix({
		Id = "B3_WreckedCamp", Item = "B3", Region = "MountainAscent", Leg = "M6_StormTrail>M6_StormGlen",
		X = -6490, Z = -7175, Yaw = 300, Sink = 1.5, Tone = "Dark",
		Boxes = {
			{ 0, 3, 0, 12, 6, 10, 20 }, -- a collapsed tent
			{ 10, 1.5, -6, 4, 3, 4 }, { 13, 1.5, 4, 3, 3, 6 }, -- crates
			{ -10, 6, 6, 2, 12, 2 }, -- a standing pole
			{ -2, 0.5, 12, 8, 1, 8 }, -- the fire pit's char
		},
		Note = "a wrecked climbers' camp at the glen's head",
	}),
	-- C1: the Summit Temple (160) reads smaller than three mid-game landmarks. A beacon spire on its crown takes the skyline,
	-- the temple's top to about 280 above its base.
	fix({
		Id = "C1_SummitBeacon", Item = "C1", Region = "MountainAscent", Leg = "M4_ThousandSteps>Altar_ColosseumAntechamber",
		X = -7200, Z = -8100, Yaw = 0, Sink = 3, Tone = "Stone", OnLandmark = true,
		Boxes = {
			{ 0, 114, 0, 22, 56, 22 }, -- the beacon's base, from the flat roof (86 over the ground) round the temple's finial
			{ 0, 190, 0, 14, 96, 14 }, -- the spire
			{ 0, 246, 0, 22, 16, 22 }, -- the fire cage
			{ 0, 266, 0, 6, 24, 6 }, -- the finial
		},
		Note = "beacon spire on the Summit Temple's crown",
	}),
	-- B2: the Bellwood centre (area 2, 44 cells). The recheck found no forest dressing outside the Bellwood slice in the
	-- data (SliceDressing covers Glade > Bell Terrace only), so the area is bare in game too, not a counting gap. Grove masses
	-- (three canopy volumes each, 44 to 50 tall) stand where the planted forest would go, beside the roads that cross it.
	fix({
		Id = "B2_GroveRavineRoad", Item = "B2", Region = "Forest", Leg = "Altar_MonasteryGate>F3_RiverRavine",
		X = -2550, Z = -2210, Yaw = 0, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the River Ravine road's south bend",
	}),
	fix({
		Id = "B2_GroveBridgeWood", Item = "B2", Region = "Forest", Leg = "Altar_BellTerrace>Altar_BambooShrine",
		X = -2790, Z = -2620, Yaw = 47, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the wood by the rope bridge",
	}),
	fix({
		Id = "B2_GroveShrineEast", Item = "B2", Region = "Forest", Leg = "F3_RiverRavine>Altar_BambooShrine",
		X = -2480, Z = -3010, Yaw = 94, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, east of the Bamboo Shrine road",
	}),
	fix({
		Id = "B2_GroveCloisterRoad", Item = "B2", Region = "Forest", Leg = "Altar_BambooShrine>Altar_DesecratedCloister",
		X = -3020, Z = -3810, Yaw = 141, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the Cloister road's first mile",
	}),
	fix({
		Id = "B2_GroveGorgeRoad", Item = "B2", Region = "Forest", Leg = "Altar_BambooShrine>S1_HeadwaterGorge",
		X = -2630, Z = -3960, Yaw = 188, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the Gorge road leaving the shrine",
	}),
	fix({
		Id = "B2_GroveSnowline", Item = "B2", Region = "Snowfields", Leg = "Altar_BambooShrine>S1_HeadwaterGorge",
		X = -2700, Z = -4260, Yaw = 235, Sink = 2, Tone = "Grove",
		Boxes = { { 0, 25, 0, 34, 50, 34 }, { 30, 22, 14, 26, 44, 26 }, { -22, 23, 20, 24, 46, 24 } },
		Note = "grove mass, the snowline on the Gorge road",
	}),
	-- B5: Caravan Descent > Observatory Shelf (1,096, nothing on it). A caravan rest halfway, with a signal post the
	-- observatory's gate can see.
	fix({
		Id = "B5_CaravanRest", Item = "B5", Region = "GoldenRavine", Leg = "B1_CaravanDescent>G11_ObservatoryShelf",
		X = -7500, Z = -2470, Yaw = 270, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 4, 0, 28, 8, 20 }, -- the rest's walled yard
			{ -6, 10, -4, 14, 8, 10 }, -- its lodge
			{ 16, 15, 8, 4, 30, 4 }, -- the signal post
			{ 16, 31, 8, 8, 3, 3 }, -- its arm
			{ 4, 1.5, 14, 10, 3, 6 }, -- a cart
		},
		Note = "caravan rest halfway along the observatory road",
	}),
	-- D1 to D3 (orchestrator, 9 Dec, after the before/after): the three legs the fixes left just under the 45 s flag get one stop
	-- each, at the middle of their empty run, to bring them to about 20 s. D1: Far Side > Caravan Descent ran 40 s empty.
	fix({
		Id = "D1_FallenGuardian", Item = "D1", Region = "GoldenRavine", Leg = "G4_FarSide>B1_CaravanDescent",
		X = -7060, Z = -3010, Yaw = 135, Sink = 1.5, Tone = "Stone",
		Boxes = {
			{ 0, 3, 0, 16, 6, 16 }, -- the plinth
			{ 20, 4, 4, 24, 8, 10 }, -- the toppled body, lying beside it
			{ 36, 4, 10, 8, 8, 8 }, -- the head, rolled clear
			{ -6, 15, -8, 3, 30, 3 }, -- its spear, still standing in the plinth
		},
		Note = "a toppled guardian statue beside the road, its spear left standing",
	}),
	-- D2: Cistern > Canyon ran 41 s empty.
	fix({
		Id = "D2_WatchStump", Item = "D2", Region = "AridBasin", Leg = "Altar_BasinCistern>B5_Canyon",
		X = -8740, Z = -3400, Yaw = 0, Sink = 1.5, Tone = "Stone",
		Boxes = { { 0, 12, 0, 14, 24, 14 }, { 14, 4, 0, 8, 8, 12 }, { -12, 1.5, 8, 8, 3, 6 } },
		Note = "a ruined watch-tower stump with a herder's lean-to against it",
	}),
	-- D3: Headwater Gorge > Snow Refuge ran 44 s empty.
	fix({
		Id = "D3_FisherHut", Item = "D3", Region = "Snowfields", Leg = "S1_HeadwaterGorge>Altar_SnowRefuge",
		X = -3240, Z = -5710, Yaw = 0, Sink = 1.5, Tone = "Pale",
		Boxes = {
			{ 0, 5, 0, 14, 10, 12 }, -- the hut
			{ 14, 6, 0, 2, 12, 14 }, -- the drying rack
			{ -14, 2, 4, 6, 3, 16 }, -- an upturned boat
			{ 8, 13, 10, 2, 26, 2 }, -- the marker pole
		},
		Note = "a lake fisher's hut, rack and upturned boat",
	}),
}

-- Footprint corners of a box in world X, Z (CFrame.Angles(0, rad(Yaw), 0): x' = lx cos + lz sin, z' = -lx sin + lz cos).
function MapGreybox.corners(f: Fix, b: Box): { { number } }
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local out = {}
	for _, k in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 }, { 0, 0 } } do
		local lx, lz = b[1] + k[1] * b[4] / 2, b[3] + k[2] * b[6] / 2
		table.insert(out, { f.X + lx * c + lz * s, f.Z - lx * s + lz * c })
	end
	return out
end

-- The fix's base: the lowest ground under any of its footprints, less Sink.
function MapGreybox.base(f: Fix, heightAt: (number, number) -> number): number
	local lo = math.huge
	for _, b in f.Boxes do
		for _, p in MapGreybox.corners(f, b) do
			lo = math.min(lo, heightAt(p[1], p[2]))
		end
	end
	return lo - f.Sink
end

export type Placed = { X: number, Y: number, Z: number, Yaw: number, Tilt: number, SX: number, SY: number, SZ: number }

-- Terrain's drawn surface stands about 2 above heightAt (4-stud voxels; 1.5 to 2.7 at 14 points in Play, 9 Dec).
MapGreybox.Surface = 2

-- How far a box's lowest point stands over the base: its centre less its vertical half-extent, tilt included.
function MapGreybox.lift(b: Box): number
	local t = math.rad(b[7] or 0)
	return b[2] - (b[6] / 2 * math.abs(math.sin(t)) + b[5] / 2 * math.cos(t))
end

local function isGround(b: Box): boolean
	return MapGreybox.lift(b) <= 0.5 and (b[7] or 0) == 0
end

-- Every box of a fix in world terms: centre, yaw and tilt in degrees, size.
function MapGreybox.place(f: Fix, heightAt: (number, number) -> number): { Placed }
	local base = MapGreybox.base(f, heightAt)
	local c, s = math.cos(math.rad(f.Yaw)), math.sin(math.rad(f.Yaw))
	local function seat(b: Box): (number, number)
		-- a ground box's world bottom and top: from the base up to its height over its own highest ground
		local hi = -math.huge
		for _, p in MapGreybox.corners(f, b) do
			hi = math.max(hi, heightAt(p[1], p[2]))
		end
		local top = math.max(base + b[2] + b[5] / 2, hi + MapGreybox.Surface + math.max(b[2] + b[5] / 2 - f.Sink, 1))
		return base, top
	end
	local shift = 0
	local first = f.Boxes[1]
	if not f.OnLandmark and isGround(first) then
		local _, top = seat(first)
		shift = top - (base + first[2] + first[5] / 2)
	end
	local out = {}
	for _, b in f.Boxes do
		local y, sy = base + b[2] + shift, b[5]
		if not f.OnLandmark and isGround(b) then
			local lo, top = seat(b)
			y, sy = (lo + top) / 2, top - lo
		elseif not f.OnLandmark and (b[7] or 0) ~= 0 and MapGreybox.lift(b) <= 0.5 then
			-- a tilted slab on the ground (a shed scale): rests on the mean ground under its own footprint
			local sum, n = 0, 0
			for _, p in MapGreybox.corners(f, b) do
				sum += heightAt(p[1], p[2])
				n += 1
			end
			y = sum / n - f.Sink + b[2]
		end
		table.insert(out, {
			X = f.X + b[1] * c + b[3] * s, Y = y, Z = f.Z - b[1] * s + b[3] * c,
			Yaw = f.Yaw, Tilt = b[7] or 0, SX = b[4], SY = sy, SZ = b[6],
		})
	end
	return out
end

-- A7 (near-line main legs) is a check in the vantage renders, so it has no blocks here.
MapGreybox.Checks = { "A7" }

table.freeze(MapGreybox.Fixes)
return table.freeze(MapGreybox)
