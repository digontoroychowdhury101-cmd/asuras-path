--!nonstrict
-- Your own ground first (Workspace.AsuraGroundFirst, Overworld.GroundFirst): whoever joins, travels or wakes gets the ground under them
-- before anything else, and is never set down where none is written. Runs the real functions, cut from their files, on a fake clock.
-- Run from the project root: python tools/lune_compat.py tools/test_ground_first.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function read(path) return (string.gsub(fs.readFile(path), "\r", "")) end
local function between(source, first, last)
	local a = assert(string.find(source, first, 1, true), "not found: " .. first)
	local b = assert(string.find(source, last, a + #first, true), "not found: " .. last)
	return string.sub(source, a, b - 1)
end
local base = { math = math, table = table, string = string, type = type, pairs = pairs, next = next, tostring = tostring, tonumber = tonumber, assert = assert,
	error = error, pcall = pcall, select = select, setmetatable = setmetatable, buffer = buffer, print = print, Vector3 = Vector3, CFrame = CFrame }
local function run(source, name, env)
	return luau.load(source, { debugName = name, environment = setmetatable(env, { __index = base }) })()
end
-- A clock that only task.wait moves: every wait is a coroutine step, taken by tick().
local now, asleep = 0, {}
local function start(fn, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	local ok, wake = coroutine.resume(co, ...)
	assert(ok, wake)
	if coroutine.status(co) ~= "dead" then table.insert(asleep, { co, now + (wake or 0) }) end
end
local function tick(seconds)
	now += seconds
	local due = asleep
	asleep = {}
	for _, one in due do
		if one[2] <= now + 1e-9 then start(one[1]) else table.insert(asleep, one) end
	end
end
local task = { spawn = start, wait = function(s) return coroutine.yield(s or 1 / 60) end, delay = function(s, fn) table.insert(asleep, { coroutine.create(fn), now + s }) end }
local clock = { clock = function() return now end }

local function overworld(value)
	return run(read("src/shared/Overworld.luau"), "Overworld", { Color3 = roblox.Color3, Vector2 = roblox.Vector2, Enum = roblox.Enum,
		workspace = { GetAttribute = function(_, name) return if name == "AsuraGroundFirst" then value else nil end } })
end
local Off, On = overworld(nil), overworld(true)
check("the switch is off unless the place says otherwise", Off.GroundFirst == false and overworld("true").GroundFirst == false and On.GroundFirst == true)

-- 1. The record is read while the server starts.
do
	local here, joined, left = {}, nil, 0
	local Players = { PlayerAdded = { Connect = function(_, fn) joined = fn; return { Disconnect = function() joined = nil end } end },
		GetPlayers = function() local l = {}; for _, p in here do table.insert(l, p) end; return l end,
		GetPlayerByUserId = function(_, id) return here[id] end }
	local loads, unloads, told = {}, {}, {}
	local Persistence = { Load = function(id) loads[id] = (loads[id] or 0) + 1; task.wait(1); if id == 4 then error("refused", 0) end; return { id = id } end,
		Unload = function(id) table.insert(unloads, id) end, InTurn = function(_, _, work) work(); return true end }
	local EarlyLoad = run(read("src/server/Services/EarlyLoad.luau"), "EarlyLoad", { task = task })
	here[1] = { UserId = 1 }
	local finish = EarlyLoad.start(Players, Persistence, function(id, profile) told[id] = profile.id end)
	here[2], here[3], here[4] = { UserId = 2 }, { UserId = 3 }, { UserId = 4 }
	for id = 2, 4 do joined(here[id]) end
	joined(here[2])
	check("early: whoever is here or joins is read at once, once", loads[1] == 1 and loads[2] == 1 and loads[3] == 1)
	here[3] = nil -- gone while the record is read
	tick(1)
	check("early: a read record is passed on; a refused one is left to hydrate", told[1] == 1 and told[2] == 2 and told[4] == nil)
	check("early: whoever left while it was read is released and never announced", told[3] == nil and #unloads == 1 and unloads[1] == 3)
	here[2] = nil -- gone before the ordinary leave connection exists
	finish()
	check("early: at the end of the start whoever has left is released, and nobody else", table.find(unloads, 2) ~= nil and table.find(unloads, 1) == nil and joined == nil)
end
do
	local boot = read("src/server/Bootstrap.server.luau")
	local function at(needle) return assert(string.find(boot, needle, 1, true), needle) end
	check("early: right after the store opens, before the world and the fighters; ended once the leave connection stands",
		at("Persistence.Start()") < at("EarlyLoad.start(") and at("EarlyLoad.start(") < at("\tCharacters.Start()") and at("PlayerRemoving:Connect(release)") < at("\t\tbootLoads()"))
end

-- 2. The writer: the ring round the points first, nearest first; the others keep their order; a slow frame never cuts the ring.
local function terrain(O)
	local services = { Workspace = { Terrain = {} }, ReplicatedStorage = { AsurasPath = { Shared = { Overworld = O } } } }
	local compute = run(read("src/server/Services/OverworldTerrainCompute.luau"), "Compute", { os = os })
	return run(read("src/server/Services/OverworldTerrain.luau"), "OverworldTerrain", { game = { GetService = function(_, n) return services[n] end },
		require = function(m) return m end, task = { wait = function() end }, os = os, warn = function() end, ipairs = ipairs, Enum = roblox.Enum, Region3 = {},
		script = { Parent = { WaitForChild = function() return compute end, FindFirstChild = function() return nil end } } })
end
local Terrain = terrain(On)
local F = On.Frame
do
	local tiles = {}
	for i = 1, 400 do
		tiles[i] = { Key = tostring(i), Order = i, X0 = F.MinX + ((i * 37) % 61) * 128, Z0 = F.MinZ + ((i * 53) % 59) * 128 }
		tiles[i].X1, tiles[i].Z1 = tiles[i].X0 + 128, tiles[i].Z0 + 128
	end
	local px, pz = F.MinX + 3000, F.MinZ + 3000
	local function away(t) return math.sqrt(((t.X0 + t.X1) / 2 - px) ^ 2 + ((t.Z0 + t.Z1) / 2 - pz) ^ 2) end
	Terrain.Ring(tiles, 9, { { px, pz } })
	local whole = true
	for i = 1, 8 do whole = whole and tiles[i].Order == i end
	local ring, order, split = 0, true, true
	for i = 9, 400 do
		if tiles[i].Near then
			ring += 1
			split = split and away(tiles[i]) <= 1280 and (i == 9 or (tiles[i - 1].Near and away(tiles[i - 1]) <= away(tiles[i])))
		else
			split = split and away(tiles[i]) > 1280
			order = order and (tiles[i - 1].Near or i == 9 or tiles[i - 1].Order < tiles[i].Order)
		end
	end
	check("ring: what is written stays where it is", whole)
	check("ring: every tile within 1,280 studs goes first, nearest first", ring > 20 and split)
	check("ring: all others keep their order", order)
	local first = tiles[1]
	Terrain.Ring(tiles, 1, {})
	check("ring: nobody in the world leaves the order alone", tiles[1] == first)
end
do
	local dt, waits = 1 / 60, 0
	local t = 0
	local s = Terrain.NewSlicer(0.006, function() return t end, function() waits += 1; t += dt end, function() return dt end)
	dt = 0.2
	for _ = 1, 20 do t += 0.007; s.Check() end
	local low = s.Scale
	s.Firm = true
	local before = waits
	for _ = 1, 10 do t += 0.007; s.Check() end
	check("ring: a struggling server cuts the far tiles' slice, never the ring's", low < 0.5 and s.Scale >= 1 and waits - before == 10)
	s.Firm = false
	for _ = 1, 20 do t += 0.007; s.Check() end
	check("ring: past the ring the cut is back", s.Scale < 0.5)
end
local planned = {}
for _, tile in Terrain.Plan() do planned[tile.Key] = true end
local function writeAround(x, z, r)
	for i = math.floor((x - r - F.MinX) / 128), math.floor((x + r - F.MinX) / 128) do
		for j = math.floor((z - r - F.MinZ) / 128), math.floor((z + r - F.MinZ) / 128) do Terrain.Manifest[i .. "," .. j] = {} end
	end
end
do
	local a = On.Altars.Altar_MountainRefuge.Spawn
	check("stands: no ground, no", Terrain.Stands(a.X, a.Z, planned) == false)
	writeAround(a.X, a.Z, 100)
	check("stands: the tile underfoot alone is not enough", Terrain.Stands(a.X, a.Z, planned) == false)
	writeAround(a.X, a.Z, 256)
	check("stands: 256 studs all round are", Terrain.Stands(a.X, a.Z, planned) == true)
	check("stands: tiles nobody will write are not waited for", Terrain.Stands(a.X + 3000, a.Z, {}) == true)
	Terrain.Manifest = {}
end

-- 3. Asking for ground, the points the writer follows, and the long transits. The real askGround, carry and focus.
local moves, body, player = {}, nil, { UserId = 7, Parent = true }
local ServiceSource = read("src/server/Services/OverworldService.luau")
local function service(O)
	local env = { Overworld = O, Terrain = Terrain, os = clock, task = task, LEAD = 3, FADE = 0.5, COOLDOWN = 3, PreStream = { start = function() end },
		Players = { GetPlayers = function() return if player.Parent then { player } else {} end }, Characters = {
			GetEntity = function() return body end, IsInDuel = function() return false end, Cinematic = function() end, Cue = function() end,
			Teleport = function(_, cf) table.insert(moves, cf); body.Root.Position = cf.Position end } }
	return run("local running, failed, blockoutDone, total = true, nil, true, 1\nlocal transit, wanted, planned, boarding = {}, {}, {}, {}\nlocal OverworldService = {}\n"
		.. between(ServiceSource, "-- Overworld.GroundFirst. Asks for", "\nlocal function prompt(") .. "\n" .. between(ServiceSource, "local function focus()", "\n-------")
		.. "\nreturn { Ask = askGround, AskAltar = OverworldService.AskAltar, Carry = carry, Focus = focus, Wanted = wanted, Transit = transit, Planned = planned, Fail = function() failed = 'x' end }", "OverworldService cut", env)
end
do
	local s = service(On)
	for key in planned do s.Planned[key] = true end
	local a, gate = On.Altars.Altar_MountainRefuge.Spawn, On.Altars[On.Gateway].Placement
	local function listed(x, z) for _, p in s.Focus() do if math.abs(p[1] - x) < 1 and math.abs(p[2] - z) < 1 then return true end end return false end
	check("ask: a shrine without ground is not ready, and the writer goes there before the player has a body", s.AskAltar(7, "Altar_MountainRefuge") == false and listed(a.X, a.Z))
	check("ask: no shrine, an unknown one, or a place off the map waits for nothing", s.AskAltar(7, nil) and s.AskAltar(7, "Altar_Nowhere") and s.Ask(7, Vector3.new(0, 603, 920)))
	body = { Root = { Position = Vector3.new(0, 603, 920), AssemblyLinearVelocity = Vector3.zero }, Fighter = { State = "Idle" } }
	check("ask: from the lobby the glade is kept coming too", listed(gate.X, gate.Z) and listed(a.X, a.Z))
	writeAround(a.X, a.Z, 256)
	check("ask: once written, yes", s.AskAltar(7, "Altar_MountainRefuge") == true)
	body.Root.Position = Vector3.new(a.X, a.Y, a.Z)
	s.Focus()
	check("ask: whoever has arrived asks for nothing more", next(s.Wanted) == nil and listed(a.X, a.Z))
	-- a lift to a far end that is not written
	local far = On.Altars.Altar_BellTerrace.Spawn
	local there = CFrame.new(far.X, far.Y, far.Z)
	s.Carry(player, there, "x", "x")
	check("carry: the lift waits where it is", #moves == 0)
	tick(0.1); tick(5)
	check("carry: the guard may still rescue them meanwhile", next(s.Transit) == nil)
	check("carry: however long that takes", #moves == 0 and listed(far.X, far.Z))
	s.Carry(player, there, "x", "x") -- a second press adds nothing: one move below
	writeAround(far.X, far.Z, 256)
	tick(0.1); tick(0.5)
	check("carry: and goes once the far end stands", #moves == 1 and moves[1].Position == there.Position)
	Terrain.Manifest = {}
	tick(10)
	s.Carry(player, CFrame.new(a.X, a.Y, a.Z), "x", "x")
	body.Root.Position += Vector3.new(60, 0, 0)
	writeAround(a.X, a.Z, 256)
	tick(0.1); tick(0.5)
	check("carry: never somebody who has walked off meanwhile", #moves == 1)
	Terrain.Manifest = {}
	s.Ask(7, there.Position)
	player.Parent = nil
	check("ask: whoever has left asks for nothing", #s.Focus() == 0)
	player.Parent = true
	s.Fail()
	check("ask: a failed writer keeps nobody waiting", s.Ask(7, there.Position) == true)
	-- off: a lift goes at once, and the points are the two of today
	local o = service(Off)
	for key in planned do o.Planned[key] = true end
	table.clear(moves)
	tick(10)
	body.Root.Position = Vector3.new(a.X, a.Y, a.Z)
	o.Carry(player, there, "x", "x")
	tick(0.5)
	check("off: the lift goes as today", #moves == 1)
	body.Root.Position = Vector3.new(0, 603, 920)
	check("off: nothing is asked for from the lobby", #o.Focus() == 0)
end

-- 4. Joining, travelling, waking, resting.
do
	local boot = read("src/server/Bootstrap.server.luau")
	local ready, awaited, spawned, asked, bounded = false, {}, 0, nil, 0
	local p = { UserId = 7, Parent = true, Kick = function() error("kicked") end, GetAttribute = function() return nil end }
	local profile = { souls = { world = { activeAltar = "Altar_MountainRefuge" } } }
	local function hydrate(on)
		return run("local loading, shuttingDown = {}, false\n" .. between(boot, "local function hydrate(", "\nlocal function release(") .. "\nreturn hydrate", "hydrate", {
			GROUND_FIRST = on, ALTAR_GROUND_WAIT = 20, LOAD_RETRY_DELAY = 1, task = task, warn = print, trace = tostring, syncProfile = function() end,
			Persistence = { Load = function() return profile end, Get = function() return profile end, Unload = function() end, InTurn = function(_, _, work) work(); return true end }, Colosseum = { Recover = function() return true end },
			Characters = { Await = function(id, w) awaited[id] = w end, RefreshRoster = function() spawned += 1 end },
			OverworldWorld = { AskAltar = function(_, id) asked = id; return ready end, WaitSpawnGround = function() bounded += 1; return false end } })
	end
	start(hydrate(true), p)
	tick(0.1); tick(60)
	check("join: no body while there is no ground, however long, and nobody else's arrival gives them one", spawned == 0 and awaited[7] == true and asked == "Altar_MountainRefuge")
	ready = true
	tick(0.1)
	check("join: the body comes with the ground", spawned == 1 and awaited[7] == false and bounded == 0)
	ready = false
	start(hydrate(true), p)
	p.Parent = nil
	tick(0.1)
	check("join: whoever leaves meanwhile gets none", spawned == 1 and #asleep == 0)
	p.Parent = true
	start(hydrate(false), p)
	check("off: joining waits as today, for at most 20 seconds", spawned == 2 and bounded == 1)
end
do
	local cs = read("src/server/CharacterService.luau")
	local wake = run("local hooks = {}\n" .. between(cs, "local function wakeReady(", "\nlocal function handleDefeat(") .. "\nreturn function(h, e) hooks = h; return wakeReady(e) end", "wakeReady", {})
	local yes, no = { WakeReady = function() return true end }, { WakeReady = function() return false end }
	check("wake: not before the ground stands; at once where they fell, without the hook, or if it breaks",
		wake(no, { Id = 7 }) == false and wake(yes, { Id = 7 }) == true and wake({}, { Id = 7 }) == true and wake(no, { Id = 7, SpawnOverride = CFrame.new() }) == true
		and wake({ WakeReady = function() error("x") end }, { Id = 7 }) == true)
	check("wake: the defeat asks it", string.find(cs, "now >= e.RespawnAt and not e.Respawning and wakeReady(e) then", 1, true) ~= nil)
	check("wake: a body lost while it waits is not put back over nothing either", string.find(cs, "clock >= (retryAt[e.Id] or 0) and wakeReady(e) then", 1, true) ~= nil)
	check("join: both rosters pass over whoever is awaited", select(2, string.gsub(cs, "profileReady%(player%) and not awaited%[player%.UserId%] then", "")) == 2)
end
do
	local world = read("src/server/Services/WorldService.luau")
	local ground, went, waited = true, 0, nil
	local altar = { Id = "B", Spawn = { X = 1, Y = 2, Z = 3 }, Radius = 10 }
	local PreStream = { Ground = nil, start = function() return function() waited = now end end }
	local travel = run(between(world, "local TRAVEL_STREAM = 1", "\nlocal function swap(") .. "\nreturn travel", "travel", { task = task, PreStream = PreStream,
		World = { Altars = { B = altar } }, AI = { IsHunting = function() return false end }, nearAltar = function() return { Id = "A" } end, Shrines = { refusal = function() return nil end },
		toCFrame = function(s) return CFrame.new(s.X, s.Y, s.Z) end, altarParts = {}, Recovery = {}, Players = { GetPlayerByUserId = function() return player end }, sessions = setmetatable({}, { __index = function(_, k) return if k == 7 then altar.Session else nil end }),
		Characters = { GetEntity = function() return body end, Teleport = function() went += 1 end, Cue = function() end, GetFighter = function() return nil end },
		restAt = function() return true, "Rest" end })
	altar.Session = { UserId = 7, Altars = { B = true }, Bosses = {} }
	start(travel, altar.Session, "B")
	check("off: travel goes as today", went == 1)
	PreStream.Ground = function() return ground end
	ground = false
	start(travel, altar.Session, "B")
	tick(0.1); tick(30)
	check("travel: still at the shrine while the far one has no ground", went == 1)
	ground = true
	tick(0.1)
	check("travel: then it goes", went == 2 and waited == now)
	ground = false
	altar.Session.Life = 1
	start(travel, altar.Session, "B")
	altar.Session.Life = 2
	tick(0.1)
	ground = true
	tick(0.1)
	check("travel: never somebody who has died and woken since", went == 2)
	start(travel, altar.Session, "B")
	check("travel: and they can ask again", went == 3)
	local opening = read("src/server/Services/OpeningService.luau")
	check("opening: the duel waits for its ground before the loan and the move", (string.find(opening, "PreStream.Ground(id, mine)", 1, true) or 1e9) < (string.find(opening, "CFrame.lookAt(mine, theirs)", 1, true) or 0))
end

-- 5. Every small thing waits for its own ground, not for its whole region's.
do
	local Places = require("../src/shared/GroundPlaces")
	local WorldDefs = require("../src/shared/WorldDefinitions")
	local Biome = require("../src/shared/BiomeDressing")
	local boxes = Places.boxes(WorldDefs.Bosses, Biome)
	local plan = Terrain.Plan()
	local n, empty, count = 0, {}, { Place = 0, Court = 0, Carve = 0 }
	for area, box in boxes do
		n += 1
		count[string.match(area, "^%a+")] += 1
		if #Terrain.TilesUnder(plan, box) == 0 and box.X0 < 0 then table.insert(empty, area) end
	end
	print(string.format("places: %d (%d small, %d courts, %d caves)", n, count.Place, count.Court, count.Carve))
	check("places: every one on the map has ground of its own (" .. table.concat(empty, " ") .. ")", #empty == 0 and count.Place > 20 and count.Court >= 3 and count.Carve >= 2)
	local missing = {}
	local function need(id) if boxes["Place_" .. id] == nil then table.insert(missing, id) end end
	for _, s in require("../src/shared/FindSites").Sites do need(s.Id) end
	for _, s in require("../src/shared/HiddenWalls").Walls do need(s.Id) end
	for _, s in require("../src/shared/BowlMemories").Bowls do need(s.Id) end
	for _, s in require("../src/shared/EasterEggs").sites() do need(s.Id) end
	for _, s in require("../src/shared/WitnessBirds").Crows do need(s.Id) end
	for _, s in require("../src/shared/ClearedGround").Scenes do need(s.Id) end
	for _, room in require("../src/shared/OddCorners").Rooms do need(room.Id); if room.Notice then need(room.Id .. "Notice") end end
	check("places: each kit's every place is in the list (" .. table.concat(missing, " ") .. ")", #missing == 0)
	local largest = 0
	for area, box in boxes do if string.sub(area, 1, 6) == "Place_" then largest = math.max(largest, #Terrain.TilesUnder(plan, box)) end end
	check("places: a small place waits for a few tiles only (" .. largest .. ")", largest <= 9)
	for _, name in { "FindService", "HiddenWallService", "OddCornerService", "BowlMemoryService", "EasterEggService", "WitnessBirdService" } do
		local ready = run(between(read("src/server/Services/" .. name .. ".luau"), "local function regionReady(", "\nend") .. "\nend\nreturn regionReady", name, {})
		local function map(key) return { GetAttribute = function(_, k) return if k == key then 1 else nil end } end
		check(name .. ": its own ground is enough, another's is not, and the region still counts", ready(map("GroundReadySeconds_Place_a"), "Forest", "a") and not ready(map("GroundReadySeconds_Place_b"), "Forest", "a")
			and ready(map("RegionReadySeconds_Forest"), "Forest", "a") and ready(map("AllReadySeconds"), "Forest", "a"))
	end
	-- the caves: cut once their own tiles are there
	local carvable = run("local landLeft, regionTotal, regionDone = {}, { A = 5, B = 5 }, {}\n" .. between(ServiceSource, "local function written(", "\nlocal function carveInteriors(")
		.. "\nreturn function(left, done) landLeft.Carve_x = left; regionDone = done; return carvable('A', { Id = 'x', Through = 'B' }) end", "carvable", {})
	check("caves: cut with their own ground; off, with both regions", carvable(0, {}) and not carvable(1, { A = 5, B = 5 }) and carvable(nil, { A = 5, B = 5 }) and not carvable(nil, { A = 5 }))
	-- the foes: each with its own ground, near ones never behind a far region
	local sites = Terrain.SiteTiles(plan)
	local without, foes = {}, 0
	for _, region in WorldDefs.RegionOrder do
		for _, entry in WorldDefs.spawnsIn(region) do
			if On.Regions[entry.Region] then
				foes += 1
				if not sites["Spawn_" .. entry.Id] then table.insert(without, entry.Id) end
			end
		end
	end
	check("foes: every one on the map has a site the writer reports (" .. foes .. "; without: " .. table.concat(without, " ") .. ")", foes > 20 and #without == 0)
	local attrs, rose, told = {}, {}, {}
	local populate = run("local running = true\n" .. between(read("src/server/Services/WorldService.luau"), "local function populate()", "\nlocal function hooks(") .. "\nreturn populate", "populate", {
		task = task, warn = function(text) table.insert(told, text) end, Overworld = { Root = "Map", Regions = { Far = true, Near = true } }, Workspace = { FindFirstChild = function() return { GetAttribute = function(_, k) return attrs[k] end } end },
		World = { RegionOrder = { "Lobby", "Far", "Near" }, spawnsIn = function(r) return { { Id = r .. "1", Region = r }, { Id = r .. "2", Region = r } } end }, AI = { SpawnMob = function(id) table.insert(rose, id) end } })
	start(populate)
	for _ = 1, 20 do tick(0.1) end
	check("foes: those off the map rise at once, the others wait", table.concat(rose, " ") == "Lobby1 Lobby2")
	attrs.SiteReady_Spawn_Near2 = true
	for _ = 1, 20 do tick(0.1) end
	check("foes: the near one rises while the far region is unwritten", rose[3] == "Near2" and #rose == 3)
	attrs.AllReadySeconds = 1
	for _ = 1, 20 do tick(0.1) end
	check("foes: all of them once, and the watch ends", #rose == 6 and #asleep == 0)
	check("foes: one whose ground never came is named, nobody else", #told == 3 and string.find(told[1], "Far1", 1, true) ~= nil and not string.find(table.concat(told), "Near2", 1, true) and not string.find(table.concat(told), "Lobby", 1, true))
end

do -- resting, waking and travelling call the region's foes back: those whose ground is still to come are left to populate
	local ai = read("src/server/Services/AIService.luau")
	local attrs = {}
	local function await(on)
		return run(between(ai, "local GROUND_TIMEOUT = ", "\nfunction AIService.SpawnMob(") .. "\nreturn awaitGround", "awaitGround", { os = clock, task = task, warn = function() end,
			Overworld = { Active = true, GroundFirst = on, Root = "Map", Regions = { R = true } }, World = { spawnById = function() return { Region = "R" } end },
			Workspace = { FindFirstChild = function() return { Parent = true, GetAttribute = function(_, k) return attrs[k] end } end } })
	end
	check("rest: a foe without ground is passed over at once, not waited for", await(true)("a") == false)
	local got
	start(function() got = await(false)("a") end)
	tick(1)
	check("off: it is waited for, as today", got == nil)
	attrs.SiteReady_Spawn_a = true
	tick(0.1)
	check("rest: with its ground it rises", got == true and await(true)("a") == true)
end

-- 6. The picture lifts only over ground this device has.
do
	local on, hit, paused = true, nil, false
	local p = { Character = {}, GameplayPaused = false }
	local standing = run(between(read("src/loading/Loading.client.luau"), "local GROUND_GRACE", "\nlocal started = ") .. "\nreturn standing", "standing", { os = clock, player = p,
		RaycastParams = { new = function() return {} end }, workspace = { GetAttribute = function() return on end, Raycast = function() return hit end } })
	local root = { Position = Vector3.zero, IsA = function() return true end }
	check("picture: stays while there is nothing underfoot", standing(root) == false)
	hit = {}
	check("picture: lifts over ground", standing(root) == true)
	p.GameplayPaused = true
	check("picture: not while the engine pauses for loading", standing(root) == false)
	now += 16
	check("picture: never longer than 15 seconds after the body", standing(root) == true)
	now, on, hit = 0, nil, nil
	check("off: lifts as today", standing(root) == true)
end

do -- the film's returning player: a Studio attribute, and only on Studio's throwaway records
	local Store, Schema = require("../src/server/ProfileStore"), require("../src/shared/ProfileSchema")
	local source, altar = read("src/server/PersistenceService.luau"), nil
	local record = run(between(source, "local function firstRecord(", "\nlocal dataStore") .. "\nreturn firstRecord", "firstRecord",
		{ Engine = Store, Schema = Schema, workspace = { GetAttribute = function() return altar end } })
	local function loaded()
		local store = Store.new({ UpdateAsync = function(_, key, callback) return callback(Store.Copy(record(key))) end }, Schema,
			{ owner = "t", now = os.time, wait = function() end, attempts = 1, leaseSeconds = 600 })
		return assert(store:Load(7)).souls.world.activeAltar
	end
	check("studio: without the attribute everybody is new", record("Player_7") == nil and loaded() == "Altar_SanctuaryBonfire")
	altar = "Altar_BasinCistern"
	check("studio: with it they last rested there", loaded() == altar)
	check("studio: real records never see it", select(2, string.gsub(source, "firstRecord%(key%)", "")) == 2 and string.find(source, "firstRecord(key)))", 1, true) < string.find(source, "\nelse\n", 1, true))
end

print(string.format("ground first: %d passed, %d failed", passed, failed))
if failed > 0 then error("ground first checks failed") end
