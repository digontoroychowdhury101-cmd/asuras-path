--!nonstrict
-- Nothing a player has earned is lost on the way into their record: who rejoins the same server while their old leave still runs, a boss win while
-- the record store does not answer, and a win under a tenth of the damage (its remembrance must still be earned).
-- The real store, persistence, join and leave (Bootstrap), early load and save queue (WorldService) run here on a pretend clock and a pretend DataStore.
-- Run from the project root: python tools/lune_compat.py tools/test_safe_saves.luau
local fs, luau = require("@lune/fs"), require("@lune/luau")
local Store = require("../src/server/ProfileStore") :: any
local Schema = require("../src/shared/ProfileSchema") :: any
local Arsenal = require("../src/simulation/ArsenalInventory") :: any
local WorldDefs = require("../src/shared/WorldDefinitions") :: any
local passed, failed = 0, 0
local function check(name, condition, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else "")) end
end
local function read(path) return (string.gsub(fs.readFile(path), "\r", "")) end
local function between(source, first, last)
	local a = assert(string.find(source, first, 1, true), "not found: " .. first)
	return string.sub(source, a, assert(string.find(source, last, a + #first, true), "not found: " .. last) - 1)
end
local base = { math = math, table = table, string = string, type = type, pairs = pairs, next = next, tostring = tostring, tonumber = tonumber, assert = assert,
	error = error, pcall = pcall, xpcall = xpcall, select = select, setmetatable = setmetatable, getmetatable = getmetatable, print = print, debug = debug, coroutine = coroutine }
local function run(source, name, env)
	return luau.load(source, { debugName = name, environment = setmetatable(env, { __index = base }) })()
end

-- A clock that only waits move.
local now, asleep = 0, {}
local function start(fn, ...)
	local co = if type(fn) == "thread" then fn else coroutine.create(fn)
	local ok, wake = coroutine.resume(co, ...)
	assert(ok, tostring(wake) .. debug.traceback(co))
	if coroutine.status(co) ~= "dead" then table.insert(asleep, { co, now + (wake or 0) }) end
	return co
end
local frame = 0.05
local function pass(seconds)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now += frame
		local due = asleep
		asleep = {}
		for _, one in due do
			if one[2] <= now + 1e-9 then start(one[1]) else table.insert(asleep, one) end
		end
	end
end
local task = { spawn = start, defer = start, wait = function(s) return coroutine.yield(math.max(s or 0, 0.01)) end }
local clock = { clock = function() return now end, time = function() return 1e6 + math.floor(now) end }
local never = function() end

-- One pretend DataStore, shared by every server of a test. Slow = seconds a call takes; Down = it only gives errors; Lost = it writes, then gives an error.
local function dataStore()
	local db = { Data = {}, Slow = 0, Down = false, Lost = 0, Calls = 0 }
	function db:UpdateAsync(key, fn)
		db.Calls += 1
		if db.Slow > 0 then task.wait(db.Slow) end
		if db.Down then error("503: no answer") end
		local value = fn(Store.Copy(db.Data[key]))
		if value ~= nil then db.Data[key] = Store.Copy(value) end
		if db.Lost > 0 then db.Lost -= 1; error("504: the answer was lost") end
		return Store.Copy(value)
	end
	return db
end

local boot, world = read("src/server/Bootstrap.server.luau"), read("src/server/Services/WorldService.luau")
local servers = 0
local function server(db)
	servers += 1
	local S = { Kicked = {}, Here = {}, Warned = {}, Spawned = 0, Cues = {}, Awaited = {}, Recover = 0, Stains = {}, At = 1 }
	local function warned(...) table.insert(S.Warned, table.concat({ tostring((...)) }, " ")) end
	S.Players = { GetPlayerByUserId = function(_, id) return S.Here[id] end, GetPlayers = function() local l = {}; for _, p in S.Here do table.insert(l, p) end; return l end,
		PlayerAdded = { Connect = function(_, fn) S.EarlyJoin = fn; return { Disconnect = function() S.EarlyJoin = nil end } end } }
	local services = { ReplicatedStorage = { AsurasPath = { ProfileSchema = Schema, Shared = { Config = { Backend = { AutosaveSeconds = 45, LeaseSeconds = 180, StudioLiveData = false } } } } },
		RunService = { IsStudio = function() return false end }, HttpService = { GenerateGUID = function() return "g" .. servers end },
		DataStoreService = { GetDataStore = function() return db end }, Players = S.Players }
	services.ReplicatedStorage.AsurasPath.Config = services.ReplicatedStorage.AsurasPath.Shared.Config
	S.Persistence = run(read("src/server/PersistenceService.luau"), "Persistence", { os = clock, task = task, warn = warned, workspace = {}, require = function(m) return m end,
		script = { Parent = { ProfileStore = Store } }, game = { JobId = "server" .. servers, GetService = function(_, name) return services[name] end } })
	S.Persistence.Start()

	S.Sessions = {}
	local queue = run("local WorldService = {}\n" .. between(world, "local function souls(", "\n-- Read-only mirror") .. "\n" .. between(world, "local function flushPending(", "local placesById") .. "\nlocal function flush(s) s.LastFlush = os.clock(); if s.Unbanked > 0 then local n = s.Unbanked; s.Unbanked = 0\n"
		.. "enqueue(s, 'WorldFlush', function(store) return store:GrantEssence(s.UserId, n) end, function() s.Unbanked += n end) end end\n"
		.. between(world, "-- Blocking flush used", "\n---------") .. between(world, "local function onPlayerDeath(", "\tlocal altar = World.Altars[s.ActiveAltar]") .. "\nend\nreturn { Flush = WorldService.Flush, FlushAll = WorldService.FlushAll, enqueue = enqueue, flush = flush, session = session, die = onPlayerDeath }", "queue", {
		Persistence = S.Persistence, Players = S.Players, MAX_SAFE_INTEGER = 2 ^ 53 - 1, Overworld = {}, destroyStain = never, placeStain = function(_, stain) table.insert(S.Stains, stain.essence) end,
		World = { regionAt = function() return "Forest" end }, Recovery = { claimDeath = function() return true end },
		Characters = { Cue = never, GetEntity = function() return { Root = { Position = { X = S.At, Y = 2, Z = 3 } } } end },
		os = clock, task = task, warn = warned, BUSY_RETRIES = 3, KEEP_PAUSE = 30, ProfileStore = Store, engine = function() return S.Persistence.Engine end, publish = never, sessions = S.Sessions })
	S.Queue = queue

	local env = { GROUND_FIRST = false, ALTAR_GROUND_WAIT = 20, LOAD_RETRY_DELAY = 2, FLUSH_BUDGET = 8, TURN_WAIT = 30, SHUTDOWN_BUDGET = 25, READY_ATTRIBUTE = "Ready", os = clock, task = task, warn = warned, trace = tostring,
		syncProfile = never, characterConnections = {}, shopBudgets = {}, shopBusy = {}, Workspace = { SetAttribute = never }, Wagering = { Close = never }, Players = S.Players,
		Persistence = S.Persistence, Colosseum = { Recover = function() S.Recover += 1; return true end, Disconnect = function() if S.Break then error("disconnect broke") end end, Close = never },
		Characters = { Await = function(id, waiting) S.Awaited[id] = waiting or nil end, RefreshRoster = function()
			for id, player in S.Here do if S.Persistence.Get(id) and not S.Awaited[id] and not player.Body then player.Body = true; S.Spawned += 1; S.session(player) end end
		end },
		OverworldWorld = {}, WorldService = { Flush = function(...) if S.BreakFlush then error("flush broke") end; return queue.Flush(...) end, FlushAll = queue.FlushAll } }
	S.Boot = run("local loading, shuttingDown = {}, false\n" .. between(boot, "local function hydrate(", "\n-- Death and respawn") .. between(boot, "local function shutdown(", "\n---------")
		.. "\nreturn { hydrate = hydrate, release = release, shutdown = shutdown }", "Bootstrap", env)
	S.Env = env
	function S.session(player) return queue.session(player.UserId) end
	function S.join(id)
		local player = { UserId = id, Parent = true, GetAttribute = never, SetAttribute = never }
		player.Kick = function(_, text) S.Kicked[player] = text; S.leave(player) end
		S.Here[id] = player
		start(S.Boot.hydrate, player)
		return player
	end
	function S.leave(player)
		if not player.Parent then return end
		player.Parent = nil
		if S.Here[player.UserId] == player then S.Here[player.UserId] = nil end
		S.Awaited[player.UserId] = nil
		local s = S.Sessions[player.UserId]
		local function worldLeave() -- WorldService's own listener; Roblox does not promise which of the two comes first
			if not s or s.Player ~= player then return end
			s.Leaving = true
			if S.Late then s.Unbanked += S.Late end
			queue.flush(s)
			if not s.Processing and s.Unbanked == 0 then S.Sessions[player.UserId] = nil end
		end
		if not S.BootFirst then worldLeave() end
		start(S.Boot.release, player)
		if S.BootFirst then worldLeave() end
	end
	-- What a player does afterwards must reach the record: the only proof that they really have one.
	function S.saves(id)
		local before, result = db.Data["Player_" .. id].profile.qiEssence, nil
		start(function() result = { S.Persistence.Transaction(id, function(p) p.qiEssence += 7 end) } end)
		pass(20)
		return result ~= nil and result[1] == true and db.Data["Player_" .. id].profile.qiEssence == before + 7, result and result[2] or "no answer"
	end
	function S.lease(id) local r = db.Data["Player_" .. id]; return r and r.session ~= nil end
	function S.earn(id, n) local s = S.Sessions[id]; s.Unbanked += n end
	return S
end
local function essence(db, id) return db.Data["Player_" .. id].profile.qiEssence end

-- 1. Back on the same server while the old leave still runs.
do
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	check("rejoin: an ordinary join has a body and a record", S.Spawned == 1 and (S.saves(1)))
	local had = essence(db, 1)
	S.earn(1, 100)
	db.Slow = 1.5
	S.leave(first); pass(0.5)
	local second = S.join(1); pass(0.5)
	check("rejoin: no body from the old record while the leave still runs", second.Body == nil)
	pass(20)
	check("rejoin: the old visit's last earnings are saved", essence(db, 1) == had + 100, essence(db, 1) - had)
	check("rejoin: not turned away", S.Kicked[second] == nil and second.Parent == true, S.Kicked[second])
	check("rejoin: a body and a fresh live session of their own", second.Body == true and S.Sessions[1] ~= nil and S.Sessions[1].Player == second)
	check("rejoin: what they do afterwards is saved", S.saves(1))
	pass(60)
	check("rejoin: and still after the next autosave", second.Parent == true and (S.saves(1)))
	S.leave(second); pass(30)
	check("rejoin: at the end the record is given back", not S.lease(1) and S.Persistence.Engine.profiles[1] == nil)
end
do -- two leaves in a row, then a third visit
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	db.Slow = 1.5
	S.earn(1, 100); S.leave(first); pass(0.2)
	local second = S.join(1); pass(0.2)
	S.leave(second); pass(0.2)
	local third = S.join(1); pass(40)
	check("two leaves in a row: the third visit plays and is saved", third.Body == true and S.Kicked[third] == nil and (S.saves(1)))
	check("two leaves in a row: nobody who has left gets a body", second.Body == nil)
	pass(60)
	check("two leaves in a row: still saved a minute later", third.Parent == true and (S.saves(1)))
end
for _, wait in { 0.2, 1.4, 1.6, 2.5 } do -- gone in the middle of a load, and back
	local db = dataStore()
	local S = server(db)
	db.Slow = 1.5
	local first = S.join(1); pass(wait)
	S.leave(first); pass(0.2)
	local second = S.join(1); pass(40)
	check("left " .. wait .. " s into a load of 1.5 s, and back: plays and is saved", second.Body == true and S.Kicked[second] == nil and (S.saves(1)))
	S.leave(second); pass(30)
	check("left " .. wait .. " s into a load: nothing is kept at the end", not S.lease(1))
end
do -- the ranked look-up after a load still runs when they leave
	local db = dataStore()
	local S = server(db)
	S.Env.Colosseum.Recover = function() task.wait(3); return true end
	local first = S.join(1); pass(1)
	S.leave(first); pass(0.2)
	local second = S.join(1); pass(40)
	check("left during the ranked look-up, and back: saved", second.Body == true and (S.saves(1)))
end
do -- the store fails for 30 s while they leave and come back
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	S.earn(1, 100)
	db.Down = true
	S.leave(first); pass(1)
	local second = S.join(1); pass(29)
	db.Down = false
	pass(40)
	local third = if second.Parent then second else S.join(1)
	check("store down for 30 s: whoever is turned away is told so in the known words", second.Parent or string.find(S.Kicked[second] or "", "could not be safely loaded", 1, true) ~= nil, S.Kicked[second])
	pass(40)
	check("store down for 30 s: no mark is left behind, the next visit plays and is saved", third.Body == true and (S.saves(1)))
end
do -- a release that wrote and only lost the answer
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	db.Lost = 4
	S.leave(first); pass(12)
	local second = S.join(1); pass(5)
	check("a leave whose answers were lost: the next visit has a real record", second.Body == true and (S.saves(1)))
	pass(60)
	check("a leave whose answers were lost: and is not turned out a minute later", second.Parent == true, S.Kicked[second])
end
do -- a leave the store refused: the record must not stay taken for ever
	local db = dataStore()
	local S, other = server(db), server(db)
	local first = S.join(1); pass(1)
	db.Down = true
	S.leave(first); pass(30)
	db.Down = false
	pass(200)
	local elsewhere = other.join(1); pass(30)
	check("a leave the store refused: another server gets the record within its lease", elsewhere.Body == true and other.Kicked[elsewhere] == nil, other.Kicked[elsewhere])
end
for _, broken in { "Break", "BreakFlush" } do
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	S[broken] = true
	local co = coroutine.create(function() S.leave(first) end)
	S.Env.task = task
	pcall(coroutine.resume, co)
	pass(30)
	S[broken] = nil
	check(broken .. ": a step of the leave that breaks does not keep the record", not S.lease(1))
	local second = S.join(1); pass(35)
	check(broken .. ": and the next visit plays and is saved", second.Body == true and (S.saves(1)))
end
do -- the server closes while a leave runs and the same player waits
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	S.earn(1, 100)
	local had = essence(db, 1)
	db.Slow = 1.5
	S.leave(first); pass(0.5)
	local second = S.join(1); pass(0.2)
	start(S.Boot.shutdown); pass(25)
	check("closing during a leave: the earnings are saved and the record is given back", essence(db, 1) == had + 100 and not S.lease(1))
	check("closing during a leave: who waited is not told a wrong reason", S.Kicked[second] == nil and second.Body == nil)
end
do -- a purchase arrives while the leave runs
	local db = dataStore()
	local S = server(db)
	local first = S.join(1); pass(1)
	db.Slow = 1.5
	S.leave(first); pass(0.4)
	local had, granted = essence(db, 1), nil
	local function buy() start(function() granted = S.Persistence.ProcessReceipt(1, "buy-1", 5, function(p) p.qiEssence += 1000 end) end) end
	buy()
	local second = S.join(1); pass(30)
	if granted ~= true then buy(); pass(10) end -- Roblox asks again until it is told yes
	check("a purchase during a leave: granted once, never lost", granted == true and essence(db, 1) == had + 1000, essence(db, 1) - had)
	buy(); pass(10)
	check("a purchase during a leave: and not twice; the visit is saved", essence(db, 1) == had + 1000 and second.Body == true and (S.saves(1)))
end
do -- records read while the server starts (EarlyLoad): gone while it was read, and back
	local db = dataStore()
	local S = server(db)
	db.Slow = 1.5
	local EarlyLoad = run(read("src/server/Services/EarlyLoad.luau"), "EarlyLoad", { task = task })
	local finish = EarlyLoad.start(S.Players, S.Persistence, never)
	local a = { UserId = 1, Parent = true }
	S.Here[1] = a; S.EarlyJoin(a); pass(0.5)
	S.Here[1] = nil; a.Parent = nil; pass(1.2) -- its unloading runs now
	local b = { UserId = 1, Parent = true, Kick = function(p) S.Kicked[p] = true end, GetAttribute = never, SetAttribute = never }
	S.Here[1] = b; S.EarlyJoin(b); pass(0.1)
	finish()
	start(S.Boot.hydrate, b); pass(30)
	check("early: gone while the record was read, and back: plays and is saved", b.Body == true and S.Kicked[b] == nil and (S.saves(1)))
end
do -- the store itself never hands out a record it is giving back
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	db.Slow = 1
	start(function() S.Persistence.Unload(1) end); pass(0.3)
	local got, why = S.Persistence.Engine:Load(1)
	check("the store: a record on its way back is busy, not loaded", got == nil and why == "Profile is busy", why)
end

-- 2. A boss win while the store does not answer.
local BOSS = "TwinSentinels"
local PAY = WorldDefs.Bosses[BOSS].Essence
local function win(S, s, credited: any)
	-- the same commit as endFight queues, cut from it
	local source = between(world, "enqueue(s, \"BossDefeat\"", "if hasTelemetry then Telemetry.bossWon")
	run("return function(s, userId, fight, boss, credited, helped)\n" .. source .. "\nend", "win", { enqueue = S.Queue.enqueue, next = next, materialList = function() return "" end,
		Characters = { CueTo = function(_, kind, _, data) table.insert(S.Cues, data.paid.essence) end } })(s, s.UserId, { BossId = BOSS, BossEntity = -9 }, { Essence = PAY }, credited ~= false, false)
end
local function wins(db, id) return db.Data["Player_" .. id].profile.souls.world.bosses[BOSS] == true end
for _, seconds in { 8, 30, 100 } do
	local db = dataStore()
	local S = server(db)
	local p = S.join(1); pass(1)
	local had = essence(db, 1)
	db.Down = true
	win(S, S.Sessions[1]); pass(seconds)
	db.Down = false
	pass(40)
	check("a win while the store is down for " .. seconds .. " s is saved", wins(db, 1))
	check("... paid once, and told once (" .. seconds .. " s)", essence(db, 1) == had + PAY and #S.Cues == 1 and S.Cues[1] == PAY, essence(db, 1) - had)
	check("... and the queue is free again (" .. seconds .. " s)", S.Sessions[1].Processing == false and p.Parent == true)
end
do -- the pauses grow: a store in trouble is not hammered
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	db.Down = true
	win(S, S.Sessions[1]); pass(60)
	local calls = db.Calls; pass(60)
	check("a lasting outage: at most a dozen calls in its second minute", db.Calls - calls <= 12 and db.Calls > calls, db.Calls - calls)
end
do -- it wrote, and every answer was lost
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	local had = essence(db, 1)
	db.Lost = 4
	win(S, S.Sessions[1]); pass(60)
	check("a win that was written although only errors came back is not paid twice", wins(db, 1) and essence(db, 1) == had + PAY, essence(db, 1) - had)
	local materials = db.Data.Player_1.profile.inventory.Materials
	check("... nor its materials", materials.SpiritIronOre == 8 and materials.DragoniteCore == 2)
end
do -- an uncredited one the same way: one mark, no pay
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	local had = essence(db, 1)
	db.Lost = 4
	win(S, S.Sessions[1], false); pass(60)
	check("an unpaid win written twice stays unpaid", wins(db, 1) and essence(db, 1) == had and db.Data.Player_1.profile.souls.world.unpaidBosses[BOSS] == true)
end
do -- order, and a refusal
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	local had = essence(db, 1)
	db.Down = true
	win(S, S.Sessions[1])
	S.earn(1, 50); S.Queue.flush(S.Sessions[1]); pass(20)
	db.Down = false
	pass(40)
	check("what was earned behind a waiting win arrives as well", essence(db, 1) == had + PAY + 50, essence(db, 1) - had)
	local ran = 0
	S.Queue.enqueue(S.Sessions[1], "Refused", function() ran += 1; return false, "Invalid boss record" end, nil, true)
	local after = false
	S.Queue.enqueue(S.Sessions[1], "Next", function() after = true; return true end)
	pass(5)
	check("a write the store refuses for good is not repeated and holds nobody up", ran == 1 and after)
end
do -- the player leaves while it waits: the last flush tries at once, and what comes back in time is saved
	local db = dataStore()
	local S = server(db)
	local p = S.join(1); pass(1)
	local had = essence(db, 1)
	db.Down = true
	win(S, S.Sessions[1]); pass(25) -- now in one of the long pauses
	db.Down = false
	S.leave(p); pass(20)
	check("leaving during a pause: the win is written before the record goes back", wins(db, 1) and essence(db, 1) == had + PAY and not S.lease(1))
end
do -- the same at a shutdown
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	db.Down = true
	win(S, S.Sessions[1]); pass(25)
	db.Down = false
	start(S.Boot.shutdown); pass(25)
	check("closing during a pause: the win is written and the record goes back", wins(db, 1) and not S.lease(1))
end
do -- the store stays down through the leave: it ends in time and blocks nobody
	local db = dataStore()
	local S = server(db)
	local p = S.join(1); pass(1)
	db.Down = true
	win(S, S.Sessions[1]); pass(3)
	S.leave(p); pass(60)
	check("store down through the whole leave: the queue ends", S.Sessions[1] == nil)
	local calls = db.Calls; pass(30)
	check("... and nothing goes on calling for someone who has left", db.Calls == calls, db.Calls - calls)
end
do -- a talk with Gao flushes a player who stays: the pauses are not short for good
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	db.Down = true
	win(S, S.Sessions[1]); pass(3)
	start(function() S.Queue.Flush(1, 3) end); pass(60)
	local calls = db.Calls; pass(60)
	check("after a flush of someone who stays, the pauses are long again", db.Calls - calls <= 12, db.Calls - calls)
end
do -- which writes are kept: each of these may be repeated; a death may not
	local kept = {}
	for label, rest in string.gmatch(world, 'enqueue%(s, "(%w+)", function(.-)\n\t*end[^\n]*%f[\n]') do kept[label] = rest end
	for _, label in { "BossDefeat", "RecoverBloodstain", "ActivateAltar", "AbbotBeads" } do
		local at = assert(string.find(world, 'enqueue(s, "' .. label .. '"', 1, true))
		local line = string.sub(world, (string.sub(world, 1, at):match(".*()\n") or 0) + 1, at - 1)
		local close = assert(string.find(world, "\n" .. line .. "end", at, true))
		check(label .. " is kept until it is written", string.match(world, "^\n%s*end, nil, true%)", close) ~= nil)
	end
	check("RecordDeath is not repeated: a second one would take the first one's Essence", string.find(world, 'enqueue(s, "RecordDeath", writeDeath)', 1, true) ~= nil)
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	local e = S.Persistence.Engine
	assert(e:RecordDeath(1, "Forest", 1, 2, 3, 40))
	local stain = e:Souls(1).world.bloodstain
	local had = essence(db, 1)
	assert(e:RecoverBloodstain(1, stain.death))
	local back = essence(db, 1)
	e.profiles[1].profile.souls.world.bloodstain = Store.Copy(stain) -- as if the answer had been lost
	e:RecoverBloodstain(1, stain.death)
	check("a bloodstain taken twice pays once", back == had + stain.essence and essence(db, 1) == back)
	e:ActivateAltar(1, "Altar_BellTerrace", true, true); local once = db.Data.Player_1.profile.souls.world.activeAltar
	e:ActivateAltar(1, "Altar_BellTerrace", true, true)
	check("a shrine lit twice is the same shrine", once == "Altar_BellTerrace" and db.Data.Player_1.profile.souls.world.activeAltar == once)
	e:UnlockSpell(1, "SutraOfMending"); e:UnlockSpell(1, "SutraOfMending")
	check("the beads taken twice teach once", e:Souls(1).inventory.spells.SutraOfMending == true)
end

-- 2b. What a fresh reader found (26 Dec).
do -- the store is silent for longer than the lease lasts
	local db = dataStore()
	local S = server(db)
	local p = S.join(1); pass(1)
	db.Down = true; pass(240)
	check("silent for longer than the lease: they are told, not left playing for nothing", S.Kicked[p] ~= nil)
	db.Down = false; pass(10)
	local again = S.join(1); pass(10)
	check("... and the same server takes them back once the store answers", again.Body == true and S.Kicked[again] == nil and (S.saves(1)), S.Kicked[again])
end
for _, deaths in { 1, 2, 3 } do -- fallen while a win waits
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	S.earn(1, 300); S.Queue.flush(S.Sessions[1]); pass(1)
	local had, fell = essence(db, 1), nil -- the store itself moves a stain to ground that can be reached
	S.Persistence.Engine.RecordDeath = function(self, id, region, x, ...) fell = x; return Store.RecordDeath(self, id, region, x, ...) end
	db.Down = true
	win(S, S.Sessions[1]); pass(1)
	for n = 1, deaths do S.At = n * 100; S.earn(1, 10); S.Queue.die(S.Sessions[1]); pass(6) end
	db.Down = false; pass(40)
	local stain = db.Data.Player_1.profile.souls.world.bloodstain
	check(deaths .. " falls while a win waits: one bloodstain with everything, where they fell last", stain ~= nil and stain.essence == had + PAY + 10 * deaths and fell == deaths * 100 and essence(db, 1) == 0
		and #S.Stains == 1, string.format("%s at %s, purse %d, shown %d", tostring(stain and stain.essence), tostring(fell), essence(db, 1), #S.Stains))
	S.At = 900; S.Queue.die(S.Sessions[1]); pass(2)
	check("... and a fall after that forfeits it, as ever", db.Data.Player_1.profile.souls.world.bloodstain == nil or db.Data.Player_1.profile.souls.world.bloodstain.essence == 0)
end
do -- the autosave comes round while the leave runs and the same player waits
	frame = 1 / 60
	local out = 0
	for n = 0, 59 do
		local db = dataStore()
		local S = server(db)
		local p = S.join(1); pass(43 + n / 30)
		db.Slow = 1.2 + (n % 7) * 0.083
		S.leave(p); pass(0.3 + n % 3 / 60)
		local q = S.join(1); pass(8)
		db.Slow = 0
		if S.Kicked[q] or not q.Body then out += 1 end
	end
	frame = 0.05
	check("the autosave never turns out who waits for their own leave (60 moments)", out == 0, out)
end
do -- a talk begun just before the leave
	local lost = 0
	for back = 5, 7.5, 0.5 do
		local db = dataStore()
		local S = server(db)
		local p = S.join(1); pass(1)
		db.Down = true
		win(S, S.Sessions[1]); pass(8.2)
		start(function() S.Queue.Flush(1, 3) end); pass(0.5)
		S.leave(p); pass(back)
		db.Down = false; pass(20)
		if not wins(db, 1) or S.lease(1) then lost += 1 end
	end
	check("a talk begun just before the leave does not drop the waiting win", lost == 0, lost)
end
do -- Bootstrap hears of the leave first, and the leave adds something late
	local db = dataStore()
	local S = server(db)
	S.BootFirst, S.Late = true, 5
	local p = S.join(1); pass(1)
	db.Slow = 0.5
	S.leave(p); pass(0.1)
	local q = S.join(1); pass(20)
	check("either order of the leave: the next visit has a session of its own", S.Sessions[1] ~= nil and S.Sessions[1].Player == q and not S.Sessions[1].Leaving and (S.saves(1)))
end
do -- the same with something late that is still being written when the next body stands
	frame = 1 / 60
	local without = 0
	for n = 0, 59 do
		local db = dataStore()
		local S = server(db)
		S.BootFirst, S.Late = true, 5
		local p = S.join(1); pass(1)
		db.Slow = 0.4 + (n % 11) / 60
		S.leave(p); pass(0.1 + (n // 11) / 60)
		local q = S.join(1); pass(20)
		if not (q.Body and S.Sessions[1] and S.Sessions[1].Player == q) then without += 1 end
	end
	check("... and never stands there without one (60 moments)", without == 0, without)
	local db = dataStore()
	local S = server(db)
	S.BootFirst, S.Late = true, 5
	local p = S.join(1); pass(1)
	db.Slow = 0.5
	S.leave(p); pass(60)
	check("... and who does not come back leaves no session behind", S.Sessions[1] == nil)
end
do -- a store so slow that a leave outlasts the turn of the next one
	local broken, played = 0, 0
	for n = 0, 26 do -- the three waits come round every third frame: each phase of one against each of the others
		local db = dataStore()
		local S = server(db)
		local p = S.join(1); pass(1)
		db.Down, db.Slow = true, 8 + n // 9 / 60
		S.leave(p); pass(0.2)
		local q = S.join(1); pass(0.2 + n % 3 / 60)
		S.leave(q); pass(20 + n // 3 % 3 / 60)
		local r = S.join(1); pass(13)
		db.Down, db.Slow = false, 1; pass(20)
		if r.Parent and r.Body then
			played += 1
			if not S.saves(1) then broken += 1 end
		end
	end
	frame = 0.05
	check("a leave that comes late never takes the next visit's record away (27 moments)", played > 10 and broken == 0, broken .. " of " .. played)
end
do -- falling again and again while the record is busy with something else
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	S.earn(1, 5000); S.Queue.flush(S.Sessions[1]); pass(1)
	local had = essence(db, 1)
	local e = S.Persistence.Engine
	e.busy[1] = true
	for _ = 1, 4 do S.earn(1, 10); S.Queue.die(S.Sessions[1]); pass(6) end
	e.busy[1] = nil; pass(20)
	local stain = db.Data.Player_1.profile.souls.world.bloodstain
	check("four falls while the record is busy: one bloodstain with everything", stain ~= nil and stain.essence == had + 40 and #S.Stains == 1, stain and stain.essence or "none")
end

-- 3. Under a tenth of the damage: no remembrance until a later win pays for it.
do
	local db = dataStore()
	local S = server(db)
	S.join(1); pass(1)
	local e = S.Persistence.Engine
	local function owns() return Arsenal.owns(e:Souls(1).inventory, BOSS) end
	assert(e:RecordBossDefeat(1, BOSS, PAY, false))
	check("unpaid: no remembrance at the win", not owns())
	assert(e:Save(1))
	check("unpaid: nor at the next save", not owns())
	S.leave(S.Here[1]); pass(5); S.join(1); pass(5)
	check("unpaid: nor at the next visit; the road onward is theirs", not owns() and e:Souls(1).world.bosses[BOSS] == true and e:Souls(1).world.unpaidBosses[BOSS] == true)
	local had = essence(db, 1)
	assert(e:RecordBossDefeat(1, BOSS, PAY, true))
	check("then won properly: remembrance, Essence, mark gone", owns() and essence(db, 1) == had + PAY and e:Souls(1).world.unpaidBosses[BOSS] == nil)
	assert(e:Save(1))
	check("and it stays", owns())
end
do -- a record from before today: the remembrance is already there. Nothing is taken away.
	local raw = Schema.Default(5)
	local Wrapped = Store.WithSouls(Schema)
	local old = Wrapped.Migrate(raw, 5)
	old.souls.world.bosses[BOSS] = true; old.defeatedBosses[BOSS] = true
	old.souls.world.unpaidBosses[BOSS] = true
	Arsenal.award(old.souls.inventory, BOSS)
	local again = Wrapped.Migrate(Store.Copy(old), 5)
	check("who already owns it keeps it", Arsenal.owns(again.souls.inventory, BOSS) and again.souls.world.unpaidBosses[BOSS] == true and again.souls.version == old.souls.version)
	local plain = Wrapped.Migrate(Schema.Default(6), 6)
	plain.souls.world.bosses[BOSS] = true; plain.defeatedBosses[BOSS] = true
	check("a paid win of an old record without the token still gets it", Arsenal.owns(Wrapped.Migrate(Store.Copy(plain), 6).souls.inventory, BOSS))
end
print(string.format("safe saves: %d passed, %d failed", passed, failed))
if failed > 0 then error("safe saves failed") end
