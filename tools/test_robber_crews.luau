--!nonstrict
-- Run from the project root: python3 tools/lune_compat.py tools/test_robber_crews.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local World = require("../src/shared/WorldDefinitions")
local Overworld = require("../src/shared/Overworld")
local Biome = require("../src/shared/BiomeDressing")
local GraveCamp = require("../src/shared/GraveRobberCamp")
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")
local DamageShare = require("../src/shared/DamageShare")
local Vector3 = roblox.Vector3

local crewsPath = "src/shared/RobberCrews.luau"
local servicePath = "src/server/Services/RobberCrewService.luau"
local Crews = require("../src/shared/RobberCrews")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function read(path: string): string
	return (fs.readFile(path):gsub("\r\n", "\n"))
end
local function has(source: string, text: string): boolean
	return string.find(source, text, 1, true) ~= nil
end

-- A repeatable stand-in for Random: a 31-bit LCG, or a script of values.
local function lcg(seed: number)
	local state = seed
	local function nextUnit(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	return {
		NextNumber = function(_, a: number?, b: number?): number
			local u = nextUnit()
			if a and b then return a + u * (b - a) end
			return u
		end,
		NextInteger = function(_, a: number, b: number): number
			return a + math.floor(nextUnit() * (b - a + 1))
		end,
	}
end
local function scripted(numbers: { number }, integers: { number })
	local ni, ii = 0, 0
	return {
		NextNumber = function(_, a: number?, b: number?): number
			ni += 1
			local u = numbers[(ni - 1) % #numbers + 1]
			if a and b then return a + u * (b - a) end
			return u
		end,
		NextInteger = function(_, a: number, b: number): number
			ii += 1
			local v = integers[(ii - 1) % #integers + 1]
			return math.clamp(v, a, b)
		end,
	}
end

local digger = World.Mobs.GraveRobberDigger
local region = Crews.Regions.AridBasin

-------------------------------------------------------------------------------------------------
-- 1. The crew: existing M1-03 foe rows only
-------------------------------------------------------------------------------------------------
check("the crew foe is the M1-03 grave-robber digger", Crews.Foe == "GraveRobberDigger" and digger ~= nil)
check("the digger is a common foe: Dao, no Knots, no Reward, no signature",
	digger ~= nil and digger.Weapon == "Dao" and digger.Knots == nil and digger.Reward == nil and digger.Signatures == nil)
check("the crew is three foes, all the digger row", Crews.CrewSize == 3 and #Crews.Homes == 3)
for index, home in Crews.Homes do
	check("home " .. index .. " is a World.Mobs row", World.Mobs[home.Mob] ~= nil, home.Mob)
	check("home " .. index .. " has no boss-tier reward", World.Mobs[home.Mob] ~= nil and World.Mobs[home.Mob].Reward == nil)
end
check("a crew foe pays its row's Essence, under the 120 a kill guard ceiling", digger ~= nil and digger.Essence <= Crews.Drops.Ceiling, digger and digger.Essence)

-------------------------------------------------------------------------------------------------
-- 2. Sites: the region, the ground, and every keep-out list re-derived
-------------------------------------------------------------------------------------------------
local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end
local function normalYAt(x: number, z: number): number
	local hx = (Overworld.heightAt(x + 2, z) - Overworld.heightAt(x - 2, z)) / 4
	local hz = (Overworld.heightAt(x, z + 2) - Overworld.heightAt(x, z - 2)) / 4
	return 1 / math.sqrt(hx * hx + 1 + hz * hz)
end

check("AridBasin is the region of the M1-03 camp", region ~= nil and GraveCamp.Region == "AridBasin")
check("at least four sites per region, picked among them", region ~= nil and #region.Sites >= 4, region and #region.Sites)
check("the region's discovery is its own id", region ~= nil and region.Discovery == "RobberCrewTally_AridBasin")

-- Keep-out lists, as test_stair_deserters derives them.
local keep = { altar = {}, landmark = {}, poi = {}, encounter = {}, guard = {}, ring = {}, arena = {} }
for id, a in Overworld.Altars do table.insert(keep.altar, { Id = id, X = a.Placement.X, Z = a.Placement.Z }) end
for id, l in Overworld.Landmarks do table.insert(keep.landmark, { Id = id, X = l.Position.X, Z = l.Position.Z }) end
for _, p in Overworld.POIs do table.insert(keep.poi, { Id = p.Id, X = p.Position.X, Z = p.Position.Z }) end
for _, e in Overworld.EncounterSpots do
	table.insert(keep.encounter, { Id = e.Spawn, X = e.Placement.X, Z = e.Placement.Z, Reach = e.Radius })
end
for id, m in Overworld.Minibosses do
	table.insert(keep.guard, { Id = id, X = m.Placement.X, Z = m.Placement.Z, Reach = m.Radius })
	for _, crew in m.Crew or {} do
		table.insert(keep.guard, { Id = crew.Spawn, X = crew.Placement.X, Z = crew.Placement.Z, Reach = crew.Radius })
	end
end
table.insert(keep.guard, { Id = Overworld.Training.Spawn, X = Overworld.Training.Placement.X, Z = Overworld.Training.Placement.Z, Reach = Overworld.Training.Radius })
for id, r in Overworld.Rings do table.insert(keep.ring, { Id = id, X = r.X, Z = r.Z, Reach = 27 }) end
for id, ra in Overworld.ReservedArenas do
	table.insert(keep.arena, { Id = id, X = ra.Arena.Center.X, Z = ra.Arena.Center.Z, Reach = math.max(ra.Arena.Size.X, ra.Arena.Size.Z) / 2 })
end
for id, court in Overworld.Courts do
	table.insert(keep.arena, { Id = id, X = court.Arena.Center.X, Z = court.Arena.Center.Z, Reach = math.max(court.Arena.Size.X, court.Arena.Size.Z) / 2 })
end
local dressing = {}
for _, pl in Biome.plan("AridBasin").Placements do
	local piece = Biome.Pieces[pl.Piece]
	if piece and pl.X and pl.Z then
		table.insert(dressing, { Id = pl.Id or pl.Piece, X = pl.X, Z = pl.Z, Reach = piece.Radius * pl.Scale })
	end
end
check("the Saltreach dressing plan is read", #dressing > 100, #dressing)

local roads = Overworld.terrainData().Roads
local function roadDistance(x: number, z: number): number
	local best = math.huge
	for _, road in roads do
		for i = 1, #road.Points - 1 do
			local a, b = road.Points[i], road.Points[i + 1]
			local abx, abz = b[1] - a[1], b[2] - a[2]
			local len2 = abx * abx + abz * abz
			local t = if len2 > 0 then math.clamp(((x - a[1]) * abx + (z - a[2]) * abz) / len2, 0, 1) else 0
			best = math.min(best, dist(x, z, a[1] + abx * t, a[2] + abz * t))
		end
	end
	return best
end

local CAMP_REACH = 18 -- the camp's props reach about 14 studs from the centre; 18 leaves room to fight
local bounds = Overworld.Regions.AridBasin.Bounds
for _, site in region.Sites do
	local id = site.Id
	local frameYaw = Crews.yaw(site)
	check(id .. ": Y is heightAt", math.abs(Overworld.heightAt(site.X, site.Z) - site.Y) < 0.05, Overworld.heightAt(site.X, site.Z))
	check(id .. ": inside the AridBasin box with a 200 stud margin",
		math.abs(site.X - bounds.Center.X) <= bounds.Size.X / 2 - 200 and math.abs(site.Z - bounds.Center.Z) <= bounds.Size.Z / 2 - 200)
	check(id .. ": the road point is on a road centerline (within 3 studs)", roadDistance(site.Approach[1], site.Approach[2]) <= 3,
		roadDistance(site.Approach[1], site.Approach[2]))
	local roadHalf = Overworld.TerrainDef.Road.Half
	local roadGap = roadDistance(site.X, site.Z) - roadHalf
	for _, row in Crews.Props do
		local px, pz = Crews.toWorld(site, row.At[1], row.At[3])
		local size = row.Size
		local reach = math.sqrt(size[1]^2 + size[2]^2 + size[3]^2) / 2
		roadGap = math.min(roadGap, roadDistance(px, pz) - roadHalf - reach)
	end
	for _, home in Crews.homes(site) do
		roadGap = math.min(roadGap, roadDistance(home.X, home.Z) - roadHalf - home.Radius)
	end
	check(id .. ": camp props and foe homes clear the road edges by 20 studs", roadGap >= 20, roadGap)
	check(id .. ": the road is within 130 studs (the tracks are short)", dist(site.X, site.Z, site.Approach[1], site.Approach[2]) <= 130)
	check(id .. ": local -Z faces the road point", (function()
		local x, z = Crews.toWorld(site, 0, -10)
		return dist(x, z, site.Approach[1], site.Approach[2]) < dist(site.X, site.Z, site.Approach[1], site.Approach[2])
	end)())
	check(id .. ": the frame yaw is a finite angle", frameYaw == frameYaw and math.abs(frameYaw) <= 180)
	local function clear(label: string, threshold: number, items: { any })
		local worst, worstId = math.huge, ""
		for _, item in items do
			local d = dist(site.X, site.Z, item.X, item.Z) - (item.Reach or 0) - CAMP_REACH
			if d < worst then worst, worstId = d, item.Id end
		end
		check(string.format("%s: clear of %s (>= %d studs, nearest %s)", id, label, threshold, worstId), worst >= threshold, worst)
	end
	clear("every altar", 150, keep.altar)
	clear("every landmark", 250, keep.landmark)
	clear("every POI", 100, keep.poi)
	clear("every ordinary encounter", 140, keep.encounter)
	clear("every guard and crew (M1-03, M1-04, M1-05 included)", 160, keep.guard)
	clear("every PvP ring", 100, keep.ring)
	clear("every boss arena and court", 80, keep.arena)
	clear("every placed dressing piece", 12, dressing)
	check(id .. ": 300 studs from the M1-03 dig camp", dist(site.X, site.Z, GraveCamp.Frame.X, GraveCamp.Frame.Z) >= 300)
	-- Ground under every prop and home.
	local worst = 0
	for _, row in Crews.Props do
		local x, z = Crews.toWorld(site, row.At[1], row.At[3])
		worst = math.max(worst, math.abs(Overworld.heightAt(x, z) - site.Y))
	end
	check(id .. ": the ground under every camp prop is within 2.5 studs of the frame (the service seats each prop on its own ground)", worst <= 2.5, worst)
	for index, home in Crews.homes(site) do
		check(string.format("%s: home %d stands on ground within 1.6 studs, slope normal >= 0.85", id, index),
			math.abs(Overworld.heightAt(home.X, home.Z) - site.Y) <= 1.6 and normalYAt(home.X, home.Z) >= 0.85)
		for _, row in Crews.Props do
			if row.Solid then
				local px, pz = Crews.toWorld(site, row.At[1], row.At[3])
				local reach = math.max(row.Size[1], row.Size[3]) / 2
				if row.Shape == "Ball" then reach = row.Size[1] / 2 end
				local d = dist(home.X, home.Z, px, pz) - reach - home.Radius
				if d < 2 then
					check(string.format("%s: home %d keeps clear of solid %s", id, index, row.Name), false, d)
				end
			end
		end
	end
	check(id .. ": the centre is not on a slope (normal >= 0.9)", normalYAt(site.X, site.Z) >= 0.9, normalYAt(site.X, site.Z))
	-- Tracks run from the road to the camp over walkable ground.
	local stations = Crews.stations(site)
	check(id .. ": three track stations, one of each kind", #stations == 3 and stations[1].Kind == "Spade" and stations[2].Kind == "Sack" and stations[3].Kind == "Oil")
	local prior = -1
	for _, station in stations do
		local toRoad = dist(station.X, station.Z, site.Approach[1], site.Approach[2])
		check(id .. ": station " .. station.Kind .. " lies farther from the road than the one before", toRoad > prior)
		prior = toRoad
		check(id .. ": station " .. station.Kind .. " is walkable ground (normal >= 0.7)", normalYAt(station.X, station.Z) >= 0.7)
		check(id .. ": station " .. station.Kind .. " is outside the camp's fighting ground", dist(station.X, station.Z, site.X, site.Z) >= 16)
	end
end
-- Sites keep apart so a crew's wait or fight never overlaps another's camp.
for i, a in region.Sites do
	for j = i + 1, #region.Sites do
		local b = region.Sites[j]
		check(a.Id .. " and " .. b.Id .. " are 350 studs apart", dist(a.X, a.Z, b.X, b.Z) >= 350, dist(a.X, a.Z, b.X, b.Z))
	end
end

-------------------------------------------------------------------------------------------------
-- 3. The camp: parts, lights, sounds, no Neon, no particles
-------------------------------------------------------------------------------------------------
local glows, neon = 0, 0
local materials: { [string]: boolean } = {}
for _, name in { "Sandstone", "Sand", "Fabric", "Metal", "Wood", "WoodPlanks", "Rock", "Slate", "Basalt", "Salt", "SmoothPlastic" } do materials[name] = true end
for _, row in Crews.Props do
	if row.Material == "Neon" then neon += 1 end
	if row.Name == Crews.Light.On then glows += 1 end
	check("prop " .. row.Name .. " has a valid colour key", Crews.Colors[row.Color] ~= nil, row.Color)
	check("prop " .. row.Name .. " has three positive size values", #row.Size == 3 and row.Size[1] > 0 and row.Size[2] > 0 and row.Size[3] > 0)
end
for _, rows in Crews.TrackProps do
	for _, row in rows do
		if row.Material == "Neon" then neon += 1 end
	end
end
check("every prop material is one the M1-03 to M1-05 camps already use", (function()
	for _, row in Crews.Props do
		if not materials[row.Material] then return false end
	end
	for _, props in Crews.TrackProps do
		for _, row in props do if not materials[row.Material] then return false end end
	end
	return true
end)())
check("the part count (camp + three stations) is at most 60", Crews.partCount() <= 60, Crews.partCount())
check("the budget constants say 60 parts, one light, one sound", Crews.MaxParts == 60 and Crews.MaxLights == 1 and Crews.MaxSounds == 1)
check("no Neon in the camp or the tracks", neon == 0)
check("exactly one lamp glow part carries the steady light", glows == 1 and Crews.Light.On == "LampGlow" and Crews.Light.Brightness <= 1)
check("one sound, a quiet short-reach loop", Crews.Sound.Volume <= 0.3 and Crews.Sound.Reach <= 50)
check("the tally board is a prop the prompt can sit on", (function()
	for _, row in Crews.Props do if row.Name == Crews.Prompt then return true end end
	return false
end)())

-------------------------------------------------------------------------------------------------
-- 4. Spawn limits (injected clock and RNG)
-------------------------------------------------------------------------------------------------
local function ctxFor(online: number, nearest: (number, number) -> number, ready: (string) -> boolean): any
	return { Online = online, Ready = ready, Nearest = nearest }
end
local FAR = function() return math.huge end
local YES = function() return true end

check("the interval is 6 to 10 minutes", Crews.Interval.Min == 360 and Crews.Interval.Max == 600)

do
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0, 0, 1, 1, 1 }, { 1 }), 0)
	local far, near = ctxFor(1, FAR, YES), ctxFor(1, function() return 50 end, YES)
	sched:step(360, far)
	local first = sched:step(460, near)[1]
	check("the clock raises the first crew after the lead was picked", first and first.Kind == "Raise")
	if first and first.Kind == "Raise" then sched:markRaised(first.Crew, 460) end
	sched:step(461, far)
	sched:step(461 + Crews.Grace, far)
	check("the region stays empty until six minutes after the first Raise", #sched:step(819, far) == 0)
	local secondLead = sched:step(820, far)[1]
	local second = sched:step(900, near)[1]
	check("at six minutes a new lead is eligible and raises on approach",
		secondLead and secondLead.Kind == "Pick" and second and second.Kind == "Raise" and second.Crew == secondLead.Crew)
	if second and second.Kind == "Raise" then sched:markRaised(second.Crew, 900) end
	sched:step(901, far)
	sched:step(901 + Crews.Grace, far)
	check("a maximum roll stays ineligible one second before ten minutes", #sched:step(1499, far) == 0)
	local thirdLead = sched:step(1500, far)[1]
	local third = sched:step(1501, near)[1]
	check("a maximum roll becomes eligible at ten minutes and still raises on approach",
		thirdLead and thirdLead.Kind == "Pick" and third and third.Kind == "Raise" and third.Crew == thirdLead.Crew)
	if third and third.Kind == "Raise" then sched:markRaised(third.Crew, 1501) end
	check("an active crew still owns the region at the ten-minute deadline",
		#sched:step(2101, near) == 0 and third and sched:live("AridBasin") == third.Crew)
	sched:step(2101, far)
	sched:step(2101 + Crews.Grace, far)
	local missed = sched:step(2147, far)[1]
	check("the next lead is already eligible after a crew outlasts its maximum cooldown", missed and missed.Kind == "Pick")
	local expiredAt = 2147 + Crews.WaitMax
	sched:step(expiredAt, far)
	local replacement = sched:step(expiredAt + 1, far)[1]
	check("an unvisited lead expiring does not restart the cooldown from the previous Raise",
		replacement and replacement.Kind == "Pick" and missed and replacement.Crew ~= missed.Crew)
end

do
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 1 }, { 1 }), 0)
	check("an injected maximum roll is due at ten minutes", sched:nextAt("AridBasin") == 600)
	check("maximum roll waits through second 599", #sched:step(599, ctxFor(1, FAR, YES)) == 0)
	check("maximum roll allows a pick at second 600", #sched:step(600, ctxFor(1, FAR, YES)) == 1)
end

do -- the first crew waits a rolled interval from server start, never at boot
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 1000)
	check("the first pick is not due before 6 minutes after start", sched:nextAt("AridBasin") == 1000 + Crews.Interval.Min)
	check("no pick at boot", #sched:step(1000, ctxFor(1, FAR, YES)) == 0)
	check("no pick one second before the interval", #sched:step(1000 + 359, ctxFor(1, FAR, YES)) == 0)
	check("no pick with an empty server", #sched:step(1000 + 400, ctxFor(0, FAR, YES)) == 0)
	check("no pick while the region's ground is unwritten", #sched:step(1000 + 400, ctxFor(1, FAR, function() return false end)) == 0)
	local events = sched:step(1000 + 400, ctxFor(1, FAR, YES))
	check("a crew is picked once the interval has passed with a player online and the ground ready", #events == 1 and events[1].Kind == "Pick")
	check("the pick names a site of the region", events[1] and events[1].Crew.Site.Id == region.Sites[1].Id and events[1].Crew.State == "Waiting")
	check("the crew starts with no earners, no buyers", events[1] and next(events[1].Crew.Earners) == nil and next(events[1].Crew.Buyers) == nil)
	check("picking a lead without spawning does not reset eligibility", sched:nextAt("AridBasin") == 1000 + Crews.Interval.Min)
	check("a second step the same second picks nothing (one crew per region)", #sched:step(1000 + 400, ctxFor(1, FAR, YES)) == 0)
	check("still one live crew far later (it waits, then is called off)", sched:live("AridBasin") ~= nil)
end

do -- never a pick on a player, never the same site twice in a row, the server's own choice
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	local nearFirst = function(x: number, z: number): number
		if x == region.Sites[1].X and z == region.Sites[1].Z then return 50 end
		return math.huge
	end
	local events = sched:step(400, ctxFor(1, nearFirst, YES))
	check("a site with a player within the raise range is not picked", events[1] and events[1].Crew.Site.Id == region.Sites[2].Id, events[1] and events[1].Crew.Site.Id)
	local allNear = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	check("no pick when a player is near every site", #allNear:step(400, ctxFor(1, function() return 50 end, YES)) == 0)
	check("the pick waits (not lost) until a site is free", #allNear:step(401, ctxFor(1, FAR, YES)) == 1)
	-- Never repeat: run many picks.
	local rng = lcg(7)
	local seen = Crews.newScheduler(Crews.Regions, rng, 0)
	local lastSite
	local repeated = false
	local now = 0
	for _ = 1, 40 do
		now += 700
		local ev = seen:step(now, ctxFor(1, FAR, YES))
		for _, e in ev do
			if e.Kind == "Pick" then
				if lastSite == e.Crew.Site.Id then repeated = true end
				lastSite = e.Crew.Site.Id
			end
		end
		now += 500 -- the crew is called off after WaitMax (480)
		seen:step(now, ctxFor(1, FAR, YES))
	end
	check("the same site is never picked twice in a row", not repeated)
end

for _, seed in { 1, 2, 3, 4, 5 } do -- a long simulation: spacing, one live crew, per region
	local distant = {}
	for _, site in region.Sites do
		local moved = table.clone(site)
		moved.X += 30000
		table.insert(distant, moved)
	end
	local twoRegions = { AridBasin = region, Frozen = {
		Id = "Frozen", Name = "the Frostmere", Discovery = "RobberCrewTally_Frozen", Lore = region.Lore, Sites = distant } }
	local sched = Crews.newScheduler(twoRegions, lcg(seed), 0)
	local picks: { [string]: { number } } = { AridBasin = {}, Frozen = {} }
	local now = 0
	local visitor = false
	while now < 3 * 3600 do
		now += 5
		-- A visitor arrives 60 s after a pick in AridBasin only, and stays for 200 s (long enough to raise and leave).
		local nearest = function(x: number, z: number): number
			local crew = sched:live("AridBasin")
			if visitor and crew and x == crew.Site.X and z == crew.Site.Z then return 100 end
			return math.huge
		end
		visitor = (function()
			local crew = sched:live("AridBasin")
			return crew ~= nil and now - crew.PickedAt >= 60 and now - crew.PickedAt <= 260
		end)()
		for _, event in sched:step(now, ctxFor(1, nearest, YES)) do
			if event.Kind == "Pick" then table.insert(picks[event.Region], now) end
			if event.Kind == "Raise" then sched:markRaised(event.Crew, now) end
		end
	end
	for id, times in picks do
		local minGap, maxGap = math.huge, 0
		for i = 2, #times do
			minGap = math.min(minGap, times[i] - times[i - 1])
			maxGap = math.max(maxGap, times[i] - times[i - 1])
		end
		check(string.format("seed %d %s: crews appeared (>= 8 in 3 hours)", seed, id), #times >= 8, #times)
		check(string.format("seed %d %s: at least 6 minutes between spawns (min gap %.0f)", seed, id, minGap), #times < 2 or minGap >= 360 - 0.001, minGap)
		check(string.format("seed %d %s: picks respect the interval plus time to raise (max gap %.0f)", seed, id, maxGap),
			#times < 2 or maxGap <= 600 + 60 + 5, maxGap)
	end
end

do -- two regions never share a slot; each holds at most one
	local twoRegions = { AridBasin = region, Frozen = {
		Id = "Frozen", Name = "the Frostmere", Discovery = "RobberCrewTally_Frozen", Lore = region.Lore, Sites = region.Sites } }
	local sched = Crews.newScheduler(twoRegions, scripted({ 0 }, { 1 }), 0)
	local events = sched:step(400, ctxFor(1, FAR, YES))
	local byRegion = {}
	for _, e in events do byRegion[e.Region] = (byRegion[e.Region] or 0) + 1 end
	check("each region picks its own crew, one apiece", byRegion.AridBasin == 1 and byRegion.Frozen == 1)
	check("the second step adds none", #sched:step(401, ctxFor(1, FAR, YES)) == 0)
	local onlyOne = Crews.newScheduler(twoRegions, scripted({ 0 }, { 1 }), 0)
	local readyOnlyAr = function(id: string): boolean return id == "AridBasin" end
	local ev = onlyOne:step(400, ctxFor(1, FAR, readyOnlyAr))
	check("a region whose ground is not ready picks nothing while the other does", #ev == 1 and ev[1].Region == "AridBasin")
end

-------------------------------------------------------------------------------------------------
-- 5. Despawn out of range, expiry, and clearing
-------------------------------------------------------------------------------------------------
do
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	local site
	local pickAt = 400
	sched:step(pickAt, ctxFor(1, FAR, YES))
	local crew = sched:live("AridBasin")
	site = crew.Site
	local function nearAt(distance: number)
		return function(x: number, z: number): number
			if x == site.X and z == site.Z then return distance end
			return math.huge
		end
	end
	check("a picked crew stays down while nobody is within the raise range", crew.State == "Waiting" and crew.RaisedAt == nil)
	local ev = sched:step(pickAt + 10, ctxFor(1, nearAt(Crews.Activate + 1), YES))
	check("a player just outside the raise range raises nothing", #ev == 0 and crew.State == "Waiting")
	ev = sched:step(pickAt + 20, ctxFor(1, nearAt(Crews.Activate), YES))
	check("a player inside the raise range raises the camp", #ev == 1 and ev[1].Kind == "Raise" and crew.State == "Raised")
	sched:markRaised(crew, pickAt + 20)
	check("cooldown counts from spawn, not the site pick", sched:nextAt("AridBasin") == pickAt + 20 + Crews.Interval.Min)
	-- Walk to the leave edge: between Activate and Leave nothing happens (no flapping).
	ev = sched:step(pickAt + 30, ctxFor(1, nearAt(Crews.Leave - 1), YES))
	check("between the raise and leave ranges the camp stays", #ev == 0 and crew.State == "Raised" and crew.EmptySince == nil)
	ev = sched:step(pickAt + 40, ctxFor(1, nearAt(Crews.Leave + 1), YES))
	check("out of range starts the grace, nothing despawns yet", #ev == 0 and crew.EmptySince == pickAt + 40)
	ev = sched:step(pickAt + 40 + Crews.Grace - 1, ctxFor(1, nearAt(Crews.Leave + 1), YES))
	check("one second before the grace ends it still stands", #ev == 0 and sched:live("AridBasin") == crew)
	ev = sched:step(pickAt + 60, ctxFor(1, nearAt(Crews.Leave - 5), YES))
	check("walking back within the leave range resets the grace", #ev == 0 and crew.EmptySince == nil)
	ev = sched:step(pickAt + 70, ctxFor(1, nearAt(Crews.Leave + 1), YES))
	ev = sched:step(pickAt + 70 + Crews.Grace, ctxFor(1, nearAt(Crews.Leave + 1), YES))
	check("a full grace out of range despawns the crew", #ev == 1 and ev[1].Kind == "Despawn" and sched:live("AridBasin") == nil)
	check("despawning does not bring the next crew forward (no respawn before the interval)", sched:nextAt("AridBasin") >= pickAt + Crews.Interval.Min)
	ev = sched:step(pickAt + 70 + Crews.Grace + 5, ctxFor(1, FAR, YES))
	check("no respawn straight after a despawn", #ev == 0)
	ev = sched:step(sched:nextAt("AridBasin") - 1, ctxFor(1, FAR, YES))
	check("no respawn one second before the next interval ends", #ev == 0)
	ev = sched:step(sched:nextAt("AridBasin"), ctxFor(1, FAR, YES))
	check("the next crew comes when the interval ends", #ev == 1 and ev[1].Kind == "Pick")
end

do -- a sold camp that everybody leaves stands until its buyer's waiting time is over, and no longer
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	sched:step(400, ctxFor(1, FAR, YES))
	local crew = sched:live("AridBasin")
	sched:step(410, ctxFor(1, function() return 0 end, YES))
	crew.Buyers[7], crew.PickedAt = true, 420
	sched:step(430, ctxFor(1, FAR, YES))
	check("a sold camp stands one second before its buyer's time is over", #sched:step(420 + Crews.WaitMax - 1, ctxFor(1, FAR, YES)) == 0 and sched:live("AridBasin") == crew)
	local ev = sched:step(420 + Crews.WaitMax, ctxFor(1, FAR, YES))
	check("then it is taken down", #ev >= 1 and ev[1].Kind == "Despawn")
end

do -- a picked crew nobody visits is called off
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	sched:step(400, ctxFor(1, FAR, YES))
	check("a picked, unvisited crew stands inside WaitMax", #sched:step(400 + Crews.WaitMax - 1, ctxFor(1, FAR, YES)) == 0)
	local ev = sched:step(400 + Crews.WaitMax, ctxFor(1, FAR, YES))
	check("a picked crew nobody came near is called off after WaitMax", #ev >= 1 and ev[1].Kind == "Expire" and sched:live("AridBasin") == nil)
end

do -- a defeated crew: cleared state, the camp stands for the tally board, then goes
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	sched:step(400, ctxFor(1, FAR, YES))
	local crew = sched:live("AridBasin")
	local near = function() return 50 end
	sched:step(410, ctxFor(1, near, YES))
	sched:markRaised(crew, 410)
	crew.Foes = { RC_a = 1, RC_b = 2, RC_c = 3 }
	check("the first fallen foe does not clear the crew", sched:foeDown("AridBasin", "RC_a", { 11 }, 420) == false and crew.State == "Raised")
	check("a foe that is not the crew's is ignored", sched:foeDown("AridBasin", "RC_other", { 12 }, 421) == false and crew.Earners[12] == nil)
	check("the same foe falling twice cannot add an earner", sched:foeDown("AridBasin", "RC_a", { 99 }, 422) == false and not crew.Earners[99])
	check("the second fallen foe does not clear it", sched:foeDown("AridBasin", "RC_b", { 11, 22 }, 430) == false)
	check("the last fallen foe clears it, once", sched:foeDown("AridBasin", "RC_c", { 22 }, 440) == true and crew.State == "Cleared")
	check("earners are everyone who earned any crew foe", crew.Earners[11] == true and crew.Earners[22] == true and crew.Earners[33] == nil)
	check("a cleared crew's camp stands while a player is near", #sched:step(445, ctxFor(1, near, YES)) == 0 and sched:live("AridBasin") == crew)
	local ev = sched:step(440 + Crews.ClearedLife, ctxFor(1, near, YES))
	check("a cleared camp is taken down after ClearedLife", #ev == 1 and ev[1].Kind == "Clear" and sched:live("AridBasin") == nil)
	check("a defeated crew does not bring the next forward", sched:nextAt("AridBasin") >= 400 + Crews.Interval.Min)
end

do -- a cleared camp goes sooner when everyone has left
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	sched:step(400, ctxFor(1, FAR, YES))
	local crew = sched:live("AridBasin")
	sched:step(410, ctxFor(1, function() return 50 end, YES))
	crew.Foes = { a = 1, b = 2, c = 3 }
	sched:foeDown("AridBasin", "a", {}, 420)
	sched:foeDown("AridBasin", "b", {}, 420)
	sched:foeDown("AridBasin", "c", {}, 420)
	sched:step(430, ctxFor(1, FAR, YES))
	local ev = sched:step(430 + Crews.Grace, ctxFor(1, FAR, YES))
	check("a cleared camp nobody is near is taken down after the grace", #ev == 1 and ev[1].Kind == "Clear")
end

-------------------------------------------------------------------------------------------------
-- 6. Per-player drops
-------------------------------------------------------------------------------------------------
do
	local rng = scripted({ 0 }, { 20, 1, 34, 2, 24, 1 })
	local drops = Crews.rollDrops(rng, { [31] = true, [7] = true, [99] = false })
	check("only players who earned a crew kill are rolled for", drops[31] ~= nil and drops[7] ~= nil and drops[99] == nil)
	check("a player with no earned kill gets nothing", Crews.rollDrops(rng, {}) ~= nil and next(Crews.rollDrops(rng, {})) == nil)
	check("rolls go in ascending id, each player drawing their own values (7 first)",
		drops[7].Essence == 20 and drops[7].Ore == 1 and drops[31].Essence == 34 and drops[31].Ore == 2, drops[7].Essence)
	check("each player's roll differs from the other's here (independent draws)", drops[7].Essence ~= drops[31].Essence)
	for seed = 1, 200 do
		local d = Crews.rollDrops(lcg(seed), { [1] = true, [2] = true, [3] = true })
		for userId, drop in d do
			if drop.Essence < Crews.Drops.Essence.Min or drop.Essence > Crews.Drops.Essence.Max or drop.Ore < Crews.Drops.Ore.Min
				or drop.Ore > Crews.Drops.Ore.Max then
				check("a roll stays in its range", false, drop.Essence .. "/" .. drop.Ore)
			end
		end
	end
	check("the roll stays well below the miniboss reward", Crews.Drops.Essence.Max < World.Mobs.GraveRobberCaptain.Reward.Essence)
	check("the crew's Essence is a little: at most 40, under the 120 a kill ceiling and the miniboss base 400",
		Crews.Drops.Essence.Max <= 40 and Crews.Drops.Essence.Max < Crews.Drops.Ceiling and Crews.Drops.Essence.Max < World.Mobs.GraveRobberCaptain.Reward.Essence)
	check("a rolled drop contains only Essence and ore", (function()
		for _, drop in Crews.rollDrops(lcg(3), { [1] = true }) do
			for key in drop do
				if key ~= "Essence" and key ~= "Ore" then return false end
			end
		end
		return true
	end)())
	-- Bank the roll the way a kill does.
	local session = { Unbanked = 5, PendingOre = 1 }
	Crews.applyDrop(session, { Essence = 15, Ore = 2 })
	check("a roll banks into Unbanked and PendingOre like a kill", session.Unbanked == 20 and session.PendingOre == 3)
	local capped = { Unbanked = Crews.MaxSafe - 3, PendingOre = Crews.MaxSafe }
	Crews.applyDrop(capped, { Essence = 15, Ore = 2 })
	check("banking caps at the safe integer", capped.Unbanked == Crews.MaxSafe and capped.PendingOre == Crews.MaxSafe)
end

-------------------------------------------------------------------------------------------------
-- 7. The rumour: price, validation, one sale for each player and crew
-------------------------------------------------------------------------------------------------
check("the price is 80 Essence (a Spirit Iron Ore is 80 at the Hermit; one kill of a crew foe is 80)", Crews.Price == 80)
check("the price sits in the 60 to 120 band", Crews.Price >= 60 and Crews.Price <= 120)

do
	local A, B = 2301, 2302
	local data: { [string]: any } = {}
	local db = { UpdateAsync = function(_self: any, key: string, fn: (any) -> any): any
		local updated = fn(Store.Copy(data[key])); if updated then data[key] = Store.Copy(updated) end; return Store.Copy(updated)
	end }
	local store = Store.new(db, Profiles, { owner = "robbercrews", now = function() return 1000 end, wait = function() end, attempts = 1, leaseSeconds = 180 })
	assert(store:Load(A))
	assert(store:Load(B))
	store:Transaction(A, function(p) p.qiEssence = 200 end)
	store:Transaction(B, function(p) p.qiEssence = 79 end)
	local before = store:Souls(A).essence
	local ok = store:Transaction(A, function(p) Crews.chargeRumour(p) end)
	check("the profile transaction takes the price", ok == true and store:Souls(A).essence == before - 80, store:Souls(A).essence)
	local stored = store:Souls(B).essence
	local okB = store:Transaction(B, function(p) Crews.chargeRumour(p) end)
	check("one Essence short refuses and charges nothing", okB == false and store:Souls(B).essence == stored)
	store:Transaction(B, function(p) p.qiEssence = 80 end)
	check("exactly the price is enough", store:Transaction(B, function(p) Crews.chargeRumour(p) end) == true and store:Souls(B).essence == 0)
	check("the rumour writes no story flag", next(store:Souls(A).world.story or {}) == nil, next(store:Souls(A).world.story or {}))
end

do
	local sched = Crews.newScheduler(Crews.Regions, scripted({ 0 }, { 1 }), 0)
	local none, why = Crews.canBuy(sched:live("AridBasin"), 1)
	check("no crew: nothing for sale and no charge", none == false and why == Crews.Lines.None)
	sched:step(400, ctxFor(1, FAR, YES))
	local crew = sched:live("AridBasin")
	check("a picked crew is for sale", Crews.canBuy(crew, 1) == true)
	crew.Buyers[1] = true
	local again, line = Crews.canBuy(crew, 1)
	check("the same player is not sold the same crew twice", again == false and line == Crews.Lines.Known)
	check("another player may still buy it", Crews.canBuy(crew, 2) == true)
	crew.State = "Cleared"
	local gone, goneLine = Crews.canBuy(crew, 3)
	check("a defeated crew is not for sale", gone == false and goneLine == Crews.Lines.Gone)
end

do -- the text
	local site = region.Sites[1]
	local text = Crews.rumourText(region, site)
	check("the rumour names the place, the region and a bearing and distance", has(text, "Canyon Tomb") and has(text, "the Saltreach") and has(text, "studs"), text)
	check("the rumour mentions the three tracks", has(text, "Spade") or has(text, "spade"))
	check("the rumour has no gore words", not string.find(string.lower(text), "blood") and not string.find(string.lower(text), "corpse") and not string.find(string.lower(text), "gore"))
	check("the lore line is short and has no gore", #region.Lore.Text < 260 and not string.find(string.lower(region.Lore.Text), "blood"))
	check("the directions to the road agree with the world map compass", has(text, "275 studs west and 375 studs south"))
	for _, s in region.Sites do
		check(s.Id .. ": the named reference is within 1500 studs", dist(s.X, s.Z, s.Ref.X, s.Ref.Z) <= 1500, dist(s.X, s.Z, s.Ref.X, s.Ref.Z))
	end
end

-------------------------------------------------------------------------------------------------
-- 8. Wiring: the Hermit's choice, DialogueService, WorldService, project mapping, no forbidden edits
-------------------------------------------------------------------------------------------------
local Catalog = require("../src/shared/NarrativeCatalog")
local Rules = require("../src/shared/DialogueRules")
local hermit = Catalog.NPCs.Hermit
local rumourChoice
for _, choice in hermit.Nodes.Weakness.Choices do if choice.Action == "CrewRumour" then rumourChoice = choice end end
check("the Hermit's Weakness reply offers the rumour as a CrewRumour action", rumourChoice ~= nil)
check("the choice's label states the price", rumourChoice ~= nil and has(rumourChoice.Label, tostring(Crews.Price)), rumourChoice and rumourChoice.Label)
check("the choice leads to a node that exists", rumourChoice ~= nil and hermit.Nodes[rumourChoice.Next] ~= nil)
check("both greetings keep their choices (the protected progression suite pins their order)", (function()
	for _, node in { hermit.Nodes.Greeting, hermit.Nodes.GreetingBells } do
		for _, choice in node.Choices do if choice.Action == "CrewRumour" then return false end end
	end
	return #hermit.Nodes.Greeting.Choices == 3 and #hermit.Nodes.GreetingBells.Choices == 4
end)())
check("the dialogue rules resolve the choice by index", rumourChoice ~= nil and (function()
	for index, choice in hermit.Nodes.Weakness.Choices do
		if choice == rumourChoice then
			local resolved = Rules.choose("Hermit", "Weakness", index)
			return resolved ~= nil and resolved.Action == "CrewRumour"
		end
	end
	return false
end)())
check("the Weakness reply keeps a way back", (function() for _, c in hermit.Nodes.Weakness.Choices do if c.Next == "Greeting" then return true end end return false end)())
local rumourNode = rumourChoice and hermit.Nodes[rumourChoice.Next]
check("the answer node is short plain text with a way back", rumourNode ~= nil and #rumourNode.Text <= 220 and #rumourNode.Choices >= 1)

-- STRUCTURAL: these checks read source strings for wiring and API conventions.
local dialogue = read("src/server/Services/DialogueService.luau")
local actions = read("src/server/Services/DialogueActions.luau")
local world = read("src/server/Services/WorldService.luau")
local project = read("default.project.json")
check("DialogueService dispatches CrewRumour under a valid-session check",
	has(dialogue, 'choice.Action=="CrewRumour"') and has(dialogue, "Actions.choose") and has(actions, "Actions.rumour(player,npc,valid)"))
check("DialogueActions.rumour validates before, and again inside, the profile transaction",
	has(actions, "function Actions.rumour") and has(actions, "quote.Charge(p)") and has(actions, "Persistence.Transaction"))
check("the rumour is bought only through the server's handler (no client-supplied crew, site or price)",
	has(actions, "rumourHandler") and not has(dialogue, "p.price") and not has(dialogue, "p.site"))
check("default.project.json maps RobberCrews", has(project, '"RobberCrews": {\n            "$path": "src/shared/RobberCrews.luau"'))
check("default.project.json maps RobberCrewService", has(project, '"RobberCrewService": {\n            "$path": "src/server/Services/RobberCrewService.luau"'))
check("WorldService starts RobberCrewService in a pcall and stops it on destroy",
	has(world, 'FindFirstChild("RobberCrewService")') and has(world, "Robber crew startup failed"))
check("WorldService exposes GrantCrewDrop (the banking path of a kill)", has(world, "function WorldService.GrantCrewDrop"))
check("Bootstrap does not wire RobberCrewService", not has(read("src/server/Bootstrap.server.luau"), "RobberCrewService"))
check("the save schema stays at version 4", has(read("src/shared/ProfileSchema.luau"), "local CURRENT_SCHEMA_VERSION = 4\n"))

local newSources = { read(crewsPath), read(servicePath) }
for _, source in newSources do
	check("no deprecated wait/spawn/delay or BodyMovers in the new sources",
		not string.find(source, "[^%.%w_:]wait%(") and not string.find(source, "[^%.%w_:]spawn%(") and not string.find(source, "[^%.%w_:]delay%(")
		and not has(source, "BodyVelocity") and not has(source, "BodyGyro") and not has(source, "FindPartOnRay"))
end

do
	local service = read(servicePath)
	check("the service builds one Atomic model and destroys it on despawn", has(service, "ModelStreamingMode.Atomic") and has(service, ":Destroy()"))
	check("the service uses the task library", has(service, "task.spawn") or has(service, "task.wait"))
	check("the service registers dynamic spawn rows and removes them", has(service, "registerSpawn") and has(service, "unregisterSpawn"))
	check("the service takes every foe down on despawn", has(service, "DespawnEnemy"))
	check("the service rolls drops with the injected Random on the server", has(service, "Crews.rollDrops(") and has(service, "GrantDrop"))
	check("the service reads the tally board through ReadFind with no flag and pays no Essence", has(service, "ReadFind(") and not has(service, "ReadPaidFind"))
	check("the service never touches a boss reward or defeat flag", not has(service, "RecordBossDefeat") and not has(service, "RecordMinibossDefeat") and not has(service, "Remembrance"))
	check("the service gates the tally board on earners of this crew", has(service, "Earners"))
	check("the service reuses the scheduler (it makes no pick of its own)", has(service, "newScheduler") and has(service, "sched:step"))
	check("the service lights one steady point light, no particles, no Neon", has(service, "PointLight") and not has(service, "ParticleEmitter") and not has(service, "Enum.Material.Neon"))
end

local definitions = read("src/shared/WorldDefinitions.luau")
check("WorldDefinitions offers dynamic spawn rows apart from the frozen list",
	has(definitions, "function World.registerSpawn") and has(definitions, "function World.unregisterSpawn") and has(definitions, "DynamicSpawns"))
check("spawnById finds dynamic rows", (function()
	local entry = { Id = "RC_TEST_1", Mob = "GraveRobberDigger", Region = "AridBasin", Placement = { X = 0, Y = 0, Z = 0, Yaw = 0 }, Patrol = {} }
	World.registerSpawn(entry)
	local found = World.spawnById("RC_TEST_1")
	local inFrozenList = false
	for _, e in World.Spawns do if e.Id == "RC_TEST_1" then inFrozenList = true end end
	World.unregisterSpawn("RC_TEST_1")
	return found == entry and not inFrozenList and World.spawnById("RC_TEST_1") == nil
end)())
check("a dynamic row never joins the boot or rest respawn lists (World.Spawns is untouched)", (function()
	for _, entry in World.Spawns do if string.sub(entry.Id, 1, 3) == "RC_" then return false end end
	return true
end)())

-- Load the production modules with a clock, a fake terrain hit, and the real profile transaction engine.
do
	local records = {}
	local afterUpdate
	local db = { UpdateAsync = function(_, key, update)
		local candidate = update(Store.Copy(records[key]))
		if afterUpdate and candidate then
			local duringSave = afterUpdate
			afterUpdate = nil
			duringSave()
		end
		if candidate then records[key] = Store.Copy(candidate) end
		return Store.Copy(candidate)
	end }
	local store = Store.new(db, Profiles, { owner = "crew-integration", now = function() return 1000 end,
		wait = function() end, attempts = 1, leaseSeconds = 180 })
	local instance = roblox.Instance
	local workspace = instance.new("Workspace")
	local map = instance.new("Folder", workspace)
	map.Name = Overworld.Root
	map:SetAttribute("RegionReadySeconds_AridBasin", 1)
	instance.new("Terrain", workspace)
	workspace.Raycast = function(_, point)
		return { Position = Vector3.new(point.X, Overworld.heightAt(point.X, point.Z) + Crews.FloorLift, point.Z) }
	end
	roblox.implementMethod("Sound", "Play", function(self) self.Playing = true end)

	local players, actors, sessions, spawned, messages, duels = {}, {}, {}, {}, {}, {}
	for id = 1, 7 do
		local player = { UserId = id, Parent = true }
		players[id] = player
		actors[id] = { Root = { Position = Vector3.new(0, 0, 0) }, Model = { Parent = workspace }, Fighter = { State = "Idle" } }
		sessions[id] = { Player = player, Unbanked = 0, PendingOre = 0 }
		assert(store:Load(id))
		store:Transaction(id, function(p) p.qiEssence = if id == 2 then 79 elseif id == 1 or id == 3 then 160 else 80 end)
	end
	local koListener, interact
	local characters = {
		GetActor = function(id) return actors[id] end,
		GetEntity = function(id) return actors[id] end,
		IsInDuel = function(id) return duels[id] == true end,
		RefreshProgression = function() end,
		Subscribe = function(listener) koListener = listener; return function() koListener = nil end end,
		DespawnEnemy = function(id) actors[id] = nil end,
	}
	local ai = {
		IsHunting = function() return false end,
		SpawnMob = function(spawnId)
			local row = assert(World.spawnById(spawnId))
			assert(map:GetAttribute("SiteReady_Spawn_" .. spawnId))
			local id = -#spawned - 1
			table.insert(spawned, spawnId)
			local p = row.Placement
			local ledger = DamageShare.new()
			for userId, damage in { 34, 14, 5, 12, 12, 12, 11 } do
				ledger:record("Hit", userId, damage, true)
			end
			actors[id] = { Root = { Position = Vector3.new(p.X, p.Y, p.Z) }, Ledger = ledger, SpawnId = spawnId }
			return id
		end,
		GetAgent = function(id) return actors[id] end,
		Earned = function(id, userId, killer) return actors[id].Ledger:earned(userId, killer) end,
	}
	local signals = instance.new("Folder")
	local remote = {
		OnServerEvent = signals:GetPropertyChangedSignal("OnServerEvent"),
		FireClient = function(_, player, packet) messages[player.UserId] = packet end,
	}
	local net = { DialogueIntent = remote, WaitForChild = function(_, name) return if name == "DialogueIntent" then remote else nil end }
	local playersService = {
		GetPlayers = function() return players end,
		PlayerRemoving = signals:GetPropertyChangedSignal("PlayerRemoving"),
	}
	local runService = { Heartbeat = signals:GetPropertyChangedSignal("Heartbeat") }
	local modules = {
		Overworld = Overworld, RobberCrews = Crews, WorldDefinitions = World, NarrativeCatalog = Catalog,
		ProgressionRules = require("../src/shared/ProgressionRules"), DialogueRules = Rules,
		IntentProtocol = require("../src/infrastructure/IntentProtocol"), EndingRules = {}, ShopService = {}, LootService = {},
		NarrativeWorld = { build = function() return instance.new("Folder"), {} end },
		InputMap = { applyPrompt = function() end },
		PresentationAssets = require("../src/shared/PresentationAssets"),
		PartyScaling = require("../src/shared/PartyScaling"),
		CharacterService = characters, AIService = ai,
		WorldService = { Flush = function() end, Refresh = function() end, IsInBossFight = function() return false end },
		PersistenceService = {
			Get = function(id) return store:Get(id) end,
			Transaction = function(id, mutate) return store:Transaction(id, mutate) end,
		},
	}
	local names = setmetatable({}, { __index = function(_, name) return name end })
	local env = {
		task = task, script = { Parent = names }, Instance = instance, RaycastParams = roblox.RaycastParams,
		Vector3 = Vector3, CFrame = roblox.CFrame, Enum = roblox.Enum, Color3 = roblox.Color3,
		require = function(name) return assert(modules[name], name) end,
		game = { GetService = function(_, name)
			if name == "Workspace" then return workspace end
			if name == "Players" then return playersService end
			if name == "RunService" then return runService end
			return { AsurasPath = { Shared = names, Net = net } }
		end },
	}
	modules.QuestRules = luau.load(read("src/shared/QuestRules.luau"), { environment = env })()
	local actions = luau.load(read("src/server/Services/DialogueActions.luau"), { environment = env })()
	modules.DialogueActions = actions
	local dialogueService = luau.load(dialogue, { environment = env })()
	dialogueService.Start()
	local hermitPoint = Vector3.new(hermit.X, hermit.Y, hermit.Z)
	local function choose(id, index, packet)
		packet = packet or {}
		packet.action, packet.index, packet.revision = "Choose", index, messages[id].revision
		remote.OnServerEvent:Fire(players[id], packet)
		return messages[id]
	end
	local function openRumour(id)
		actors[id].Root.Position = hermitPoint
		dialogueService.Open(players[id], "Hermit")
		assert(choose(id, 2).node == "Weakness", "the Hermit's weakness reply did not open")
	end
	local service = luau.load(read(servicePath), { environment = env })()
	local now, rolls = 0, 0
	local function tick(at)
		now = at
		task.wait(0.5)
	end
	local dropRng = scripted({ 0 }, { 20, 1, 40, 2 })
	service.Start({
		GetSession = function(id) return sessions[id] end,
		GrantDrop = function(id, drop)
			rolls += 1
			Crews.applyDrop(sessions[id], drop)
			return true
		end,
		ReadFind = function(id, discovery)
			local saved, _, first = store:RecordDiscovery(id, discovery)
			return if not saved then "NoSession" elseif first then "Read" else "Known"
		end,
		RegisterInteractable = function(handler)
			interact = handler
			return function() interact = nil end
		end,
	}, function() return now end, {
		NextNumber = function(_, min) return min end,
		NextInteger = function(_, min, max)
			if #map:GetChildren() == 0 then return min end
			return dropRng:NextInteger(min, max)
		end,
	})
	tick(359)
	local bought, reason = actions.rumour(players[1], "Hermit", YES)
	check("production purchase refuses before a crew is picked", not bought and reason == Crews.Lines.None and store:Get(1).qiEssence == 160)
	tick(360)
	check("only the Hermit sells the crew rumour", not actions.rumour(players[1], "Gao", YES) and store:Get(1).qiEssence == 160)
	local checks = 0
	bought, reason = actions.rumour(players[1], "Hermit", function() checks += 1; return checks == 1 end)
	check("moving away before the transaction callback leaves the balance intact",
		not bought and reason == "Too far away" and store:Get(1).qiEssence == 160)
	bought, reason = actions.rumour(players[2], "Hermit", YES)
	check("the live action refuses one Essence short", not bought and reason == Crews.Lines.Cost and store:Get(2).qiEssence == 79)
	local site = region.Sites[1]
	local directions = Crews.rumourText(region, site)
	openRumour(1)
	local reply = choose(1, 1)
	check("DialogueService charges 80 and gives the directions for its own lead",
		reply.node == "CrewAsked" and reply.message == directions and store:Get(1).qiEssence == 80)
	openRumour(1)
	reply = choose(1, 1)
	check("a fresh dialogue revision cannot charge a buyer twice for the same crew",
		reply.node == "Weakness" and reply.message == directions and store:Get(1).qiEssence == 80)
	check("buying does not spawn the camp in the buyer's absence", #map:GetChildren() == 0)

	for _, actor in actors do actor.Root.Position = Vector3.new(site.X, site.Y + 5, site.Z) end
	tick(380)
	local camp = assert(map:GetChildren()[1], "crew service did not build a camp")
	check("the runtime raised one atomic camp with three foes", #map:GetChildren() == 1
		and camp.ModelStreamingMode == roblox.Enum.ModelStreamingMode.Atomic and #spawned == 3)
	openRumour(3)
	reply = choose(3, 1)
	tick(381)
	check("a different player can buy the active hunt without raising another crew",
		reply.node == "CrewAsked" and reply.message == directions and store:Get(3).qiEssence == 80
		and #map:GetChildren() == 1 and map:GetChildren()[1] == camp and #spawned == 3)
	openRumour(7)
	local held = store:Get(7).qiEssence
	choose(7, 1, { price = 1, target = region.Sites[2].Id, amount = -500 })
	check("DialogueService rejects a packet carrying a client price, target or amount, and charges nothing",
		store:Get(7).qiEssence == held and held == 80, store:Get(7).qiEssence)
	reply = choose(7, 1)
	check("the plain choice then sells the server's lead for 80",
		reply.node == "CrewAsked" and reply.message == directions and store:Get(7).qiEssence == 0)
	local parts, lights, sounds, neon, emitters = 0, 0, 0, 0, 0
	for _, child in camp:GetDescendants() do
		if child:IsA("BasePart") then parts += 1 end
		if child:IsA("Light") then lights += 1 end
		if child:IsA("Sound") then sounds += 1 end
		if child.Material == roblox.Enum.Material.Neon then neon += 1 end
		if child:IsA("ParticleEmitter") then emitters += 1 end
	end
	check("runtime model budget", parts == 49 and parts == Crews.partCount() and parts <= 60 and lights == 1 and sounds == 1 and neon == 0 and emitters == 0,
		string.format("%d parts, %d lights, %d sounds, %d Neon, %d emitters", parts, lights, sounds, neon, emitters))

	local board = assert(camp:FindFirstChild(Crews.Prompt))
	local prompt = assert(board:FindFirstChild("ReadCrewTally"))
	for _, player in players do actors[player.UserId].Root.Position = board.Position end
	check("world interact recognises the live prompt", interact(1, board.Position) == true)
	prompt.Triggered:Fire(players[1])
	check("the tally is locked until the crew is cleared", messages[1].action == "Refused")
	koListener({ Kind = "KO", Target = -1, Source = 1 })
	koListener({ Kind = "KO", Target = -2, Source = 1 })
	actors[4].Root.Position = board.Position + Vector3.new(80, 0, 0)
	actors[5].Fighter.State = "KO"
	duels[6] = true
	actors[-3].Ledger:record("Hit", 1, 20, true)
	koListener({ Kind = "KO", Target = -3, Source = 1 })
	koListener({ Kind = "KO", Target = -3, Source = 1 })
	check("production KO handler pays two eligible players once each with independent rolls",
		rolls == 2 and sessions[1].Unbanked == 20 and sessions[1].PendingOre == 1
		and sessions[2].Unbanked == 40 and sessions[2].PendingOre == 2)
	check("a nearby player below the contribution threshold has no drop", sessions[3].Unbanked == 0 and sessions[3].PendingOre == 0)
	for offset, reason in { "left reward range", "was downed", "entered a duel", "fell below 10% on the last foe" } do
		local recipient = sessions[offset + 3]
		check("an earlier contributor who " .. reason .. " earns no completion bonus", recipient.Unbanked == 0 and recipient.PendingOre == 0)
	end
	prompt.Triggered:Fire(players[3])
	check("the low contributor cannot read the tally after the fight", messages[3].action == "Refused")
	prompt.Triggered:Fire(players[1])
	prompt.Triggered:Fire(players[1])
	prompt.Triggered:Fire(players[2])
	check("the two contributors each record the unpaid discovery", store:Souls(1).world.discoveries[region.Discovery]
		and store:Souls(2).world.discoveries[region.Discovery] and messages[1].action == "Result" and messages[2].action == "Result"
		and store:Get(1).qiEssence == 80 and store:Get(2).qiEssence == 79)

	for _, player in players do actors[player.UserId].Root.Position = Vector3.new(0, 0, 0) end
	tick(390)
	tick(390 + Crews.Grace - 1)
	check("the camp stays until the runtime grace period elapses", camp.Parent == map)
	tick(390 + Crews.Grace)
	check("runtime cleanup removes the model, enemies, spawn rows and terrain flags", camp.Parent == nil
		and not actors[-1] and not actors[-2] and not actors[-3] and not World.spawnById(spawned[1])
		and not map:GetAttribute("SiteReady_Spawn_" .. spawned[1]))
	tick(380 + Crews.Interval.Min - 1)
	check("the live handler still refuses a new rumour before the minimum interval", not actions.rumour(players[3], "Hermit", YES))
	tick(380 + Crews.Interval.Min)
	check("the live handler sells the next rumour at the interval boundary", actions.rumour(players[3], "Hermit", YES))
	local nextSite = region.Sites[2]
	-- Whoever buys has the full waiting time from the moment of buying, however late that is.
	local nextLine = Crews.rumourText(region, nextSite)
	actors[5].Fighter.State, duels[6] = "Idle", nil
	local late = 380 + Crews.Interval.Min + Crews.WaitMax - 10
	tick(late)
	check("the rumour is still sold ten seconds before the wait ends", actions.rumour(players[5], "Hermit", YES) and store:Get(5).qiEssence == 0)
	tick(late + Crews.WaitMax - 1)
	bought, reason = actions.rumour(players[5], "Hermit", YES)
	check("the crew bought ten seconds before its end still waits for its buyer", not bought and reason == nextLine, reason)
	actors[1].Root.Position = Vector3.new(nextSite.X, nextSite.Y + 5, nextSite.Z)
	local up = late + Crews.WaitMax - 0.5
	tick(up)
	local nextCamp = assert(map:GetChildren()[1], "second camp did not spawn")
	check("a rumour about a camp that stands, with somebody near it, is sold", actions.rumour(players[6], "Hermit", YES) and store:Get(6).qiEssence == 0)
	actors[1].Root.Position = Vector3.new(0, 0, 0)
	tick(up + 1)
	bought, reason = actions.rumour(players[1], "Hermit", YES)
	check("a camp that is already being cleared away is not sold", not bought and reason == Crews.Lines.Gone and store:Get(1).qiEssence == 80, reason)
	tick(up + 1 + Crews.Grace)
	check("the camp waits for the one who bought it when the others leave", nextCamp.Parent == map)
	actors[1].Root.Position = Vector3.new(nextSite.X, nextSite.Y + 5, nextSite.Z)
	tick(up + 2 + Crews.Grace)
	nextCamp = assert(map:GetChildren()[1], "no camp when somebody comes back")
	openRumour(4)
	local retired = false
	afterUpdate = function()
		service.Destroy()
		retired = true
	end
	reply = choose(4, 1)
	check("retiring during the payment write leaves no net debit and gives no directions",
		retired and store:Get(4).qiEssence == 80 and reply.node == "Weakness" and reply.message == Crews.Lines.Gone)
	check("service destruction unregisters the listeners and the Hermit's offer", not koListener and not interact
		and not actions.rumour(players[3], "Hermit", YES))
	check("service destruction tears down an undefeated crew", nextCamp.Parent == nil and not World.spawnById(spawned[4])
		and not actors[-4] and not actors[-5] and not actors[-6])
	dialogueService.Destroy()
end

print(string.format("robber crews: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_robber_crews failed") end
