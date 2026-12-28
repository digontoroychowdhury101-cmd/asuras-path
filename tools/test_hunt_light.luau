--!nonstrict
-- The lights under Anselm's lake (HuntLight) stand where the server says, move without a jump between its ten words a second, and leave nothing behind, whichever way they end.
local roblox = require("@lune/roblox")
local Scene = require("./rig_scene")
local V3, CF = roblox.Vector3, roblox.CFrame
local passed, failed = 0, 0
local function check(name: string, ok: any, note: any?) if ok then passed += 1 else failed += 1; print("FAIL " .. name .. " " .. tostring(note or "")) end end

local now, beats, made = 0, {}, {}
local function item(class)
	local o = { ClassName = class }
	function o.Destroy() o.Dead = true; o.Parent = nil end
	if class == "Part" then table.insert(made, o) end
	return o
end
local function strip(o) o.Parts = made; return o end
local drawn = true
local heard, hushed, dim = {}, 0, 0
local lamps, lakeLook = { 1, 1, 1, 1, 1, 1 }, false
local flames = {}
for i = 1, 6 do local a = (i - 0.5) * math.pi / 3; flames[i] = V3.new(math.cos(a) * 98, 14, math.sin(a) * 98) end -- as LakeLook.flames gives them in the wide ring
local lake = { turn = function(state) dim = state.Dim; for i, share in state.Lamps or {} do lamps[i] = share end end }
local env = { script = { Parent = { FindFirstChild = function(_, name) return if name == "LakeLight" then lake else nil end, SpellFx = { arrived = function() return drawn end, flatUnit = function(v, f) local d = V3.new(v.X, 0, v.Z); return if d.Magnitude > 1e-3 then d.Unit else f end },
	SpatialAudio = { preload = function() end, hush = function(q) hushed = q end, play = function(key, at, volume, looped, pitch) local s = { Key = key, At = at, T = now, Pitch = pitch }; table.insert(heard, s); return s end },
	CombatSurfaces = { ground = function() return { Position = V3.new(0, 0, 0) } end } } },
	Instance = { new = item }, Vector3 = V3, CFrame = CF, Color3 = roblox.Color3, Enum = roblox.Enum,
	NumberSequence = { new = function(a) return a end }, ColorSequence = { new = function(c) return c end } }
local services = { RunService = { Heartbeat = { Connect = function(_, fn) local link = { Fn = fn }; function link.Disconnect() link.Off = true end; table.insert(beats, link); return link end } },
	Workspace = { GetServerTimeNow = function() return now end, CurrentCamera = {} }, ReplicatedStorage = { AsurasPath = { Shared = { EffectsPreference = { flash = function(x) return x end }, LakeLook = { on = function() return lakeLook end, flames = function() return flames end }, FindFirstChild = function(self, name) return rawget(self, name) end } } } }
env.game = { GetService = function(_, n) return services[n] end }
local Hunt = Scene.load("src/client/Controllers/HuntLight.luau", strip(env))

local prey, him = { Root = { Parent = true, Position = V3.new(0, 3, 0) } }, { Root = { Parent = true, Position = V3.new(-5, 5, -31) } }
local function tell(state, at, more)
	local way = prey.Root.Position - at
	local d = { move = "HuntingLight", index = 1, target = 7, state = state, x = at.X, y = at.Y, z = at.Z, wx = way.X, wz = way.Z }
	for k, v in more or {} do d[k] = v end
	Hunt.cue({ Kind = "HuntingLight", Source = more and more.source or -1, Data = d }, him, function(id) return if id == 7 then prey else nil end)
end
local function beat(dt) now += dt; for _, l in beats do if not l.Off then l.Fn(dt) end end end
local function alive() local n = 0; for _, p in made do if not p.Dead then n += 1 end end; return n end
local function running() local n = 0; for _, l in beats do if not l.Off then n += 1 end end; return n end

drawn = false; check("without its pictures it is not on: nobody is hunted by what they cannot see", Hunt.on() == false); drawn = true; check("with them it is", Hunt.on() == true)
tell("spent", V3.new(0, -1, -9)); check("a word about a light never seen here makes none", alive() == 0)

-- It wakes far off, swims at them at 26 studs a second, told ten times a second, gathers, leaps, misses and dives.
local A, B, F, T, N, L -- its attachments, in the order they are made
local taps = {}
local new = env.Instance.new
env.Instance.new = function(c) local o = new(c); if c == "Attachment" or c == "Beam" or c == "PointLight" then table.insert(taps, o) end; return o end
Hunt = Scene.load("src/client/Controllers/HuntLight.luau", env)
local at, told = V3.new(3, -1, -36), 0
tell("wake", at)
A, B, F, T, N, L = taps[1], taps[2], taps[3], taps[4], taps[5], taps[6]
local beams, count = {}, 0
for _, o in taps do if o.ClassName == "Beam" then count += 1; local name = string.sub(o.Texture, 14); beams[if beams[name] then "TRAIL" else name] = o end end
check("six strips a light: three lights and his next blow stay under the 32 a picture may cost", count == 6, count)
local last, jump, lag, short, high = nil, 0, 0, 1e9, 0
local function look(dt)
	beat(dt)
	local head = A.WorldCFrame.Position
	if last then jump = math.max(jump, (head - last).Magnitude / dt) end
	last, short = head, math.min(short, (head - B.WorldCFrame.Position).Magnitude)
	high = T.WorldPosition.Y - F.WorldPosition.Y
	lag = (V3.new(F.WorldPosition.X, 0, F.WorldPosition.Z) - V3.new(at.X, 0, at.Z)).Magnitude
end
local ran, before, swell = 0, nil, false
for i = 1, 14 do
	look(1 / 60)
	local head = A.WorldCFrame.Position
	if before and (head - before).Magnitude > 0 then ran += (head - before).Magnitude end
	before, swell = head, swell or beams.HUNT_LIFT.Enabled
	if i == 1 then check("the click starts at his feet", (head - V3.new(him.Root.Position.X, 0, him.Root.Position.Z)).Magnitude < 9, head) end
	if i == 7 then check("and runs through the water, seen", beams.HUNT_P_1.Enabled or beams.HUNT_P_2.Enabled) end
end
check("no water lifts before it has arrived", not swell)
for _ = 1, 12 do look(1 / 60) end
check("0.43 s after the click it is awake where the server says, under a swell, and looks at its prey", beams.HUNT_P_1.Enabled and beams.HUNT_LIFT.Enabled and high > 3 and lag < 4 and (A.WorldCFrame.Position - B.WorldCFrame.Position).Unit:Dot((prey.Root.Position - at).Unit) > 0.8, `{high} {lag}`)
jump, last = 0, nil
local worst = 0
while at.Magnitude > 5.5 do
	at += V3.new(-at.X, 0, -at.Z).Unit * 26 / 60; told += 1
	if told % 6 == 0 then tell("fly", at) end
	look(1 / 60); worst = math.max(worst, lag)
end
local strokes = {}
for _, s in heard do if s.Key == "HuntStroke" then table.insert(strokes, s) end end
check("a bead clicks and it wakes, each with a sound of its own", heard[1].Key == "ShenBeadClick" and heard[1].At == him.Root and heard[2].Key == "HuntWake" and heard[2].At == F)
check("it is heard from where it swims, and not only close by", #strokes >= 4 and strokes[1].At == F and strokes[1].RollOffMinDistance == 18, #strokes)
check("swimming it never jumps between two words", jump < 110, jump)
check("and stays within its own weaving of the server's place", worst < 5, worst)
check("its picture is never a flat bar", short > 10.5, short)
for _, wait in { 0.6, 0.9 } do -- a gathering lasts 0.6 to 0.9 s, new for each leap
	tell("gather", at, { impact = now + wait }); jump = 0
	local early, from = nil, now
	table.clear(heard)
	for i = 1, math.floor(wait * 60) do
		if i % 6 == 0 then tell("fly", at) end
		look(1 / 60)
		if i == math.floor(wait * 20) then early = high end
	end
	check(`the gathering is heard so that its end is the leap, and nothing else then ({wait} s)`, #heard == 2 and heard[1].Key == "HuntGather" and heard[2].Key == "ShenBeadClick" and math.abs(from + wait - heard[1].T - 0.58) < 0.02, `{#heard} {heard[1] and from + wait - heard[1].T}`)
	check(`the water lifts until it leaps, also after {wait} s`, high > 3.6 and high > early + 1.2, `{early} {high}`)
	check(`gathered it lies where the server has it ({wait} s)`, lag < 0.9, lag)
	tell("dive", at); for _ = 1, 30 do look(1 / 60) end
	check(`broken off, the water settles again ({wait} s)`, high < 2.4, high)
end
tell("gather", at, { impact = now + 0.6 }); for _ = 1, 36 do look(1 / 60) end
table.clear(heard); tell("leap", at, { impact = now + 0.08 })
check("the leap is heard as it begins", #heard == 1 and heard[1].Key == "HuntLeap")
local seen, top = false, 0
for i = 1, 12 do
	local left = prey.Root.Position - at
	at += if left.Magnitude > 1 then left.Unit else left
	if i % 6 == 0 then tell("fly", at) end
	look(1 / 60); seen = seen or beams.HUNT_FACE.Enabled; top = math.max(top, N.WorldPosition.Y)
end
check("the water it broke through stays behind, torn, and goes from picture to picture", (F.WorldPosition - at).Magnitude > 2 and beams.HUNT_LIFT.Texture == "rbxassetid://VOW_SPLIT_3" and beams.HUNT_LIFT.Attachment0 == T, beams.HUNT_LIFT.Texture)
check("out of the water it is seen, up to the body", seen and top > 1.8, top)
tell("dodged", at); at = V3.new(2, -1, 4); tell("dive", at); for _ = 1, 40 do look(1 / 60) end
check("and its own swell is back", beams.HUNT_LIFT.Texture == "rbxassetid://HUNT_LIFT" and beams.HUNT_LIFT.Attachment0 == F, beams.HUNT_LIFT.Texture)
check("missed, it is under water again", not beams.HUNT_FACE.Enabled and not beams.TRAIL.Enabled and beams.HUNT_P_1.Enabled, N.WorldPosition)
tell("gather", at, { impact = now + 0.6 }); for _ = 1, 36 do look(1 / 60) end
tell("leap", at, { impact = now + 0.08 }); at += V3.new(0, 3, 0); tell("fly", at); for _ = 1, 8 do look(1 / 60) end
tell("parried", at); tell("break", at); look(1 / 60)
check("parried in the air, the water it broke through stays on the lake", F.WorldPosition.Y < 0.5, F.WorldPosition)
local start = (A.WorldCFrame.Position - him.Root.Position).Magnitude
for _ = 1, 27 do look(1 / 60) end
local home = (V3.new(A.WorldCFrame.Position.X, 0, A.WorldCFrame.Position.Z) - V3.new(him.Root.Position.X, 0, him.Root.Position.Z)).Magnitude
check("parried, its light runs back to him over the water, seen all the way", home < 6 and start > home + 10 and A.WorldCFrame.Position.Y < 0.5 and beams.HUNT_P_1.Enabled and not beams.HUNT_FACE.Enabled, `{start} {home}`)
Hunt.blow(now); for _ = 1, 20 do beat(1 / 60) end
check("and nothing is left, nor is anything still counting", alive() == 0 and running() == 0, `{alive()} {running()}`)

-- A press that comes late: the light is already spent when the word of the parry arrives, and no "break" follows it.
tell("wake", V3.new(9, -1, -20)); for _ = 1, 20 do beat(1 / 60) end
tell("spent", V3.new(9, -1, -20)); beat(1 / 60); tell("parried", V3.new(9, -1, -20)); for _ = 1, 42 do beat(1 / 60) end
check("parried a moment after it was spent, it still runs home", alive() == 1, alive())
for _ = 1, 8 do beat(1 / 60) end
check("and then it is gone", alive() == 0 and running() == 1, `{alive()} {running()}`)
Hunt.blow(now); for _ = 1, 20 do beat(1 / 60) end

-- The other ends, each without a dive before it.
for _, how in { "spent", "gone" } do
	tell("wake", V3.new(9, -1, -20)); tell("wake", V3.new(-9, -1, -20), { index = 2 }); tell("wake", V3.new(-9, -1, -20), { source = -2 })
	check(`{how}: two of his and one of another foe are three`, alive() == 3, alive())
	for _ = 1, 20 do beat(1 / 60) end
	tell(how, V3.new(9, -1, -20))
	for i = 1, 40 do beat(1 / 60); if i % 6 == 0 then tell("fly", V3.new(-9, -1, -20), { index = 2 }); tell("fly", V3.new(-9, -1, -20), { source = -2 }) end end
	check(`{how}: only that one goes, within 0.67 s`, alive() == 2, alive())
	tell("fly", V3.new(-9, -1, -20), { index = 2 }); Hunt.clear(); beat(1 / 60)
	check(`{how}: clear takes the rest`, alive() == 0 and running() == 0, `{alive()} {running()}`)
end
tell("wake", V3.new(9, -1, -20)); Hunt.blow(now); for _ = 1, 95 do beat(1 / 60) end
check("a light whose last word was lost goes by itself", alive() == 0 and running() == 0, alive())
do
	-- He needs one second to be here: the ear alone must tell how near (AnselmLights: 26 studs a second inside 30, circling at 7).
	Hunt.clear(); table.clear(heard)
	prey.Root.Position = V3.new(0, 3, 0)
	local from, near, waited = now, V3.new(0, -1, -30), 0
	tell("wake", near, { index = 77, n = 1, of = 6 })
	while near.Magnitude > 5 and now - from < 4 do
		if near.Magnitude < 7.1 and waited < 1 then waited += 1 / 60 else near += V3.new(0, 0, 26 / 60) end
		beat(1 / 60); told += 1
		if told % 6 == 0 then tell("fly", near, { index = 77 }) end
	end
	local straight, gaps, slower, lower, held = 0, {}, 0, 0, {}
	local before
	for _, s in heard do
		if s.Key == "HuntStroke" then
			if s.T - from < 25 / 26 then straight += 1 end
			if before then
				local gap = s.T - before.T
				table.insert(gaps, gap)
				if #gaps > 1 and gap > gaps[#gaps - 1] + 0.02 then slower += 1 end
				if s.Pitch < before.Pitch - 0.02 then lower += 1 end
				if s.T - from > 1.4 and s.T - from < 1.8 then table.insert(held, gap) end
			end
			before = s
		end
	end
	check("straight from 30 studs at least four strokes are heard before it is 5 away", straight >= 4, straight)
	check("the nearer, the quicker and the higher, never the other way", slower == 0 and lower == 0 and gaps[#gaps] < 0.6 * gaps[1] and before.Pitch > 1.2, `{slower} {lower} {gaps[1]} {gaps[#gaps]} {before.Pitch}`)
	check("while it waits at one distance its pace stays the same", #held >= 2 and math.max(table.unpack(held)) - math.min(table.unpack(held)) < 0.02, #held)
	Hunt.clear()
end
prey = nil; tell = nil
Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = 1, state = "wake", x = 1, y = -1, z = -20 } }, nil, function() return nil end); beat(1 / 60)
check("a player who has left, or a way that is missing, breaks nothing", alive() == 1)
Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = 2, state = "wake", x = 1 } }, nil, function() return nil end)
check("a word without a place is no light", alive() == 1)
-- The quiet after his last bead.
Hunt.clear(); prey, now = { Root = { Parent = true, Position = V3.new(0, 3, 0) } }, now + 30
local function wakes(index) Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = index, state = "wake", x = 3, y = -1, z = -36, wx = 0, wz = 1, target = 7 } }, him, function() return prey end) end
local function wait(s) for _ = 1, math.floor(s * 60) do beat(1 / 60) end end
wakes(1); wait(0.7); check("between two clicks nothing changes", hushed == 0 and dim == 0, hushed); wakes(2); wait(0.9); check("nor just after the second", hushed == 0, hushed)
wait(0.8); check("after the last click the vault darkens and the music sinks", hushed > 0.8 and dim > 0.35, `{hushed} {dim}`)
Hunt.blow(now + 1.3); wait(1.2); check("it holds while he raises the blade", hushed > 0.8, hushed); wait(0.3); check("and ends as the blade lands", hushed == 0 and dim == 0, `{hushed} {dim}`)
wakes(8); wait(2); Hunt.cue({ Source = -1, Data = { move = "HuntingLight", state = "over", impact = now + 0.5 } }, him, function() return prey end); wait(0.3)
check("the server says when a count is over: it holds until that blow, though the word names no place", hushed > 0.8, hushed); wait(0.4); check("and ends with it", hushed == 0 and dim == 0, `{hushed} {dim}`); wait(3)
wakes(3); wait(11); check("without a blow it ends by itself", hushed == 0 and dim == 0 and running() == 0, `{hushed} {running()}`)
wakes(4); wait(1.8); Hunt.clear(); check("and with him", hushed == 0 and dim == 0, hushed)
-- One lantern dies with each click (Orchestrator, 26 Dec 2026).
now += 30; wakes(1); wait(0.5)
check("without the lake's look no lantern is touched", table.concat(lamps, " ") == "1 1 1 1 1 1", table.concat(lamps, " "))
Hunt.clear(); lakeLook = true; now += 30
local function dark() local n = 0; for _, share in lamps do if share <= 0.02 then n += 1 end end; return n end
local function click(index, place, whose) local to = whose.Root.Position - place; local way = V3.new(to.X, 0, to.Z).Unit
	Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = index, state = "wake", x = place.X, y = -1, z = place.Z, wx = way.X, wz = way.Z, target = 7 } }, him, function() return whose end) end
local places = {}
local function pick(n, low, high) return low + (high - low) * ((math.sin(n * 12.9898) * 43758.5453) % 1) end
for i = 1, 6 do local a, far = pick(i, -0.6, 0.6), pick(i + 9, 30, 40); places[i] = prey.Root.Position + V3.new(math.sin(a) * far, -4, math.cos(a) * far) end
local first, order, steps, brightest = nil, {}, true, 0
for i, place in places do
	local was, taken = table.clone(lamps), #taps
	click(i, place, prey)
	if i == 1 then
		wait(0.04)
		first = taps[taken + 1].WorldCFrame.Position
	end
	for _ = 1, 30 do beat(1 / 60); for _, share in lamps do brightest = math.max(brightest, share) end end
	for n = 1, 6 do if was[n] > 0.5 and lamps[n] <= 0.02 then table.insert(order, n) end end
	steps = steps and dark() == i
end
check("six clicks, six different lanterns, one with each", #order == 6 and steps, table.concat(order, " "))
check("the first to die is the one before the player's eyes", (flames[order[1]] - prey.Root.Position).Unit:Dot((places[1] - prey.Root.Position).Unit) > 0.8, order[1])
check("and its flame runs from there", (V3.new(flames[order[1]].X, 0, flames[order[1]].Z) - V3.new(first.X, 0, first.Z)).Magnitude < 30, first)
check("it flares no brighter than it burned", brightest <= 1)
wait(1.7); check("in the silence all six are out", dark() == 6 and dim > 0.35, table.concat(lamps, " "))
local function over(at) Hunt.cue({ Source = -1, Data = { move = "HuntingLight", state = "over", impact = at } }, him, function() return prey end) end
Hunt.blow(now); wait(3); check("a small blow of his before the count is over ends the dark, and lights no lantern", dark() == 6 and dim == 0, `{dark()} {dim}`)
wait(12); check("nor does waiting for his great blow", dark() == 6, dark())
over(now + 0.5); wait(0.4); check("they stay out until it lands", dark() == 6, dark())
wait(0.7); local some = dark(); wait(1.4)
check("his blow has landed: they catch fire again, not all at once, within two seconds", some > 0 and some < 6 and math.min(table.unpack(lamps)) == 1, `{some} {table.concat(lamps, " ")}`)
-- A second player, whose picture of the first one is a little behind, sees the same ones die.
wait(3); local one = table.concat(order, " "); order = {}; now += 60
local behind = { Root = { Parent = true, Position = prey.Root.Position + V3.new(1.5, 0, -2) } }
for i, place in places do
	local was, to = table.clone(lamps), prey.Root.Position - place
	Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = 20 + i, state = "wake", x = place.X, y = -1, z = place.Z, wx = V3.new(to.X, 0, to.Z).Unit.X, wz = V3.new(to.X, 0, to.Z).Unit.Z, target = 7 } }, him, function() return behind end)
	wait(0.55)
	for n = 1, 6 do if was[n] > 0.5 and lamps[n] <= 0.02 then table.insert(order, n) end end
	if i == 3 then check("half way three are out", dark() == 3, dark()) end
end
check("two players see the same lanterns die", table.concat(order, " ") == one, `{one} / {table.concat(order, " ")}`)
over(now); wait(2.1); check("a count that is broken off lights them all again", math.min(table.unpack(lamps)) == 1 and hushed == 0, table.concat(lamps, " "))
now += 30; click(40, places[1], prey); wait(0.5); check("one is out", dark() == 1); Hunt.clear(); check("he is gone: it burns again at once", dark() == 0 and math.min(table.unpack(lamps)) == 1, table.concat(lamps, " "))
-- However few beads a count has, its last click leaves all six dark, and none comes back while it is open (Orchestrator, 26 Dec 2026, 22:28).
local function count(of, from) -- how many are dark 0.4 s after each click, and whether one caught fire meanwhile
	local said, back = {}, false
	for n = 1, of do
		local place = places[(n - 1) % 6 + 1]; local to = prey.Root.Position - place; local way = V3.new(to.X, 0, to.Z).Unit
		local was = dark()
		Hunt.cue({ Source = -1, Data = { move = "HuntingLight", index = from + n, state = "wake", n = n, of = of, x = place.X, y = -1, z = place.Z, wx = way.X, wz = way.Z, target = 7 } }, him, function() return prey end)
		wait(0.4); table.insert(said, dark())
		for _ = 1, 18 do local a = dark(); beat(1 / 60); back = back or dark() < a end
		back = back or dark() < was
	end
	return table.concat(said, " "), back
end
for of, want in { [2] = "3 6", [4] = "2 3 5 6", [6] = "1 2 3 4 5 6", [8] = "1 2 3 4 5 6 6 6" } do
	now += 30; local said, back = count(of, 100 * of)
	check(`{of} beads: one more at least with each click, all six with the last`, said == want and not back, said)
	over(now); wait(2.1); check(`{of} beads: and all burn again`, dark() == 0 and math.min(table.unpack(lamps)) == 1, table.concat(lamps, " "))
end
now += 30; count(6, 900); over(now); wait(0.45); local still = dark()
click(990, places[1], prey); wait(0.4); local later = dark(); wait(2)
check("a new count while they catch fire: one more goes out, and what was still out stays out", still > 0 and still < 6 and later == still + 1 and dark() == later, `{still} {later} {dark()}`)
Hunt.clear(); check("he is gone: all burn", dark() == 0, dark())
print(`hunt light: {passed} passed, {failed} failed`)
if failed > 0 then error("hunt light checks failed") end
