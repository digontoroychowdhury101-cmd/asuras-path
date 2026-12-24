--!nonstrict
-- Lune test: the player's rhythm (CombatSettings.Flow, off). Each light lands a beat after the last and a steady hand still runs
-- the whole string; the client shows the cut the server will start; an unlocked guard turns to face a foe; a heavy shoves the
-- foe it hurts, never through a wall or off an edge. Switched off, nothing is different.
-- Run: python3 tools/lune_compat.py tools/test_combat_flow.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Schema = require("../src/simulation/MoveSchema")
local Buffer = require("../src/simulation/InputBuffer")
local Prediction = require("../src/simulation/LocalPrediction")
local Strike = require("../src/simulation/StrikeGeometry")
local Tempo = require("../src/simulation/Tempo")
local Settings = require("../src/shared/CombatSettings")
local Sim = require("./foe_sim")
local Players = require("./foe_players")
local TICK, Flow = Tempo.TickSeconds, Settings.Flow

local passed, failed = 0, 0
local function check(ok, message)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

-- The server's own way with a press: eligibleFor, immediate and drainBuffer, cut out of CharacterService.
local SERVER = string.gsub(fs.readFile("src/server/CharacterService.luau"), "\r", "")
local function piece(head) return assert(string.match(SERVER, "\n(" .. head .. "%(.-\nend\n)"), head .. " is gone from CharacterService") end
local people = {}
local env
env = {
	simTime = 0, InputBuffer = Buffer, Combat = Combat, Schema = Schema, Strike = Strike, Tempo = Tempo, Settings = Settings, Lag = { MAX_REWIND = 0.15 },
	entities = people, frameEvents = {}, eventPoints = {}, eventPresentation = {}, ruleset = function() end, terminal = function() end, awardXp = function() end,
	perform = function(e, action, press)
		if action == "Deflect" then return Combat.tryDeflect(e.Fighter, env.simTime, press) end
		if action == "Dash" then return Combat.tryDash(e.Fighter, "Dash", env.simTime, 0, 1, {}, press) ~= nil, "" end
		return Combat.tryAttack(e.Fighter, action, env.simTime)
	end,
}
local Server = luau.load("local Service = {}\n" .. piece("local function eligibleFor") .. piece("local function calmLights") .. piece("local function immediate")
	.. piece("local function drainBuffer") .. piece("local function resolveContact") .. piece("function Service.SetFlow")
	.. "return { eligibleFor = eligibleFor, immediate = immediate, drainBuffer = drainBuffer, resolveContact = resolveContact, SetFlow = Service.SetFlow }",
	{ debugName = "CharacterService", environment = env })()
local function person(id, kind, weapon)
	local e = { Id = id, Kind = kind, Fighter = Combat.new(id, weapon, 0), Buffer = Buffer.new(nil, nil), Omni = { Air = {} }, Attributes = {} }
	e.Fighter.MaxStamina, e.Fighter.Stamina = 200, 200
	e.Model = { SetAttribute = function(_, name, value) e.Attributes[name] = value end }
	e.Eligible = Server.eligibleFor(e)
	people[id] = e
	return e
end

-- One player and nobody else. `presses` are the times light is pressed on the player's own clock, or { time, action }; each
-- reaches the server `trip` later. Returns every move as { Index, Id, Start, Contact } on the server's clock, and the fighter.
local function play(weapon, flow, presses, seconds, trip)
	local e, events, out = person(1, "Player", weapon), {}, {}
	local f = e.Fighter
	f.MaxStamina, f.Stamina = 1e6, 1e6
	Server.SetFlow(1, flow)
	local nextPress, now = 1, 0
	while now < seconds do
		env.simTime = now
		while presses[nextPress] do
			local press = presses[nextPress]
			local at, action = if type(press) == "table" then press[1] else press, if type(press) == "table" then press[2] else "Light"
			if at + (trip or 0) > now + 1e-6 then break end
			local stamp = math.min(Tempo.reconcile(at, now, 0.15), now)
			if action == "Block" then Server.immediate(e, { action = "Block", held = true, time = at }) else Buffer.push(e.Buffer, action, stamp, nil, nil, nil, now, nextPress) end
			nextPress += 1
		end
		Combat.step(f, now, TICK, events)
		local before = if f.Move then f.MoveStart else nil
		Server.drainBuffer(e)
		if f.Move and f.MoveStart ~= before then
			table.insert(out, { Index = f.Move.ComboIndex, Id = f.Move.Id, Kind = f.Move.Kind, Start = now, Contact = now + f.Move.Timing.StartupSeconds })
		end
		now += TICK
	end
	return out, f
end
local function steady(pace, seconds)
	local presses = {}
	for i = 0, math.floor(seconds / pace) do table.insert(presses, i * pace) end
	return presses
end
local function whole(list, lights)
	for i = 1, lights do
		if not list[i] or list[i].Index ~= i then return false end
	end
	return true
end
local PACES, TRIPS = { 0.1, 0.13, 0.15, 0.2, 0.25, 0.3 }, { 0, 0.05, 0.075, 0.15 } -- s between presses; s from the key to the server

-- 1. The beat, for every weapon at every pace a hand keeps and every distance from the server.
check(Flow.Enabled == false, "the switch is off")
for _, id in Weapons.WeaponKeys do
	local lights = #Weapons.Weapons[id].Light
	for _, pace in PACES do
		for _, trip in TRIPS do
			if whole(play(id, false, steady(pace, 3), 3, trip), lights) then
				check(whole(play(id, true, steady(pace, 3), 3, trip), lights), string.format("%s pressed every %.2f s from %.3f s away runs its whole string, as it does today", id, pace, trip))
			end
		end
	end
end
-- The scythe's own recovery ends two ticks before its beat would, so it keeps a quicker one.
local SHORT = { ChainScythe = 25 * TICK }
for _, id in Weapons.WeaponKeys do
	local weapon = Weapons.Weapons[id]
	local beat = SHORT[id] or Flow.Beat[id] or Flow.Beat[weapon.WeightClass]
	local list = play(id, true, steady(0.1, 4), 4)
	local least, most = math.huge, 0
	for i = 2, #weapon.Light do
		local gap = list[i].Contact - list[i - 1].Contact
		least, most = math.min(least, gap), math.max(most, gap)
	end
	check(least >= beat - 1e-3 and most <= beat + 1.5 * TICK, string.format("%s lands every %.3f s (%.3f to %.3f)", id, beat, least, most))
end
for id, beat in { Jian = 0.25, TwinDaggers = 0.20, Guandao = 0.45 } do
	local list = play(id, false, steady(0.1, 2), 2)
	check(list[2].Contact - list[1].Contact < beat - 0.04, id .. " today is quicker than its beat")
end
-- Let go, and the string ends: nothing starts later than a light waits.
for _, id in Weapons.WeaponKeys do
	local latest = 0
	for _, pace in PACES do
		for count = 1, 6 do
			local presses = steady(pace, pace * count + 1e-6)
			local list = play(id, true, presses, 2.5)
			latest = math.max(latest, list[#list].Start - presses[#presses])
			if #list > #presses then check(false, id .. " cuts more often than it is asked to") end
		end
	end
	check(latest <= Flow.LightWait + TICK, string.format("%s stops when the hand does (last cut %.3f s after)", id, latest))
end
-- A heavy after a light starts exactly when it does today, whenever it is pressed.
for _, id in { "Jian", "TwinDaggers", "Guandao", "IronBullMaul" } do
	local same, linked = true, 0
	for step = 1, 45 do
		local presses = { 0, { step * TICK, "Heavy" } }
		local today, flow = play(id, false, presses, 2), play(id, true, presses, 2)
		same = same and #today == #flow and (not today[2] or math.abs(today[2].Start - flow[2].Start) < 1e-6)
		if today[2] then linked += 1 end
	end
	check(same and linked > 10, id .. " takes a heavy after a light as it does today")
end
-- A light still waiting never swings you out of the guard or the dodge you pressed after it; one pressed after it answers.
for _, id in { "Jian", "Guandao" } do
	local recovery = Weapons.Weapons[id].Light[1].Timing.StartupSeconds + Weapons.Weapons[id].Light[1].Timing.ActiveSeconds
	local early, guard = recovery - TICK, recovery + 4 * TICK
	local list, f = play(id, true, { 0, early, { guard, "Block" }, { guard, "Deflect" } }, guard + 0.12)
	check(#list == 1 and (f.State == "Deflecting" or f.State == "Blocking"), id .. " keeps the guard that came after a waiting light (" .. f.State .. ")")
	list, f = play(id, true, { 0, early, { guard, "Block" } }, guard + 0.12)
	check(#list == 1 and f.State == "Blocking", id .. " keeps a plain guard too")
	list = play(id, true, { 0, early, { guard, "Block" }, { guard, "Deflect" }, guard + 3 * TICK }, guard + 0.5)
	check(#list == 2, id .. " still answers with a light pressed after the guard")
end
do
	local cancel = Weapons.Weapons.Jian.Light[1].Timing.StartupSeconds + Weapons.Weapons.Jian.Light[1].Timing.ActiveSeconds
	local list, f = play("Jian", true, { 0, cancel - TICK, { cancel + 2 * TICK, "Dash" } }, 1)
	check(#list == 1, "nor a dodge short (" .. #list .. ", " .. f.State .. ")")
end
-- Only a light waits longer. A dodge or a deflect pressed too early is dropped as soon as it is today, and a light has its
-- whole wait however far it travelled.
for _, trip in TRIPS do
	local buffer = Buffer.new(nil, nil)
	buffer.LightWindow = Flow.LightWait
	Buffer.push(buffer, "Dash", 1 - trip, nil, nil, nil, 1)
	Buffer.push(buffer, "Light", 1 - trip, nil, nil, nil, 1)
	Buffer.flush(buffer, 1 + Settings.Input.BufferWindow + 0.02)
	check(not Buffer.has(buffer, "Dash", 1.12) and Buffer.has(buffer, "Light", 1.12), "a dodge waits no longer than today")
	check(Buffer.has(buffer, "Light", 1.24) and not Buffer.has(buffer, "Light", 1.26), string.format("a light from %.3f s away waits 0.25 s", trip))
end
-- Off, the opening is what it was: from the recovery's first tick, for the combo window.
do
	local same = true
	for _, id in Weapons.WeaponKeys do
		for _, move in Weapons.Weapons[id].Light do
			local f = Combat.new(1, id, 0)
			f.Move, f.MoveStart, f.State = move, 0, "Recovery"
			for tick = 0, 60 do
				local into = tick * TICK
				local open = move.Timing.ComboWindowSeconds > 0 and into <= move.Timing.ComboWindowSeconds + Tempo.HalfTick
				same = same and Combat.comboWindowOpen(f, Combat.recoveryStart(f) + into, "Light") == open
			end
		end
	end
	check(same, "off, every weapon's opening is the one it had")
end

-- 2. The player's own screen starts the same cut at the same moment as the server, whenever they press and however far away.
-- Until the server answers, the swing is on the player's own clock; after that it is on the server's (`trip` later).
for _, flow in { false, true } do
	for _, trip in if flow then TRIPS else { 0 } do
		local told, wrong, owed, missed = 0, 0, 0, 0
		for _, id in { "Jian", "TwinDaggers", "Guandao", "IronBullMaul" } do
			for step = 1, 45 do
				local at = step * TICK
				local f = Combat.new(1, id, 0)
				f.MaxStamina, f.Stamina = 200, 200
				assert(Combat.tryAttack(f, "Light", 0))
				local snapshot = Combat.unpackString(Combat.packString(f, 0), 0)
				local heard = at >= 2 * trip
				local swing = { Move = f.Move.Id, Started = if heard then trip else 0 }
				local list = play(id, flow, { 0, at }, 2, trip)
				local move, start = Prediction.followUp(snapshot, "Light", swing, at, 0, flow, if heard then trip else nil)
				if not move then move, start = Prediction.restart(snapshot, "Light", swing, at, 0, flow) end
				if move then
					told += 1
					local ahead = if list[2] then list[2].Start - start else math.huge -- the screen may lead by the trip, never lag
					if not list[2] or list[2].Id ~= move or ahead < -1.6 * TICK or ahead > trip + 1.6 * TICK then wrong += 1 end
				end
				-- A press that reaches the server before the link opens, and not at the very edge of the wait, must be shown.
				local opens = if list[2] then list[2].Start - (if heard then 0 else trip) else 0
				if list[2] and list[2].Index == 2 and list[2].Start > at + trip + TICK and opens - at < (if flow then Flow.LightWait else Settings.Input.BufferWindow) - 0.03 - TICK then
					owed += 1
					if move ~= list[2].Id then missed += 1 end
				end
			end
		end
		check(wrong == 0 and told > 20, string.format("flow %s, %.3f s away: %d presses shown, %d of them not what the server did", tostring(flow), trip, told, wrong))
		check(missed == 0 and owed >= 8, string.format("flow %s, %.3f s away: %d early links, %d not shown", tostring(flow), trip, owed, missed))
	end
end

-- 3. A raised guard faces a foe.
do
	local front, side, back = { 7, 0, -8 }, { 8, 9, 0 }, { 9, 0, 20 }
	local id, yaw = Strike.guardFoe(0, 0, { side, front, back }, nil)
	check(id == 7 and math.abs(yaw) < 1e-6, "raised, it picks the nearest in reach")
	check(Strike.guardFoe(0, 0, { back }, nil) == nil, "and nobody past 13 studs")
	check(Strike.guardFoe(0, 0, {}, 7) == nil, "and nobody when they are gone")
	check(Strike.guardFoe(0, 0, { { 7, 0, -9 }, { 8, 6, 0 } }, 7) == 7, "it stays on him when another comes nearer")
	check(Strike.guardFoe(0, 1, { front, side }, 7) == 7, "backing away does not turn your back")
	check(Strike.guardFoe(1, 0, { front, side }, 7) == 8, "pointing at another foe moves it to him")
	check(Strike.guardFoe(math.sin(math.rad(45)), -math.cos(math.rad(45)), { front, { 8, 9, -0.1 } }, 7) == 7, "pointing between them does not")
	check(Strike.guardFoe(0, 0, { side, back }, 7) == 8, "when he goes, it takes the next")
	-- 120 degrees round, at the guard's own rate, is covered within 0.2 s (a guard covers what CharacterService calls Facing: a dot of 0.15).
	local yawNow, bearing = 0, math.rad(120)
	for _ = 1, 12 do yawNow = Strike.turn(yawNow, bearing, Strike.turnStep("Blocking", 0, 0, 1 / 60)) end
	check(math.cos(bearing - yawNow) >= 0.15 and math.cos(bearing) < 0.15, "a foe 120 degrees round is covered within 0.2 s")
end

-- 4. The shove: the real WeaponEffects and SpellGeometry over a floor with an edge and a wall.
do
	local edge, wall = math.huge, math.huge -- along +X
	local world = { Raycast = function(_, origin, ray)
		if ray.Y < 0 then return if origin.X < edge and origin.Y + ray.Y <= 0 then { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.yAxis } else nil end
		return if origin.X <= wall and origin.X + ray.X >= wall then { Position = Vector3.new(wall, origin.Y, origin.Z) } else nil
	end }
	local hear, pulls, thrown, tick, outcome = nil, {}, {}, nil, "Ignored"
	local characters = {
		Entities = function() return people end, GetEntity = function(id) return people[id] end, IsHostile = function() return true end,
		OnEntityRemoved = function() return function() end end, OnStep = function(listener) tick = listener; return function() end end, ResolveWeaponHit = function() return outcome end,
		Subscribe = function(listener) hear = listener; return function() hear = nil end end,
		Now = function() return 0 end, Cue = function(kind, _, data) table.insert(thrown, kind .. data.effect .. data.target) end,
	}
	local modules = { Settings = Settings, Combat = Combat, World = require("../src/shared/WorldDefinitions"), Characters = characters, Magic = {} }
	local function load(path, name)
		return luau.load(fs.readFile(path), { debugName = name, environment = {
			game = { GetService = function(_, service)
				if service == "Workspace" then return world end
				return { AddItem = function() end, WaitForChild = function() return { Shared = { CombatSettings = "Settings", WorldDefinitions = "World" }, Simulation = { CombatRules = "Combat" } } end }
			end },
			require = function(key) return modules[key] end, Vector3 = Vector3, task = { delay = function() end },
			script = { Parent = { CharacterService = "Characters", MagicService = "Magic", SpellGeometry = "Geometry" } },
			RaycastParams = { new = function() return {} end }, Enum = { RaycastFilterType = {}, ActuatorRelativeTo = {} },
			Instance = { new = function(kind)
				local made = {}
				if kind == "LinearVelocity" then table.insert(pulls, made) end
				return made
			end },
		} })()
	end
	modules.Geometry = load("src/server/Services/SpellGeometry.luau", "SpellGeometry")
	local Effects = load("src/server/Services/WeaponEffects.luau", "WeaponEffects")
	Effects.Start()
	-- How far a blow carries the foe, 5 studs along +X from the player. `move` is the blow's own; `doing` what the player is at now.
	local function carried(kind, move, flow, foe, doing)
		table.clear(pulls)
		people[1] = { Id = 1, Kind = "Player", Fighter = { Flow = flow, Move = doing }, Root = { Position = Vector3.new(0, 3, 0) }, Model = {} }
		people[-5] = { Id = -5, Kind = "Enemy", Ordinary = foe == nil, Fighter = {}, Model = { GetScale = function() return 1 end },
			Root = { Position = Vector3.new(5, 3, 0), AssemblyMass = 10 } }
		hear({ Kind = kind, Source = 1, Target = -5, Value = 20, Move = move })
		return if pulls[1] then pulls[1].VectorVelocity.X * 0.18 else 0
	end
	local heavy, light = Weapons.Weapons.Jian.Heavy, Weapons.Weapons.Jian.Light[1]
	local function is(value, wanted) return math.abs(value - wanted) < 1e-3 end
	check(is(carried("Hit", heavy, true), Flow.Shove), "a heavy that hurts carries him 2 studs")
	check(is(carried("CounterHit", heavy, true), Flow.Shove), "so does one into his own swing")
	check(is(carried("Block", heavy, true), 0), "a blocked one does not")
	check(is(carried("Hit", light, true), 0), "nor a light, or the string would miss")
	check(is(carried("Hit", heavy, true, "Boss"), 0), "nor any blow a boss, or a foe with a reward of its own")
	check(is(carried("Hit", nil, true, nil, heavy), 0), "nor a burn that ticks while he winds a heavy up")
	check(is(carried("Hit", heavy, nil), 0), "nor anything with the switch off")
	-- The chain's pull and the daggers' launch follow the blow that landed: up close the blade is there before the service looks.
	local swings = 0
	local function thrower(weapon, gap, boss, side, up)
		table.clear(pulls); table.clear(thrown)
		local move = Weapons.Weapons[weapon].Heavy
		local striker = Combat.new(1, weapon, 0)
		swings += 1
		striker.Move, striker.State, striker.MoveStart = move, "Active", swings
		people[1] = { Id = 1, Kind = "Player", Fighter = striker, Model = {},
			Root = { Position = Vector3.new(0, 3, 0), Parent = true, AssemblyMass = 10, CFrame = { LookVector = Vector3.xAxis } } }
		people[-5] = { Id = -5, Kind = "Enemy", Boss = boss, Fighter = Combat.new(-5, "Unarmed", 0), Model = {},
			Root = { Position = Vector3.new(gap, 3 + (up or 0), side or 0), Parent = true, AssemblyMass = 10, AssemblyLinearVelocity = Vector3.zero } }
		return move, people[-5], function(kind) hear({ Kind = kind, Source = 1, Target = -5, Value = 20, Move = move }) end
	end
	do
		local _, foe, blow = thrower("TwinDaggers", 3)
		blow("Hit"); tick(0, 1 / 60)
		check(foe.Root.AssemblyLinearVelocity.Y == 40 and thrown[1] == "WeaponEffectLaunch-5" and #thrown == 1, "a launch lands on a foe the blade reached first, once: " .. #thrown)
		_, foe, blow = thrower("TwinDaggers", 3)
		blow("Block"); blow("KO"); tick(0, 1 / 60)
		check(foe.Root.AssemblyLinearVelocity.Y == 0, "a guard stops it")
		_, foe, blow = thrower("ChainScythe", 8)
		blow("Hit")
		check(#pulls == 1 and is(pulls[1].VectorVelocity.X * 0.18, -4), "a pull brings him to 4 studs")
		_, foe, blow = thrower("ChainScythe", 12, true)
		outcome = "Hit"; tick(0, 1 / 60); blow("Hit"); outcome = "Ignored"
		check(#pulls == 1 and is(pulls[1].VectorVelocity.X * 0.18, 8), "and at a boss it brings the player, once")
		_, foe, blow = thrower("ChainScythe", 23, true, 0, 14)
		blow("Hit")
		check(#pulls == 0 and #thrown == 0, "a chain on a colossus's leg does not haul the player up to his middle")
		_, foe, blow = thrower("ChainScythe", 2.7, false, -7.5)
		blow("Hit")
		check(#pulls == 0, "one caught at the edge of the swing is hit, and the pull is kept for the foe in front")
	end
	-- Deflected, a foe that has room to give is thrown off his line, to either side in turn; one without a list stays where he is, and so
	-- does a player whose blow was turned.
	do
		local room = modules.World.Mobs.CorruptWanderingMonk.Tactics.Room
		local function turned(source, target, definition, state)
			table.clear(pulls)
			local attributes = { AsuraFoeTactics = definition == "CorruptWanderingMonk" or nil, AsuraDefinition = definition }
			people[1] = { Id = 1, Kind = "Player", Fighter = {}, Model = { GetScale = function() return 1 end }, Root = { Position = Vector3.new(0, 3, 0), AssemblyMass = 10 } }
			people[-5] = { Id = -5, Kind = "Enemy", Fighter = { State = state or "Blockstun" }, Model = { GetScale = function() return 1 end, GetAttribute = function(_, k) return attributes[k] end },
				Root = { Position = Vector3.new(5, 3, 0), AssemblyMass = 10 } }
			hear({ Kind = "DeflectSpark", Source = source, Target = target, Value = 0 })
			return if pulls[1] then pulls[1].VectorVelocity * 0.18 else Vector3.zero
		end
		local one, two = turned(1, -5, "CorruptWanderingMonk"), turned(1, -5, "CorruptWanderingMonk")
		check(is(one.Magnitude, room.Given) and one.X > 0, "deflected, he is thrown back")
		check(is(one.Z, -two.Z) and math.abs(one.Z) > 1, "off his line, to the other side the next time")
		check(turned(1, -5, "CorruptWanderingMonk", "StanceBroken").Magnitude == 0, "his stance broken by it, he stays where the finish can reach him")
		check(turned(-5, 1, "CorruptWanderingMonk").Magnitude == 0, "his hand turns the player's blade and leaves the player where they stand")
		check(turned(1, -5, "SaltRoadBandit").Magnitude == 0, "a foe without a list stands as before")
	end
	edge = 6.5
	check(is(carried("Hit", heavy, true), 1), "at an edge he stops on the last stud of floor")
	edge = 5.5
	check(is(carried("Hit", heavy, true), 0), "and is never put over it")
	edge, wall = math.huge, 6
	check(is(carried("Hit", heavy, true), 0), "nor into a wall")
	Effects.Destroy()
	check(hear == nil, "and it stops listening when the service does")
	-- A foe that fights by a list goes the whole of its step or leap back, stops when it is struck and never leaves the floor; a launch in
	-- the middle of it still lifts it. Any other foe gets one push, as before.
	do
		local source = fs.readFile("src/server/CharacterService.luau")
		local from = assert(string.find(source, "local function applyDash(e: Entity)", 1, true))
		local to = assert(string.find(source, "-- Press aim for a swing that just started", from, true))
		local floorEnds = math.huge
		local applyDash = luau.load(string.sub(source, from, to - 1) .. "\nreturn applyDash", { debugName = "applyDash", environment = {
			Vector3 = Vector3, TICK = 1 / 60, airParams = {}, flatUnit = function(v) return v.Unit end,
			Workspace = { Raycast = function(_, at) return if at.X < floorEnds then {} else nil end },
		} })()
		local function travel(studs, listed, struckAt, lift)
			local e = { Kind = "Enemy", AppliedDashSeq = 0, Root = { Position = Vector3.new(0, 3, 0), AssemblyLinearVelocity = Vector3.zero, CFrame = { LookVector = Vector3.new(0, 0, -1) } },
				Model = { GetAttribute = function() return listed end, GetScale = function() return 1 end },
				Fighter = { State = "Dashing", DashSeq = 1, DashDirX = 1, DashDirZ = 0, DashDistance = studs, DashDuration = 0.22 } }
			local pushes = 0
			for tick = 1, 30 do
				if tick > 0.22 * 60 then e.Fighter.State = "Idle" end
				if struckAt and tick >= struckAt then e.Fighter.State = "Hitstun" end
				if lift and tick == struckAt then e.Root.AssemblyLinearVelocity += Vector3.new(0, 40, 0) end
				local before = e.Root.AssemblyLinearVelocity
				applyDash(e)
				if e.Root.AssemblyLinearVelocity ~= before or e.Carried then pushes += 1 end
				e.Root.Position += Vector3.new(e.Root.AssemblyLinearVelocity.X, 0, 0) / 60
			end
			return e.Root.Position.X, pushes, e.Root.AssemblyLinearVelocity.Y
		end
		check(math.abs(travel(3.5, true) - 3.5) < 0.3 and math.abs(travel(14, true) - 14) < 1.1, "a step of 3.5 studs, a leap of 14")
		check(travel(14, true, 4) < 14 * 4 / 13, "struck on the fourth tick, it goes no further")
		check(select(3, travel(14, true, 4, true)) == 40, "and a launch lifts it")
		floorEnds = 5
		check(travel(14, true) < 5, "it stops before the floor ends")
		floorEnds = 0.5
		check(travel(14, true) == 0, "and does not start at an edge")
		floorEnds = math.huge
		check(select(2, travel(14, nil)) == 1, "any other foe is pushed once, as before")
	end
	-- What falls from straight overhead (Skarn's bolts) is met by a raised guard whichever way the player looks; a thrown thing still wants his face.
	do
		local source = fs.readFile("src/server/CharacterService.luau")
		local from = assert(string.find(source, "function Service.ApplyBossAttack(", 1, true))
		local to = assert(string.find(source, "-- Broadcast a presentation cue", from, true))
		local bodies = {}
		local server: any = {
			Combat = Combat, entities = bodies, simTime = 5, frameEvents = {}, eventPoints = {}, FACING_DOT = 0.15, Vector3 = Vector3, InputBuffer = {}, Wait = 0,
			alive = function() return true end, hostile = function() return true end, facingDot = function() return -1 end }
		server.graceFor = function() return server.Wait end
		local contacts = luau.load("local Service = {}\nlocal bossContacts: any = {}\nlocal resolveBossContacts: any\ntype BossContact = any type Entity = any\n" .. string.sub(source, from, to - 1)
			.. "\nreturn { Apply = Service.ApplyBossAttack, Resolve = function() resolveBossContacts() end }", { debugName = "boss contacts", environment = server })()
		local function lost(above)
			local boss, player = Combat.new(-1, "Unarmed", 0), Combat.new(1, "Jian", 0)
			Combat.setGuard(player, true, 1)
			bodies[-1] = { Fighter = boss, Root = { Position = Vector3.new(0, 0, 40), AssemblyLinearVelocity = Vector3.zero } }
			bodies[1] = { Fighter = player, Root = { Position = Vector3.zero, AssemblyLinearVelocity = Vector3.zero } }
			contacts.Apply(-1, 1, 20, 10, "Barrage", above)
			contacts.Resolve()
			return player.MaxHP - player.ActiveHP
		end
		check(lost(nil) == 20, "guarding with your back to a thrown thing does not stop it")
		check(lost(true) > 0 and lost(true) < 10, "guarding under a bolt from the sky does, whichever way you look")
		-- Hester's eclipse: whoever reaches her shadow within half their delay is not struck; nobody gets longer than that.
		local function runner(wait, arrives, swings)
			local boss, player = Combat.new(-1, "Unarmed", 0), Combat.new(1, "Jian", 0)
			local body = { Fighter = player, Root = { Position = Vector3.new(10, 0, 0), AssemblyLinearVelocity = Vector3.zero } }
			bodies[-1] = { Fighter = boss, Root = { Position = Vector3.new(0, 0, 40), AssemblyLinearVelocity = Vector3.zero } }
			bodies[1] = body
			server.simTime, server.Wait = 5, wait
			contacts.Apply(-1, 1, 40, 64, "Ritual", true, function(at) return at.X < 5 end)
			for tick = 0, 12 do
				server.simTime = 5 + tick / 60
				if swings and tick == 1 then assert(Combat.tryAttack(player, "Heavy", server.simTime)) end -- begun while the blow waits
				if tick / 60 >= arrives then body.Root.Position = Vector3.zero end
				contacts.Resolve()
			end
			return player.MaxHP - player.ActiveHP
		end
		check(runner(0.1, 0.05) == 0, "in her shadow within half their delay: not struck")
		check(runner(0.1, 0.05, true) == 0, "even in the middle of a swing")
		check(runner(0.1, 0.15) == 40, "later than that: struck, once")
		check(runner(0, 0.05) == 40, "without a delay there is no wait")
	end
	-- The server says which blow it was.
	local a, d = person(1, "Player", "Jian"), person(-5, "Enemy", "Unarmed")
	a.Fighter.Move, a.Fighter.State = heavy, "Active"
	Server.resolveContact({ Attacker = a, Defender = d, Move = heavy, At = 0, State = "Idle", Facing = false, Region = "Torso", Point = Vector3.zero }, 0)
	check(#env.frameEvents > 0 and env.frameEvents[1].Move == heavy, "a contact names its blow")
end

-- 5. It belongs to players, one at a time.
do
	local e, foe = person(1, "Player", "Jian"), person(-5, "Enemy", "Unarmed")
	Server.SetFlow(1, true); Server.SetFlow(-5, true); Server.SetFlow(99, true)
	check(e.Fighter.Flow == true and e.Buffer.LightWindow == Flow.LightWait and e.Attributes.AsuraFlow == true, "it reaches the fighter, the wait and the player's own screen")
	check(foe.Fighter.Flow == nil and foe.Buffer.LightWindow == nil and foe.Attributes.AsuraFlow == nil, "only a player's fighter is given it")
	Server.SetFlow(1, false)
	check(e.Fighter.Flow == nil and e.Buffer.LightWindow == nil and e.Attributes.AsuraFlow == nil, "and it is taken back whole")
end
check(string.find(SERVER, "Service.SetFlow(id, Settings.Flow.Enabled)", 1, true) ~= nil, "a new body starts from the switch")
check(string.find(fs.readFile("src/server/Services/AIService.luau"), "Flow", 1, true) == nil, "no foe has it")

-- 6. With it on, reading the new Monk and mixing the answers still beats any one trick, and no blow of his is less fair.
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local function fights(name)
	local wins, lost, unfair = 0, 0, 0
	for seed = 1, 20 do
		local r = Sim.fight({ Source = SOURCE, New = true, Seed = seed, Seconds = 60, Flow = true, Policy = Players.make(name, Sim, seed) })
		wins += if r.Won then 1 else 0
		lost += (100 - r.Health) / 20
		unfair += r.Unwarned + r.Rear
	end
	return wins, lost, unfair
end
local wins, lost, unfair = fights("Mixed")
check(wins == 20 and lost < 3 and unfair == 0, string.format("mixing wins 20 of 20 for %.1f health", lost))
for _, name in { "LightsOnly", "HeaviesOnly", "SlowHeavies", "HeavyThreeLights", "HeavyFeintLoop", "SprintLights" } do
	local _, cost, bad = fights(name)
	check(cost > lost + 8 and bad == 0, string.format("%s costs %.1f health, against %.1f for mixing", name, cost, lost))
end

print(string.format("combat flow: %d passed, %d failed", passed, failed))
if failed > 0 then error(failed .. " combat flow checks failed") end
