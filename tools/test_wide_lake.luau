--!nonstrict
-- Anselm's much larger round ring (AsuraWideLake; creator, 26 Dec 2026): its shape, its two-step start, what sinks in it, the six
-- reflections near its middle and the table of times for the red lake. Run: python tools/lune_compat.py tools/test_wide_lake.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local V, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function read(path) return (string.gsub(fs.readFile(path), "\r\n", "\n")) end
local function env(more)
	local e = { Vector3 = V, CFrame = CF, Color3 = roblox.Color3, Vector2 = roblox.Vector2, Enum = roblox.Enum }
	for k, v in more or {} do e[k] = v end
	return e
end
local function world(value)
	local workspace = if value ~= "none" then { GetAttribute = function(_, name) return if name == "AsuraWideLake" then value else nil end } else nil
	local L = luau.load(read("src/shared/LandmarkLayout.luau"), { debugName = "LandmarkLayout", environment = env({ workspace = workspace }) })()
	local O = luau.load(read("src/shared/Overworld.luau"), { debugName = "Overworld", environment = env({ workspace = workspace,
		require = function(path) assert(path == "./LandmarkLayout", path); return L end }) })()
	return O, L
end

-- 1. Off, in every way it can be off: the ring of today.
for _, value in { "none", false, "true", 1 } do
	local k = world(value).shenLake()
	check("off with " .. tostring(value) .. ": the old ring", k.Arena.Radius == nil and k.Arena.Size.X == 170 and k.Arena.Size.Z == 180
		and k.Gate.Field == nil and k.Gate.Meet == nil and k.Gate.Trigger.Size.X == 170)
end

-- 2. The shape.
local O, L = world(true)
local lake, bw = O.shenLake(), L.Landmarks.Bellwood
local A, G = lake.Arena, lake.Gate
local R, mid = A.Radius, V.new(A.Center.X, 0, A.Center.Z)
local function flat(p) return V.new(p.X, 0, p.Z) end
local function out(p) return (flat(p) - mid).Magnitude - R end -- studs outside the ring
local exit = L.kitToWorld(bw, bw.Tunnel.Passage[#bw.Tunnel.Passage])
check("nearly twice as wide as today", R >= 150)
check("the stair foot and the way back stay outside it", out(lake.StairToe) >= 15 and out(G.Outside) > 5)
check("forty studs stay free before the tunnel's mouth", out(exit) >= 40)
check("clear of the gate towers", out(L.gateSpot(bw)) >= bw.Basin.Gate.Radius)
local shore = true
for i = 1, 72 do
	local a = math.rad(i * 5)
	shore = shore and L.basinEllipse(bw, mid.X + math.cos(a) * R, mid.Z + math.sin(a) * R, -20) < 1
end
check("the whole ring lies on the lake, twenty studs from the shore at least", shore)
check("whoever is set back into it lands on the water inside", O.contains(A, G.Inside.X, G.Inside.Y, G.Inside.Z) and out(G.Inside) < -12)
check("a corner of the square round it is not in it", not O.contains(A, A.Center.X + R - 2, A.Center.Y, A.Center.Z + R - 2))
check("he waits in the middle", (flat(lake.BossSpawn) - mid).Magnitude < 1e-6)

-- 3. The wall: no gap, and nobody pressed against it counts as outside.
local Faces = luau.load(read("src/shared/ArenaFaces.luau"), { debugName = "ArenaFaces" })()
do
	local pieces, tight, inner = Faces.round(R + 1, 48), true, math.huge
	for i, w in pieces do
		local n = pieces[i % #pieces + 1]
		local function edge(piece, side)
			return (CF.new(V.new(piece.Offset[1], 0, piece.Offset[3])) * CF.Angles(0, math.rad(piece.Yaw), 0) * CF.new(0, 0, side * piece.Size[3] / 2)).Position
		end
		local gap = math.min((edge(w, 1) - edge(n, -1)).Magnitude, (edge(w, -1) - edge(n, 1)).Magnitude)
		tight = tight and gap < 0.5
		inner = math.min(inner, V.new(w.Offset[1], 0, w.Offset[3]).Magnitude - w.Size[1] / 2)
	end
	check("the wall is closed all round", #pieces == 48 and tight)
	check("its inner face lies on the ring's edge", math.abs(inner - R) < 1e-6)
	check("BossArenas builds it one stud out", read("src/server/Services/BossArenas.luau"):find("Faces.round(radius + 1, 48)", 1, true) ~= nil)
end

-- 4. BossMotion.clamp keeps him twelve studs off it, all round.
do
	local source = read("src/server/Services/BossMotion.luau")
	local body = source:match("(function Motion%.clamp.-\nend\n)")
	local clamp = luau.load("local Motion, Characters, World = {}, ...\n" .. body .. "return Motion.clamp", { debugName = "clamp", environment = env() })(
		{ GetEntity = function() return { Model = { GetAttribute = function() return "GrandmasterShen" end } } end }, { Bosses = { GrandmasterShen = { Arena = A } } })
	local right = true
	for i = 1, 24 do
		local way = V.new(math.cos(i), 0, math.sin(i))
		local far, near = clamp(1, mid + way * 400 + V.yAxis * 7), mid + way * 100 + V.yAxis * 7
		right = right and math.abs((flat(far) - mid).Magnitude - (R - 12)) < 1e-3 and math.abs(far.Y - 7) < 1e-4 and (flat(far) - mid).Unit:Dot(way) > 0.9999 and (clamp(1, near) - near).Magnitude < 1e-3
	end
	check("he keeps twelve studs from the edge on every side, and is left alone inside", right)
end

-- 5. The start, through WorldService's own functions, with pretend players and a clock of our own.
local clock = 100
local LakeRules = require("../src/shared/ShenLakeRules")
local function trial()
	local source = read("src/server/Services/WorldService.luau")
	local function cut(from, to)
		local a = assert(string.find(source, from, 1, true), "missing: " .. from)
		return string.sub(source, a, assert(string.find(source, to, a + 1, true), "missing: " .. to) - 1)
	end
	local w = { entities = {}, sessions = {}, fights = {}, log = {}, lake = { State = "Stilled", Since = 0, Summoners = {} } }
	local boss = { Id = lake.Boss, Title = "", Arena = A, Spawn = lake.BossSpawn, Essence = 1, FogGate = G.Id }
	local HIM = 900
	local function him() w.entities[HIM] = { Root = { Position = V.new(boss.Spawn.X, boss.Spawn.Y, boss.Spawn.Z) }, Fighter = { State = "Idle", ActiveHP = 100, MaxHP = 100 } } end
	him()
	local function note(...) table.insert(w.log, table.concat({ ... }, " ")) end
	local e = {}
	for _, k in { "math", "table", "string", "next", "pairs", "ipairs", "type", "tostring", "assert", "setmetatable", "pcall" } do e[k] = getfenv()[k] end
	e.os = { clock = function() return clock end }
	for k, v in {
		Vector3 = V, CFrame = CF, sessions = w.sessions, fights = w.fights, running = true, lake = w.lake, LakeRules = LakeRules, Overworld = O, hasTelemetry = false,
		Characters = { GetEntity = function(id) return w.entities[id] end, Teleport = function(id, cf) w.entities[id].Root.Position = cf.Position; note("move", id) end,
			Cue = function(kind, id) note(kind, id) end, IsInDuel = function() return false end, Now = function() return clock end },
		World = { contains = function(b, x, y, z) return O.contains(b, x, y, z) end, Bosses = { [boss.Id] = boss }, FogGates = { [G.Id] = G }, CourtGates = {} },
		BossArenas = { ready = function() return true end, loot = function() end }, setGate = function(_, on) w.sealed = on end, FarGate = {},
		AI = { PreviewBoss = function() if not w.entities[HIM] then him() end; return HIM end, SpawnBoss = function() note("rises"); return HIM end,
			StalkBoss = function() note("stalks") end, DespawnBoss = function() w.entities[HIM] = nil end, IsBossPresent = function() return w.entities[HIM] ~= nil end, SetBossTargets = function() end },
		EncounterHandoff = { forget = function() end, release = function() end }, lakeGate = function() return G end,
		BossRules = { lifecycle = function(living, _, present) return if living == 0 or not present then "Reset" else "Running" end },
		publish = function() end, flush = function() end, enqueue = function() end, session = function(id) return w.sessions[id] end,
		task = { wait = function() end, spawn = function(f, ...) f(...) end },
	} do e[k] = v end
	local body = table.concat({
		cut("local function toCFrame(", "\nlocal function inBounds("), cut("local function inBounds(", "\nend") .. "\nend",
		"local function entityPosition(id) local e = Characters.GetEntity(id); return e and e.Root.Position end",
		cut("local function admits(", "\nend") .. "\nend", "local previewAt = {}", cut("local OPEN_COURT_PREVIEW", "local function showRelic("),
		"local function tickLake() end local function setLake(s) lake.State = s end",
		cut("local function endFight(", "local function updateGates()"), cut("local function updateGates()", "\n-------"),
		cut("local function onEvent(", "\n\tif event.Kind ~= \"KO\"") .. "\nend",
		"return { tick = updateGates, endFight = endFight, struck = onEvent }",
	}, "\n")
	local api = luau.load(body, { debugName = "WorldService cut", environment = e })()
	w.tick, w.endFight, w.struck = api.tick, api.endFight, api.struck
	function w.join(id, at, relic)
		w.entities[id] = { Root = { Position = V.new(at.X, lake.StillTop + 3, at.Z) }, Fighter = { State = "Idle" }, Respawning = false, Humanoid = { Health = 100 } }
		w.sessions[id] = { UserId = id, Bosses = {}, Player = { UserId = id, SetAttribute = function(_, k, v) w[k .. id] = v end } }
		w.lake.Summoners[id] = relic or nil
		w.tick()
	end
	function w.go(id, at) w.entities[id].Root.Position = V.new(at.X, lake.StillTop + 3, at.Z); clock += 0.1; w.tick() end
	function w.at(id) return flat(w.entities[id].Root.Position) end
	-- On foot or running, ten looks a second, until it closes or he is there.
	function w.walk(id, to, step)
		while (flat(to) - w.at(id)).Magnitude > step and not w.fights[G.Id] do w.go(id, w.at(id) + (flat(to) - w.at(id)).Unit * step) end
	end
	function w.count(what) local n = 0; for _, line in w.log do if line == what then n += 1 end end return n end
	return w
end
local toe = flat(lake.StairToe)
local inward = (mid - toe).Unit
local across = V.new(-inward.Z, 0, inward.X)
local function round(depth, degrees) return mid + CF.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(-inward) * (R - depth) end

do
	local w = trial()
	w.join(1, toe, true)
	for _ = 1, 100 do w.go(1, toe) end
	check("whoever only stands at the stair foot is not shut in", not w.fights[G.Id] and not w.sealed)
	w.walk(1, mid - inward * (R - 58), 1.6)
	check("fifty-eight studs inside: still open", not w.fights[G.Id])
	w.walk(1, toe, 1.6)
	check("and they may turn back", not w.fights[G.Id] and (w.at(1) - toe).Magnitude < 2)
end
for _, step in { 1.6, 2.9 } do
	local w = trial()
	w.join(1, toe, true)
	w.walk(1, mid, step)
	local deep = -out(w.at(1))
	check("straight in it closes behind them once they are sixty inside (" .. step .. ")", w.sealed == true and deep >= 60 and deep < 60 + 2 * step + 0.1)
	check("he only comes nearer yet: no health bar, no blow", w.count("stalks") == 1 and w.count("rises") == 0 and w.count("FogGateSealed 900") == 0 and w.AsuraEncounter1 == nil and w.sessions[1].Fight == G.Id)
	w.go(1, mid - inward * 40); w.go(1, mid - inward * 29)
	check("forty and twenty-nine studs from him: still not", w.count("rises") == 0)
	w.go(1, mid - inward * 27)
	check("within twenty-eight the fight begins, once", w.count("rises") == 1 and w.count("FogGateSealed 900") == 1 and w.AsuraEncounter1 == lake.Boss)
	w.go(1, mid - inward * 80); w.go(1, mid - inward * 20)
	check("and never twice", w.count("rises") == 1 and w.count("FogGateSealed 900") == 1)
end
for _, side in { 1, -1 } do for _, depth in { 1, 12, 35, 59 } do for _, step in { 1.6, 2.9 } do
	local w, closed = trial(), nil
	w.join(1, toe, true)
	w.walk(1, round(depth, 0), step)
	for degrees = 0, 180 do
		if closed then break end
		w.walk(1, round(depth, side * degrees), step)
		closed = w.fights[G.Id] and degrees
	end
	check(string.format("along the edge, %d studs inside, side %d, step %.1f: it closes long before the tunnel (%s)", depth, side, step, tostring(closed)),
		closed and closed < 75 and out(w.at(1)) < 0 and out(w.at(1)) + depth < 3)
	w.go(1, mid + inward * (R + 6))
	check("and whoever gets past the wall after all is set back inside", out(w.at(1)) < 0)
end end end
do
	local w = trial()
	w.join(1, exit, true)
	w.walk(1, mid, 1.6)
	check("from the tunnel's side the same", w.sealed and -out(w.at(1)) >= 60)
end
do
	local w = trial()
	w.join(1, toe, true); w.walk(1, mid, 1.6)
	w.struck({ Kind = "Whiff", Source = 1, Target = 900 }); w.struck({ Kind = "Evade", Source = 1, Target = 900 }); w.struck({ Kind = "Evade", Source = 900, Target = 7 })
	w.tick()
	check("a miss, a player's own dodge or a stranger's blow does not bring it on", w.count("rises") == 0)
	w.struck({ Kind = "Evade", Source = 900, Target = 1 }) -- what CombatRules says of a blow on whoever cannot be hurt yet
	w.tick()
	check("whoever strikes him first has the fight at once", w.count("rises") == 1)
end
do
	local w = trial()
	w.join(1, toe, true); w.walk(1, mid, 1.6)
	local before = clock
	while w.count("rises") == 0 and clock < before + 60 do w.go(1, w.at(1)) end
	check("and nobody waits longer than twenty-five seconds", clock - before > 24 and clock - before < 25.5)
end
do
	local w = trial()
	w.join(1, toe, true); w.join(2, toe, false); w.join(3, toe, false)
	w.walk(2, mid - inward * 100, 1.6)
	check("a friend without the relic closes nothing alone", not w.fights[G.Id])
	w.go(1, mid - inward * (R - 5))
	check("with its bearer on the water both are taken along, and whoever stayed on the stair is not", w.sealed and w.sessions[1].Fight and w.sessions[2].Fight and not w.sessions[3].Fight and w.count("move 3") == 0)
	w.go(3, mid - inward * 120)
	check("nobody else comes in later", out(w.at(3)) > 0)
	w.entities[1].Fighter.State = "KO"; w.tick()
	check("one falls while he still comes nearer: the other fights on", w.fights[G.Id] ~= nil and w.fights[G.Id].Stalking)
	w.entities[2].Fighter.State = "KO"; w.tick()
	check("both fall: it opens again and he waits", w.fights[G.Id] == nil and w.sealed == false and w.lake.State == "Stilled")
	w.entities[1].Fighter.State = "Idle"; w.go(1, toe); w.tick(); w.walk(1, mid, 1.6)
	check("the next try starts the same way", w.fights[G.Id] ~= nil and w.count("stalks") == 2)
end
do
	local w = trial()
	w.join(1, toe, true); w.walk(1, mid, 1.6); w.go(1, mid - inward * 20)
	w.endFight(G.Id, false)
	for _ = 1, 20 do w.go(1, w.at(1)) end
	check("a fight that broke off does not close again round whoever still stands in the middle", w.fights[G.Id] == nil)
	w.walk(1, toe, 1.6)
	check("and lets them walk out", w.fights[G.Id] == nil and (w.at(1) - toe).Magnitude < 2)
end

-- 6. What stands in the ring sinks, and nobody sinks with it or is walled into it on the way back.
do
	local source = read("src/server/Services/BossArenas.luau")
	local a = assert(source:find("Arenas.SinkTag, Arenas.SinkSeconds", 1, true))
	local body = source:sub(a, assert(source:find("-- Courts (World.CourtGates", a, true)) - 1)
	local home = CF.new(mid + V.yAxis * 10) * CF.Angles(0, 1, 0)
	local p = { CanCollide = true, At = {} }
	local reeds = { CanCollide = false, At = {} }
	for _, part in { p, reeds } do
		function part:IsA() return true end
		function part:GetAttribute(k) return self.At[k] end
		function part:SetAttribute(k, v) self.At[k] = v end
	end
	local at, attributes = home, { AsuraSinkBy = 12 }
	local model = { Parent = true, FindFirstChild = function() return nil end, GetAttribute = function(_, k) return attributes[k] end, SetAttribute = function(_, k, v) attributes[k] = v end, GetPivot = function() return at end,
		PivotTo = function(_, cf) at = cf end, GetDescendants = function() return { p, reeds } end, GetBoundingBox = function() return at * CF.new(1, 0, 0), V.new(10, 8, 6) end }
	local body1 = { Position = mid + V.new(500, 10, 0) }
	local now, threads = 0, {}
	local e = env({ os = { clock = function() return now end }, CollectionService = { GetTagged = function() return { model } end },
		game = { GetService = function() return { GetPlayers = function() return { { Character = { PrimaryPart = body1 } } } end } end },
		task = { spawn = function(f) table.insert(threads, coroutine.create(f)); coroutine.resume(threads[#threads]) end, wait = function() coroutine.yield() end } })
	local sink = luau.load("local Arenas = {}\n" .. body .. "\nreturn sink", { debugName = "sink", environment = e })()
	local function pass(seconds) for _ = 1, seconds * 20 do now += 0.05; for _, t in threads do if coroutine.status(t) == "suspended" then assert(coroutine.resume(t)) end end end end
	sink(true)
	check("whoever stands on a ruin is let down at once, onto the still water", not p.CanCollide)
	pass(5)
	check("it sinks as far as it was told", math.abs(home.Position.Y - 12 - at.Position.Y) < 1e-3)
	body1.Position = home.Position
	sink(false); pass(8)
	check("it does not rise through anybody", math.abs(home.Position.Y - 12 - at.Position.Y) < 1e-3 and not p.CanCollide)
	body1.Position = home.Position + V.new(40, 0, 0)
	pass(2); body1.Position = home.Position; pass(6)
	check("whoever walks into its place while it rises is not walled in", math.abs(home.Position.Y - at.Position.Y) < 1e-3 and not p.CanCollide)
	body1.Position = home.Position + V.new(40, 0, 0); pass(1)
	check("once they are gone it is as it was", p.CanCollide and not reeds.CanCollide and (at.Position - home.Position).Magnitude < 1e-3)
	sink(true); pass(1); sink(false); pass(6)
	check("turned round halfway it comes home too", p.CanCollide and (at.Position - home.Position).Magnitude < 1e-3)
end

-- 6b. The dry walk in the ring sinks with them, and the very same ground comes back.
do
	local source = read("src/server/Services/BossArenas.luau")
	local a = assert(source:find("local grounds: { [Instance]: any } = {}", 1, true))
	local body = source:sub(a, assert(source:find("local function sink(on: boolean)", a, true)) - 1)
	local cells, writes = {}, 0 -- [x y z] = { material, solid, liquid }, world cells of four studs
	local mid2 = V.new(-3700, 152, -2362)
	local turned = CF.lookAt(mid2, mid2 + V.new(-0.9841, 0, 0.1777))
	local function key(x, y, z) return x .. " " .. y .. " " .. z end
	local function there(x, y, z) -- a walk 16 wide and 60 long, its top at 151.5, a rock beyond it, water at 150.5
		local p = turned:PointToObjectSpace(V.new(x + 0.5, y + 0.5, z + 0.5) * 4)
		if y == 37 then return if math.abs(p.X) < 9 and math.abs(p.Z) < 31 then { "Rock", 0.875, 0 } elseif p.X > 18 and p.Z > 28 then { "Slate", 0.7, 0.3 } else { "Air", 0, 0.625 } end
		return if y == 38 and math.abs(p.X) < 3 and math.abs(p.Z) < 20 then { "Rock", 0.1, 0 } else { "Air", 0, 0 }
	end
	local function cell(x, y, z) local k = key(x, y, z); cells[k] = cells[k] or there(x, y, z); return cells[k] end
	local terrain = {}
	local function each(region, f)
		local n = region.Size / 4
		for x = 1, n.X do for y = 1, n.Y do for z = 1, n.Z do f(x, y, z, region.Low.X + x - 1, region.Low.Y + y - 1, region.Low.Z + z - 1) end end end
	end
	function terrain:ReadVoxelChannels(region)
		local out = { SolidMaterial = {}, SolidOccupancy = {}, LiquidOccupancy = {} }
		each(region, function(x, y, z, a1, b1, c1)
			for i, name in { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" } do
				local t = out[name]; t[x] = t[x] or {}; t[x][y] = t[x][y] or {}; t[x][y][z] = cell(a1, b1, c1)[i]
			end
		end)
		return out
	end
	function terrain:WriteVoxelChannels(region, _, t)
		writes += 1
		each(region, function(x, y, z, a1, b1, c1) cells[key(a1, b1, c1)] = { t.SolidMaterial[x][y][z], t.SolidOccupancy[x][y][z], t.LiquidOccupancy[x][y][z] } end)
	end
	local grid = { new = function(low, high) return { ExpandToGrid = function()
		local l = V.new(math.floor(low.X / 4), math.floor(low.Y / 4), math.floor(low.Z / 4))
		local h = V.new(math.ceil(high.X / 4), math.ceil(high.Y / 4), math.ceil(high.Z / 4))
		return { Low = l, Size = (h - l) * 4, CFrame = CF.new((l + h) * 2) }
	end } end }
	local earth = luau.load(body .. "\nreturn earth", { debugName = "earth", environment = env({ workspace = { Terrain = terrain }, Region3 = grid, Enum = { Material = { Air = "Air" } } }) })()
	local model = { FindFirstChild = function() return { Size = V.new(16, 8, 60) } end }
	earth(model, turned, 0.01)
	check("nothing is written before it has moved", writes == 0)
	local before = {}
	for k, c in cells do before[k] = table.clone(c) end
	earth(model, turned, 0.5)
	local half, alone, wet = 0, true, true
	for k, c in cells do
		local was = before[k]
		if was[1] == "Rock" then half += if math.abs(c[2] - was[2] / 2) < 1e-6 then 0 else 1; wet = wet and c[3] == (if string.find(k, " 37 ") then 0.625 else 0)
		else alone = alone and c[1] == was[1] and c[2] == was[2] and c[3] == was[3] end
	end
	check("halfway down half of the walk is left, with the lake standing over it", half == 0 and wet)
	check("the water beside it and the rock beyond it are not touched", alone)
	earth(model, turned, 1)
	local left = 0
	for _, c in cells do if c[1] == "Rock" or (c[1] == "Air" and c[2] > 0) then left += 1 end end
	check("all the way down nothing of it stands over 148", left == 0)
	local n = writes
	earth(model, turned, 0.99)
	check("a hair's breadth is no new write", writes == n)
	earth(model, turned, 0.4); earth(model, turned, 0)
	local same = true
	for k, c in cells do for i = 1, 3 do same = same and c[i] == before[k][i] end end
	check("afterwards it is the very same ground, cell for cell", same)
	for i = 0, 80 do earth(model, turned, i / 80) end
	check("one way down is sixteen writes", writes == n + 2 + 16)
end

-- 7. The six lanterns, the six reflections, the table of times.
local Look = luau.load(read("src/shared/LakeLook.luau"), { debugName = "LakeLook", environment = env({ script = { Parent = {} }, require = function() return O end, workspace = { GetAttribute = function() return nil end } }) })()
local feet, kneel, flames = Look.lanterns(), Look.brothers(), Look.flames()
do
	local edge, near, same, uneven = true, true, true, true
	for i, foot in feet do
		local from, to = flat(foot.Position) - mid, flat(kneel[i]) - mid
		edge = edge and math.abs(from.Magnitude - R - Look.Lantern.Out) < 1e-3
		near = near and to.Magnitude > 59.99 and to.Magnitude < 80.01 and kneel[i].Y == lake.StillTop
		same = same and from.Unit:Dot(to.Unit) < math.cos(math.rad(21)) and from.Unit:Dot(to.Unit) > math.cos(math.rad(32)) and (flat(flames[i]) - flat(foot.Position)).Magnitude < 1e-3 and flames[i].Y > lake.StillTop + 10
		uneven = uneven and math.abs(to.Magnitude - (flat(kneel[i % 6 + 1]) - mid).Magnitude) >= 5
	end
	check("six lanterns out at the edge", #feet == 6 and edge)
	check("six brothers sixty to eighty studs round him, each beside his lantern, none in one line with it", #kneel == 6 and near and same)
	check("and never a drawn circle", uneven)
	local old = luau.load(read("src/shared/LakeLook.luau"), { debugName = "LakeLook", environment = env({ script = { Parent = {} }, require = function() return (world(false)) end }) })()
	local kept = true
	for i, foot in old.lanterns() do kept = kept and math.abs(foot:PointToObjectSpace(old.brothers()[i]).Z + 5) < 1e-3 and math.abs(foot:PointToObjectSpace(old.brothers()[i]).X) >= 16 end
	check("in the old ring too: half his robe, half the lantern's foot and a strip of free water lie between them", kept)
end
for _, name in { "Scene", "Short" } do
	local row = Look.Turn[name]
	check(name .. ": six times each, every lantern goes out after his brother is struck", #row.Struck == 6 and #row.Drowned == 6 and (function()
		for i = 1, 6 do if row.Drowned[i] <= row.Struck[i] + 0.3 then return false end end
		return true
	end)())
	local before, right = Look.turnAt(name, 0), true
	for t = 0, 8, 0.05 do
		local now = Look.turnAt(name, t)
		right = right and now.Red >= before.Red
		for i = 1, 6 do right = right and now.Tear[i] >= before.Tear[i] and now.Lamps[i] <= before.Lamps[i] and (t > row.Struck[i] or now.Tear[i] == 0) end
		before = now
	end
	local start, last = Look.turnAt(name, 0), Look.turnAt(name, 8)
	local function all(list, n) for i = 1, 6 do if list[i] ~= n then return false end end return true end
	check(name .. ": whole and clear at the start, all torn, dark and red at the end, never backwards", right and start.Red == 0 and all(start.Tear, 0) and all(start.Lamps, 1)
		and last.Red == 1 and all(last.Tear, 1) and all(last.Lamps, 0))
end
do -- the order of the scene: 6, 1, 4, 3, 5, 2
	local order = { 1, 2, 3, 4, 5, 6 }
	table.sort(order, function(a, b) return Look.Turn.Scene.Struck[a] < Look.Turn.Scene.Struck[b] end)
	check("in the scene they tear 6, 1, 4, 3, 5, 2", table.concat(order, " ") == "6 1 4 3 5 2")
end

-- 8. The light: one wall all round, seen only by whoever is near it; a reflection gone before anybody walks over it.
local function lakeLight(O, Look)
	local nothing = function() return {} end
	return luau.load(read("src/client/Controllers/LakeLight.luau"), { debugName = "LakeLight", environment = env({ script = { Parent = {} }, Instance = { new = nothing },
		game = { GetService = function() return { WaitForChild = function(self, name) return if name == "LakeLook" or name == "Overworld" then name else self end } end },
		require = function(what) return if what == "LakeLook" then Look elseif what == "Overworld" then O else {} end }) })()
end
do
	local Light = lakeLight(O, Look)
	local function wall(at) local list = Light.walls(at, mid, V.new(R * 2, 0, R * 2), R); return #list, list[1] end
	local n, middle = wall(mid)
	local _, close = wall(mid + across * (R - 2))
	local _, off = wall(mid + across * (R - 14))
	check("one wall, unseen from the middle and from fourteen studs, full beside it", n == 1 and middle.Share == 0 and off.Share == 0 and close.Share == 1)
	check("its mist lies on the edge beside them and looks outward", math.abs((flat(close.At.Position) - mid).Magnitude - R) < 1e-3 and close.At.LookVector:Dot(across) > 0.999)
	local seen = Light.seen({ kneel[3] + V.new(18, 0, 0), kneel[5] + V.new(0, 4, 23) })
	check("a reflection is gone within nineteen studs, half there at twenty-three, whole beyond twenty-seven", seen[3] == 0 and seen[5] == 0.5 and seen[1] == 1 and seen[2] == 1)
	local old = world(false)
	local oldLook = luau.load(read("src/shared/LakeLook.luau"), { debugName = "LakeLook", environment = env({ script = { Parent = {} }, require = function() return old end }) })()
	local whole = lakeLight(old, oldLook).seen({ oldLook.brothers()[3] })
	check("in the old ring too", whole[3] == 0 and whole[1] == 1)
end

print(string.format("wide lake: %d passed, %d failed", passed, failed))
assert(failed == 0, failed .. " checks failed")
