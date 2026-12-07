--!nonstrict
-- tools/qa/SiteWait.luau, the shared harness wait (perf-lag, 8 Dec 2026). Section 1 checks the Ready ids it takes from the
-- shared Overworld and LandmarkLayout. Section 2 runs it against a model: a virtual clock, a terrain writer that ranks tiles as
-- OverworldTerrain.Refocus does (the 256 studs round each player first, then the glade, then the rest nearest a player) and the
-- ground guard; the model's seconds are not Studio's. Section 3 reads the game code the helper relies on.
-- Run from the project root: lune run tools/test_site_wait.luau
local fs = require("@lune/fs")
local SiteWait = require("./qa/SiteWait")
local Overworld = require("../src/shared/Overworld")
local Layout = require("../src/shared/LandmarkLayout")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

-- 1. The ids OverworldService.Ready answers, from the shared modules.
local data = SiteWait.dataFrom(Overworld, Layout)
check("one region per terrain region id", #data.Regions == #Overworld.RegionIds)
for _, id in Overworld.RegionIds do
	check(id .. " is a region", SiteWait.kind(id, data) == "Region")
end
for id in Overworld.Altars do
	check(id .. " is a site", SiteWait.kind(id, data) == "Site")
end
check("the barrier node is a site", SiteWait.kind(Overworld.BarrierNode, data) == "Site")
check("the sparring phantom's spawn is a site", SiteWait.kind("Spawn_" .. Overworld.Training.Spawn, data) == "Site")
check("an encounter spawn is a site", SiteWait.kind("Spawn_" .. Overworld.EncounterSpots[1].Spawn, data) == "Site")
for id, lm in Layout.Landmarks do
	local kind, note = SiteWait.kind("Landmark_" .. id, data)
	if lm.TerrainBox then
		check("Landmark_" .. id .. " waits on its own TerrainBox", kind == "Landmark" and note == nil)
	else
		check("Landmark_" .. id .. " waits on every tile, and says so", kind == "All" and note ~= nil)
	end
end
check("Bellwood declares its TerrainBox", SiteWait.kind("Landmark_Bellwood", data) == "Landmark")
local kind, note = SiteWait.kind("Landmark_Nowhere", data)
check("an unknown landmark waits on every tile, and says so", kind == "All" and note ~= nil and string.find(note, "is no landmark", 1, true))
kind, note = SiteWait.kind("Landmark_Plain", { Regions = {}, Sites = {}, Landmarks = { Plain = false } })
check("a landmark with no TerrainBox waits on every tile, and says so", kind == "All" and note ~= nil and string.find(note, "declares no TerrainBox", 1, true))
check("AshColosseum carries no tiles, so it is refused", SiteWait.kind("AshColosseum", data) == nil)
kind, note = SiteWait.kind("MountainAscnet", data)
check("a misspelt area is refused with a reason", kind == nil and note ~= nil and string.find(note, "never comes true", 1, true))
for _, a in { "Glade", "Altars", "All" } do
	check(a .. " passes through", SiteWait.kind(a, data) == a)
end
-- The region under each reserved boss arena is the one its court waits on (BossArenas.ready).
for id, arena in Overworld.ReservedArenas do
	local c = arena.Arena.Center
	check(id .. "'s arena lies in " .. arena.Region, SiteWait.regionAt(c.X, c.Z, data) == arena.Region)
end
check("outside the overworld there is no region", SiteWait.regionAt(0, 0, data) == nil)

-- 2. A model world: 24 x 24 tiles of 128 studs in four quadrant regions, the glade round GATE in SW.
local TILE, SIDE, HALF = 128, 24, 24 * 128 / 2
local URGENT, GLADE = 256, 640
local GATE = { X = 200, Y = 10, Z = 200 }
local SITE = { X = 2900, Y = 10, Z = 2900, Yaw = 45 }
local function quadrant(x: number, z: number): string
	return (if z < HALF then "S" else "N") .. (if x < HALF then "W" else "E")
end
local REGIONS = {
	{ Id = "SW", MinX = 0, MaxX = HALF, MinZ = 0, MaxZ = HALF }, { Id = "SE", MinX = HALF, MaxX = 2 * HALF, MinZ = 0, MaxZ = HALF },
	{ Id = "NW", MinX = 0, MaxX = HALF, MinZ = HALF, MaxZ = 2 * HALF }, { Id = "NE", MinX = HALF, MaxX = 2 * HALF, MinZ = HALF, MaxZ = 2 * HALF },
}

local function world(opts: any)
	local w = { now = 0, written = {}, count = 0, players = {}, rescues = 0, violations = 0, unprotected = 0, log = {} }
	local tiles = {}
	for i = 0, SIDE - 1 do
		for j = 0, SIDE - 1 do
			local cx, cz = (i + 0.5) * TILE, (j + 0.5) * TILE
			table.insert(tiles, { key = i * SIDE + j, cx = cx, cz = cz, region = quadrant(cx, cz),
				glade = math.sqrt((cx - GATE.X) ^ 2 + (cz - GATE.Z) ^ 2) <= GLADE })
		end
	end
	local function keyAt(x: number, z: number): number?
		if x < 0 or z < 0 or x >= SIDE * TILE or z >= SIDE * TILE then return nil end
		return math.floor(x / TILE) * SIDE + math.floor(z / TILE)
	end
	local function isWritten(x: number, z: number): boolean
		local k = keyAt(x, z)
		return k ~= nil and w.written[k] == true
	end
	local function write(t)
		if not w.written[t.key] then w.written[t.key] = true; w.count += 1 end
	end
	for _, t in tiles do
		if opts.allWritten or (opts.glade and t.glade) then write(t) end
	end
	for id = 1, opts.players or 2 do
		w.players[id] = { pos = { X = GATE.X + id, Y = GATE.Y, Z = GATE.Z }, entity = true, KOProtected = false, placed = false }
	end
	-- OverworldTerrain.Refocus, reduced: unwritten ground within URGENT of a player first (nearest first), then the glade
	-- tiles, then the rest nearest a player.
	local function rank(t): number
		local best = math.huge
		for _, p in w.players do
			if p.entity then best = math.min(best, math.sqrt((t.cx - p.pos.X) ^ 2 + (t.cz - p.pos.Z) ^ 2)) end
		end
		if best <= URGENT then return best - 1e6 end
		if t.glade then return math.sqrt((t.cx - GATE.X) ^ 2 + (t.cz - GATE.Z) ^ 2) end
		return 2000 + best
	end
	local function step(dt: number)
		-- The ground guard first: it looks every 0.2 s, sooner than the writer re-ranks round a player who just arrived
		-- (every 8 tiles, seconds apart when Studio pages), so off unwritten ground, back to the glade.
		for _, p in w.players do
			if p.entity and not isWritten(p.pos.X, p.pos.Z) then
				p.pos = { X = GATE.X, Y = GATE.Y, Z = GATE.Z }
				w.rescues += 1
			end
		end
		for _ = 1, math.floor((opts.perStep or 6) * dt / 0.5 + 0.5) do
			local pick, best = nil, math.huge
			for _, t in tiles do
				if not w.written[t.key] then
					local r = rank(t)
					if r < best then pick, best = t, r end
				end
			end
			if not pick then break end
			write(pick)
		end
		if opts.rule then opts.rule(w) end
		for _, p in w.players do
			if p.placed and p.entity and p.KOProtected ~= true then w.unprotected += 1 end
		end
	end
	function w.ready(area: string): boolean
		if area == "All" then return w.count == #tiles end
		for _, t in tiles do
			if t.region == area and not w.written[t.key] then return false end
		end
		return area == "SW" or area == "SE" or area == "NW" or area == "NE"
	end
	w.isWritten = isWritten
	w.deps = {
		data = { Regions = REGIONS, Sites = {}, Landmarks = {} },
		ready = w.ready,
		tiles = function() return w.count, #tiles end,
		written = isWritten,
		ground = function(x: number, _y: number?, z: number): number? return if isWritten(x, z) then 10 else nil end,
		position = function(id: number)
			local p = w.players[id]
			return if p and p.entity then p.pos else nil
		end,
		place = function(id: number, at)
			if not isWritten(at.X, at.Z) then w.violations += 1 end
			local p = w.players[id]
			p.pos, p.placed = { X = at.X, Y = at.Y, Z = at.Z }, true
		end,
		protect = function(id: number, on: boolean?): boolean?
			local p = w.players[id]
			if not p.entity then return nil end
			local was = p.KOProtected
			p.KOProtected = on
			return was
		end,
		clock = function() return w.now end,
		wait = function(dt: number) w.now += dt; step(dt) end,
		log = function(line: string) table.insert(w.log, line) end,
	}
	-- seconds until ready(area) with nobody moved by the helper, as the harnesses waited before
	function w.idle(area: string, limit: number): number
		while not w.ready(area) and w.now < limit do w.deps.wait(0.5) end
		return w.now
	end
	return w
end
local function within(p, at, studs: number): boolean
	return math.sqrt((p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2) <= studs
end
local MOVE_CAP = 2 * (SiteWait.HOPS + 1 + SiteWait.CORRECTIONS)

-- 2a. The waits a harness had: everyone idle at the glade.
local idleNE = world({ glade = true }).idle("NE", 3000)
local idleAll = world({ glade = true }).idle("All", 3000)
check("the model's idle wait for NE is nearly its wait for every tile", idleNE > 0.8 * idleAll)

-- 2b. The helper: the region under the site, the players walked in over written ground.
local w = world({ glade = true })
local r = SiteWait.run({ players = { 1, 2 }, site = SITE, timeout = 3000 }, w.deps)
check("ready", r.ok and r.reason == "ready")
local helped = r.seconds
check("the area defaults to the region under the site", r.area == "NE" and r.kind == "Region" and r.note == nil)
check(string.format("sooner than idle (%.1f s against %.1f s for NE, %.1f s for every tile)", r.seconds, idleNE, idleAll),
	r.seconds < 0.75 * idleNE)
check("never put a player over unwritten ground", w.violations == 0)
check("the guard never had to move anyone", w.rescues == 0)
check("the site's own tile came before the region", r.siteSeconds ~= nil and r.siteSeconds <= r.seconds)
check("moved nearer at least once, within the hop limit", r.hops >= 1 and r.hops <= SiteWait.HOPS)
check("both stand at the site", r.atSite and within(w.players[1].pos, SITE, SiteWait.SLACK) and within(w.players[2].pos, SITE, SiteWait.SLACK))
check("side by side, not stacked", math.abs(w.players[1].pos.X - w.players[2].pos.X) >= SiteWait.SPREAD - 0.01)
check("moves stay within the caps", r.moves >= 2 and r.moves <= MOVE_CAP)
check("KO-protected while they waited", w.unprotected == 0)
check("protection restored afterwards", w.players[1].KOProtected == false and w.players[2].KOProtected == false)
check("tile counts reported", r.total == SIDE * SIDE and r.done >= 1 and r.done <= r.total)
check("one log line", #w.log == 1 and string.find(w.log[1], "[SiteWait] ready NE (Region)", 1, true) ~= nil)

-- 2c. A timeout: the writer stops after the glade.
w = world({ glade = true, perStep = 0 })
r = SiteWait.run({ players = { 1, 2 }, site = SITE, area = "NE", timeout = 30 }, w.deps)
check("times out", not r.ok and r.reason == "timeout" and r.seconds >= 30 and r.seconds < 31)
check("waited at the written ground nearest the site", r.hops == 1 and not r.atSite and r.siteSeconds == nil)
check("no unwritten ground on a timeout either", w.violations == 0 and w.rescues == 0)
check("protection restored after a timeout", w.players[1].KOProtected == false and w.players[2].KOProtected == false)

-- 2d. Refused at once: an area Ready never answers, and a site in no region.
w = world({ glade = true })
r = SiteWait.run({ players = { 1, 2 }, site = SITE, area = "Atlantis" }, w.deps)
check("an unknown area returns at once", r.reason == "unknown area" and r.seconds == 0 and r.moves == 0 and r.kind == nil
	and r.note ~= nil)
r = SiteWait.run({ players = { 1, 2 }, site = { X = 9000, Y = 0, Z = 9000 } }, w.deps)
check("a site in no region asks for an area", r.reason == "unknown area" and r.seconds == 0 and r.note ~= nil
	and string.find(r.note, "pass area", 1, true))

-- 2e. Ready already: no wait, the players are put at the site.
w = world({ allWritten = true })
r = SiteWait.run({ players = { 1, 2 }, site = SITE, area = "NE" }, w.deps)
check("ready at once", r.ok and r.seconds == 0 and r.siteSeconds == 0 and r.hops == 0)
check("and both put at the site", r.atSite and r.moves == 2)

-- 2f. A court that turns visitors away: corrections stop at the cap and the wait still ends.
w = world({ glade = true, rule = function(m)
	for _, p in m.players do
		if within(p.pos, SITE, 60) then p.pos = { X = SITE.X - 400, Y = SITE.Y, Z = SITE.Z } end
	end
end })
r = SiteWait.run({ players = { 1, 2 }, site = SITE, area = "NE", timeout = 3000 }, w.deps)
check("turned away at the site, the wait still ends ready", r.ok and not r.atSite)
check("corrections stop at the cap", r.moves <= MOVE_CAP)

-- 2g. A player with no entity yet (respawning) is placed once they have one.
w = world({ glade = true, rule = function(m)
	if m.now >= 20 and not m.players[2].entity then
		m.players[2].entity, m.players[2].pos = true, { X = GATE.X, Y = GATE.Y, Z = GATE.Z }
	end
end })
w.players[2].entity = false
r = SiteWait.run({ players = { 1, 2 }, site = SITE, timeout = 3000 }, w.deps)
check("a late player still ends at the site", r.ok and r.atSite and w.violations == 0)

-- 2h. protect = false leaves KOProtected alone.
w = world({ glade = true })
r = SiteWait.run({ players = { 1, 2 }, site = SITE, timeout = 3000, protect = false }, w.deps)
check("protect = false never touches KOProtected", r.ok and w.players[1].KOProtected == false and w.unprotected > 0)

-- 3. The game code the helper relies on.
local ow = fs.readFile("src/server/Services/OverworldService.luau")
check("OverworldService.Ready(area) is still the readiness call", string.find(ow, "function OverworldService.Ready(area: string?): boolean", 1, true))
check("Ready still answers an unregistered Landmark_ id with every tile", string.find(ow, 'string.sub(area, 1, 9) == "Landmark_"', 1, true))
check("the guard still sends players off unwritten ground to a written altar",
	string.find(ow, "Terrain.Verdict(p.X, p.Y, p.Z)", 1, true) and string.find(ow, "Terrain.RescueAltar(", 1, true))
local terrain = fs.readFile("src/server/Services/OverworldTerrain.luau")
local urgent = tonumber(string.match(terrain, "local URGENT = (%d+)"))
check("SLACK stays inside the generator's urgent band", urgent ~= nil and SiteWait.SLACK < urgent)
check("Verdict still names unwritten ground", string.find(terrain, 'return "Unwritten"', 1, true))
check("a court still waits on its region's terrain",
	string.find(fs.readFile("src/server/Services/BossArenas.luau"), '"RegionReadySeconds_" .. boss.Region', 1, true))
local presave = fs.readFile("tools/qa/PreSaveAssetCheck.luau")
check("PreSaveAssetCheck flags a QA_SiteWait left in ServerScriptService",
	string.find(presave, '"^QA_"', 1, true) and string.find(presave, 'game:GetService("ServerScriptService")', 1, true))

print(string.format("site wait: %d passed, %d failed (model: NE ready %.0f s with the helper, %.0f s idle; every tile %.0f s)",
	passed, failed, helped, idleNE, idleAll))
if failed > 0 then error("site wait regression failed") end
