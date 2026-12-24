--!nonstrict
-- SkarnStorm, the one source of wind and rain in his fight: what a player at a spot is told at each moment, from the cues the server sends. Pure
-- numbers; it does not show the rain. Run from the project root: lune run tools/test_skarn_storm.luau
local Roblox = require("@lune/roblox") :: any -- a direct @lune import also puts this suite in lune_compat --all (verify_all)
local Scene = require("./rig_scene")
local V3 = Scene.V3
local clock = 0
local Storm = Scene.load("src/shared/SkarnStorm.luau", { workspace = { GetServerTimeNow = function() return clock end }, os = { clock = function() return clock end } })
local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local HE, AT = V3.new(0, 15, 0), V3.new(50, 3, 0)
local function speed(s) return s.Wind.X end -- the player stands on +X: above 0 is away from him
local function told(kind, time, data) return { Kind = kind, Source = -5, Time = time, Data = data } end
local function near(a, b, t) return math.abs(a - b) <= (t or 1e-6) end

local f = Storm.new()
local s = Storm.sample(f, HE, 0, AT, 10)
check("he stands: the wind goes out from him, 14 studs a second, in full rain", near(speed(s), 14) and near(s.Wind.Z, 0) and s.Rain == 1 and not s.Still and s.Quiet == 0 and s.Spots == nil)
check("on his other side it leans the other way", Storm.sample(f, HE, 0, V3.new(-50, 3, 0), 10).Wind.X < 0)
check("he flies: stronger, and stronger still on the stroke", speed(Storm.sample(f, HE, 1, AT, 10, 0)) > 14 and speed(Storm.sample(f, HE, 1, AT, 10, 1)) > speed(Storm.sample(f, HE, 1, AT, 10, 0)))
check("exactly under him there is no wind and no error", Storm.sample(f, HE, 0, HE, 10).Wind.Magnitude == 0)

-- first sight
Storm.hear(f, told("BossIntro", 20, { boss = "AzureWyrm" }))
s = Storm.sample(f, HE, 0, AT, 20.5)
check("first sight: everything stands still for a second", s.Still and s.Quiet == 1 and speed(s) == 0)
check("sound is back exactly at its end", Storm.sample(f, HE, 0, AT, 21).Quiet == 0 and Storm.sample(f, HE, 0, AT, 20.8).Quiet == 1)
do -- with his arrival scene: the storm blows while he wakes, stops for the second before the roar, and falls with it
	local g = Storm.new()
	Storm.hear(g, told("BossIntro", 50, { boss = "AzureWyrm", arrival = 0, roar = 58.65 }))
	local waking, held, roar = Storm.sample(g, HE, 0, AT, 55), Storm.sample(g, HE, 0, AT, 58.2), Storm.sample(g, HE, 0, AT, 59.3)
	check("the scene: storm, one still second before the roar, storm", waking.Rain == 1 and speed(waking) > 13 and not waking.Still and held.Still and speed(held) == 0 and not roar.Still and speed(roar) > 13)
	Storm.hear(g, told("BossOrbit", 53, {}))
	check("everybody skipped it: no still second in the middle of the fight", g.Began == nil and not Storm.sample(g, HE, 0, AT, 58.2).Still)
	g = Storm.new() -- skipped inside the still second itself
	Storm.hear(g, told("BossIntro", 50, { boss = "AzureWyrm", arrival = 0, roar = 58.65 }))
	Storm.hear(g, told("Telegraph", 58, { move = "AzureTail", stage = "mark", impact = 59.15 }))
	local at, later = Storm.sample(g, HE, 0, AT, 58.02), Storm.sample(g, HE, 0, AT, 58.35)
	check("skipped inside the still second: he attacks, so the sky lets go at once and the wind comes back without a jolt", not at.Still and speed(at) < 2 and near(speed(later), 14) and later.Quiet == 0)
end
s = Storm.sample(f, HE, 0, AT, 21.7)
check("then all of it falls", not s.Still and s.Rain == 1 and s.Quiet == 0 and near(speed(s), 14))

-- the hush and the seven bolts
local places = {}
for i = 1, 7 do places[i] = { x = i * 20, y = 0, z = 0, impact = 32 + (i - 1) * 0.24 } end
Storm.hear(f, told("BossHush", 30, { start = 30, finish = 30.8, radius = 10, points = places }))
check("the hush begins with the storm still blowing", speed(Storm.sample(f, HE, 0, AT, 30)) > 13)
s = Storm.sample(f, HE, 0, AT, 30.3)
check("a quarter second on, nothing moves and it is quiet, and the seven places are known", s.Still and speed(s) == 0 and s.Quiet == 1 and #s.Coming == 7 and s.Spots == nil)
s = Storm.sample(f, HE, 0, AT, 30.9)
check("then rain falls there at once, and the calm goes on", speed(s) == 0 and not s.Still and s.Quiet == 1 and #s.Spots == 7 and s.Coming == nil)
Storm.hear(f, told("Telegraph", 30.8, { move = "DescendingThunder", stage = "mark", x = 20, y = 0, z = 0, radius = 10, impact = 32 }))
Storm.hear(f, told("BossHazard", 30.8, { move = "DescendingThunder", stage = "mark", stray = true, x = 5, y = 0, z = 0, radius = 9, impact = 31.9 }))
s = Storm.sample(f, HE, 0, AT, 31.5)
check("rain falls on the seven spots only", s.Spots ~= nil and #s.Spots == 7 and s.SpotRadius == 10 and speed(s) == 0)
s = Storm.sample(f, HE, 0, AT, 32.1)
check("the struck spot is dry, six are left", #s.Spots == 6 and s.Spots[1].X == 40)
check("sound is back with the first bolt", Storm.sample(f, HE, 0, AT, 31.99).Quiet == 1 and Storm.sample(f, HE, 0, AT, 32.35).Quiet == 0)
Storm.hear(f, told("BossHazard", 32, { move = "DescendingThunder", stage = "strike", x = 20, y = 0, z = 0, impact = 32 }))
check("a strike is not a new spot", #Storm.sample(f, HE, 0, AT, 32.1).Spots == 6)
s = Storm.sample(f, HE, 0, AT, 32 + 6 * 0.24 + 0.7)
check("after the last bolt the storm is whole again", s.Spots == nil and near(speed(s), 14) and s.Rain == 1 and s.Quiet == 0)

-- broken in the hush
Storm.hear(f, told("BossHush", 40, { start = 40, finish = 40.8, radius = 10, points = {} }))
Storm.hear(f, told("BossHazardCancel", 40.4, { move = "DescendingThunder", boss = "AzureWyrm" }))
s = Storm.sample(f, HE, 0, AT, 40.75)
check("broken in the hush, the storm is back within a third of a second", not s.Still and s.Coming == nil and near(speed(s), 14) and s.Quiet == 0 and speed(Storm.sample(f, HE, 0, AT, 40.42)) < 2)

-- gale, breath, vanish
Storm.hear(f, told("Telegraph", 50, { move = "WingSweep", stage = "mark", impact = 51.15 }))
check("the gale rises to 40 at the blow and dies down", near(speed(Storm.sample(f, HE, 0, AT, 51.15)), 40) and speed(Storm.sample(f, HE, 0, AT, 50.3)) > 14 and near(speed(Storm.sample(f, HE, 0, AT, 51.8)), 14))
Storm.hear(f, told("Telegraph", 60, { move = "HeavenlyBreathRun", stage = "mark", impact = 62, duration = 3, safe = 22, tugs = { 60.6, 61.3 } }))
s = Storm.sample(f, HE, 1, AT, 61.9)
check("he breathes in: the wind turns to him and the rain thins", near(speed(s), -30) and s.Rain < 0.25)
check("each tug is seen in the rain", speed(Storm.sample(f, HE, 1, AT, 60.6)) < -50 and speed(Storm.sample(f, HE, 1, AT, 61.3)) < -50 and near(speed(Storm.sample(f, HE, 1, AT, 61.05)), -30, 1.5))
s = Storm.sample(f, HE, 1, AT, 62.6)
check("he breathes out: away from him, in full rain", near(speed(s), 45) and s.Rain == 1)
check("he breathes out: calm under him, where the banner sends the player", Storm.sample(f, HE, 1, V3.new(2, 3, 0), 63).Wind.Magnitude < 5 and Storm.sample(f, HE, 1, V3.new(11, 3, 0), 63).Wind.Magnitude < 23)
Storm.hear(f, told("BossTeleport", 70, { stage = "warn", x = 100, y = 0, z = 0, impact = 71.5 }))
check("gone: it leans away from where he will come back, and still does while his body is on its way", speed(Storm.sample(f, HE, 0, AT, 71)) < 0 and speed(Storm.sample(f, HE, 0, AT, 71.6)) < 0)
check("then from him, wherever he stands", speed(Storm.sample(f, HE, 0, AT, 72.6)) > 0)

-- no jump from frame to frame, in any of it (the vanish apart: there the source itself moves), and only sound numbers
do
	local g = Storm.new()
	Storm.hear(g, told("BossIntro", 0, {}))
	local cues = { { 5, "Telegraph", { move = "WingSweep", impact = 6.15 } }, { 10, "BossHush", { start = 10, finish = 10.8, radius = 10, points = { { x = 9, y = 0, z = 0, impact = 12 } } } },
		{ 20, "Telegraph", { move = "HeavenlyBreathRun", impact = 22, duration = 3, safe = 22, tugs = { 20.6, 21.3 } } }, { 21.8, "BossHazardCancel", {} },
		{ 24, "Telegraph", { move = "HeavenlyBreathRun", impact = 26, duration = 3, safe = 22, tugs = { 24.6, 25.3 } } }, { 30, "BossDefeated", {} } }
	local worst, moment, last, sound = 0, 0, nil, true
	for frame = 0, 35 * 60 do
		local now = frame / 60
		while cues[1] and now >= cues[1][1] do local q = table.remove(cues, 1); Storm.hear(g, told(q[2], q[1], q[3])) end
		g.Aloft = if now > 14 and now < 19 then math.clamp((now - 14) * 4, 0, 1) else 0 -- he climbs, stays up, and drops in one frame
		local w = Storm.sample(g, HE, g.Aloft, AT, now)
		if last and math.abs(speed(w) - last) > worst then worst, moment = math.abs(speed(w) - last), now end
		last = speed(w)
		if w.Rain ~= w.Rain or w.Rain < 0 or w.Rain > 1 or w.Quiet < 0 or w.Quiet > 1 then sound = false end
	end
	check(string.format("the wind never jumps: at most %.1f studs a second in one frame, at %.2f s", worst, moment), worst < 13)
	check("rain and quiet stay between 0 and 1", sound)
	check("laid to rest: the wind drops and the rain stops", last == 0 and Storm.sample(g, HE, 0, AT, 34).Rain == 0)
end

-- the client's one storm: only his, only with the server's mark on him, and only near his court
do
	local heard
	local function being(marks, height) return { Root = { Position = V3.new(0, height or 18, 0), Parent = true }, Model = { GetAttribute = function(_, k) return marks[k] end } } end
	local marks = { AsuraStorm = true, AsuraBossAwaiting = true }
	local he, other = being(marks), being({})
	local state = { Entities = { [-5] = he, [-9] = other }, OnCue = function(_, l) heard = l; return function() end end }
	function state:Get(id) return self.Entities[id] end
	Storm.listen(state, V3.new(0, 0, 0))
	clock = 100
	check("no storm while he sleeps in his court", Storm.here(AT) == nil and Storm.fight() == nil)
	heard({ Kind = "BossIntro", Source = -9, Time = 100, Data = {} }); heard({ Kind = "BossIntro", Source = -77, Time = 100, Data = {} })
	check("another boss, or one not here, starts none", Storm.here(AT) == nil)
	marks.AsuraBossAwaiting = nil
	heard({ Kind = "BossIntro", Source = -5, Time = 100, Data = {} })
	check("his first cue does", Storm.here(AT) ~= nil and Storm.here(AT).Still and Storm.fight().Began == 100)
	clock = 110
	local ground = Storm.here(AT).Wind.X
	he.Root.Position = V3.new(0, 50, 0)
	check("aloft the wind is stronger", Storm.here(AT).Wind.X > ground)
	check("who only walks the trail has no storm of his", Storm.here(V3.new(400, 3, 0)) == nil and Storm.here(V3.new(300, 3, 0)) ~= nil)
	marks.AsuraStorm = nil
	check("without the server's mark there is no storm", Storm.here(AT) == nil)
	marks.AsuraStorm = true
	check("one who comes late, with no cue heard, stands in it at once", Storm.here(AT) ~= nil and Storm.here(AT).Rain == 1 and not Storm.here(AT).Still)
	he.Root.Parent = nil
	check("none when his body has gone", Storm.here(AT) == nil and Storm.fight() == nil)
end
check("the module is in the place and the client starts it", string.find(require("@lune/fs").readFile("default.project.json"), "src/shared/SkarnStorm.luau", 1, true) ~= nil
	and string.find(require("@lune/fs").readFile("src/client/Bootstrap.client.luau"), "SkarnStorm.listen(state", 1, true) ~= nil)
print(string.format("skarn storm: %d passed, %d failed", passed, failed))
if failed > 0 then error("failed") end
