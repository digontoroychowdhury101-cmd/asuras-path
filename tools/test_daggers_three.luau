--!nonstrict
-- The Twin Daggers' art in three cuts of 1.25 s (Workspace.AsuraThreeCuts, off unless true), beside today's art of one cut.
-- The server's own tick, contacts and windows are cut out of CharacterService; CombatRules, LagCompensation and the hurt shapes are real.
-- Prints the old move beside the new one and whom each reaches. No Studio, no clip, no film.
-- Run from the project root: python3 tools/lune_compat.py tools/test_daggers_three.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Combat = require("../src/simulation/CombatRules")
local Strike = require("../src/simulation/StrikeGeometry")
local Weapons = require("../src/simulation/WeaponSchema")
local Schema = require("../src/simulation/MoveSchema")
local Tempo = require("../src/simulation/Tempo")
local Settings = require("../src/shared/CombatSettings")
local Trajectories = require("../src/shared/StrikeTrajectories")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local V3, CF = Scene.V3, Scene.CF
local TICK, T = Tempo.TickSeconds, 100
local OLD, NEW = "TwinDaggers_Art", "TwinDaggers_ArtThree"

local passed, failed = 0, 0
local function check(name, ok, got)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if got ~= nil then " (" .. tostring(got) .. ")" else "")) end
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

local cs = string.gsub(fs.readFile("src/server/CharacterService.luau"), "\r", "")
local function between(from, to)
	local s = assert(string.find(cs, from, 1, true), from)
	return string.sub(cs, s, (assert(string.find(cs, to, s, true), to)) - 1)
end
local Lag = Scene.load("src/server/LagCompensation.luau", {})
local globals = { Vector3 = V3, CFrame = CF, math = math, table = table, type = type, next = next, ipairs = ipairs, pairs = pairs, tostring = tostring, string = string, assert = assert, os = os }
local server = "local Combat, Lag, Strike, Weapons, Trajectories, Schema, Settings, Tempo, Workspace, entities, frameEvents, act = ...\n"
	.. "local TICK, FACING_DOT, simTime, eventPoints, Service = Tempo.TickSeconds, 0.15, 0, {}, {}\n"
	.. "local function alive() return true end\nlocal function airborne() return false end\nlocal function resolveBossContacts() end\n"
	.. "local function hostile(a, b) return (a.Id > 0) ~= (b.Id > 0) end\n"
	.. "local function awardXp(e, amount) e.Xp = (e.Xp or 0) + amount end\n"
	.. between("local function flatUnit(", "\nlocal function alive(") .. "\n"
	.. between("local function weaponSegment(", "\n-------") .. "\n"
	.. between("local function ruleset(", "\n-- With Flow a light may wait") .. "\n"
	.. between("local function commitStrike(", "\n-- Contacts (combat recovery Stage 2") .. "\n"
	.. between("local function facingAt(", "\n-- Whiffs (batch 09)") .. "\n"
	.. between("function Service.ScaleEnemy(", "\nfunction Service.Tint(") .. "\n"
	.. "local function stepFighter(e, now)\n\tCombat.step(e.Fighter, now, TICK, frameEvents)\n\tact(e, now, eligibleFor(e))\nend\n"
	.. "return function(now)\n\tsimTime = now\n\tlocal live = {}\n\tfor _, e in entities do\n\t\ttable.insert(live, e)\n\t\tLag.record(e.History, now, e.Root.CFrame, Vector3.zero)\n\tend\n"
	.. "\ttable.sort(live, function(a, b) return a.Id > b.Id end)\n"
	.. between("\tlocal stepped = #frameEvents + 1", "\tannotateWhiffs(stepped)") .. "end, Service.ScaleEnemy"
if string.find(server, "local function facingDot(", 1, true) == nil then error("facingDot is not in the cut") end

local function place(e, at) e.Root.CFrame, e.Root.Position = at, at.Position end
local function entity(id, weapon, at)
	local attributes, scale = {}, 1
	local e = { Id = id, Kind = if id > 0 then "Player" else "Enemy", Fighter = Combat.new(id, weapon, T - 10), History = Lag.newHistory(), Root = {}, Strikes = {},
		Omni = { Aim = nil, AimFor = -1, Yaw = nil, YawFor = -1, LastFace = 0, Air = Strike.newAir(), Blade = nil, BladeFor = nil, BladeScale = 1 } }
	e.Model = { GetScale = function() return scale end, ScaleTo = function(_, to) scale = to end, GetAttribute = function(_, k) return attributes[k] end,
		SetAttribute = function(_, k, v) attributes[k] = v; if k == "AsuraStrike" then table.insert(e.Strikes, Strike.decode(v)) end end }
	place(e, at)
	return e
end
local function ahead(x, y, z) return CF.lookAt(V3.new(x, y, z), V3.new(0, y, 0)) end -- looking at the player, who stands at the middle
local PERFORM = {
	Light = Combat.tryAttack, Heavy = Combat.tryAttack, WeaponArt = Combat.tryAttack,
	Dash = function(f, kind, now) return Combat.tryDash(f, kind, now, 0, 1, nil, now) ~= nil end,
	Roll = function(f, kind, now) return Combat.tryDash(f, kind, now, 0, 1, nil, now) ~= nil end,
	Deflect = function(f, _, now) return Combat.tryDeflect(f, now, now) end,
	Block = function(f, _, now) return Combat.setGuard(f, true, now) end,
}

-- One fight. `on`: the switch. `foes`: entities. `script(tick, player)` runs before each tick and may set anyone's Want.
-- Returns the player, the log ({ Tick, Kind, Target, Value }) and what was pressed when.
local function fight(on, foes, script, weapon, ticks)
	local entities, events, log, done = {}, {}, {}, {}
	local tick, switch = 0, { On = on }
	local Workspace = { GetAttribute = function(_, name) return if name == "AsuraThreeCuts" then switch.On else nil end }
	local function act(e, now, eligible)
		if e.Want and eligible(e.Want, "") then
			local want = e.Want
			e.Want = nil
			local ok, why = PERFORM[want](e.Fighter, want, now)
			table.insert(done, { Id = e.Id, Tick = tick, Action = want, Ok = ok, Why = why })
		end
	end
	local step, scaleEnemy = luau.load(server, { debugName = "ServerTick", environment = globals })(Combat, Lag, Strike, Weapons, Trajectories, Schema, Settings, Tempo, Workspace, entities, events, act)
	local player = entity(1, weapon or "TwinDaggers", CF.lookAt(V3.new(0, 3.2, 0), V3.new(0, 3.2, -10)))
	player.Fighter.Qi, player.Fighter.RecoverableHP, player.Fighter.RallyUntil = 80, 60, T + 10
	player.Fighter.ActiveHP -= 60
	player.Want = "WeaponArt"
	entities[1] = player
	for _, foe in foes do
		entities[foe.Id] = foe
		if foe.Size then scaleEnemy(foe.Id, foe.Size, foe.Shape) end
		for i = -20, -1 do Lag.record(foe.History, T + i * TICK, foe.Root.CFrame, V3.zero) end
	end
	for i = 0, ticks or 90 do
		tick = i
		if script then script(i, player, switch, events) end
		local before = #events
		step(T + i * TICK)
		for _, foe in foes do foe.Spent = math.max(foe.Spent or 0, foe.Fighter.MaxStamina - foe.Fighter.Stamina) end
		for n = before + 1, #events do
			local e = events[n]
			table.insert(log, { Tick = i, Kind = e.Kind, Source = e.Source, Target = e.Target, Value = e.Value })
		end
	end
	return player, log, done
end
local HURTS = { Hit = true, CounterHit = true, Armored = true }
local function blows(log, kinds, target)
	local list = {}
	for _, e in log do if (kinds or HURTS)[e.Kind] and (target == nil or e.Target == target) then table.insert(list, e) end end
	return list
end
local function foe(id, x, z, weapon)
	local e = entity(id, weapon or "Jian", ahead(x, 3.39, z))
	Combat.applyStats(e.Fighter, { MaxHP = 4000, MaxStamina = 300, PostureCapacity = 600 }, true)
	return e
end

-- 1. The data: one move beside today's, which stays as it is.
local daggers = Weapons.Weapons.TwinDaggers
local old, new = daggers.Moves[OLD], daggers.Moves[NEW]
check("both moves are in the list both sides share", old ~= nil and new ~= nil and daggers.WeaponArt == old)
check("today's art is as it was", old.BaseDamage == 20.5 and old.Cuts == nil and old.Timing.StartupFrames == 19 and old.Timing.ActiveFrames == 5 and old.Timing.TotalFrames == 44 and old.Timing.CancelFrame == 31)
check("the new one lasts 1.25 s, strikes on the same frame and lets a dodge out as early", new.Timing.TotalFrames == 75 and near(new.Timing.TotalSeconds, 1.25) and new.Timing.StartupFrames == 19 and new.Timing.CancelFrame == 31)
for _, field in { "Kind", "BaseDamage", "PostureDamage", "QiCost", "StaminaCost", "Reach", "Arc", "Lunge", "DamageType", "Deflectable", "Unblockable", "HyperArmor", "Bleed", "Startup", "Active", "Name" } do
	check("the new one has today's " .. field, old[field] == new[field], new[field])
end
local whole = 0
for i, cut in new.Cuts do
	local row = Trajectories.forMove(if i == 1 then NEW else NEW .. "_" .. i)
	check("cut " .. i .. " has its own baked path on its own frames", row ~= nil and near(row.Startup, cut.From * TICK, 1e-4) and near(row.Active, (cut.To - cut.From) * TICK, 1e-4) and #row.Samples == cut.To - cut.From + 1)
	whole += cut.Share
	check("the first cut is the greatest", i == 1 or cut.Share < new.Cuts[1].Share)
end
check("three cuts make one whole blow", #new.Cuts == 3 and near(whole, 1))
do
	local f = Combat.new(1, "TwinDaggers", T)
	f.ArtMove = NEW
	assert(Combat.tryAttack(f, "WeaponArt", T))
	check("the snapshot names the move to the player's own machine", Combat.unpack(Combat.pack(f, T)).Move == NEW)
end

-- 2. Off is today; on is three cuts that add up to today.
local function sums(e, player)
	local f, trauma = e.Fighter, 0
	for _, amount in f.Trauma do trauma += amount end
	return { Damage = f.MaxHP - f.ActiveHP, Recoverable = f.RecoverableHP, Permanent = f.PermanentDeficit, Posture = f.Posture, Bleed = f.Bleed, Trauma = trauma,
		Stamina = e.Spent, Qi = player.Fighter.Qi, Rally = player.Fighter.ActiveHP, Xp = player.Xp or 0 }
end
local function same(name, a, b)
	for key, value in a do check(name .. ": " .. key .. " is today's", near(value, b[key], 1e-6), string.format("%.4f, today %.4f", b[key], value)) end
end
-- `make` builds the foe, `script` drives it; both runs are measured 60 ticks in, before anything wears off.
local function pair(make, script, weapon)
	local out = {}
	for _, on in { false, true } do
		local e = make()
		local player, log, done = fight(on, { e }, function(tick, p, switch, events) if script then script(tick, e, p, switch, events) end end, weapon, 60)
		table.insert(out, { Foe = e, Player = player, Log = log, Done = done, Sums = sums(e, player) })
	end
	return out[1], out[2]
end
local today, three = pair(function() return foe(-1, 0, -4) end)
do
	local a, b = blows(today.Log), blows(three.Log)
	check("off: one cut, as today", #a == 1 and today.Player.Fighter.Move == nil and #today.Player.Strikes == 1 and today.Player.Strikes[1].Move == OLD, #a)
	check("on: three cuts, each inside its own frames", #b == 3 and b[1].Tick >= 19 and b[1].Tick <= 24 and b[2].Tick >= 31 and b[2].Tick <= 36 and b[3].Tick >= 46 and b[3].Tick <= 51, #b)
	same("clean hit", today.Sums, three.Sums)
	check("a clean hit hurts at all", today.Sums.Damage > 15 and today.Sums.Bleed > 0 and today.Sums.Posture > 0 and today.Sums.Xp == 10)
	if #b == 3 then
		check("shares: half, a fifth, three tenths", near(b[1].Value, a[1].Value * 0.5) and near(b[2].Value, a[1].Value * 0.2) and near(b[3].Value, a[1].Value * 0.3))
		print(string.format("DAMAGE today %.2f at %.3f s | new %.2f at %.3f s, %.2f at %.3f s, %.2f at %.3f s", a[1].Value, a[1].Tick * TICK, b[1].Value, b[1].Tick * TICK, b[2].Value, b[2].Tick * TICK, b[3].Value, b[3].Tick * TICK))
	end
	local told = three.Player.Strikes
	check("each cut is told to the clients with its own start", #told == 3 and told[1].Move == NEW and told[3].Move == NEW and near(told[1].Start, T + 19 * TICK, 0.002) and near(told[2].Start, T + 31 * TICK, 0.002) and near(told[3].Start, T + 46 * TICK, 0.002))
end
do
	local a, b = pair(function() local e = foe(-1, 0, -4); Combat.setGuard(e.Fighter, true, T - 1); return e end)
	check("a guard meets one blow today and three cuts now", #blows(a.Log, { Block = true }) == 1 and #blows(b.Log, { Block = true }) == 3)
	same("guarded", a.Sums, b.Sums)
	local differs = {}
	for stamina = 1, 40 do
		local x, y = pair(function() local e = foe(-1, 0, -4); Combat.setGuard(e.Fighter, true, T - 1); e.Fighter.Stamina = stamina; return e end)
		if (#blows(x.Log, { GuardBreak = true }) > 0) ~= (#blows(y.Log, { GuardBreak = true }) > 0) then table.insert(differs, stamina) end
		if stamina == 1 then print(string.format("GUARD BROKEN by the move: damage today %.2f, new %.2f (the later cuts find him open)", x.Sums.Damage, y.Sums.Damage)) end
	end
	check("a guard breaks at the same stamina", #differs == 0, table.concat(differs, " "))
end
do -- struck in its own windup: the bonus is won once, for the whole blow
	local function winding(weapon) return pair(function() return foe(-1, 0, -4, weapon) end, function(tick, e) if tick == 8 then e.Want = "Heavy" end end) end
	local a, b = winding("Jian")
	local first = blows(b.Log)[1]
	check("a foe caught in its windup is counter-hit in both", #blows(a.Log, { CounterHit = true }) == 1 and first ~= nil and first.Kind == "CounterHit" and #blows(b.Log, { CounterHit = true }) == 1 and #blows(b.Log) == 3)
	check("the counter-hit is worth more", a.Sums.Damage > today.Sums.Damage * 1.2 and a.Sums.Xp == 20)
	same("counter-hit", a.Sums, b.Sums)
	local x, y = winding("Guandao") -- its heavy is armoured: he is not stopped and strikes back
	print(string.format("TRADED against an armoured heavy begun at picture 8: damage dealt today %.2f, new %.2f in %d cuts (his blow stops the rest)", x.Sums.Damage, y.Sums.Damage, #blows(y.Log, nil, -1)))
end
do -- a burn is lit once
	local a, b = pair(function() return foe(-1, 0, -4) end, function(tick, _, p) if tick == 0 then p.Fighter.InfusionBurn = 2 end end)
	check("a burning blade lights the foe once, at the first cut", near(b.Foe.Fighter.BurnUntil, T + blows(b.Log)[1].Tick * TICK + 4, 1e-6) and near(a.Foe.Fighter.BurnUntil, b.Foe.Fighter.BurnUntil, 2 * TICK + 1e-6))
end

-- 3. A parry of any cut ends the move, and pays once.
do
	local far = CF.lookAt(V3.new(0, 3.39, -40), V3.new(0, 3.39, 0))
	local spark = { DeflectSpark = true }
	local reflected
	for index, moment in { { 0, 18 }, { 26, 30 }, { 40, 45 } } do
		local function run(on)
			local e = foe(-1, 0, -3.5)
			if moment[1] > 0 then place(e, far) end
			local player, log = fight(on, { e }, function(tick)
				if tick == moment[1] then place(e, ahead(0, 3.39, -3.5)) end
				if tick == moment[2] then e.Want = "Deflect" end
			end)
			return player, log
		end
		if index == 1 then reflected = blows(select(2, run(false)), spark)[1].Value end
		local player, log = run(true)
		local sparks = blows(log, spark)
		check("a parry of cut " .. index .. " throws the whole move's posture back once and ends it", #sparks == 1 and near(sparks[1].Value, reflected) and #blows(log) == 0 and player.Fighter.Move == nil and #player.Strikes == index,
			#sparks .. " sparks, " .. #blows(log) .. " hits, " .. #player.Strikes .. " cuts")
	end
end

-- The later blades are shorter: they still find whom an earlier cut met, but nobody who comes that near only afterwards.
do
	local far = CF.lookAt(V3.new(0, 3.39, -40), V3.new(0, 3.39, 0))
	local _, met = fight(true, { foe(-1, 0, -6) })
	check("a foe met at 6 studs takes all three", #blows(met) == 3, #blows(met))
	local _, guarded = fight(true, { (function() local e = foe(-1, 0, -6); Combat.setGuard(e.Fighter, true, T - 1); return e end)() })
	check("and so does his guard", #blows(guarded, { Block = true }) == 3, #blows(guarded, { Block = true }))
	for _, case in { { 5.5, 0 }, { 3.5, 2 } } do
		local e = foe(-1, 0, -4)
		place(e, far)
		local _, log = fight(true, { e }, function(tick) if tick == 26 then place(e, ahead(0, 3.39, -case[1])) end end)
		check("who steps in after the first cut, at " .. case[1] .. " studs, meets " .. case[2], #blows(log) == case[2], #blows(log))
	end
end

-- 4. When the player is free. Every action is asked for from the first cut on and taken as soon as the server allows it.
local free = {}
for _, action in { "Block", "Deflect", "Dash", "Roll", "Light", "Heavy", "WeaponArt" } do
	free[action] = {}
	for i, on in { false, true } do
		local _, _, done = fight(on, { foe(-1, 0, -4) }, function(tick, p) if tick == 19 then p.Want = action end end)
		local taken = done[2]
		check(action .. " is taken the moment it is allowed", taken ~= nil and taken.Action == action and taken.Ok, taken and taken.Why)
		free[action][i] = if taken then taken.Tick else math.huge
	end
end
for _, action in { "Block", "Deflect", "Dash", "Roll" } do check(action .. " is free as early as today", free[action][1] == free[action][2], free[action][1] .. " " .. free[action][2]) end
for _, action in { "Light", "Heavy", "WeaponArt" } do check(action .. " waits for the last cut: picture 51", free[action][2] == 51, free[action][2]) end
check("today: guard 24, dodge 31, another cut 44, another art 31", free.Block[1] == 24 and free.Dash[1] == 31 and free.Light[1] == 44 and free.WeaponArt[1] == 31, free.Block[1] .. " " .. free.Dash[1] .. " " .. free.Light[1] .. " " .. free.WeaponArt[1])

-- 5. Whoever leaves early, or is struck, gives up the cuts that were still to come.
for _, case in { { "Block", 20, 1 }, { "Dash", 31, 1 }, { "Dash", 37, 2 } } do
	local _, log = fight(true, { foe(-1, 0, -4) }, function(tick, p) if tick == case[2] then p.Want = case[1] end end)
	check(case[1] .. " asked for at " .. case[2] .. " leaves " .. case[3] .. " cut(s)", #blows(log) == case[3], #blows(log))
end
do
	local other = foe(-1, 0, -4)
	local player, log = fight(true, { other }, function(tick, p, _, events)
		if tick == 27 then Combat.resolveHit(other.Fighter, p.Fighter, T + tick * TICK, { Facing = true, Region = "Torso", Move = Weapons.Weapons.Jian.Heavy, At = T + tick * TICK }, events) end
	end)
	check("struck after the first cut, the rest never come", #blows(log, nil, -1) == 1 and #player.Strikes == 1, #blows(log, nil, -1))
end
do
	local _, log = fight(true, { foe(-1, -1.2, -3.4), foe(-2, 1.2, -3.4) })
	check("two foes: each cut strikes each of them once", #blows(log, nil, -1) == 3 and #blows(log, nil, -2) == 3, #blows(log, nil, -1) .. " " .. #blows(log, nil, -2))
	local _, flipped = fight(true, { foe(-1, 0, -4) }, function(tick, _, switch) if tick == 25 then switch.On = false end end)
	check("a move that has begun is finished when the switch goes off", #blows(flipped) == 3)
	local _, late = fight(false, { foe(-1, 0, -4) }, function(tick, _, switch) if tick == 5 then switch.On = true end end)
	check("a move that has begun stays today's when it goes on", #blows(late) == 1)
	local jian = fight(true, { foe(-1, 0, -4) }, nil, "Jian")
	check("another weapon keeps its own art", jian.Strikes[1].Move == "Jian_Art" and #jian.Strikes == 1)
end
do -- a struck foe is held from the first cut to the last, and let go after it as after a light blow
	local held, freed = true, {}
	for i, on in { false, true } do
		local e = foe(-1, 0, -4)
		fight(on, { e }, function(tick) if tick >= 25 then
			local can = Combat.couldDefend(e.Fighter, T + (tick - 1) * TICK)
			if can and not freed[i] then freed[i] = tick - 1 end
		end end)
	end
	check("a struck foe cannot parry between the cuts", freed[2] ~= nil and freed[2] > 51, freed[2])
	print(string.format("STUN a struck foe can defend again at picture %d today (the player strikes again from %d), %d now (from %d)", freed[1], free.Light[1], freed[2], free.Light[2]))
end

-- 6. Whom it reaches. One fight with a crowd that does not touch one another: today's cut beside the three.
local SHARES = { 0.5, 0.2, 0.3 }
local function cutOf(tick) return if tick <= 24 then 1 elseif tick <= 36 then 2 else 3 end
local function crowd(bodies)
	local result = {}
	for i, on in { false, true } do
		local foes = {}
		for n, b in bodies do
			local e = foe(-n, 0, -4)
			e.Size, e.Shape = b.Size, b.Shape
			place(e, b.At)
			table.insert(foes, e)
		end
		local _, log = fight(on, foes, nil, nil, 55)
		for _, e in blows(log) do
			local r = result[-e.Target] or { Old = false, Share = 0, First = false }
			result[-e.Target] = r
			if not on then r.Old = true else
				local cut = cutOf(e.Tick)
				r.Share += SHARES[cut]
				if cut == 1 then r.First = true end
			end
		end
	end
	return result
end
local function tell(name, bodies, note)
	local result, was, still, first, share, extra, lost = crowd(bodies), 0, 0, 0, 0, 0, {}
	for n, b in bodies do
		local r = result[n]
		if r and r.Old then
			was += 1
			share += r.Share
			if r.Share > 0 then still += 1 else table.insert(lost, b.Name) end
			if r.First then first += 1 end
		elseif r then extra += 1 end
	end
	print(string.format("REACH %-34s of %4d places today hits %4d | now hit %4d, by the first cut %4d, %3.0f %% of the damage there | new places %3d%s", name, #bodies, was, still, first, if was > 0 then 100 * share / was else 0, extra, if #lost > 0 then " | lost: " .. table.concat(lost, ", ", 1, math.min(#lost, 14)) else ""))
	check(name .. ": whoever today's cut reaches is reached by the first cut and takes the whole damage", first == was and near(share, was, 1e-6), first .. " of " .. was .. ", " .. share)
	return result, was, still, first
end
local function polar(angle, distance, y) local a = math.rad(angle); return ahead(math.sin(a) * distance, y, -math.cos(a) * distance) end

local ANGLES = { -90, -60, -45, -30, -15, 0, 15, 30, 45, 60, 90 }
local function ring(size, drop, near_, far)
	local bodies = {}
	for _, angle in ANGLES do
		for d = near_ or 1.5, far or 9, 0.25 do
			table.insert(bodies, { Name = angle .. "/" .. d, Angle = angle, D = d, Size = size, At = polar(angle, d, 3.39 * (size or 1) + (drop or 0)) })
		end
	end
	return bodies
end
local standing = ring()
local result = tell("a man, on the same floor", standing)
do
	local line = { Old = {}, First = {}, Any = {} }
	for n, b in standing do
		local r = result[n]
		if r then
			if r.Old then line.Old[b.Angle] = math.max(line.Old[b.Angle] or 0, b.D) end
			if r.First then line.First[b.Angle] = math.max(line.First[b.Angle] or 0, b.D) end
			if r.Share > 0 then line.Any[b.Angle] = math.max(line.Any[b.Angle] or 0, b.D) end
		end
		if b.D <= 4.5 and math.abs(b.Angle) <= 45 then
			check("within 4.5 studs in front the first cut strikes whom today's strikes: " .. b.Name, not (r and r.Old) or r.First)
		end
	end
	for _, key in { "Old", "First", "Any" } do
		local parts = {}
		for _, angle in ANGLES do table.insert(parts, string.format("%d: %.2f", angle, line[key][angle] or 0)) end
		print(string.format("FARTHEST %-5s (degrees left - / right +: studs) %s", key, table.concat(parts, "  ")))
	end
	check("no farther forward than today", (line.Any[0] or 0) <= line.Old[0] + 1e-6)
	for _, angle in ANGLES do check("at most a stud wider at " .. angle, (line.Any[angle] or 0) <= (line.Old[angle] or 0) + 1, line.Any[angle]) end
end
for _, case in { { "a small foe, half a man's height", 0.5 }, { "a man 2 studs lower", 1, -2 }, { "a man 4 studs lower", 1, -4 }, { "a man 2 studs higher", 1, 2 }, { "a man 4 studs higher", 1, 4 }, { "a man 5 studs higher", 1, 5 }, { "a man 6 studs higher", 1, 6 },
	{ "the bell giant (1.35)", 1.35 } } do
	tell(case[1], ring(case[2], case[3]))
end
-- Bosses, by the gap between the player and their skin: every heading of the body, straight ahead and 30 degrees to either side.
local AXIS = { V3.new(0, 0.4, 0), V3.new(0, 5, 0) }
local function around(size, shape, lift)
	local capsules = {}
	for _, c in (if shape then shape.Capsules else Lag.HumanoidProfile.Capsules) do
		local a, b = if shape then V3.new(c.A[1], c.A[2], c.A[3]) else c.A, if shape then V3.new(c.B[1], c.B[2], c.B[3]) else c.B
		table.insert(capsules, { A = a * size, B = b * size, Radius = c.Radius * size })
	end
	local bodies = {}
	for heading = 0, 330, 30 do
		for _, angle in { -30, 0, 30 } do
			local a, gap = math.rad(angle), 7
			for d = 70, 1, -0.25 do
				local at = CF.new(V3.new(math.sin(a) * d, Bodies.RootHeight * size + (lift or 0), -math.cos(a) * d)) * CF.Angles(0, math.rad(heading), 0)
				local clear = math.huge
				for _, c in capsules do
					clear = math.min(clear, math.sqrt((Lag.segmentSegment(AXIS[1], AXIS[2], at:PointToWorldSpace(c.A), at:PointToWorldSpace(c.B)))) - c.Radius)
				end
				if clear <= gap then
					table.insert(bodies, { Name = heading .. "/" .. angle .. "/" .. gap, Gap = gap, Size = size, Shape = shape, At = at })
					gap = math.min(gap, clear) - 0.5
				end
				if gap < 0.5 then break end
			end
		end
	end
	return bodies
end
local B = World.Bosses
for _, boss in { { "Skarn, on the ground", B.AzureWyrm.Scale, "WyrmSculpt" }, { "Skarn, flying 4 studs up", B.AzureWyrm.Scale, "WyrmSculpt", 4 }, { "Skarn, flying 9 studs up", B.AzureWyrm.Scale, "WyrmSculpt", 9 },
	{ "Cairn", B.SlumberingTitan.Scale, "TitanSculpt" }, { "Drust", B.VenerableBaize.Scale, "BaizeP1Sculpt" }, { "Drust, second form", B.VenerableBaize.Scale, "BaizeSculpt" }, { "Drust, 5 studs up in his leap", B.VenerableBaize.Scale, "BaizeSculpt", 5 },
	{ "Anselm", B.GrandmasterShen.Scale }, { "Voss", B.TwinSentinels.Scale }, { "the Bulwark", B.TwinSentinels.Partner.Scale }, { "Hester", B.SovereignWu.Scale }, { "Hester, 4 studs up", B.SovereignWu.Scale, nil, 4 } } do
	tell(boss[1], around(boss[2] or 1, if boss[3] then assert(Bodies.Shapes[boss[3]], boss[3]) else nil, boss[4]))
end

-- 7. The table.
local function row(name, a, b, form) print(string.format("TABLE %-46s %10s %10s", name, string.format(form or "%.2f", a), string.format(form or "%.2f", b))) end
print("TABLE                                                     today        new")
row("damage, clean hit", today.Sums.Damage, three.Sums.Damage)
row("posture damage", today.Sums.Posture, three.Sums.Posture)
row("the move lasts, s", old.Timing.TotalSeconds, new.Timing.TotalSeconds, "%.3f")
row("first cut, s", 19 * TICK, 19 * TICK, "%.3f")
for _, action in { "Block", "Dash", "Light", "WeaponArt" } do row("free for " .. action .. ", s", free[action][1] * TICK, free[action][2] * TICK, "%.3f") end
row("damage per second until the next cut", today.Sums.Damage / (free.Light[1] * TICK), three.Sums.Damage / (free.Light[2] * TICK))
row("damage per second, out by dash at once", today.Sums.Damage / (free.Dash[1] * TICK), three.Sums.Damage * 0.5 / (free.Dash[2] * TICK))

print(string.format("daggers in three cuts: %d passed, %d failed (local regression; the clip, Studio and human play are separate)", passed, failed))
if failed > 0 then error("daggers in three cuts failed") end
