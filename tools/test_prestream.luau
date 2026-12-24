--!nonstrict
-- PreStream (perf-lag, 8 Dec 2026): a long move's destination is streamed to the client before the pivot. Studio queue
-- 12 measured the arrival burst (574 ms in three frames at the Wyrm court) with the stream request sent in the same frame
-- as the pivot. This pins the helper's contract with fakes for the engine calls, and that the court portal, altar travel
-- and both fade transits start the stream before they pivot.
-- Run from the project root: python3 tools/lune_compat.py tools/test_prestream.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name, condition)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function load(path)
	return luau.load(fs.readFile(path), { debugName = path, environment = { Vector3 = roblox.Vector3 } })()
end
local V = roblox.Vector3.new

local S = load("src/server/Services/PreStream.luau")

-- 1. Defaults match CharacterService.Teleport's own threshold, and the engine calls are the seams.
check("range is Teleport's 128 studs", S.Range == 128)
check("one request may take 5 s", S.Timeout == 5)
check("engine seams are functions", type(S.Request) == "function" and type(S.Spawn) == "function" and type(S.Wait) == "function")
check("Teleport still streams moves over 128 studs itself", string.find(fs.readFile("src/server/CharacterService.luau"),
	"(e.Root.Position - cframe.Position).Magnitude > 128", 1, true) ~= nil)

-- Fakes: a clock the waits advance, a spawn that parks the request until the test lets it finish.
local now, parked, requests = 0, {}, {}
S.Clock = function() return now end
S.Wait = function(seconds) now += seconds end
S.Spawn = function(fn) table.insert(parked, fn) end
S.Request = function(player, position, timeout) table.insert(requests, { player = player, position = position, timeout = timeout }) end
local function finish() local fns = parked; parked = {}; for _, fn in fns do fn() end end
local player = { Name = "fake" }

-- 2. A short move or no player starts nothing and never waits.
local ready = S.start(player, V(0, 0, 0), V(100, 0, 0))
check("short move: no request", #parked == 0 and #requests == 0)
check("short move: ready at once", ready(5) == true and now == 0)
check("no player: ready at once", S.start(nil, V(0, 0, 0), V(5000, 0, 0))(5) == true and #parked == 0)

-- 3. A long move requests the destination before the caller pivots, and the waiter returns as soon as it is in.
ready = S.start(player, V(0, 0, 0), V(5000, 10, 0))
check("long move: one request parked", #parked == 1)
finish()
check("request carries the player, the destination and the timeout", #requests == 1 and requests[1].player == player
	and requests[1].position == V(5000, 10, 0) and requests[1].timeout == 5)
check("streamed: waiter true without waiting", ready(1) == true and now == 0)

-- 4. A stream slower than the budget: the waiter gives up at the budget, counted from start, and says so.
now, requests = 0, {}
ready = S.start(player, nil, V(0, 0, 9000)) -- unknown origin still streams
now = 0.4 -- the caller's fade
local got = ready(1)
check("slow stream: waiter false at the budget", got == false and now >= 1 and now < 1 + S.Poll + 1e-9)
finish()
check("slow stream: true once it lands", ready(0) == true)

-- 5. A head start only: a zero budget never yields.
now = 0
ready = S.start(player, V(0, 0, 0), V(0, 0, 9000))
check("zero budget: no wait", ready(0) == false and now == 0)
finish()

-- 6. A failing request (player left, place not streaming) ends the wait instead of erroring.
S.Request = function() error("RequestStreamAroundAsync failed") end
now = 0
ready = S.start(player, V(0, 0, 0), V(0, 0, 9000))
finish()
check("failed request: waiter returns, no error", ready(1) == true and now == 0)

-- 7. Call sites: each long-move path starts the stream before it pivots.
local function before(path, startNeedle, pivotNeedle, from)
	local src = fs.readFile(path)
	local a = string.find(src, startNeedle, from or 1, true)
	local b = a and string.find(src, pivotNeedle, a, true)
	return a ~= nil and b ~= nil
end
check("court portal (BossArenas) waits for the stream, then pivots",
	before("src/server/Services/BossArenas.luau", "PreStream.start(player, e.Root.Position, destination)(PORTAL_STREAM)", "Characters.Teleport(e.Id"))
check("altar travel (WorldService) waits for the stream, then pivots",
	before("src/server/Services/WorldService.luau", "PreStream.start(player, if entity then entity.Root.Position else nil, at)(TRAVEL_STREAM)", "Characters.Teleport(s.UserId"))
check("altar travel checks again after the wait",
	before("src/server/Services/WorldService.luau", "(TRAVEL_STREAM)", "refusal, origin = travelRefusal(s, altarId)"))
check("transit (OverworldService.carry) streams behind its fade",
	before("src/server/Services/OverworldService.luau", "PreStream.start(player, e.Root.Position, destination.Position)", "task.delay(FADE, function()"))
check("Sanctuary portal waits for the stream, then cues the fade and teleports",
	before("src/server/Services/SanctuaryService.luau", "arrivalCFrame(DESTINATION).Position)(PORTAL_STREAM)", 'Characters.Cue("PortalTransit"')
	and before("src/server/Services/SanctuaryService.luau", 'Characters.Cue("PortalTransit"', "Characters.Teleport(userId, arrivalCFrame(DESTINATION))"))
check("PreStream is mapped in the Rojo tree", string.find(fs.readFile("default.project.json"), '"src/server/Services/PreStream.luau"', 1, true) ~= nil)

print(string.format("prestream: %d passed, %d failed", passed, failed))
if failed > 0 then error("prestream failed") end
