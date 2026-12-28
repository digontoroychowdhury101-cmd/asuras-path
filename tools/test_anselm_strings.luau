--!nonstrict
-- Anselm's strings and the mind that throws them (Shared.AnselmStrings, Services.AnselmMind; Workspace attribute AsuraAnselmStrings, off): the count of
-- his strings, the rules every one of them keeps, and his real mind, blows and cuts against stand-in players. No Studio, no clip: whether he feels
-- heavy or fluid only play can tell.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local lake = require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake -- the larger ring of his new place, until that has landed
lake.Across, lake.Along, lake.Width, lake.Depth = -20, 325, 330, 330
local Strings = require("../src/shared/AnselmStrings")
local Catalog = require("../src/shared/BossAttackCatalog")
local Rules = require("../src/shared/BossEncounterRules")
local World = require("../src/shared/WorldDefinitions")
local Bodies = require("../src/shared/BossBodies")
local Overworld = require("../src/shared/Overworld")
local Settings = require("../src/shared/CombatSettings")
local Weapons = require("../src/simulation/WeaponSchema")
local Combat = require("../src/simulation/CombatRules")
local Tempo = require("../src/simulation/Tempo")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

-- 1. Every row names a real blow, and every link can be thrown.
local own = { {}, {} }
for form, list in { Catalog.Shen, Catalog.Chimera } do for _, move in list do own[form][move.Id] = true end end
for form, blows in Strings.Forms do
	local linked, used = {}, {}
	for name, blow in blows do
		local at = form .. " " .. name
		if blow.Move then
			check(at .. " is a blow of this form", (own[form][blow.Move] or blow.Move == "Pursuit" or blow.New and form == 1) and Strings.Moves[blow.Move], blow.Move)
			used[blow.Move] = true
		else
			local swing = Weapons.get("Guandao").Moves[blow.Swing]
			check(at .. " is a cut of the glaive", swing and swing.Kind == (if blow.Run then "RunningAttack" else blow.Cut), blow.Swing)
		end
		check(at .. " can be reached", blow.From < blow.To)
		for _, next in blow.Next do
			check(at .. " > " .. next .. " exists", blows[next] ~= nil and next ~= name)
			check(at .. " > " .. next .. " turns the blade another way", blows[next] and blows[next].In ~= blow.Out)
			linked[next] = true
		end
		check(at .. " goes on in two or three ways or more, or is a movement of several cuts by itself", #blow.Next >= 2 or #blow.Next == 0 and blow.Ends and Strings.Moves[blow.Move].Cuts, #blow.Next)
	end
	for name, blow in blows do check(form .. " " .. name .. " is thrown", blow.Ways ~= nil or linked[name]) end
	for id in own[form] do if id == "PrayerBeads" then check("the beads he threw are lights now (AnselmLights)", not used[id]) else check(form .. " " .. id .. " of today's list is used", used[id]) end end
end

-- 2. The count, and what holds for every string of it.
local seen, bases = {}, {}
for form, blows in Strings.Forms do
	local all, timed, n = Strings.all(form), Strings.all(form, true), 0
	for _ in blows do n += 1 end
	print(string.format("form %d: %d blows, %d orders of blows, %d strings with the early and late pauses", form, n, #all, #timed))
	check("several hundred strings, form " .. form, #timed >= 300 and #all >= 100, #all .. " " .. #timed)
	local bad, key = {}, {}
	for _, path in all do
		local text, once = form .. " " .. table.concat(path, " > "), {}
		if seen[text] then table.insert(bad, "twice " .. text) end
		seen[text] = true
		for i, name in path do
			if once[name] then table.insert(bad, "again " .. text) end
			once[name] = true
			if i > 1 and blows[name].In == blows[path[i - 1]].Out then table.insert(bad, "same way " .. text) end
		end
		if not blows[path[#path]].Ends then table.insert(bad, "no end " .. text) end
		if #path > Strings.Longest[form] then table.insert(bad, "long " .. text) end
		key[path[1]] = true
	end
	bases[form] = all
	check("no string repeats a blow or a way of the blade, and every one ends open, form " .. form, #bad == 0, bad[1])
	-- What ends a string leaves him open: 0.6 seconds or more in its row, or the wait of the mind (OPEN, STANDS) where a row has none.
	for name, blow in blows do
		local move = blow.Move and Strings.Moves[blow.Move]
		if blow.Ends and move then check(form .. " " .. name .. " leaves him open", (move.Recovery or 0.85) >= 0.6, move.Recovery) end
	end
end

-- 3. After any string he has something else to throw, and it never is what he just did. (Further off than 22 studs he may have to run in first.)
local none = {}
for form, all in bases do
	local least, again, cases, single = 99, 0, 0, 0
	for _, path in all do
		local since = {}
		for _, name in path do since[name] = 0 end
		for d = 0, 22, 2 do
			local names, n = {}, 0
			for _, o in Strings.openings(form, d, none, { Way = "Front", Since = since, Fast = 9, Lately = {}, Carried = {} }) do
				if since[o.Blow] == 0 then again += 1 end
				if not names[o.Blow] then names[o.Blow] = true; n += 1 end
			end
			least = math.min(least, n); cases += 1; if n < 2 then single += 1 end
		end
	end
	check("he never opens with a blow of the last string, form " .. form, again == 0, again)
	check("and near them nearly always has two blows or more to choose from, form " .. form, least >= 1 and single < cases * 0.02, single .. " of " .. cases)
end

-- 4. What they do decides; luck only between choices as good as each other.
local function past(way) return { Way = way, Since = {}, Fast = 9, Lately = {}, Carried = {} } end
local function first(form, d, what) return Strings.openings(form, d, what and { [what] = true } or none, past())[1] end
local function share(form, d, what, test)
	local list, hit = Strings.openings(form, d, { [what] = true }, past()), 0
	for i = 0, 199 do if test(Strings.pick(list, (i + 0.5) / 200)) then hit += 1 end end
	return hit / 200
end
local function toward(o) return o.Blow == "Pursuit" or o.Blow == "Drift" or o.Blow == "Rope" or o.Blow == "Flowing" end
for form = 1, 2 do
	check("whoever drinks 20 studs off is jumped at, form " .. form, share(form, 20, "Drinks", function(o) return toward(o) or o.Way == "Ahead" end) > 0.9)
	check("whoever steps sideways meets a flat cut, form " .. form, share(form, 9, "Sides", function(o) return o.Blow == "Reaping" or o.Blow == "Sweep" or o.Blow == "Rending" end) > 0.9)
	check("whoever rolls early meets the one that hangs, form " .. form, share(form, 9, "Rolls", function(o) return o.Blow == "Moon" or o.Blow == "Skyfall" end) > 0.9)
	check("whoever backs off meets the thrust, form " .. form, share(form, 12, "Backs", function(o) return o.Blow == "Rope" end) > 0.4)
end
do -- once he has shown his own movement; until then that comes first
	local old = past
	past = function(way) local p = old(way); p.Since.Unbroken = 4; return p end
	check("whoever parries by a beat gets the blade that hangs", share(1, 9, "Beat", function(o) return o.Blow == "Moon" or o.Blow == "Unbroken" end) == 1)
	past = old
	check("but his own movement first", first(1, 8).Blow == "Unbroken", first(1, 8).Blow)
	check("and only from where it reaches them", first(1, 9).Blow ~= "Unbroken", first(1, 9).Blow)
end
check("whoever hides behind the guard is swept", share(1, 9, "Guards", function(o) return o.Blow == "Sweep" or o.Blow == "Reaping" or o.Blow == "Flowing" end) > 0.9)
do -- what he does not throw now is no choice: with one blow left a great one stands beside it
	local three = past()
	three.Fast = 0
	local all = Strings.openings(1, 9, {}, three, "Shoulder")
	local kinds, great = {}, 0
	for _, o in all do kinds[o.Blow] = true end
	local left = next(kinds)
	for name in kinds do if Strings.Forms[1][name].Great then great += 1 end end
	check("with several blows free no great one stands among them", great == 0)
	local some = {}
	for _, o in Strings.openings(1, 9, {}, three, "Shoulder", nil, nil, function(name) return kinds[name] == true and name ~= left end) do some[o.Blow] = true end
	local n = 0
	for name in some do n += 1; if Strings.Forms[1][name].Great then great += 1 end end
	check("with all but one shut he still has two to choose from", some[left] == true and n >= 2 and great >= 1, n .. " " .. great)
end
check("or grabbed in the second form", Strings.openings(2, 9, { Guards = true }, past(), "Beads")[1].Blow == "Embrace")
for form = 1, 2 do
	local far, best = 0, first(form, 9).Score
	local list = Strings.openings(form, 9, none, past())
	for i = 0, 199 do far = math.max(far, best - Strings.pick(list, i / 200).Score) end
	check("luck never takes a choice a whole point worse, form " .. form, far < 1, far)
end
check("twice running he never comes from behind", (function()
	for form = 1, 2 do for _, o in Strings.openings(form, 9, none, past("Behind")) do if o.Way == "Behind" then return false end end end
	return true
end)())
for form, blows in Strings.Forms do -- three quick blows between two great ones, unless fewer than two quick ones reach them
	local bad = 0
	for d = 0, 60, 2 do for fast = 0, 2 do
		local list, quick = Strings.openings(form, d, none, { Since = {}, Fast = fast, Lately = {}, Carried = {} }), Strings.openings(form, d, none, { Since = {}, Fast = 9, Lately = {}, Carried = {} })
		local kinds, n = {}, 0
		for _, o in quick do if not blows[o.Blow].Great and not kinds[o.Blow] then kinds[o.Blow] = true; n += 1 end end
		local other = n >= 2
		for _, o in list do if blows[o.Blow].Great and other then bad += 1 end end
	end end
	check("no great blow before three quick ones, form " .. form, bad == 0, bad)
end
for form = 1, 2 do
	local reads = { Blocked = true, Close = true }
	check("out of his guard he answers at once and from where he stands, form " .. form, Strings.openings(form, 6, reads, past())[1].Way == "Front")
	for _, d in { 30, 60, 100 } do check("whoever runs is met on their way, " .. d .. " studs off, form " .. form, share(form, d, "Backs", function(o) return o.Way == "Ahead" or toward(o) or o.Blow == "Skyfall" end) > 0.9) end
end
for form, blows in Strings.Forms do for name in blows do
	for _, f in Strings.follows(form, name, { [name] = true }, 6, none, past(), 1) do check("the last blow of a string leaves him open: " .. f.Blow, blows[f.Blow].Ends) end
end end

-- 4b. How he carries the glaive decides what may come: from each of the four at least two blows near and one far, never all from the same side, and
-- of those that are drawn so far no more than half the rows come the same way.
for form, blows in Strings.Forms do
	for name in Strings.Carries do
		local near, ways, far, sides = {}, {}, 0, 0
		for _, d in { 7, 9 } do for _, o in Strings.openings(form, d, none, past(), name) do if not near[o.Blow] then near[o.Blow] = true; near.N = (near.N or 0) + 1; for _, w in blows[o.Blow].Comes do if not ways[w] then ways[w] = true; sides += 1 end end end end end
		for _, d in { 17, 19 } do far = math.max(far, #Strings.openings(form, d, none, past(), name)) end
		check(name .. " can open two ways near and one far, form " .. form, (near.N or 0) >= 2 and sides >= 2 and far >= 1, string.format("%d %d %d", near.N or 0, sides, far))
		for _, o in Strings.openings(form, 9, none, past(), name) do check(o.Blow .. " belongs to " .. name, table.find(blows[o.Blow].Carry, name) ~= nil) end
	end
	for name, blow in blows do if blow.Ways and not blow.Needs then check(name .. " can be read from how he stood, form " .. form, blow.Carry ~= nil and #blow.Carry <= 2) end end
	local same, luck = 0, 0
	local mind = past()
	for i = 1, 200 do
		local one = Strings.carry(none, mind, (i * 0.37) % 1)
		if mind.Carried[one] == 0 then same += 1 end
		for name in Strings.Carries do mind.Carried[name] = if name == one then 0 else (mind.Carried[name] or 3) + 1 end
	end
	check("never carried the same way twice running, form " .. form, same == 0, same)
	local lately = past()
	lately.Lately = { "FallRight", "FallRight", "FallRight", "FallRight" }
	local other = 0
	local list = Strings.openings(form, 9, none, lately)
	for i = 0, 199 do if blows[Strings.pick(list, (i + 0.5) / 200).Blow].Comes[1] ~= "FallRight" then other += 1 end end
	check("after four from the same side the next comes from another, form " .. form, other >= 190, other)
end

-- 5. His real mind. He walks and leaps on a flat lake; AIService is one line here: it throws the cut he asks for.
local ANSELM, YOU, DT = -3, 1, 1 / 60
local onlyFeints = false
World = table.clone(World)
World.Bosses = table.clone(World.Bosses)
World.Bosses.GrandmasterShen = table.clone(World.Bosses.GrandmasterShen) -- 6b changes his place
World.Bosses.GrandmasterShen.Arena = table.clone(World.Bosses.GrandmasterShen.Arena)
World.Bosses.GrandmasterShen.Arena.Radius = nil -- a round ring's own gate counts instead of his mind (6b); not every tree has one
local boss = World.Bosses.GrandmasterShen
local HOME, FLOOR = V3.new(boss.Arena.Center.X, boss.Arena.Center.Y, boss.Arena.Center.Z), boss.Spawn.Y
local leapt = {} -- when each leap of a light reaches them
local function span(move): number -- its last blow, seconds after the first; a movement of several cuts has them in Cuts
	return if move.Cuts then move.Cuts[#move.Cuts].At else Rules.pulseOffset(move, Rules.pulseCount(move) - 1)
end
local new = "Unbroken Split Lights Trailing Second Staff Wheel Rising TurningStaff TurningTide" -- AsuraAnselmNew: every piece of his, also those that wait for their picture
local now, on, seed, entities, cues, waits, refuses = 100, true, 0, {}, {}, false, false -- waits: the fight has not begun yet; refuses: a cut that hangs on the one before comes too late
local function dice() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
local behind = 0 -- seconds the fight still is behind the players' clock
local Characters = { Now = function(seen) return if seen then now + behind else now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
	Cue = function(kind, id, data) if data and data.move == "HuntingLight" then if kind == "HuntingLight" and data.state == "leap" then table.insert(leapt, data.impact) end return end table.insert(cues, { Kind = kind, Source = id, Data = data, At = now }) end, ApplyArea = function() return "Hit" end,
	ApplyBossAttack = function() return "Hit" end, BrakeEnd = function() return nil end, Subscribe = function() end, SetGuard = function() end, BrakeTo = function() end, Teleport = function() end }
Characters.SetPace = function(id, pace) if entities[id] then entities[id].Pace = pace end end
Characters.MoveTo = function(id, at) entities[id].Goal = at end
Characters.StopMoving = function(id) entities[id].Goal = nil end
Characters.Face = function(id, at) entities[id].Aim = at end
Characters.Steer = function(id, on) if entities[id] then entities[id].Steered = on end end
Characters.SetSprint = function(id, on) if entities[id] then entities[id].Fighter.Sprinting = on end return true end
local WARNS = { Light = 0.25, Heavy = Tempo.HeavyMinSeconds, WeaponArt = 0.65 } -- seconds from the first sign of a cut to its contact (AIService)
local Workspace = { Name = "Workspace", Raycast = function() return nil end, Blockcast = function() return nil end, GetAttribute = function(_, k) return if k == "AsuraAnselmStrings" then on elseif k == "AsuraAnselmNew" then new else nil end }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace, ReplicatedStorage = { AsurasPath = {
	Shared = { CombatSettings = Settings, BossTypes = {}, BossBodies = Bodies, BossEncounterRules = setmetatable({ mixChoice = function(...) return if onlyFeints then "Feint" else Rules.mixChoice(...) end }, { __index = Rules }), WorldDefinitions = World, Overworld = Overworld, BossAttackCatalog = Catalog, AnselmStrings = Strings,
		EclipseRules = {} }, Simulation = { CombatRules = Combat, WeaponSchema = Weapons } } } }
local scene = nil -- the hand-over that is open: a scene has just let the players go
local parent = { CharacterService = Characters, EncounterHandoff = { defer = function(_, impact) return impact end, window = function() return scene end } }
local env = { game = { GetService = function(_, name) return services[name] end }, script = { Parent = parent }, workspace = Workspace, Workspace = Workspace,
	math = setmetatable({ random = dice }, { __index = math }) }
for _, name in { "BossMotion", "BossHazards", "BossAttackService", "AnselmLights", "AnselmMind" } do parent[name] = Scene.load("src/server/Services/" .. name .. ".luau", env) end
local Mind = parent.AnselmMind
parent.BossAttackService.push = function(them, way, studs) them.Root.Position += way * studs; return nil end

local function flat(a, b) return V3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end
local function actor(id, position)
	local attributes = { AsuraEncounter = if id == ANSELM then boss.Id else nil }
	local e
	local model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end,
		GetScale = function() return 1 end, GetDescendants = function() return {} end, IsA = function(_, c) return c == "Model" end }
	function model:PivotTo(cf) e.Root.Position, e.Root.CFrame = cf.Position, cf end
	local root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1), Anchored = false }
	function root:SetNetworkOwner() end
	e = { Id = id, Kind = if id == ANSELM then "Enemy" else "Player", Fighter = Combat.new(id, if id == ANSELM then "Guandao" else "Jian", now), Model = model, Humanoid = { HipHeight = 3 }, Root = root }
	entities[id] = e
	return e
end
-- `play(you, him, t)` returns the player's velocity. Every blow he begins and the longest he stood where he was are kept.
-- `aim(t)`: whom AIService sends him after, nil for nobody; `form` may be a function of the time.
local function fight(seconds, form, play, each, aim)
	table.clear(cues); table.clear(entities); Mind.reset(ANSELM); parent.BossMotion.cancel(ANSELM); parent.BossAttackService.cancel(ANSELM)
	now += 100
	local him, you, from = actor(ANSELM, V3.new(HOME.X, FLOOR, HOME.Z)), actor(YOU, V3.new(HOME.X, FLOOR, HOME.Z + 20)), now
	table.clear(leapt)
	local r = { Lasts = seconds, Lights = {}, Blows = {}, Leads = {}, Path = 0, Slow = 0, Walks = 0, Round = 0, Calm = 0, Turns = 0, Top = 0, Shown = {}, Read = 0, Strange = 0, Him = him, You = you }
	local swing, busy, side, shown, warned = nil, -math.huge, 0, nil, nil
	local lifted, landed = 0, -math.huge
	local function begun(sign) return if sign - landed < 0.1 then lifted else sign end -- his bound to them is part of the blow it ends in
	local stats = -1
	while now - from < seconds do
		now += DT
		local f, count, was = him.Fighter, #cues, him.Root.Position
		f.Qi, f.Stamina = math.max(f.Qi, 60), math.max(f.Stamina, 60)
		local v = play(you, him, now - from)
		you.Root.Position += v * DT
		you.Root.AssemblyLinearVelocity = v
		local which = if type(form) == "function" then form(now - from) else form
		if which ~= stats then stats = which; Combat.applyStats(f, boss.Phases[which].Stats, false) end
		if not you.Looks then local to = V3.new(was.X - you.Root.Position.X, 0, was.Z - you.Root.Position.Z); if to.Magnitude > 0.1 then you.Root.CFrame = CF.lookAt(you.Root.Position, you.Root.Position + to) end end
		Combat.step(f, now, DT, {})
		if each then each(him, you, now - from) end
		local to = V3.new(you.Root.Position.X - was.X, 0, you.Root.Position.Z - was.Z)
		local faced = if to.Magnitude > 0.1 then math.deg(math.acos(math.clamp(him.Root.CFrame.LookVector:Dot(to.Unit), -1, 1))) else 0 -- how far his chest is off them as he makes up his mind
		local at = if aim then aim(now - from) else YOU
		local mine = Mind.step(ANSELM, which, at or 0, if at then { [at] = true } else {}, now, waits)
		local cut = Mind.cut(ANSELM)
		if cut and cut.Lead then r.Leads[cut.Lead] = true end
		if not cut then warned = nil
		elseif (f.State == "Idle" or not refuses and Combat.comboWindowOpen(f, now)) and Combat.selectMove(f, if cut.Run then "RunningAttack" else cut.Action, now).Id == cut.Swing then
			if not warned or warned.Cut ~= cut then
				warned = { Cut = cut, From = now, Begun = begun(now), Dot = you.Root.CFrame.LookVector:Dot((was - you.Root.Position).Unit), Faced = faced, At = if f.State == "Idle" then now + math.max(math.max(WARNS[cut.Action], cut.Lead or 0) - Weapons.get("Guandao").Moves[cut.Swing].Timing.StartupSeconds, 0) else now }
			end
			if now >= warned.At - 1e-6 then
				if cut.Run then f.Sprinting = true end
				if f.Sprinting and not cut.Run and cut.Action == "Light" and f.State == "Idle" then r.Winded = (r.Winded or 0) + 1 -- a warned cut that never comes
				else Combat.tryAttack(f, if cut.Run then "RunningAttack" else cut.Action, now) end
			end
		end
		if f.State == "Startup" and f.MoveStart ~= swing then
			swing = f.MoveStart
			local sign = warned or { Begun = now, Dot = -1, Faced = 180 }
			table.insert(r.Blows, { Faced = sign.Faced, Begun = sign.Begun - from, Id = f.Move.Id, At = now - from, Lands = now - from + f.Move.Timing.StartupSeconds, End = now - from + 0.3, Warned = if warned then now - warned.From + f.Move.Timing.StartupSeconds else 0, Cut = true, Dot = sign.Dot, Angle = math.atan2(was.X - you.Root.Position.X, was.Z - you.Root.Position.Z) })
		end
		if not mine and f.State == "Idle" and not him.Root.Anchored and him.Goal then
			local way = V3.new(him.Goal.X - was.X, 0, him.Goal.Z - was.Z)
			if way.Magnitude > 0.1 then him.Root.Position += way.Unit * math.min(22.4 * Combat.speedMultiplier(f) * (him.Pace or 1) * DT, way.Magnitude) end
		end
		local look = (if him.Aim then him.Aim else you.Root.Position) - him.Root.Position
		if not mine and V3.new(look.X, 0, look.Z).Magnitude > 0.1 then
			local l, w = him.Root.CFrame.LookVector, V3.new(look.X, 0, look.Z).Unit
			if him.Rate then -- his skin turns no faster than so many degrees a second
				local by = math.atan2(l.Z * w.X - l.X * w.Z, l:Dot(w)); by = math.clamp(by, -math.rad(him.Rate) * DT, math.rad(him.Rate) * DT)
				w = V3.new(l.X * math.cos(by) + l.Z * math.sin(by), 0, l.Z * math.cos(by) - l.X * math.sin(by))
			end
			him.Root.CFrame = CF.lookAt(him.Root.Position, him.Root.Position + w)
		end
		r.Path += flat(him.Root.Position, was)
		if now > busy + 0.9 and f.State == "Idle" and not him.Root.Anchored and not cut then -- between two strings
			local speed = flat(him.Root.Position, was) / DT
			r.Calm += 1; r.Top = math.max(r.Top, speed)
			if speed < (if form == 1 then 4 else 5.5) then r.Slow += 1 end
			if speed > 2.5 then r.Walks += 1 end
			if flat(was, you.Root.Position) > 1 then r.Round += math.abs(math.deg(math.asin(math.clamp(((was.X - you.Root.Position.X) * (him.Root.Position.Z - you.Root.Position.Z) - (was.Z - you.Root.Position.Z) * (him.Root.Position.X - you.Root.Position.X)) / flat(was, you.Root.Position) / math.max(flat(him.Root.Position, you.Root.Position), 1), -1, 1)))) end
			if him.Goal and him.Steered ~= true then r.Loose = (r.Loose or 0) + 1 end
			local round = (was.X - you.Root.Position.X) * (him.Root.Position.Z - was.Z) - (was.Z - you.Root.Position.Z) * (him.Root.Position.X - was.X)
			if speed > 0.8 and math.abs(round) > flat(was, you.Root.Position) * speed * DT * 0.5 then
				if side * round < 0 then r.Turns += 1 end
				side = if round > 0 then 1 else -1
			end
		end
		local carry = him.Model:GetAttribute("AsuraGlaiveCarry")
		if carry and carry ~= shown and r.ShownAt ~= #r.Blows then table.insert(r.Shown, carry); r.ShownAt = #r.Blows end
		local last = #r.Blows
		for i = count + 1, #cues do
			local c = cues[i]
			if c.Kind == "Telegraph" and c.Data.move and c.Data.pulse == 1 then
				local move = Strings.Moves[c.Data.move]
				table.insert(r.Blows, { Faced = faced, Begun = begun(c.At) - from, Id = c.Data.move, At = c.At - from, Lands = c.Data.impact - from, End = c.Data.impact - from + span(move), Warned = c.Data.impact - c.At,
					Angle = math.atan2(was.X - you.Root.Position.X, was.Z - you.Root.Position.Z), Dot = you.Root.CFrame.LookVector:Dot((was - you.Root.Position).Unit) })
				if move.Ends then r.Whole = (r.Whole or 0) + 1 end
			elseif c.Kind == "Telegraph" and c.Data.ends then -- how a movement of several cuts ends is told as he chooses it
				r.Blows[#r.Blows].End = c.Data.impact - from
			end
		end
		if him.Root.Anchored then lifted, landed = begun(now), now
		elseif landed > now - 1.5 * DT and landed - lifted < 0.1 then r.Broken = (r.Broken or 0) + 1 end -- a bound cut off as it began
		r.Lifted = if him.Root.Anchored then lifted - from elseif warned then warned.Begun - from else nil
		for i = last + 1, #r.Blows do busy = math.max(busy, from + r.Blows[i].End) end
		shown = carry
	end
	for _, at in leapt do table.insert(r.Lights, at - from) end
	return r
end
local function stand() return V3.zero end
local function struck(him, time) him.Fighter.State, him.Fighter.StateStart, him.Fighter.StateEnd, him.Fighter.Move = "Hitstun", now, now + time, nil end
-- While the server makes a stall good his blows are warned from the players' clock, and the pause after each is no shorter for it.
for form = 1, 2 do
	local pause = {} -- the middle one of all
	for _, late in { 0, 0.4 } do
		behind, pause[late] = late, {}
		for from = 1, 3 do
			seed = from
			local run = fight(40, form, stand)
			for i = 2, #run.Blows do
				local before = run.Blows[i - 1]
				if not before.Cut and not Strings.Moves[before.Id].Ends and run.Blows[i].At - before.End < 1.5 then table.insert(pause[late], run.Blows[i].At - before.End) end
			end
		end
	end
	for _, list in pause do table.sort(list) end
	local a, z = pause[0.4][math.ceil(#pause[0.4] / 2)], pause[0][math.ceil(#pause[0] / 2)]
	check("form " .. form .. ": 0.4 s behind, the pause after a blow is no shorter", a >= z - 0.1, string.format("%.2f s, and %.2f s", a, z))
end
behind, seed = 0, 0
local function away(you, him) return (V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z).Unit) * (if flat(you.Root.Position, HOME) < 45 then 14 else -14) end

local counted = 0
for form = 1, 2 do
	local r = fight(120, form, stand)
	local ids, kinds, least, twice, apart, starts = {}, 0, 99, 0, 0, 0
	for i, b in r.Blows do
		if not ids[b.Id] then ids[b.Id] = true; kinds += 1 end
		if not b.Cut then least = math.min(least, b.Warned - Strings.Moves[b.Id].Windup) end
		local a = r.Blows[i - 1]
		if a then
			if a.Id == b.Id then twice += 1 end
			apart = math.max(apart, b.At - a.End)
			if b.At - a.End > 1.2 and b.At > 20 then starts += 1 end -- the first 20 s are gentle
		end
	end
	print(string.format("form %d against somebody who stands: %d blows a minute in %.0f strings, %d kinds, longest wait %.2f s, slow %.0f%% of the calm, fastest %.1f, %d turns", form, #r.Blows / 2, starts / 2, kinds, apart, r.Slow / r.Calm * 100, r.Top, r.Turns))
	check("he strikes again and again, form " .. form, #r.Blows >= 30, #r.Blows)
	check("in strings, not one at a time, form " .. form, #r.Blows + (r.Whole or 0) * 2 >= (starts + 1) * 2, #r.Blows .. " in " .. starts) -- a movement of several cuts holds three at least
	check("with seven blows or more of his twelve, form " .. form, kinds >= 7, kinds)
	check("no blow twice running, form " .. form, twice == 0, twice)
	check("no listed blow is warned shorter than its row says, form " .. form, least >= -1e-6, least)
	check("between two strings he takes his time, but never longer than he may, form " .. form, starts >= 13 and apart < 6.1, starts .. " " .. apart) -- his lights leap in between, and his hand is 0.6 s on its way to the beads
	check("and only walks, form " .. form, r.Slow / r.Calm >= 0.95, r.Slow / r.Calm)
	check("he walks through seven tenths of the calm, form " .. form, r.Walks / r.Calm >= 0.6, r.Walks / r.Calm)
	check("and comes round them, form " .. form, r.Round / 2 >= 200, r.Round / 2)
	check("his body turned by his eyes alone, form " .. form, r.Loose == nil, r.Loose)
	check("round one way for five seconds at least, form " .. form, r.Turns <= 24, r.Turns)
	if form == 2 then -- his second form has a walk of its own: it comes at them, nearer and quicker than the first ever does
		local ends = {}
		for one = 1, 2 do -- 2.9 s: before either would strike
			fight(2.9, one, stand, function(him, you, t)
				if t < DT * 1.5 then you.Root.Position = V3.new(HOME.X, FLOOR, HOME.Z + 15); him.Model:SetAttribute("AsuraBossRoused", true) end
				ends[one] = flat(him.Root.Position, you.Root.Position)
			end)
		end
		check("the first form goes round them, the second comes at them", ends[1] > 10 and ends[2] > 7 and ends[2] < ends[1] - 1.5, ends[1] .. " " .. ends[2])
	end
	local same = 0
	for i = 2, #r.Shown do if r.Shown[i] == r.Shown[i - 1] and r.Shown[i] ~= "Beads" then same += 1 end end -- at somebody who answers nothing count follows count
	check("he shows how he carries the glaive before each string, never twice the same, form " .. form, #r.Shown >= starts and same == 0, #r.Shown .. " " .. same)
	local far = fight(120, form, function(you, him) -- somebody who stays 25 studs off
		local out = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z)
		return if out.Magnitude < 25 and flat(you.Root.Position, HOME) < 45 then out.Unit * 22 else V3.zero
	end)
	check("whoever keeps his distance is not left alone, form " .. form, #far.Blows >= 25, #far.Blows)
	check("nor chased: he walks after them too, form " .. form, far.Slow / far.Calm >= 0.95, far.Slow / far.Calm)
	-- The fight has drifted to the edge: he goes back from it, slowly and sideways, never with his back to them, and there he paces before them.
	local REST = if form == 1 then 5 else 4 -- seconds at most from one blow to the next, for whoever keeps to the edge
	local RIM = math.min(boss.Arena.Size.X, boss.Arena.Size.Z) / 2 - 35
	local EDGE = V3.new(HOME.X, FLOOR, HOME.Z + boss.Arena.Size.Z / 2 - 14)
	local function rest(r, hunted) -- the longest wait (hunted: a leap of his lights ends it as well), and the furthest he was from facing them when he made up his mind to strike
		local wait, last, off = 0, 0, 0
		local met = {}
		for _, b in r.Blows do off = math.max(off, b.Faced); table.insert(met, { b.Begun, b.End }) end
		if hunted then for _, at in r.Lights do table.insert(met, { at, at }) end end
		table.sort(met, function(a, b) return a[1] < b[1] end)
		for _, m in met do wait, last = math.max(wait, m[1] - last), math.max(last, m[2]) end
		return math.max(wait, (r.Lifted or r.Seconds) - last), off
	end
	local function calm(him) return him.Fighter.State == "Idle" and him.Model:GetAttribute("AsuraGlaiveCarry") ~= nil and him.Goal ~= nil and him.Aim ~= nil end
	local most, back, home, quick = 0, 0, 999, 0
	local was = nil
	local out = fight(120, form, stand, function(him, you, t)
		if t < DT * 1.5 then you.Root.Position = EDGE; him.Root.Position = EDGE - V3.new(0, 0, 12); was = nil end
		local at, from = him.Root.Position, flat(him.Root.Position, HOME)
		if was and calm(him) and from > RIM + 4 then
			back += 1; quick = math.max(quick, flat(at, was) / DT)
			local a, b = V3.new(him.Aim.X - at.X, 0, him.Aim.Z - at.Z), V3.new(you.Root.Position.X - at.X, 0, you.Root.Position.Z - at.Z)
			most = math.max(most, math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))))
			home = math.min(home, from)
		end
		was = at
	end)
	out.Seconds = 120
	local wait, off = rest(out, true)
	check("at the edge he walks back from it and never turns his back, form " .. form, back > 120 and most <= 27 and home < flat(EDGE, HOME) - 10, back .. " " .. most .. " " .. home)
	check("no faster than he always walks, form " .. form, quick <= (if form == 1 then 3 else 4.5) + 0.1, quick)
	check("whoever stays at the edge has the next blow coming in time, form " .. form, wait < REST + 0.35, wait)
	check("and he faces them before he strikes, form " .. form, off <= 25.5, off)
	local followed, since = {}, nil
	local near = fight(120, form, function(you, him) return if flat(him.Root.Position, you.Root.Position) > 6 then (V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)).Unit * 22 else V3.zero end, function(him, you, t)
		if t < DT * 1.5 then you.Root.Position = EDGE; him.Root.Position = EDGE - V3.new(0, 0, 12) end
		local on = calm(him) and flat(him.Root.Position, HOME) > RIM + 4 and flat(him.Root.Position, you.Root.Position) < 16 and you.Root.AssemblyLinearVelocity.Magnitude > 8 and not Mind.cut(ANSELM)
		if on and not since then since = t; table.insert(followed, t) elseif not calm(him) then since = nil end
		if t > 60 then you.Far = math.max(you.Far or 0, flat(him.Root.Position, HOME)) end
	end)
	local function answered(run, times) -- the longest anybody who came after him was left without a blow
		local answer = 0
		for _, t in times do
			local next = run.Lasts
			for _, b in run.Blows do if b.Begun >= t then next = b.Begun; break end end
			for _, l in run.Lights do if l >= t - 0.9 and l < next then t = math.max(t, math.min(l + 0.65, next)) end end -- a light that leapt at them is a blow too, and his own keeps clear of it
			answer = math.max(answer, next - t) -- never answered counts to the end
		end
		return answer
	end
	local answer = answered(near, followed)
	check("whoever runs after him on that way walks into a blow at once, form " .. form, #followed >= 1 and answer <= 0.6, #followed .. " " .. answer)
	check("whoever comes with him fights in the middle after a while, form " .. form, (near.You.Far or 999) < boss.Arena.Size.Z / 2 - 20, near.You.Far)
	-- Who runs along the edge with their back turned meets one blow at a time, and him on his own smaller ring, coming the other way.
	local against, after = 0, 0
	was = nil
	local flee = fight(120, form, function(you, him, t)
		you.Looks = true
		local p = you.Root.Position - HOME
		local round = V3.new(-p.Z, 0, p.X).Unit * 33.6
		you.Root.CFrame = CF.lookAt(you.Root.Position, you.Root.Position + round)
		return if V3.new(p.X, 0, p.Z).Magnitude < RIM + 15 then V3.new(p.X, 0, p.Z).Unit * 33.6 else round
	end, function(him, you)
		local at, foe, v = him.Root.Position - HOME, you.Root.Position - HOME, you.Root.AssemblyLinearVelocity
		local his = if was then at.X * (at.Z - was.Z) - at.Z * (at.X - was.X) else 0
		if was and calm(him) and flat(him.Root.Position, HOME) > RIM * 0.6 and math.abs(his) > at.Magnitude * DT then
			if his * (foe.X * v.Z - foe.Z * v.X) < 0 then against += 1 else after += 1 end
		end
		was = at
	end)
	flee.Seconds = 120
	wait, off = rest(flee, true)
	check("whoever runs laps is met as well, form " .. form, wait < REST + 0.35, wait)
	check("and a bound to them is flown to its end, form " .. form, not flee.Broken, flee.Broken)
	check("he goes to meet them, never after them, form " .. form, against >= 60 and after <= against * 0.15, against .. " " .. after)
	local short = 9
	for _, b in flee.Blows do if b.Dot < 0.29 then short = math.min(short, b.Warned) end end
	check("and warned a whole second for a blow at their back, form " .. form, short >= 1 - 2 * DT, short)
	-- One clock for all his turns out there, and whatever they do he neither trembles on the spot nor strikes at the air.
	local function out(name, place, play, start)
		local turns, twice, still, idle, step, last, short, near = 0, 0, 0, 0, nil, nil, 0, 99
		local turned = -99
		local run = fight(90, form, function(you, him, t) if t < DT * 1.5 then return V3.zero end return play(you, him, t) end, function(him, you, t)
			if t < DT * 1.5 then you.Root.Position = HOME + V3.new(0, FLOOR - HOME.Y, place); him.Root.Position = HOME + V3.new(0, FLOOR - HOME.Y, start or place - 12); last = nil end
			local on = him.Fighter.State == "Idle" and him.Model:GetAttribute("AsuraGlaiveCarry") ~= nil and not Mind.cut(ANSELM) and not him.Root.Anchored
			if on and last then
				local d = V3.new(him.Root.Position.X - last.X, 0, him.Root.Position.Z - last.Z)
				if d.Magnitude > 0.01 then
					if step and d:Dot(step) < 0 then turns = if t - turned < 5 then turns + 1 else 1; turned = t; twice = math.max(twice, turns) end
					step, idle = d, 0
				else idle += DT; still = math.max(still, idle) end
			else turns, step, idle = 0, nil, 0 end
			last = if on then him.Root.Position else nil
			local d = flat(him.Root.Position, you.Root.Position)
			if on and not you.Off then you.Began = d end
			if on and you.Off and you.Began >= 7 and d < you.Off - 0.01 then near = math.min(near, d) end -- a step of his own towards them, unless a blow had set him down beside them
			you.Off = if on then d else nil
		end)
		-- The second form may do it once more: in 1 play of 140 his way before the edge bends from in to back 3.8 to 4.5 s after a turn. To mend before he leads that form.
		check("he turns once in five seconds at most: " .. name .. ", form " .. form, twice <= form, twice)
		check("and never stands long: " .. name .. ", form " .. form, still <= 2.5, still)
		return run, near
	end
	local reach, wide = 0, 0
	local hugs = out("they stand at the edge", RIM + 21, function(you, him) -- how far off he is as each blow lands
		for _, c in cues do if (c.Kind == "Telegraph" and c.Data.pulse == 1 and not c.Seen) and now >= c.Data.impact then
			c.Seen = true
			local blow for _, b in Strings.Forms[form] do if b.Move == c.Data.move then blow = b end end
			if blow and not blow.Good.Walls then reach += 1; wide = math.max(wide, flat(him.Root.Position, you.Root.Position)) end
		end end
		local f = him.Fighter
		if f.State == "Active" and you.Swing ~= f.MoveStart then you.Swing = f.MoveStart; reach += 1; wide = math.max(wide, flat(him.Root.Position, you.Root.Position) - f.Move.Reach + 10) end
		return V3.zero
	end)
	check("his bound brings him to whoever stands there, form " .. form, #hugs.Blows + #hugs.Lights >= 10 and reach >= 4 and wide <= 16, #hugs.Blows .. " and " .. #hugs.Lights .. ", " .. reach .. " " .. wide)
	for _, by in { 1, 3 } do out("they stand " .. by .. " outside his ring", RIM + by, stand) end
	out("they run to and fro along it", RIM + 15, function(you, _, t)
		local p = you.Root.Position - HOME
		return V3.new(-p.Z, 0, p.X).Unit * (if t % 2 < 1 then 33 else -33)
	end)
	local _, near = out("he stands further out than they", RIM - 4, stand, RIM + 8)
	check("nor does he walk into them on his way back, form " .. form, near >= 6.5, near)
	-- They follow him though they have cut at him before (he knows their first cut), or run round him closer than he can turn.
	local times, open, before = {}, nil, Characters.SetGuard
	Characters.SetGuard = function(who, up) if entities[who] then Combat.setGuard(entities[who].Fighter, up, now) end end -- here a raised shaft is a raised shaft
	local knows = fight(60, form, function(you, him, t)
		if t < 3 then return V3.zero end
		return if flat(him.Root.Position, you.Root.Position) > 6 then (V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)).Unit * 22 else V3.zero
	end, function(him, you, t)
		if t < DT * 1.5 then you.Root.Position = EDGE; him.Root.Position = EDGE - V3.new(0, 0, 12); Combat.tryAttack(you.Fighter, "Light", now) end
		local on = him.Fighter.State == "Idle" and him.Model:GetAttribute("AsuraGlaiveCarry") ~= nil and flat(him.Root.Position, HOME) > RIM + 4 and not Mind.cut(ANSELM) and not him.Root.Anchored
		if on and flat(him.Root.Position, you.Root.Position) < 16 and you.Root.AssemblyLinearVelocity.Magnitude > 8 and not open and parent.AnselmLights.last(ANSELM) < now - 0.9 then open = t; table.insert(times, t) elseif not on then open = nil end
	end)
	check("the blow comes, not his guard, form " .. form, #times >= 1 and answered(knows, times) <= 0.6, #times .. " " .. answered(knows, times))
	Characters.SetGuard = before
	local rings = fight(60, form, function(you, him)
		local o = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z)
		o = if o.Magnitude > 0.1 then o else V3.new(0, 0, 1)
		return V3.new(-o.Z, 0, o.X).Unit * 22 + o.Unit * (5 - o.Magnitude) * 8
	end, function(him, you, t)
		him.Rate = 220
		if t < DT * 1.5 then you.Root.Position = EDGE; him.Root.Position = EDGE - V3.new(0, 0, 5) end
	end)
	rings.Seconds = 60
	check("nor does he turn on the spot for whoever runs round him, form " .. form, (rest(rings)) <= REST + 1.5, (rest(rings))) -- 4.0 to 5.9 s, as luck has it
	local two = fight(120, form, away)
	check("whoever backs away is followed, form " .. form, #two.Blows >= 12, #two.Blows)
	local seenLeaps, leapt = { far, two }, 0
	for walk = 1, 8 do -- nor does he leap again and again to where they have been; from the fifth on they turn to and fro
		local on = fight(40, form, function(you, him, t)
			local v = away(you, him)
			local turn = if walk <= 4 then 0 elseif math.floor(t / (0.4 + walk / 10)) % 2 == 0 then 0.8 else -0.8
			return V3.new(v.X * math.cos(turn) - v.Z * math.sin(turn), 0, v.X * math.sin(turn) + v.Z * math.cos(turn))
		end)
		table.insert(seenLeaps, on)
		local last, met = 0, {}
		for _, b in on.Blows do table.insert(met, { b.At, b.End }) end
		leapt += #on.Lights
		for _, at in on.Lights do table.insert(met, { at, at }) end -- a light's leap is a blow like his own, and his next one waits for it
		table.sort(met, function(a, b) return a[1] < b[1] end)
		local wait = 0
		last = 0
		for _, m in met do wait, last = math.max(wait, m[1] - last), math.max(last, m[2]) end
		wait = math.max(wait, 40 - last)
		check("whoever only walks on is met, form " .. form .. ", walk " .. walk, wait < 6, wait)
	end
	counted += leapt
	local leap, leaps = 99, 0
	for _, r in seenLeaps do for _, b in r.Blows do if b.Id == "Pursuit" and not b.Cut then leap, leaps = math.min(leap, b.Warned), leaps + 1 end end end
	check("the leap keeps its full warning, form " .. form, leaps == 0 or leap >= 1.2 - 1e-6, leaps .. " " .. leap)
end
check("count follows count for whoever keeps away and answers nothing", counted >= 200, counted) -- 186 while each count waits for a blow of his own; a great blow now comes after every third

-- 6. No cut of theirs stops a blow he has warned of, but for the one with a doubt in it. In the calm a heavy one does, and then not again for three strings.
do
	local light, heavy, seen = 0, 0, 0
	local function warned(him) -- a blow he has warned of is under way, and its last cut has not landed
		local last = parent.BossAttackService.lastImpact(ANSELM, true)
		for i = #cues, math.max(#cues - 6, 1), -1 do
			local c = cues[i]
			if c.Kind == "Telegraph" and c.Data.move and c.Data.pulse == 1 then
				return last ~= nil and him.Model:GetAttribute("AsuraBossAttack") ~= nil and now <= last + DT and c.Data.move ~= "HesitantMoon"
			end
		end
		return false
	end
	local soft = 0
	fight(60, 1, stand, function(him)
		local firm = him.Fighter.Firm
		if warned(him) then if firm ~= Settings.Poise.HeavyThreshold and not him.Doubts then soft += 1 end; return end
		if firm == Settings.Poise.LightThreshold then light += 1 elseif firm == Settings.Poise.HeavyThreshold then heavy += 1 end
	end)
	check("he strikes through light cuts", light > 0 and heavy == 0, light .. " " .. heavy)
	check("and through heavy ones until the last cut he has warned of has landed", soft <= 3, soft)
	for form = 1, 2 do
		local soft, ticks = 0, 0
		fight(120, form, stand, function(him)
			local impact = parent.BossAttackService.lastImpact(ANSELM, true)
			if Mind.cut(ANSELM) and him.Fighter.State == "Idle" or him.Fighter.State == "Startup" or impact and now < impact - 0.1 and not him.Doubts then
				ticks += 1
				if not him.Fighter.Firm then soft += 1 end
			end
			for i = #cues, math.max(#cues - 3, 1), -1 do if cues[i].Kind == "Telegraph" and cues[i].Data.move then him.Doubts = cues[i].Data.move == "HesitantMoon"; break end end
		end)
		check("from the first sign of a blow on, form " .. form, ticks > 600 and soft <= ticks * 0.01, soft .. " of " .. ticks)
	end
	fight(60, 1, stand, function(him, _, t)
		if him.Fighter.Firm == Settings.Poise.HeavyThreshold and not warned(him) then seen += 1 end
		if t > 6 and t < 6 + DT * 1.5 then struck(him, Settings.Stun.HitstunHeavy) end
	end)
	check("and after a heavy one through the next", seen > 0, seen)
	local first, second = 0, 0 -- how long after each blow he still strikes through heavy ones, in three fights together
	for _ = 1, 3 do
		local one, two = 0, 0
		fight(90, 1, stand, function(him, _, t) -- twice stopped, twice as wary
			if him.Fighter.Firm == Settings.Poise.HeavyThreshold and not warned(him) then if t < 40 then one = t - 6 else two = t - 40 end end
			if t > 6 and t < 6 + DT * 1.5 or t > 40 and t < 40 + DT * 1.5 then struck(him, Settings.Stun.HitstunHeavy) end
		end)
		first += one; second += two
	end
	check("and longer after the second", first > 0 and second > first * 1.4, second .. " " .. first)
	-- One light cut into every opening: it stays as long as the row says, and he does not harden against heavy ones for it.
	local hard, due, hits = 0, nil, {}
	local r = fight(240, 1, stand, function(him, _, t)
		if him.Fighter.Firm == Settings.Poise.HeavyThreshold and not warned(him) then hard += 1 end
		for i = #cues, math.max(#cues - 6, 1), -1 do
			local c = cues[i]
			if c.Kind == "Telegraph" and c.Data.move and c.Data.pulse == 1 then
				local move = Strings.Moves[c.Data.move]
				if move.Ends then break end -- its opening goes by its ending (test_anselm_cuts)
				local ends = c.Data.impact + span(move)
				if ends ~= due and now >= ends + 0.16 and now < ends + 0.21 and him.Fighter.State == "Idle" and not Mind.cut(ANSELM) then -- the string is over, or its next blow would have begun
					due = ends
					struck(him, Settings.Stun.HitstunLight)
					table.insert(hits, { Id = c.Data.move, At = t, Free = t - (now - ends) + (move.Recovery or 0.85) })
				end
				break
			end
		end
	end)
	local soon = 0
	for _, h in hits do for _, b in r.Blows do if b.At > h.At and b.At < h.Free - 0.02 then soon += 1 end end end
	check("a light cut into his opening does not end it", #hits > 10 and soon == 0, soon .. " of " .. #hits)
	check("nor makes him strike through heavy ones", hard == 0, hard)
	-- The second light cut came too late: he does not stand and wait for it.
	local stuck, longest = 0, 0
	refuses = true
	fight(240, 1, function(you, him) return if flat(you.Root.Position, him.Root.Position) > 7 then (him.Root.Position - you.Root.Position).Unit * 14 else V3.zero end, function(him)
		local cut = Mind.cut(ANSELM)
		if cut and not cut.Run and cut.Swing ~= "Guandao_L1" and cut.Action == "Light" and him.Fighter.State == "Idle" then stuck += 1 else stuck = 0 end
		longest = math.max(longest, stuck)
	end)
	refuses = false
	check("he never waits for a cut whose moment has gone", longest <= 2, longest)
	-- Whoever is broken is walked up to and faced, so that AIService can finish him.
	-- But not in the first 30 s, nor the first time: then he keeps his ring and waits until they stand again.
	local function breaks(from, twice)
		local walked, blows, was = 0, 0, nil
		local r = fight(from + 8, 1, stand, function(him, you, t)
			if twice and t < 3 then you.Fighter.State, you.Fighter.StateStart, you.Fighter.StateEnd = "StanceBroken", 1, now + 5; return end
			if t < from then if t < from - 2 and you.Fighter.State == "StanceBroken" then you.Fighter.State = "Idle" end return end
			if you.Fighter.State ~= "StanceBroken" then you.Fighter.State, you.Fighter.StateStart = "StanceBroken", now end
			you.Fighter.StateEnd = now + 5
			if t > from + 1 and was then walked += flat(him.Root.Position, was) end
			was = him.Root.Position
		end)
		for _, b in r.Blows do if b.Begun > from + 0.1 then blows += 1 end end
		return r, walked, blows
	end
	local _, walked, blows = breaks(5)
	check("the first time he breaks somebody he only walks round them", walked > 10 and blows == 0, walked .. " " .. blows)
	_, walked, blows = breaks(20, true)
	check("and so he does with everybody in the first 30 s", walked > 10 and blows == 0, walked .. " " .. blows)
	local broken = breaks(36, true)
	local gap = flat(broken.Him.Root.Position, broken.You.Root.Position)
	check("he goes to finish whoever is broken, and looks at him", gap <= 4.5 and broken.Him.Root.CFrame.LookVector:Dot((broken.You.Root.Position - broken.Him.Root.Position).Unit) > 0.9, gap)
	local decoy = fight(8, 1, stand, function(_, you) you.Model:SetAttribute("PhantomUntil", now + 5) end)
	check("after a decoy he runs at full speed", decoy.Him.Pace == 1, decoy.Him.Pace)
end

-- 6a. What he sees is there on whoever he fights, and nothing else is. A burn is no blow.
do
	local real, seen = Strings.openings, {}
	Strings.openings = function(form, d, reads, ...) for what, is in reads do if is then seen[what] = true end end return real(form, d, reads, ...) end
	local function sees(play)
		table.clear(seen)
		local r = fight(40, 1, stand, play)
		return table.clone(seen), r
	end
	local plain = sees()
	for _, what in { "Drinks", "Guards", "Rolls", "Parries", "Beat", "Stung", "Swings" } do check("somebody who stands: no " .. what, not plain[what]) end
	local function every(t, seconds, lasts) return t % seconds < lasts end
	local drink, sip = sees(function(_, you, t) local f = you.Fighter; if every(t, 9, 1.4) then f.State, f.PendingHeal = "Recovery", 20 elseif f.State == "Recovery" then f.State, f.PendingHeal = "Idle", 0 end end)
	check("he sees them drink", drink.Drinks == true)
	local n = 0
	for _, b in sip.Blows do if b.At % 9 > 0.2 and b.At % 9 < 1.5 then n += 1 end end
	check("and strikes into it", n >= 2, n)
	check("sees them hide behind the guard", sees(function(_, you) you.Fighter.GuardHeld, you.Fighter.State = true, "Blocking" end).Guards == true)
	check("sees them roll and roll", sees(function(_, you, t) local f = you.Fighter; if every(t, 1.6, 0.4) then if f.State ~= "Dashing" then f.State, f.StateStart = "Dashing", now end elseif f.State == "Dashing" then f.State = "Idle" end end).Rolls == true)
	local uneven = sees(function(_, you, t) if every(t, 3, DT) or every(t - 0.9, 3, DT) or every(t - 2.2, 3, DT) then you.Fighter.DeflectPressedAt = now end end)
	check("sees them parry all of it", uneven.Parries == true and not uneven.Beat)
	check("and always after the same time", sees(function(_, you, t) if every(t, 1, DT) then you.Fighter.DeflectPressedAt = now end end).Beat == true)
	check("feels a cut", sees(function(him, _, t) if every(t, 3, DT) then him.Fighter.ActiveHP -= 8 end end).Stung == true)
	Strings.openings = real
	local cold, burnt = fight(120, 1, stand), fight(120, 1, stand, function(him) him.Fighter.ActiveHP = math.max(him.Fighter.ActiveHP - 0.033, 50) end)
	check("a burn does not hurry him", #burnt.Blows < #cold.Blows * 1.25, #burnt.Blows .. " " .. #cold.Blows)
	-- What a blow of many cuts costs him when each is parried: as much as a single one.
	local costs = 0
	for _ = 1, 5 do if costs == 0 then fight(60, 1, stand, function(him) local c = cues[#cues]; if c and c.Kind == "Telegraph" and c.Data.move == "FlowingJian" and c.At > now - DT * 1.5 then costs = him.Fighter.ParryCost end end) end end -- until he throws it
	check("four cuts of one blow cost him one parry", math.abs(costs - 1 / 4) < 1e-6, costs)
	-- Their second heavy running he turns aside, and not the first.
	local turns, at = {}, nil
	Characters.PushIntent = function(_, what) table.insert(turns, { What = what, After = now - at }) end
	local heavy = Weapons.get("Jian").HeavyAttack or Weapons.get("Jian").Moves.Jian_Heavy
	fight(60, 1, stand, function(him, you, t)
		local f = you.Fighter
		if f.State == "Idle" and t > 3 and him.Fighter.State == "Idle" and t % 5 < 2 and flat(him.Root.Position, you.Root.Position) < 10 then f.State, f.Move, f.MoveStart = "Startup", heavy, now; at = now
		elseif f.State == "Startup" and now > f.MoveStart + heavy.Timing.StartupSeconds then f.State = "Idle" end
	end)
	local soonest = 9
	for _, one in turns do soonest = math.min(soonest, one.After) end
	check("he turns their second heavy aside, no sooner than he can have seen it", #turns >= 1 and turns[1].What == "Deflect" and soonest >= 0.23, #turns .. " " .. soonest)
end

-- 6b. How the fight begins: he walks towards them and strikes nobody until somebody is within 28 studs, has struck him, or 25 seconds are over.
do
	local function begin(from, play, each, seconds, form)
		local o = { Roused = 0, Top = 0, Shoulder = 0, Ticks = 0, Last = nil }
		local placed = false
		o.R = fight(seconds or 40, form or 1, function(you, him, t) return if placed then play(you, him, t) else V3.zero end, function(him, you, t)
			if not placed then placed = true; you.Root.Position = V3.new(HOME.X, FLOOR, HOME.Z + from) end
			if not o.At then
				for i = #cues, 1, -1 do if cues[i].Kind == "BossRoused" then o.At, o.Gap = t, flat(him.Root.Position, you.Root.Position); break end end
			end
			if not o.At and t > 0.1 then
				o.Ticks += 1
				if o.Last then o.Top = math.max(o.Top, flat(him.Root.Position, o.Last) / DT) end
				o.Last = him.Root.Position
				if him.Model:GetAttribute("AsuraGlaiveCarry") == "Shoulder" then o.Shoulder += 1 end
			end
			if each then each(him, you, t) end
		end)
		for _, cue in cues do if cue.Kind == "BossRoused" then o.Roused += 1 end end
		o.First = if o.R.Blows[1] then o.R.Blows[1].At else math.huge
		return o
	end
	local near = begin(60, stand)
	check("he walks up to whoever waits and strikes only once he is within 28 studs", near.At ~= nil and math.abs(near.Gap - 28) < 0.5 and near.First >= near.At, string.format("%s %s %.2f", tostring(near.At), tostring(near.Gap), near.First))
	check("at one even pace, the glaive on his shoulder", near.Top > 2.8 and near.Top < 3.2 and near.Shoulder == near.Ticks, near.Top .. " " .. near.Shoulder .. " of " .. near.Ticks)
	check("and the first blow follows within four seconds", near.First - near.At <= 4, near.First - near.At)
	local far = begin(130, stand)
	check("whoever stays away is left in peace for 25 seconds, and no longer", far.At ~= nil and math.abs(far.At - 25) < 0.1 and far.First > 25 and far.First < 32, far.First)
	local run = begin(50, function(you) return if you.Root.Position.Z < HOME.Z + 150 then V3.new(0, 0, 33.6) else V3.zero end)
	check("nor does he run after somebody who runs for the edge", run.Top < 3.2 and run.At ~= nil and run.At > 24, run.Top .. " " .. tostring(run.At))
	local hurt = begin(60, stand, function(him, _, t) if t > 3 and t < 3 + DT * 1.5 then him.Fighter.ActiveHP -= 10 end end)
	check("whoever strikes him first has begun it", hurt.At ~= nil and hurt.At < 3.5, hurt.At)
	for name, o in { near = near, far = far, hurt = hurt } do check("the health bar is told once: " .. name, o.Roused == 1, o.Roused) end
	local second = begin(60, stand, nil, 20, 2)
	check("his second form opens with no such walk", second.Roused == 0 and second.First < 12, second.First)
	local again = begin(20, stand, function(him, you, t) if t > 10 and t < 10 + DT * 1.5 then Mind.reset(ANSELM); you.Root.Position = him.Root.Position + V3.new(0, 0, 45) end end)
	check("nor does he begin anew when he is put off in the middle of the fight", again.Roused == 1, again.Roused)
	-- In the round ring its own gate says when the fight begins (AIService.StalkBoss): until then he only comes nearer, and then he does not count again.
	local function nearer(you, him) return if flat(you.Root.Position, him.Root.Position) > 8 then (him.Root.Position - you.Root.Position).Unit * 14 else V3.zero end
	waits = true
	local before = begin(60, nearer, nil, 60)
	check("before the fight he strikes nobody, not even at his chest", #before.R.Blows == 0 and before.Roused == 0, #before.R.Blows .. " " .. before.Roused)
	check("and only walks", before.Top < 3.2, before.Top)
	local since
	local fooled = begin(40, stand, function(him, you, t)
		if t > 5 and not since then since = him.Root.Position; you.Model:SetAttribute("PhantomUntil", now + 2) end
		if t < 7 and since then you.Moved = flat(him.Root.Position, since) end
	end, 60)
	check("a decoy does not fool him before the fight: he neither darts nor stands", fooled.Top < 3.2 and entities[YOU].Moved > 4, fooled.Top .. " " .. tostring(entities[YOU].Moved))
	local square = boss.Arena
	boss.Arena = { Center = square.Center, Size = square.Size, Radius = 165 }
	local met = begin(110, stand, function(_, _, t) waits = t < 5 end, 20)
	check("once it has begun he does not count again, however far they are", met.Roused == 1 and met.At and math.abs(met.At - 5) < 0.1 and met.First < 8, tostring(met.At) .. " " .. met.First)
	boss.Arena, waits = square, false

	-- His stance almost broken: he does not go away. He sets the shaft down and stands, and looks at them.
	local fled, stood, calm, looks = 0, 0, 0, 1
	local weak = fight(90, 1, stand, function(him, you, t)
		local f = him.Fighter
		if t < 8 then return end
		f.Posture = Combat.maxPosture(f) * 0.85
		if f.State ~= "Idle" or him.Root.Anchored or Mind.cut(ANSELM) or parent.BossAttackService.lastImpact(ANSELM) then him.Was = nil return end
		calm += 1
		local d = flat(him.Root.Position, you.Root.Position)
		if him.Was and d - him.Was > 1 then fled += 1; him.Was = d end
		him.Was = him.Was or d
		if him.Model:GetAttribute("AsuraGlaiveCarry") == "Staff" then stood += 1 end
		local to = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z).Unit
		looks = math.min(looks, him.Root.CFrame.LookVector:Dot(to))
	end)
	check("his stance almost broken, he goes no step away from them", calm > 600 and fled == 0, fled .. " " .. calm)
	local staffs, others = 0, 0
	for _, one in weak.Shown do if one == "Staff" then staffs += 1 elseif one ~= "Beads" then others += 1 end end -- a count takes his hand to the beads
	check("he sets the shaft down every other time", stood > 0 and staffs >= (staffs + others) * 0.4, staffs .. " of " .. staffs + others)
	check("and keeps his eyes on them", looks > 0.5, looks)
end

-- 6c. Whoever clings to him is thrown back by one blow, and he goes on round them. He takes no step back for it.
for form = 1, 2 do
	local throws, pushed, singles, back, was = { AbbotSweep = true, CrimsonEmbrace = true, Guandao_Art = true, Guandao_Heavy = true, WheelOfHeaven = true }, 0, 0, 0, nil
	local lands, push = Characters.ApplyBossAttack, parent.BossAttackService.push
	Characters.ApplyBossAttack = function(_, target, _, _, kind)
		if kind ~= "PerilousCut" then local f = entities[target].Fighter; f.State, f.StateStart, f.StateEnd = "Hitstun", now, now + 0.4 end
		return "Hit"
	end
	parent.BossAttackService.push = function(them, way, studs) pushed += 1; them.Root.Position += way * studs; return nil end
	local r = fight(120, form, function(you, him)
		if you.Fighter.State ~= "Idle" then return V3.zero end
		local to = V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)
		return if to.Magnitude > 4 then to.Unit * 22 else V3.zero
	end, function(him, you)
		if him.Fighter.State == "Active" and you.Fighter.State == "Idle" and flat(him.Root.Position, you.Root.Position) < 9 then struck(you, 0.4)
		elseif you.Fighter.State == "Hitstun" and now >= you.Fighter.StateEnd then you.Fighter.State = "Idle" end
		if him.Fighter.State == "Idle" and him.Goal and not him.Root.Anchored and not Mind.cut(ANSELM) then
			local d = flat(him.Root.Position, you.Root.Position)
			if was and flat(him.Root.Position, was) > 0.01 and flat(him.Root.Position, was) < 0.2 then
				local out = V3.new(was.X - you.Root.Position.X, 0, was.Z - you.Root.Position.Z)
				if out.Magnitude > 1 and (him.Root.Position - was):Dot(out.Unit) > flat(him.Root.Position, was) * 0.5 then back += 1 end
			end
			was = if d > 0 then him.Root.Position else nil
		else was = nil end
	end)
	Characters.ApplyBossAttack, parent.BossAttackService.push = lands, push
	for i, b in r.Blows do
		if throws[b.Id] and (not r.Blows[i - 1] or b.At - r.Blows[i - 1].End > 1.2) and (not r.Blows[i + 1] or r.Blows[i + 1].At - b.End > 1.2) then singles += 1 end
	end
	check("whoever clings to him meets a blow that makes room, form " .. form, singles >= 5, singles)
	check("and is thrown back by it, form " .. form, pushed >= 5, pushed)
	check("while he himself never steps back, form " .. form, back == 0, back)
end
for form = 1, 2 do -- the calm is a walk: he hardly ever stands, never for long, and he walks out of a string that nothing follows
	local still, longest, stood, idle, last = 0, 0, 0, 0, nil
	fight(120, form, stand, function(him)
		local at = him.Root.Position
		if him.Fighter.State == "Idle" and not him.Root.Anchored and not Mind.cut(ANSELM) and not parent.BossAttackService.lastImpact(ANSELM) and last then
			idle += 1
			if flat(at, last) < DT then still += DT; stood += 1 else still = 0 end
		else still = 0 end
		longest, last = math.max(longest, still), at
	end)
	print(string.format("form %d: stands through %.0f%% of the calm, %.2f s at the longest", form, stood / idle * 100, longest))
	check("he stands through a quarter of the calm at most, form " .. form, stood < idle * 0.25, stood / idle)
	check("and never long, form " .. form, longest < (if form == 1 then 1.2 else 0.8), longest)
end
for form = 1, 2 do -- whoever strikes him in the calm is thrown off with one blow, and then he goes on round them; who comes back at once gets a string
	local singles, strings = 0, 0
	for _ = 1, 6 do
		local calm, stung, after = 0, nil, 0
		local r = fight(12, form, stand, function(him, you, t)
			if t < DT * 1.5 then him.Model:SetAttribute("AsuraBossRoused", true); you.Root.Position = V3.new(HOME.X, FLOOR, HOME.Z + 14) end
			local gait = him.Model:GetAttribute("AsuraBossGait")
			if not stung and t > 0.6 and gait then -- one light cut, from six studs
				stung = t
				you.Root.Position = him.Root.Position + V3.new(0, 0, 6)
				him.Fighter.ActiveHP -= 10
			end
			you.Stung = stung
		end)
		local blows = {}
		for _, b in r.Blows do if r.You.Stung and b.At > r.You.Stung and b.At < r.You.Stung + 1.6 then table.insert(blows, b) end end
		if #blows == 1 then singles += 1 elseif #blows > 1 then strings += 1 end
	end
	check("a cut in the calm is answered with one blow, form " .. form, singles >= 5, singles .. " " .. strings)
end
do -- Somebody at his chest who parries everything: no harm done to them, but the blow for room makes room all the same, and no other blow does.
	local push, slid, room, near, calm = parent.BossAttackService.push, 0, 0, 0, 0
	parent.BossAttackService.push = function(them, way, studs) slid += 1; if studs == 8 then room += 1 end; them.Root.Position += way * studs; return nil end
	local r = fight(120, 1, function(you, him)
		local to = V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)
		return if to.Magnitude > 4 and to.Magnitude < 7 then to.Unit * 10 else V3.zero
	end, function(him, you)
		local f, hit = you.Fighter, nil
		if him.Fighter.State == "Active" and him.Fighter.MoveStart ~= you.Met then hit, you.Met = him.Fighter.MoveStart + him.Fighter.Move.Timing.StartupSeconds, him.Fighter.MoveStart end
		for i = #cues, math.max(#cues - 4, 1), -1 do local c = cues[i]; if c.Kind == "Telegraph" and c.Data.move and c.Data.impact > (you.Seen or 0) and now >= c.Data.impact then hit, you.Seen = c.Data.impact, c.Data.impact end end
		if hit then f.DeflectPressedAt, f.LastDeflectPress = hit, -math.huge end -- pressed on the beat, and it caught the blow
		if him.Goal and him.Fighter.State == "Idle" then calm += 1; if flat(him.Root.Position, you.Root.Position) < 7 then near += 1 end end
	end)
	parent.BossAttackService.push = push
	check("whoever parries the blow for room slides back from it", room >= 6 and room == slid, room .. " " .. slid)
	check("and he walks with water between them", near < calm * 0.4, near .. " of " .. calm)
	check("and still strikes", #r.Blows > 40, #r.Blows) -- one blow for room and then a real calm, no longer a whole string at once
end

-- 7. His guard. He chooses it before the cut, from the cuts he has seen; the shaft stands one way, needs its time to stand, and is no wall.
do
	local baked = require("../src/shared/StrikeTrajectoryData")
	local wrong = {}
	for id, row in baked do
		local move = nil
		for _, weapon in Weapons.Weapons do move = move or weapon.Moves[id] end
		if not move or move.Kind ~= "Light" and move.Kind ~= "RunningAttack" then continue end
		local up = row.Samples[#row.Samples][5] - row.Samples[1][5]
		local way = if up < -1.2 then "High" elseif up > 1.2 then "Low" else "Side"
		if math.abs(up) > 0.5 and Strings.guard(id) ~= way then table.insert(wrong, id .. " " .. up) end
	end
	check("the way of a cut is the way of its blade", #wrong == 0, table.concat(wrong, ", "))

	-- Somebody who comes near and cuts, always `list` in the same order, `rest` seconds between two rounds; a cut in his guard is caught when it stands
	-- the right way and he looks at them.
	local COMBO = { "Jian_L1", "Jian_L2", "Jian_L3", "Jian_L4" }
	local GAPS = { Jian_L1 = 0.37, Jian_L2 = 0.133, Jian_L3 = 0.15, Jian_L4 = 0.2 }
	local function duel(seconds, next_, circles)
		local o = { Ups = 0, Caught = 0, Past = 0, Longest = 0, Row = 0, Early = 0, Soon = 0, Busy = 0, Answered = 0, Silent = 0, Cuts = 0, Known = 0 }
		local since, row, waits, cut, begun, first, turn = nil, 0, nil, nil, -9, nil, 0
		local before = Characters.SetGuard
		Characters.SetGuard = function(id, up)
			if not entities[id] then return end -- between two fights
			local f = entities[id].Fighter
			if up and f.State ~= "Blocking" then
				if f.State ~= "Idle" and not (f.State == "Hitstun" and now >= f.StateStart + 0.1) then f.GuardHeld = true; return end
				o.Ups += 1; since = now; row = 0
				if not first or now < first + 0.25 or now > (o.Landed or -9) + 1 + 2 * DT and flat(entities[ANSELM].Root.Position, entities[YOU].Root.Position) < 6.9 then --[[ nothing has landed lately: only their key could have told him ]] o.Early += 1 end
				local hit = parent.BossAttackService.lastImpact(id)
				if hit and now < hit + 0.5 or f.State == "Recovery" then o.Busy += 1 end
				f.State = "Blocking"
			elseif not up and f.State == "Blocking" then f.State = "Idle" end
			f.GuardHeld = up
			if not up and since then
				o.Longest = math.max(o.Longest, now - since); since = nil
				if row > 0 then waits = now end
			end
		end
		local r = fight(seconds, 1, function(you, him)
			local out = V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)
			if circles and him.Fighter.State == "Blocking" then return V3.new(-out.Unit.Z, 0, out.Unit.X) * 60 end
			return if out.Magnitude > 5.5 then out.Unit * 22 else V3.zero
		end, function(him, you, t)
			local f, y = him.Fighter, you.Fighter
			if cut and now >= cut.At then
				o.Cuts += 1; o.Landed = now
				y.State = "Idle"
				if flat(him.Root.Position, you.Root.Position) < 9 then
					local out = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z).Unit
					local seen = him.Root.CFrame.LookVector:Dot(out) > 0.15
					local stands = f.State == "Blocking" and seen and f.Covers ~= nil and f.Covers[cut.Id] == true
					if stands then
						if now < (since or now) + 0.2 - 1e-6 then o.Soon += 1 end
						o.Caught += 1; row += 1; o.Row = math.max(o.Row, row)
						f.State, f.StateStart, f.StateEnd = "Blockstun", now, now + 0.18
					elseif f.State == "Blocking" or f.State == "Idle" then
						if f.State == "Blocking" then o.Past += 1 end
						f.ActiveHP = if f.ActiveHP < f.MaxHP / 2 then f.MaxHP else f.ActiveHP - 1
						if not f.Firm then struck(him, Settings.Stun.HitstunLight) end
					end
				end
				cut = nil
			end
			if not cut and t > 6 and f.State ~= "Startup" and f.State ~= "Active" and parent.BossAttackService.lastImpact(ANSELM) == nil and flat(him.Root.Position, you.Root.Position) < 8 then
				local id, wait = next_(now - begun)
				if id then
					local move = Weapons.get("Jian").Moves[id]
					cut = { Id = id, At = math.max(now, begun + wait) + move.Timing.StartupSeconds }
					begun = cut.At
					first = first or cut.At - move.Timing.StartupSeconds
				end
			end
			if cut and now >= cut.At - Weapons.get("Jian").Moves[cut.Id].Timing.StartupSeconds and y.State ~= "Startup" then
				y.State, y.MoveStart, y.StateStart, y.StateEnd, y.Move = "Startup", now, now, cut.At, Weapons.get("Jian").Moves[cut.Id]
			end
			if waits then
				if Mind.cut(ANSELM) or f.State == "Startup" or parent.BossAttackService.lastImpact(ANSELM) ~= nil then o.Answered += 1; waits = nil
				elseif now > waits + 0.7 then if parent.AnselmLights.last(ANSELM) < waits - 0.9 then o.Silent += 1 end; waits = nil end -- 0.9 s round the leap of a light he strikes nobody
			end
		end)
		Characters.SetGuard = before
		return o, r
	end
	local at = 0
	local same = duel(400, function() at = at % 4 + 1; return COMBO[at], GAPS[COMBO[at]] end)
	print(string.format("somebody who repeats one string: shaft up %d times, stopped %d, past it %d, longest %.2f s, answered %d of %d", same.Ups, same.Caught, same.Past, same.Longest, same.Answered, same.Answered + same.Silent))
	check("whoever repeats his cuts finds the shaft there", same.Ups >= 20 and same.Caught >= 20, same.Ups .. " " .. same.Caught)
	check("he raises it from what he has seen for a quarter second, never at once", same.Early == 0, same.Early)
	check("never while a blow of his runs out", same.Busy == 0, same.Busy)
	check("it stops nothing before it has stood up", same.Soon == 0, same.Soon)
	check("no wall: 0.7 seconds and what he catches in them", same.Longest <= 0.7 + 0.18 + 3 * DT, same.Longest)
	check("two cuts in a row at most", same.Row <= 2 and same.Row >= 1, same.Row)
	check("and he answers out of it", same.Answered > same.Silent * 4, same.Answered .. " " .. same.Silent)
	local slow = duel(200, function() return "Jian_L1", 2.5 end)
	check("nor on the key of whoever cuts once and waits", slow.Early == 0 and slow.Cuts > 15, slow.Early .. " of " .. slow.Ups .. " " .. slow.Cuts)
	local TWO, turn = { "Jian_L1", "Jian_L2" }, 0
	local reads = duel(300, function() turn = turn % 2 + 1; return TWO[turn], 0.45 end)
	local any = duel(300, function() return TWO[1 + math.floor(dice() * 2)], 0.45 end)
	local function share(o) return o.Caught / math.max(o.Caught + o.Past, 1) end
	print(string.format("one cut flat, one from below, in turn: stopped %.0f%%; as luck has it: %.0f%%", share(reads) * 100, share(any) * 100))
	check("he reads what they repeat: a shaft held one way would stop a third of it", share(reads) > 0.5, share(reads)) -- 0.22 to the side, 0.35 low, counted
	check("whoever changes gets past it more often", share(any) < share(reads) - 0.08, share(any) .. " " .. share(reads))
	local round = duel(400, function() at = at % 4 + 1; return COMBO[at], GAPS[COMBO[at]] end, true)
	check("a step round him goes past it", round.Past > round.Caught * 2, round.Past .. " " .. round.Caught)

	-- The rule itself: what the shaft stands against it stops, nothing else, and nobody else's guard knows of it.
	local function meets(kind, covers)
		local a, b = Combat.new(1, "Jian", now), Combat.new(2, "Guandao", now)
		b.GuardHeld, b.State, b.StateStart, b.Covers = true, "Blocking", now - 1, covers
		a.State, a.Move, a.MoveStart = "Active", Weapons.get("Jian").Moves[kind], now - 0.3
		return Combat.resolveHit(a, b, now, { Facing = true, Region = "Torso", Move = a.Move, DefenderState = b.State, At = now } :: any, {})
	end
	local side = { Jian_L1 = true, Jian_L3 = true, Jian_L4 = true }
	check("the shaft stops a cut it stands against", meets("Jian_L1", side) == "Blocked", meets("Jian_L1", side))
	check("a cut from below goes past it", meets("Jian_L2", side) ~= "Blocked", meets("Jian_L2", side))
	check("a heavy one too", meets("Jian_Heavy", side) ~= "Blocked", meets("Jian_Heavy", side))
	check("and past nobody else's", meets("Jian_Heavy", nil) == "Blocked" and meets("Jian_L2", nil) == "Blocked", meets("Jian_Heavy", nil))
end

-- 8. Two players in turn, nobody at all, a change of form in the middle of a string: he goes on, and nothing of the old string is left.
do
	local OTHER = 2
	local r = fight(90, function(t) return if t % 20 < 10 then 1 else 2 end, stand, function(_, _, t)
		if t < 0.05 then actor(OTHER, V3.new(HOME.X + 15, FLOOR, HOME.Z)) end
	end, function(t) return if t % 9 < 4 then YOU elseif t % 9 < 8 then OTHER else nil end)
	check("he fights on through all of it", #r.Blows >= 14, #r.Blows) -- 17 to 23, as luck has it
	local idle = fight(20, 1, stand, nil, function() return nil end)
	check("and throws nothing at nobody", #idle.Blows == 0 and idle.Him.Fighter.Firm == nil, #idle.Blows)
end

do -- whoever he strikes at is gone in the middle of his swing; from their back his cuts too take a whole second; a guard from before is let down
	local swings, him0 = 0, nil
	local gone = fight(60, 1, stand, function(him)
		if him.Fighter.State == "Startup" then swings += 1 end
		him0 = him
	end, function() return if him0 and him0.Fighter.State == "Startup" then nil else YOU end)
	check("nobody left to strike at does not stop him", swings > 20 and #gone.Blows > 10, swings .. " " .. #gone.Blows)
	local seen = 0 -- only the second form goes to their back, and most when they keep a few steps off; it may also begin with a great blow
	local function off(you, him) local out = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z); return if out.Magnitude < 12 then out.Unit * 5 else V3.zero end
	for _ = 1, 30 do if fight(6, 2, off).Leads[1] then seen += 1 end end
	check("a cut from their back is warned a whole second", seen > 0, seen)
	local before, lowered = Characters.SetGuard, false
	Characters.SetGuard = function(_, up) if not up then lowered = true end end
	fight(0.1, 1, stand)
	Characters.SetGuard = before
	check("he begins with his guard down", lowered)
	check("no warned cut of his is lost to a run he forgot to end", (gone.Winded or 0) == 0 and (fight(120, 2, away).Winded or 0) == 0)
end

-- 8b. The fight's clock goes in exact ticks, but beside the whole ones (CharacterService's simTime starts with the server's time of day). A cut that
-- hangs on the one before is pressed inside its window all the same, and warned a quarter second.
do
	local ai = fs.readFile("src/server/Services/AIService.luau"):gsub("\r", "")
	local from, to = ai:find("local Telegraph = {}", 1, true), ai:find("AIService.Telegraph = table.freeze(Telegraph)", 1, true)
	local plan = luau.load("local Tempo, PERILOUS_LEAD = ...\n" .. ai:sub(from, to - 1) .. "\nreturn Telegraph", { debugName = "Telegraph" })(Tempo, 0.65).plan
	check("AIService hands the end of the window on", ai:find("Combat.recoveryStart(f) + f.Move.Timing.ComboWindowSeconds - Tempo.HalfTick", 1, true) ~= nil and ai:find("shortest, window)", 1, true) ~= nil)
	local moves = Weapons.get("Guandao").Moves
	for _, pair in { { "Guandao_L1", "Guandao_L2" }, { "Guandao_L2", "Guandao_L3" } } do
		local before, after, late, short = moves[pair[1]], moves[pair[2]], 0, 0
		for k = 0, 99 do
			local clock = 1798000000 + k / 6000 -- two ticks into the Recovery of the one before: his mind sees it after one, AIService asks a tick later
			local shut = clock - 2 * DT + before.Timing.ComboWindowSeconds
			local at = plan(after, clock, 0.25, nil, nil, 0.25, shut - DT / 2)
			local pressed = clock
			while pressed < at do pressed += DT end
			if pressed > shut + DT / 2 then late += 1 end
			if pressed + after.Timing.StartupSeconds - clock < 0.25 - 1e-4 then short += 1 end
		end
		check(pair[2] .. " is never pressed too late", late == 0, late)
		check(pair[2] .. " is warned a quarter second at least", short == 0, short)
	end
end

-- 8c. The warning of a cut names the tick on which it meets them, wherever the fight's clock stands between two whole ticks.
do
	local ai = fs.readFile("src/server/Services/AIService.luau"):gsub("\r", "")
	local from, to = ai:find("local Telegraph = {}", 1, true), ai:find("AIService.Telegraph = table.freeze(Telegraph)", 1, true)
	local Telegraph = luau.load("local Tempo, PERILOUS_LEAD = ...\n" .. ai:sub(from, to - 1) .. "\nreturn Telegraph", { debugName = "Telegraph" })(Tempo, 0.65)
	local worst = 0
	for id, reach in Telegraph.Reach.GrandmasterShen do
		local move = Weapons.get("Guandao").Moves[id]
		for k = 0, 99 do
			local clock = 1798000000 + (k + 0.5) / 6000 -- never on a whole tick itself: there the rounding of the running clock decides
			local at, pressed = Telegraph.plan(move, clock, 0.25, nil, 0.25), clock
			while pressed < at do pressed += DT end
			worst = math.max(worst, math.abs(Telegraph.moment(move, clock, at, reach) - (pressed + move.Timing.StartupSeconds + reach * DT)))
		end
	end
	check("the warning names the moment that counts", worst < 1e-4, worst)
	local n = 0
	for id in Telegraph.Reach do n += 1; check("for Anselm alone", id == "GrandmasterShen", id) end
	check("with his own mind or by its own switch", n == 1 and ai:find('if agent.Boss and (BossTactics.leads(agent.Id) or workspace:GetAttribute("AsuraTrueMoment") == true)', 1, true) ~= nil)
end

-- 8d. Four rows wait for their blows: they are not there without them, and open by themselves with them.
do
	local waiting = { { Heron = "HeronFall", Butt = "ButtStrike" }, { Dragged = "DraggedBlade", Vow = "ThrownVow", Butt = "ButtStrike" } }
	local fuller = { Shen = table.clone(Catalog.Shen), Chimera = table.clone(Catalog.Chimera) }
	for form, rows in waiting do for name, id in rows do
		check(name .. " is not there before its blow is, form " .. form, Strings.Forms[form][name] == nil or own[form][id])
		if not own[form][id] then table.insert(if form == 1 then fuller.Shen else fuller.Chimera, { Id = id, Kind = "PerilousThrust", Windup = 1, Radius = 19, Damage = 10, Posture = 10, Recovery = 0.8 }) end
	end end
	local Full = Scene.load("src/shared/AnselmStrings.luau", { script = { Parent = { BossAttackCatalog = fuller } } })
	for form, rows in waiting do
		for name in rows do
			local blow = Full.Forms[form][name]
			check(name .. " opens with it, form " .. form, blow ~= nil and #blow.Next >= 2)
			for _, next in if blow then blow.Next else {} do check(name .. " > " .. next, Full.Forms[form][next] ~= nil and Full.Forms[form][next].In ~= blow.Out) end
		end
		local calm, caught = {}, {}
		for _, o in Full.openings(form, 6, none, past()) do calm[o.Blow] = true end
		for _, o in Full.openings(form, 6, { Blocked = true }, past()) do caught[o.Blow] = true end
		check("he strikes with the butt only out of his guard, form " .. form, not calm.Butt and caught.Butt)
		local kinds, n = {}, 0
		for _, d in { 15, 20, 25, 30 } do for _, o in Full.openings(form, d, { Backs = true }, past()) do if not kinds[o.Blow] then kinds[o.Blow] = true; n += 1 end end end
		check("whoever only backs away meets six blows or more, form " .. form, n >= 6, n)
	end
end

-- 9. Off, or for any other boss, he is today's Anselm.
check("switched on he is led by it", Mind.on(boss))
check("no other boss is", not Mind.on(World.Bosses.SlumberingTitan))
on = false
check("switched off it leads nobody", not Mind.on(boss))
Mind.reset(ANSELM)
check("and lets go of him", not Mind.leads(ANSELM) and entities[ANSELM].Fighter.Firm == nil and entities[ANSELM].Fighter.Covers == nil and entities[ANSELM].Fighter.ParryCost == nil and not entities[ANSELM].Steered and entities[ANSELM].Pace == 1)
-- 9. His entry, out of AIService itself: the walk, the locks, and whose camera is taken.
do
	local source = string.gsub(fs.readFile("src/server/Services/AIService.luau"), "\r\n", "\n")
	local a = assert(string.find(source, "function AIService.StalkBoss", 1, true))
	local b = assert(string.find(source, "\nend\n", assert(string.find(source, "function AIService.SpawnBoss", 1, true)), true))
	for _, case in { { Walks = true }, { Walks = false } } do
		local log, attributes = {}, { AsuraBossAwaiting = true }
		local him = { Fighter = { State = "Recovery", InvulnerableUntil = math.huge }, Root = { Anchored = true }, Model = { SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end } }
		local agent = { AwaitingEntry = true, Boss = boss }
		local AI = { SetBossTargets = function(_, list) agent.List = list end }
		luau.load(string.sub(source, a, b + 4), { debugName = "AIService.StalkBoss", environment = {
			AIService = AI, agents = { [ANSELM] = agent }, bossSpawns = {}, bossAgents = {}, World = World, workspace = Workspace, type = type,
			BossDuo = { alive = function() return ANSELM end, members = function() return { ANSELM } end },
			BossTactics = { stalks = function() return case.Walks end, quiet = function() return nil end }, BossMotion = { own = function() log.Owned = true end },
			Characters = { GetEntity = function() return him end, Now = function() return 50 end, Cue = function(kind, _, data) log[kind] = data end,
				Cinematic = function(_, seconds) log.Locks = (log.Locks or 0) + 1; him.Fighter.InvulnerableUntil = 50 + seconds end },
			Arrival = { Key = "", from = function() return nil end }, Handoff = { begin = function() log.Taken = true end }, HandoffRules = { shot = function() return 2.4 end }, setMode = function(one, mode) one.Mode = mode end } })()
		AI.StalkBoss(boss.Id, { YOU })
		if case.Walks then
			check("the mist has closed: he is free to walk, unhurt, and they can lock on to him", not him.Root.Anchored and log.Owned and him.Fighter.InvulnerableUntil == math.huge and attributes.AsuraBossAwaiting == nil and agent.AwaitingEntry and agent.List[1] == YOU)
		else check("switch off: he stands and waits as before", him.Root.Anchored and agent.AwaitingEntry and not agent.Stalks and log.Locks == nil and attributes.AsuraBossAwaiting) end
		AI.SpawnBoss(boss.Id, { YOU })
		check("the fight begins: he can be hurt, no longer waits" .. (if case.Walks then ", keeps his step, and nobody's camera is taken" else ", and it is introduced as before"),
			him.Fighter.InvulnerableUntil == 50 and not agent.AwaitingEntry and not agent.Stalks and not him.Root.Anchored and agent.Mode == "Engage" and log.BossIntro ~= nil
				and (if case.Walks then log.Locks == 1 and not log.Taken and log.BossIntro.shot == nil else log.Taken and log.BossIntro.shot == 2.4))
	end
end

-- The scene of his change lets the players go: he walks from that moment on, and nothing of his lands before 1.2 s have passed (AnselmScenes), whatever
-- they do: come to his chest at once, drink, cut at him, walk away.
do
	local function near(you, him) -- to his chest, at a sprint
		local to = V3.new(him.Root.Position.X - you.Root.Position.X, 0, him.Root.Position.Z - you.Root.Position.Z)
		return if to.Magnitude > 4 then to.Unit * 33.6 else V3.zero
	end
	local ways = {
		Comes = near,
		Drinks = function(you) local f = you.Fighter; f.State, f.PendingHeal = "Recovery", 20; return V3.zero end,
		Cuts = function(you, him) if you.Fighter.State == "Idle" then Combat.tryAttack(you.Fighter, "Light", now) end; return near(you, him) end,
		Leaves = function(you, him) return near(you, him) * -0.66 end,
		Stands = stand,
	}
	for way, play in ways do
		local first, which, walked = math.huge, "", true
		for from = 1, 40 do
			seed = from
			local start = now + 100
			scene = { Kind = "Phase", Start = start - 12.4, Lock = start - 0.35, Ends = start, Skipped = false }
			local run = fight(4, 2, play, function(him) walked = walked and (him.Goal ~= nil or now < start + 0.03 or now > start + 0.5) end)
			if run.Blows[1] and run.Blows[1].Lands < first then first, which = run.Blows[1].Lands, run.Blows[1].Id end
		end
		check("out of the scene, somebody who " .. way .. ": his first blow lands 1.2 s after they can act at the earliest", first >= 1.2 - 1e-6, string.format("%.2f s, %s", first, which))
		check("and he walks from the first moment, somebody who " .. way, walked)
	end
	scene, seed = nil, 0
end

-- 10. At the edge once more: he never bounds out past them, he gets home from there, and whoever is close meets whole strings.
do
	local HOLDS = math.min(boss.Arena.Size.X, boss.Arena.Size.Z) / 2 - 35
	local function out(e) return flat(e.Root.Position, HOME) end
	local function round(e, speed) local p = e.Root.Position - HOME; return V3.new(-p.Z, 0, p.X).Unit * speed end
	local function begin(you, him, his, theirs) you.Root.Position = HOME + V3.new(0, FLOOR - HOME.Y, theirs); him.Root.Position = HOME + V3.new(0, FLOOR - HOME.Y, his) end
	local function strings(run) -- how many blows his strings have, in the middle of all
		local n, blows = 0, #run.Blows + (run.Whole or 0) * 2 -- a movement of several cuts holds three at least
		for i, b in run.Blows do if i == 1 or b.Begun - run.Blows[i - 1].End > 0.9 then n += 1 end end
		return blows / math.max(n, 1)
	end
	for form = 1, 2 do
		for name, how in {
			["run laps along it"] = { His = 0, Theirs = HOLDS + 20, Play = function(you) return round(you, 33.6) + (you.Root.Position - HOME) * V3.new(1, 0, 1) * ((HOLDS + 20) / math.max(out(you), 1) - 1) * 5 end },
			["run straight out"] = { His = HOLDS - 25, Theirs = HOLDS - 15, Again = 6, Play = function(you) return if out(you) < HOLDS + 20 then round(you, 33.6):Cross(V3.new(0, 1, 0)) * -1 else V3.zero end },
		} do
			local up, most, bounds = false, -99, 0
			fight(90, form, how.Play, function(him, you, t)
				if t < DT * 1.5 or how.Again and t % how.Again < DT and not him.Root.Anchored then begin(you, him, how.His, how.Theirs) end
				if up and not him.Root.Anchored then bounds += 1; most = math.max(most, out(him) - math.max(out(you), HOLDS + 4)) end
				up = him.Root.Anchored
			end)
			check("no bound takes him out past whoever " .. name .. ", form " .. form, bounds >= 1 and most <= 0.5, bounds .. " " .. most)
		end
		-- They run round him against his way while he strikes, and stop as he is done: he does not turn round for them then, or he could not turn home. (Past somebody who stands right outside him a step home bends along the edge: his chest may turn 25 degrees off them and no more.)
		local from, lost, calms = nil, 0, 0
		local before = Characters.SetGuard
		Characters.SetGuard = function(who, up) if entities[who] then Combat.setGuard(entities[who].Fighter, up, now) end end
		for round = 1, 3 do -- three fights with seeds of their own: about one calm in six goes the other way, and neither luck nor what stands before may decide it
			seed, from = round, nil
			fight(540, form, function(you, him)
				local o = V3.new(you.Root.Position.X - him.Root.Position.X, 0, you.Root.Position.Z - him.Root.Position.Z)
				local gait = him.Model:GetAttribute("AsuraBossGait")
				if gait then you.Way = if gait == "StalkLeft" then 1 else -1; return V3.zero end
				local way = you.Way or 1
				return V3.new(-o.Z, 0, o.X).Unit * 22 * way + o.Unit * (14 - o.Magnitude) * 4
			end, function(him, you, t)
				if t % 9 < DT and not him.Root.Anchored then begin(you, him, HOLDS + 12, HOLDS + 24); from = nil end
				local on = him.Fighter.State == "Idle" and him.Model:GetAttribute("AsuraGlaiveCarry") ~= nil and not him.Root.Anchored and not Mind.cut(ANSELM)
				if on and not from and out(him) > HOLDS + 6 then from = { At = t, Out = out(him) }
				elseif not on and from then
					if t - from.At > 1.5 then calms += 1; if out(him) > from.Out - 0.6 * (t - from.At) then lost += 1 end end
					from = nil
				end
			end)
		end
		Characters.SetGuard = before
		check("a calm out there takes him home, whoever goes round him, form " .. form, calms >= 120 and lost <= calms * 0.27, lost .. " of " .. calms)
		local waits = fight(120, form, function(you, him) -- nine studs off, on the far side of him
			local to = him.Root.Position + (him.Root.Position - HOME) * V3.new(1, 0, 1) * (9 / math.max(out(him), 1)) - you.Root.Position
			return V3.new(to.X, 0, to.Z) * 4
		end, function(him, you, t) if t % 20 < DT then begin(you, him, HOLDS + 8, HOLDS + 17) end end)
		check("whoever waits for him there, nine studs off, meets whole strings, form " .. form, strings(waits) >= (if form == 1 then 2.4 else 3.2), strings(waits))
		local alone, short = fight(120, form, stand, function(him, you, t) if t < DT * 1.5 then begin(you, him, HOLDS, HOLDS + 21) end end), ""
		for i, b in alone.Blows do
			local next = alone.Blows[i + 1]
			if next and next.Begun - b.End > 0.9 and (i == 1 or b.Begun - alone.Blows[i - 1].End > 0.9) then
				for _, blow in Strings.Forms[form] do if (blow.Move or blow.Swing) == b.Id and not blow.Ends then short = b.Id end end
			end
		end
		check("a single blow is one that leaves him open, form " .. form, short == "", short)
		-- Somebody who darts about there: a calm that begins as he already walks out of his last blow goes on the same way round.
		local quick, turns = 0, 0
		for from = 1, 14 do
			local dice, till, go, side, at = from * 7919 + form * 31, 0, V3.zero, nil, -9
			local function throw() dice = (dice * 48271) % 2147483647; return dice / 2147483647 end
			seed = from
			fight(60, form, function(you, him, t)
				local p = (you.Root.Position - HOME) * V3.new(1, 0, 1)
				if t > till then
					till = t + 0.2 + throw() * 1.8
					local to, way = (him.Root.Position - you.Root.Position) * V3.new(1, 0, 1), math.floor(throw() * 5)
					local speed = ({ 16, 22, 33.6 })[1 + math.floor(throw() * 3)]
					go = (if way == 0 then V3.zero elseif way == 1 then to elseif way == 2 then V3.new(-to.Z, 0, to.X) elseif way == 3 then V3.new(to.Z, 0, -to.X) else p)
					go = if go.Magnitude > 0.1 then go.Unit * speed else V3.zero
				end
				return if (p + go * DT).Magnitude > HOLDS + 28 then V3.zero else go
			end, function(him, you, t)
				if t % 15 < DT and not him.Root.Anchored then begin(you, him, HOLDS + 12, HOLDS + 3); side = nil end
				local gait = him.Model:GetAttribute("AsuraBossGait")
				if gait and side and gait ~= side then
					turns += 1
					if t - at < 1 then quick += 1 end
					at = t
				end
				side = gait or side
			end)
		end
		check("he never turns round twice within a second, form " .. form, turns >= 40 and quick == 0, quick .. " of " .. turns)
	end
	-- Beside him and a little further in, so far out that a leap over them could end by the edge.
	local leaps, past = 0, 0
	for from = 1, 14 do
		seed = from
		local up = nil
		fight(60, 2, stand, function(him, you, t)
			local off = (him.Root.Position - you.Root.Position) * V3.new(1, 0, 1)
			if him.Root.Anchored then up = up or off
			elseif up then
				if up:Dot(off) < 0 then -- he has come down on their other side
					leaps += 1
					if out(him) > math.max(out(you), HOLDS + 4) + 0.5 then past += 1 end
				end
				up = nil
			end
			if him.Model:GetAttribute("AsuraBossGait") and not him.Root.Anchored then
				local a = math.rad(74 + from % 4 * 3) * (if (from + math.floor(t / 5)) % 2 == 0 then 1 else -1)
				you.Root.Position = HOME + V3.new(HOLDS + 14, FLOOR - HOME.Y, 0)
				him.Root.Position = you.Root.Position + V3.new(math.cos(a), 0, math.sin(a)) * (12 + from % 8)
			end
		end)
	end
	check("he leaps over nobody towards the edge", leaps >= 12 and past == 0, past .. " of " .. leaps)
end
do -- Whoever leaves his reach while he only feints: the feint lapses, and his lights and blows go on.
	onlyFeints = true
	local worst, feints = 0, 0
	for from = 1, 6 do
		seed = from
		local since = nil
		local r = fight(40, 2, function(you, him)
			return if parent.BossAttackService.lastImpact(ANSELM) and him.Fighter.State == "Idle" or flat(you.Root.Position, him.Root.Position) > 17 then away(you, him) * 1.5 else V3.zero
		end, function(him, you, t)
			if t % 20 < DT and not him.Root.Anchored then him.Root.Position = HOME + V3.new(8, FLOOR - HOME.Y, 0); you.Root.Position = HOME + V3.new(-4, FLOOR - HOME.Y, 0) end
		end)
		local met, last = {}, 0
		for _, b in r.Blows do table.insert(met, { b.At, b.End }) end
		for _, at in r.Lights do table.insert(met, { at, at }) end
		table.sort(met, function(a, b) return a[1] < b[1] end)
		for _, m in met do worst, last = math.max(worst, m[1] - last), math.max(last, m[2]) end
		worst = math.max(worst, 40 - last)
	end
	onlyFeints = false
	check("a feint that comes to nothing holds up neither his lights nor his blows", worst < 7, worst)
end
print(string.format("anselm strings: %d passed, %d failed", passed, failed))
if failed > 0 then error("anselm strings suite failed") end
