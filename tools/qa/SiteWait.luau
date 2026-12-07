--!strict
-- Shared Studio QA helper (server, during Play): put the test players by their site, then wait for that site's own ground,
-- OverworldService.Ready(area), instead of for every overworld tile. Evidence type: none of its own; it only shortens a
-- harness's wait. The generator writes the unwritten ground nearest the players first (OverworldService focus,
-- OverworldTerrain.Refocus: 256 studs round each player before anything else), and a boss court admits nobody until its
-- region is written (BossArenas.ready), so the region is the wait a boss fight needs. Waiting on every tile took 900 s and
-- more in two-player runs on this PC (outputs/perf/2026-12/BASELINE.md).
--
-- The players never stand on unwritten ground: OverworldService's guard (every 0.2 s) sends anyone there to the nearest written
-- altar. So they wait on the written ground nearest the site, moving closer (HOP studs at a time, at most HOPS times) as the
-- ground around them is written, and go to the site itself once its own tile is written. A player moved more than SLACK studs
-- (the guard, a court putting a visitor back at its gate, a respawn) is put back, at most CORRECTIONS times. Each long move
-- costs that client an arrival stall, so measure after hold() returns, not during it.
--
-- Launch (in memory only, never saved): inject this file as a ModuleScript named QA_SiteWait in ServerScriptService beside the
-- harness Script (PreSaveAssetCheck flags QA_ names; remove it with the harness). In the harness, once the entities exist:
--   local SiteWait = require(game:GetService("ServerScriptService"):WaitForChild("QA_SiteWait"))
--   local r = SiteWait.hold({ players = { A, B }, site = CFrame.new(x, y, z), area = "MountainAscent", timeout = 900 })
-- site: where the players should stand (a CFrame, Vector3 or { X, Y, Z, Yaw }), outside any court: a court puts a fightless
-- visitor back at its gate. area: a region id (a boss's: Overworld.ReservedArenas.<Boss>.Region), "Landmark_<id>" (a
-- LandmarkLayout landmark that declares a TerrainBox), an altar or "Spawn_<id>" site, "Glade", "Altars" or "All"; omitted,
-- the region under the site. protect (default true): KO-protected while they wait, restored after.
-- Returns { ok, reason ("ready", "timeout", "unknown area"), area, kind, note, seconds, siteSeconds, hops, moves, atSite,
-- done, total } and prints one "[SiteWait] ..." line. Tested by tools/test_site_wait.luau.

local SiteWait = {}

SiteWait.POLL = 0.5 -- seconds between checks
SiteWait.TIMEOUT = 900 -- default seconds before giving up
SiteWait.SLACK = 192 -- studs: a player this near their spot is left there; inside OverworldTerrain's URGENT band (256)
SiteWait.HOP = 384 -- studs: a new waiting spot must be this much nearer the site before the players move to it
SiteWait.HOPS = 8 -- moves to nearer waiting spots, at most
SiteWait.CORRECTIONS = 4 -- per player: moves back to the spot after something else moved them
SiteWait.SPREAD = 4 -- studs between neighbouring players at a spot
SiteWait.RING = 128 -- studs between the rings searched for written ground (one terrain tile)
SiteWait.REACH = 4096 -- studs: the farthest waiting spot searched for

export type Point = { X: number, Y: number, Z: number, Yaw: number? }
export type Box = { Id: string, MinX: number, MaxX: number, MinZ: number, MaxZ: number }
export type Data = {
	Regions: { Box }, -- terrain regions (Overworld.RegionIds), in that order
	Sites: { [string]: boolean }, -- every other Ready id: the altars, the barrier node and Spawn_<id>
	Landmarks: { [string]: boolean }, -- LandmarkLayout id -> declares a TerrainBox
}
export type Deps = {
	data: Data,
	ready: (area: string) -> boolean, -- OverworldService.Ready
	tiles: () -> (number, number), -- tiles written, tiles planned
	written: (x: number, z: number) -> boolean, -- the overworld tile under (x, z) is written; false outside the overworld
	ground: (x: number, y: number?, z: number) -> number?, -- top of the collidable surface under (x, z), near y if given
	position: (userId: number) -> Point?, -- the player's root; nil while they have no entity
	place: (userId: number, at: Point) -> (), -- CharacterService.Teleport
	protect: (userId: number, on: boolean?) -> boolean?, -- sets the fighter's KOProtected, returns the value it had
	clock: () -> number,
	wait: (seconds: number) -> (),
	log: (line: string) -> (),
}
export type Options = { players: { number }, site: Point, area: string?, timeout: number?, protect: boolean? }
export type Report = {
	ok: boolean,
	reason: string,
	area: string,
	kind: string?,
	note: string?,
	seconds: number, -- from the call to ready, or to the timeout
	siteSeconds: number?, -- from the call to the site's own tile being written
	hops: number, -- moves to nearer waiting spots
	moves: number, -- teleports made, every player counted
	atSite: boolean, -- every player within SLACK of the site at return
	done: number, -- tiles written at return
	total: number, -- tiles planned
}

-- The terrain region under (x, z), flat: OverworldTerrain's regions only (Overworld.regionAt answers "AshColosseum" first,
-- which no tile carries, so Ready would never come true for it).
function SiteWait.regionAt(x: number, z: number, data: Data): string?
	for _, r in data.Regions do
		if x >= r.MinX and x <= r.MaxX and z >= r.MinZ and z <= r.MaxZ then
			return r.Id
		end
	end
	return nil
end

-- What OverworldService.Ready(area) waits on: "Region", "Landmark", "Site", "Glade", "Altars" or "All"; nil when it would never
-- come true. Ready answers an unregistered "Landmark_" id with every tile, so that comes back "All" with a note.
function SiteWait.kind(area: string, data: Data): (string?, string?)
	if area == "Glade" or area == "Altars" or area == "All" then
		return area, nil
	end
	for _, r in data.Regions do
		if r.Id == area then
			return "Region", nil
		end
	end
	if data.Sites[area] then
		return "Site", nil
	end
	if string.sub(area, 1, 9) == "Landmark_" then
		local id = string.sub(area, 10)
		if data.Landmarks[id] then
			return "Landmark", nil
		end
		return "All", id .. (if data.Landmarks[id] == false then " declares no TerrainBox" else " is no landmark")
			.. ": Ready waits on every tile"
	end
	return nil, area .. " is no region, landmark or site: Ready never comes true"
end

-- Data from the shared modules (ReplicatedStorage.AsurasPath.Shared Overworld and LandmarkLayout): the same ids
-- OverworldService registers in generate().
function SiteWait.dataFrom(overworld: any, layout: any): Data
	local regions: { Box } = {}
	for _, id in overworld.RegionIds do
		local b = overworld.Regions[id].Bounds
		table.insert(regions, { Id = id, MinX = b.Center.X - b.Size.X / 2, MaxX = b.Center.X + b.Size.X / 2,
			MinZ = b.Center.Z - b.Size.Z / 2, MaxZ = b.Center.Z + b.Size.Z / 2 })
	end
	local sites: { [string]: boolean } = { [overworld.BarrierNode] = true }
	for id in overworld.Altars do
		sites[id] = true
	end
	local spots: { any } = { overworld.Training }
	for _, m in overworld.Minibosses do
		table.insert(spots, m)
		for _, crew in m.Crew or {} do
			table.insert(spots, crew)
		end
	end
	for _, m in overworld.EncounterSpots or {} do
		table.insert(spots, m)
	end
	for _, m in spots do
		sites["Spawn_" .. m.Spawn] = true
	end
	local landmarks: { [string]: boolean } = {}
	for id, lm in layout.Landmarks do
		landmarks[id] = lm.TerrainBox ~= nil
	end
	if overworld.UnderhallEnabled then
		landmarks.TitanUnderhall = true -- OverworldService registers the Underhall's rock as a landmark box
	end
	return { Regions = regions, Sites = sites, Landmarks = landmarks }
end

local function flat(a: Point, x: number, z: number): number
	return math.sqrt((a.X - x) ^ 2 + (a.Z - z) ^ 2)
end

function SiteWait.run(options: Options, deps: Deps): Report
	local started = deps.clock()
	local site = options.site
	local area = options.area or SiteWait.regionAt(site.X, site.Z, deps.data)
	local report: Report = { ok = false, reason = "unknown area", area = area or "?", kind = nil, note = nil, seconds = 0,
		siteSeconds = nil, hops = 0, moves = 0, atSite = false, done = 0, total = 0 }
	local players = options.players
	local n = #players
	local protect = options.protect ~= false
	local previous: { [number]: boolean } = {}
	local protected: { [number]: boolean } = {}
	local corrections: { [number]: number } = {}

	local function finish(reason: string): Report
		for userId in protected do
			deps.protect(userId, previous[userId])
		end
		report.reason = reason
		report.seconds = deps.clock() - started
		local all = n > 0
		for _, userId in players do
			local p = deps.position(userId)
			all = all and p ~= nil and flat(p :: Point, site.X, site.Z) <= SiteWait.SLACK
		end
		report.atSite = all
		report.done, report.total = deps.tiles()
		deps.log(string.format("[SiteWait] %s %s (%s) after %.1f s; site ground %s; %d hops, %d moves; at site %s; tiles %d/%d%s",
			reason, report.area, tostring(report.kind), report.seconds,
			if report.siteSeconds then string.format("at %.1f s", report.siteSeconds) else "not written",
			report.hops, report.moves, tostring(report.atSite), report.done, report.total,
			if report.note then "; " .. report.note else ""))
		return report
	end

	if not area then
		report.note = "the site lies in no terrain region: pass area"
		return finish("unknown area")
	end
	local kind, note = SiteWait.kind(area, deps.data)
	report.kind, report.note = kind, note
	if not kind then
		return finish("unknown area")
	end

	local function offset(i: number): number
		return (i - (n + 1) / 2) * SiteWait.SPREAD
	end
	-- written under every player's place at a spot centred on (x, z)
	local function writtenAt(x: number, z: number): boolean
		if not deps.written(x, z) then
			return false
		end
		for i = 1, n do
			if not deps.written(x + offset(i), z) then
				return false
			end
		end
		return true
	end
	-- The written ground nearest the site, searched ring by ring out to limit studs.
	local function nearestWritten(limit: number): (number?, number?, number?)
		local r = SiteWait.RING
		while r <= limit do
			local count = math.max(6, math.ceil(2 * math.pi * r / SiteWait.RING))
			for k = 0, count - 1 do
				local a = 2 * math.pi * k / count
				local x, z = site.X + r * math.cos(a), site.Z + r * math.sin(a)
				if writtenAt(x, z) then
					return x, z, r
				end
			end
			r += SiteWait.RING
		end
		return nil, nil, nil
	end

	local spot: Point? = nil
	local spotIsSite = false
	local spotDistance = math.huge
	local deadline = started + (options.timeout or SiteWait.TIMEOUT)
	while true do
		local now = deps.clock()
		-- 1. Where the players should be: the site once its own tile is written, else the written ground nearest it.
		local fresh = false
		if not spotIsSite and writtenAt(site.X, site.Z) then
			report.siteSeconds = report.siteSeconds or (now - started)
			local y = deps.ground(site.X, site.Y, site.Z)
			if y then
				spot, spotIsSite, spotDistance, fresh = { X = site.X, Y = y + 3, Z = site.Z, Yaw = site.Yaw }, true, 0, true
			end
		end
		if not spotIsSite and report.hops < SiteWait.HOPS then
			local x, z, r = nearestWritten(math.min(SiteWait.REACH, spotDistance - SiteWait.HOP))
			local y = if x and z then deps.ground(x, nil, z) else nil
			if x and z and r and y then
				local yaw = math.deg(math.atan2(-(site.X - x), -(site.Z - z))) -- facing the site
				spot, spotDistance, fresh = { X = x, Y = y + 3, Z = z, Yaw = yaw }, r, true
				report.hops += 1
			end
		end
		-- 2. Put each player there, protected while they wait.
		if spot then
			for i, userId in players do
				local p = deps.position(userId)
				if p then
					if protect then
						local was = deps.protect(userId, true)
						if not protected[userId] then
							protected[userId], previous[userId] = true, was == true
						end
					end
					local x, z = spot.X + offset(i), spot.Z
					local away = flat(p, x, z)
					local move = fresh and away > SiteWait.SPREAD * n + 2
					if not fresh and away > SiteWait.SLACK and (corrections[userId] or 0) < SiteWait.CORRECTIONS then
						corrections[userId] = (corrections[userId] or 0) + 1
						move = true
					end
					if move then
						deps.place(userId, { X = x, Y = spot.Y, Z = z, Yaw = spot.Yaw })
						report.moves += 1
					end
				end
			end
		end
		-- 3. Ready, or out of time.
		if deps.ready(area) then
			report.ok = true
			return finish("ready")
		end
		if now >= deadline then
			return finish("timeout")
		end
		deps.wait(SiteWait.POLL)
	end
end

-- Studio (server, during Play): the game's own services.
function SiteWait.studio(): Deps
	local Players = game:GetService("Players")
	local RS = game:GetService("ReplicatedStorage")
	-- the exact Rojo paths (default.project.json), so the modules are the instances the game itself required
	local S = game:GetService("ServerScriptService"):WaitForChild("AsurasPath"):WaitForChild("Services")
	local Characters = require(S:WaitForChild("CharacterService") :: ModuleScript) :: any
	local World = require(S:WaitForChild("OverworldService") :: ModuleScript) :: any
	local Terrain = require(S:WaitForChild("OverworldTerrain") :: ModuleScript) :: any
	local Shared = RS:WaitForChild("AsurasPath"):WaitForChild("Shared")
	local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript) :: any
	local Layout = require(Shared:WaitForChild("LandmarkLayout") :: ModuleScript) :: any
	local F = Overworld.Frame
	-- Top of the first collidable, visible surface below (x, from, z) within depth studs; characters, invisible colliders
	-- and lids are passed through.
	local function surface(x: number, z: number, from: number, depth: number): number?
		local skip: { Instance } = {}
		for _, p in Players:GetPlayers() do
			if p.Character then table.insert(skip, p.Character) end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		for _ = 1, 8 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, -depth, 0), params)
			if not hit then return nil end
			local part = hit.Instance
			if part:IsA("Terrain") or not part:IsA("BasePart") or (part :: BasePart).Transparency < 0.95 then
				return hit.Position.Y
			end
			table.insert(skip, part)
		end
		return nil
	end
	return {
		data = SiteWait.dataFrom(Overworld, Layout),
		ready = function(area: string): boolean return World.Ready(area) end,
		tiles = function(): (number, number)
			local st = World.Stats()
			return st.Done or 0, st.Total or 0
		end,
		written = function(x: number, z: number): boolean
			return x >= F.MinX and x < F.MaxX and z >= F.MinZ and z < F.MaxZ and Terrain.Verdict(x, 1e6, z) == nil
		end,
		ground = function(x: number, y: number?, z: number): number?
			-- near the given height first, so an arch or roof over the site is not chosen; then from above everything
			return (if y then surface(x, z, y + 20, 520) else nil) or surface(x, z, 3000, 3500)
		end,
		position = function(userId: number): Point?
			local e = Characters.GetEntity(userId)
			if not e or not e.Root then return nil end
			local p = e.Root.Position
			return { X = p.X, Y = p.Y, Z = p.Z }
		end,
		place = function(userId: number, at: Point)
			Characters.Teleport(userId, CFrame.new(at.X, at.Y, at.Z) * CFrame.Angles(0, math.rad(at.Yaw or 0), 0))
		end,
		protect = function(userId: number, on: boolean?): boolean?
			local e = Characters.GetEntity(userId)
			if not e then return nil end
			local was = e.Fighter.KOProtected
			e.Fighter.KOProtected = on
			return was
		end,
		clock = os.clock,
		wait = function(seconds: number) task.wait(seconds) end,
		log = print,
	}
end

-- Studio entry: players as Players or user ids; site as a CFrame, a Vector3 or a Point.
function SiteWait.hold(options: { players: { any }, site: any, area: string?, timeout: number?, protect: boolean? }): Report
	local ids: { number } = {}
	for _, p in options.players do
		table.insert(ids, if typeof(p) == "Instance" then (p :: Player).UserId else p)
	end
	local s = options.site
	local site: Point
	if typeof(s) == "CFrame" then
		local _, yaw = (s :: CFrame):ToEulerAnglesYXZ()
		site = { X = s.X, Y = s.Y, Z = s.Z, Yaw = math.deg(yaw) }
	elseif typeof(s) == "Vector3" then
		site = { X = s.X, Y = s.Y, Z = s.Z }
	else
		site = s
	end
	return SiteWait.run({ players = ids, site = site, area = options.area, timeout = options.timeout, protect = options.protect },
		SiteWait.studio())
end

return SiteWait
