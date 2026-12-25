--!nonstrict
-- Boss pacing (8 Dec 2026, after the creator saw the Titan glide): a phase's Rest (free seconds after an attack ends), a move's
-- Hold (the boss is let go while its hazard runs on), and a boss body's own speed cap and turn limit. The real BossTactics,
-- BossAttackService and BossHazards run on stub entities and a stepped clock; the CharacterService functions are cut out of
-- its source. Nothing here is a Studio view of a walking boss.
-- Run from the project root: lune run tools/test_boss_pacing.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Strike = require("../src/simulation/StrikeGeometry")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function near(a: number, b: number, slack: number?): boolean return math.abs(a - b) <= (slack or 1e-6) end

-- Server stubs: a clock, a cue log, a hit log and the entities an attack reads
local now = 100
local cues, hits, entities = {}, {}, {}
local Characters = {
	Now = function() return now end,
	GetEntity = function(id) return entities[id] end,
	Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data, Time = now }) end,
	ApplyBossAttack = function(id, victim, damage, posture, kind) table.insert(hits, { Boss = id, Victim = victim, Kind = kind, Time = now }) end,
}
for _, name in { "StopMoving", "SetGuard", "Face", "Teleport" } do Characters[name] = function() end end
local function actor(id: number, kind: string, position)
	local attributes = {}
	local model = {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	entities[id] = { Id = id, Kind = kind, Fighter = { State = "Idle" }, Model = model, Humanoid = { HipHeight = 6 },
		Root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.new(0, 0, 0) } }
	return entities[id]
end
local WorldStub = { Bosses = {}, FogGates = {} } -- one table, so section 5 can name a boss on a site
local game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules, WorldDefinitions = WorldStub },
		Simulation = { CombatRules = {} } } }
end }
local Motion = { cancel = function() end, clamp = function(_, v) return v end, begin = function() end, plant = function() end, approach = function(_, _, aim) return aim end,
	step = function() end, partner = function() return nil end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = game, script = { Parent = { CharacterService = Characters } } })
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } } })
local Tactics = Scene.load("src/server/Services/BossTactics.luau", { game = game, script = { Parent = { CharacterService = Characters,
	BossAttackService = Attacks, BossMotion = Motion } } })

local PLAYER = 1
local allowed = { [PLAYER] = true }
local THINK = 1 / 15
local nextBoss = -10
local function fresh(playerAt): number -- a fresh boss long after the last scenario, so no schedule or hazard carries over
	nextBoss -= 1
	now += 100
	table.clear(cues); table.clear(hits)
	actor(PLAYER, "Player", playerAt or V3.new(8, 3, 0))
	actor(nextBoss, "Enemy", V3.new(0, 3, 0))
	return nextBoss
end

-- 1. Rest: free seconds after an attack ends
local grab = { Id = "Grab", Kind = "PerilousGrab", Radius = 22, Damage = 10, Posture = 10, Windup = 1.6 }
local ritual = { Id = "Wake", Kind = "Ritual", Radius = 30, Damage = 10, Posture = 10, Windup = 2, Duration = 4, Height = 9 }
-- Thinks the boss for `seconds`; returns each attack's start time and the time each one let go of him, from the first think.
local function run(boss, id: number, seconds: number): ({ number }, { number })
	local t0 = now
	local starts, ends = {}, {}
	local busy = false
	for i = 0, math.floor(seconds / THINK) do
		now = t0 + i * THINK
		local before = #cues
		local held = Tactics.step(id, boss, 1, PLAYER, allowed, now)
		for c = before + 1, #cues do
			if cues[c].Kind == "Telegraph" and cues[c].Data.pulse == 1 then table.insert(starts, now - t0) end
		end
		if busy and not held then table.insert(ends, now - t0) end
		busy = held
	end
	return starts, ends
end
local function bossDef(moves, rest: number?)
	return { Id = "Probe", Archetype = "Colossus", Phases = { { Attacks = moves, AttackInterval = 3.2, Rest = rest } } }
end
do -- no Rest: the interval alone, counted from the start (today's behaviour)
	local id = fresh()
	local starts = run(bossDef({ grab }), id, 12)
	check("no Rest: the first attack starts 2 s after the first think", near(starts[1] or -1, 2, THINK))
	check("no Rest: a short move is followed one interval after its start", near((starts[2] or -1) - (starts[1] or 0), 3.2, THINK))
end
do
	local id = fresh()
	local starts, ends = run(bossDef({ ritual }), id, 16)
	-- He is never let go between the two: the next starts on the think after the first ends (6 s of windup and duration).
	check("no Rest: a move longer than the interval is followed at once", #starts >= 2 and #ends == 0 and near(starts[2] - starts[1], 6, 3 * THINK))
end
do -- the oath's scene holds him; skipped by everyone, he does not wait for the end it would have had (Tactics.sooner, BossDuo)
	local id = fresh()
	Tactics.hold(id, now + 5)
	check("held: nothing starts before the scene is over", near(run(bossDef({ grab }), id, 8)[1] or -1, 5, THINK))
	id = fresh()
	Tactics.hold(id, now + 5)
	local till = now + 5
	Tactics.hold(id, now + 0.5)
	Tactics.sooner(id, till, now + 0.5)
	check("held, then skipped: he may begin when the skipped scene ends", near(run(bossDef({ grab }), id, 8)[1] or -1, 0.5, THINK))
	id = fresh()
	run(bossDef({ grab }), id, 2.2) -- his first attack has begun: the next one is due an interval after it
	Tactics.hold(id, now + 0.2)
	Tactics.sooner(id, now + 0.2, now + 0.1)
	local starts = run(bossDef({ grab }), id, 4)
	check("held for less than his own rest: that rest stays", near(starts[1] or -1, 3, 3 * THINK), starts[1])
end
do -- Rest 3
	local id = fresh()
	local starts, ends = run(bossDef({ grab }, 3), id, 14)
	check("Rest: the next attack waits 3 s after a short move ends", #starts >= 2 and #ends >= 1 and near(starts[2] - ends[1], 3, THINK))
	check("Rest: that is later than the interval alone would start it", #starts >= 2 and starts[2] - starts[1] > 3.2 + 1)
end
do
	local id = fresh()
	local starts, ends = run(bossDef({ ritual }, 3), id, 20)
	check("Rest: the next attack waits 3 s after a long move ends", #starts >= 2 and #ends >= 1 and near(starts[2] - ends[1], 3, THINK))
	check("Rest: the long move still holds him for its windup and duration", #ends >= 1 and near(ends[1] - starts[1], 6, 2 * THINK))
end
do -- a longer interval still wins over a shorter Rest
	local id = fresh()
	local boss = bossDef({ grab }, 0.5)
	boss.Phases[1].AttackInterval = 6
	local starts = run(boss, id, 12)
	check("Rest shorter than what is left of the interval changes nothing", #starts >= 2 and near(starts[2] - starts[1], 6, THINK))
end
do -- the gap closer rests too
	local id = fresh(V3.new(200, 3, 0))
	local boss = bossDef({ grab }, 3)
	boss.Phases[1].GapCloser = { Range = 40, Delay = 0, Cooldown = 0.1, Motion = "Lunge" }
	local starts, ends = run(boss, id, 9)
	local ok = #starts >= 2 and #ends >= 1
	for i = 2, #starts do
		local last = 0
		for _, e in ends do if e <= starts[i] then last = e end end
		if starts[i] - last < 3 - THINK then ok = false end
	end
	check("Rest: a gap closer does not start inside the rest either", ok)
end

-- 1b. Recovery: he stands in his follow-through after the last blow, and is open the whole time
do
	local function lastHeld(move: any, state: ((number) -> string)?): (number, number)
		local id = fresh(V3.new(0, 3, -8)) -- in front of him, inside the cut
		local t0 = now
		Attacks.start(id, move, PLAYER, allowed, now)
		local last = -1
		for i = 1, 90 do
			now = t0 + i * THINK
			if state then entities[id].Fighter.State = state(now - t0) end
			if Attacks.step(id, now) then last = now - t0 end
		end
		return last, #hits
	end
	local cuts = { Id = "Cuts", Kind = "PerilousCut", Radius = 18, Damage = 10, Posture = 10, Windup = 0.8, Pulses = { 0, 0.4 }, Arc = 170 }
	local plain, plainHits = lastHeld(cuts)
	local open = table.clone(cuts) :: any
	open.Recovery = 0.9
	local held, heldHits = lastHeld(open)
	check("no Recovery: he is free on the last blow", near(plain, 1.2, THINK))
	check("Recovery: he is held that long after the last blow", near(held, 1.2 + 0.9, 2 * THINK))
	check("Recovery: no blow is added or lost", plainHits == heldHits and heldHits == 2)
	local struck = lastHeld(open, function(t) return if t > 1.5 then "Hitstun" else "Idle" end)
	check("Recovery: a hit that staggers him ends it", near(struck, 1.5, 2 * THINK))
	do -- a hazard's opening is measured too, not only read from the catalogue
		local sky
		for _, list in { "Shen", "Chimera" } do
			for _, m in require("../src/shared/BossAttackCatalog")[list] do if m.Id == "GuandaoSkyfall" then sky = m end end
		end
		sky = table.clone(sky) :: any
		sky.Motion = nil
		check("Guandao Skyfall holds him for its whole opening, counted from the landing", near(lastHeld(sky), sky.Windup + sky.Recovery, 2 * THINK))
		sky.Recovery = nil
		check("which outlasts the ring itself", lastHeld(sky) < 1.5 + 0.8)
	end
	for name, list in { Shen = "Anselm's ", Chimera = "Anselm's ", Zhao = "Voss's ", Bull = "the Bulwark's " } do -- every melee move and the skyfall leaves an opening; a volley or a wave holds him for its own flight
		for _, move in require("../src/shared/BossAttackCatalog")[name] do
			local rides = move.Kind == "Barrage" or move.Kind == "Shockwave"
			check(list .. move.Id .. " leaves an opening", rides or (move.Recovery or 0) >= 0.6)
		end
	end
end

-- 1c. The Bulwark's running charge: it runs only for a body with its own running clip, and strikes from its take-off on
do
	local charge
	for _, m in require("../src/shared/BossAttackCatalog").Bull do if m.Id == "IronCharge" then charge = m end end
	local begin, approach = Motion.begin, Motion.approach
	Motion.approach = function(_, _, aim) return aim end
	Motion.begin = function(_, _, _, _, _, _, _, _, runs) return runs ~= nil end
	local function cast(clip: boolean, second: number): (any, { [number]: boolean })
		local id = fresh(V3.new(43, 3, 0))
		actor(2, "Player", V3.new(second, 3, 0))
		entities[id].Model:SetAttribute("AsuraLookKey", "IronBull")
		if clip then entities[id].Model:SetAttribute("AsuraBossAnimation_IronBull_P1_IronChargeRun", "rbxassetid://1") end
		local t0 = now
		Attacks.start(id, charge, PLAYER, { [1] = true, [2] = true }, now)
		for i = 1, 40 do now = t0 + i * THINK; Attacks.step(id, now) end
		local struck = {}
		for _, h in hits do struck[h.Victim] = true end
		entities[2] = nil
		for _, c in cues do if c.Kind == "Telegraph" then return c.Data, struck end end
		return nil, struck
	end
	local cue, struck = cast(true, 8)
	check("with his running clip he runs the full 43.2 studs", cue and cue.run == true and near(cue.x, 43, 0.01))
	check("he strikes the player he lands on, not the one he ran past", struck[1] and not struck[2])
	cue, struck = cast(true, 25)
	-- 24 Dec 2026: he used to strike the whole lane as he landed, half a second after he had gone over them (evidence/bosses/HIT_AREAS.md)
	check("a player he leapt over is not struck when he lands beyond", struck[1] and not struck[2])
	cue, struck = cast(true, 40)
	check("one beside the mark is", struck[1] and struck[2])
	cue, struck = cast(false, 8)
	check("without the clip he makes the planted 28-stud charge, and strikes nobody he passed at the start", cue and cue.run == nil and near(cue.x, 28, 0.01) and not struck[2] and not struck[1])
	cue, struck = cast(false, 26)
	check("but whoever stands where he lands", struck[2] and not struck[1])
	Motion.begin, Motion.approach = begin, approach
end

-- 2. Hold: the boss is let go while the hazard runs on
local function tremor(hold: number?)
	return { Id = "Tremor", Kind = "Shockwave", Radius = 240, Damage = 10, Posture = 10, Windup = 1.5, Repeats = 2, Interval = 1.15,
		Speed = 30, Height = 11, Hold = hold }
end
-- Steps the attack service to `untilT` seconds after `t0`; returns when it last reported the boss held.
local function hold(id: number, t0: number, untilT: number, each: ((number) -> ())?): number
	local last = -1
	for i = 1, math.floor(untilT / THINK) do
		now = t0 + i * THINK
		if each then each(now - t0) end
		if Attacks.step(id, now) then last = now - t0 end
	end
	return last
end
local function count(kind: string): number
	local n = 0
	for _, c in cues do if c.Kind == kind then n += 1 end end
	return n
end
local function hitTimes(t0: number): { number }
	local list = {}
	for _, h in hits do table.insert(list, h.Time - t0) end
	return list
end
-- A player 150 studs out is reached by the first ring at 1.5 + 150 / 30 = 6.5 s and by the second at 7.65 s.
local FAR = V3.new(150, 3, 0)
do -- no Hold: held until the last ring has run out (1.5 + 240 / 30 + 1.15)
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(nil), PLAYER, allowed, now)
	local last = hold(id, t0, 12)
	check("no Hold: the boss is held to the end of the last ring", near(last, 10.65, 2 * THINK))
	check("no Hold: both rings reach the far player", #hits == 2)
end
do -- Hold 3.7
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(3.7), PLAYER, allowed, now)
	local flagAt4, pendingAt4
	local pendingAtStart = Attacks.lastImpact(id)
	local last = hold(id, t0, 12, function(t)
		if flagAt4 == nil and t >= 4 then
			flagAt4 = entities[id].Model:GetAttribute("AsuraBossAttack") or false
			pendingAt4 = Attacks.lastImpact(id) or false
		end
	end)
	check("Hold: the boss is let go 3.7 s after the move started", near(last, 3.7, 2 * THINK))
	check("Hold: his attack flag is clear once he is let go", flagAt4 == false)
	local times = hitTimes(t0)
	check("Hold: both rings still reach the far player", #times == 2)
	check("Hold: they land when the rings arrive, after he was let go", #times == 2 and near(times[1], 6.5, 0.15) and near(times[2], 7.65, 0.15))
	check("Hold: letting go retracts no ring", count("BossHazardCancel") == 0)
	check("Hold: his last impact is still pending after he is let go, at the same time as before",
		type(pendingAtStart) == "number" and pendingAt4 == pendingAtStart)
	check("Hold: nothing is pending once the rings are spent", Attacks.lastImpact(id) == nil)
end
do -- a new attack does not end the released rings
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(3.7), PLAYER, allowed, now)
	local started = false
	hold(id, t0, 12, function(t)
		if not started and t >= 5 then started = true; Attacks.start(id, grab, PLAYER, allowed, now) end
	end)
	local rings = 0
	for _, h in hits do if h.Kind == "Shockwave" then rings += 1 end end
	check("Hold: a new attack leaves the released rings running", rings == 2)
	check("Hold: starting the new attack retracts no ring", count("BossHazardCancel") == 0)
end
do -- a flinch does not end them
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(3.7), PLAYER, allowed, now)
	hold(id, t0, 12, function(t)
		entities[id].Fighter.State = if t >= 5 and t < 5.5 then "Hitstun" else "Idle"
	end)
	check("Hold: a flinch after he is let go leaves the rings running", #hits == 2)
end
do -- a stance break ends them, and retracts a ring that had not launched yet
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(1.6), PLAYER, allowed, now) -- let go before the second ring launches at 2.65 s
	local last = hold(id, t0, 12, function(t)
		if t >= 2 then entities[id].Fighter.State = "StanceBroken" end
	end)
	check("Hold shorter than the ring spacing still lets him go on time", near(last, 1.6, 2 * THINK))
	check("Hold: a stance break ends the released rings", #hits == 0)
	check("Hold: and retracts the ring still queued on clients, once", count("BossHazardCancel") == 1)
end
do -- the fight's reset ends them
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(3.7), PLAYER, allowed, now)
	hold(id, t0, 5)
	Attacks.cancel(id)
	hold(id, t0 + 5, 7)
	check("Hold: cancel (reset, kneel) ends the released rings", #hits == 0)
end
do -- two released hazards run side by side
	local id = fresh(FAR)
	local t0 = now
	Attacks.start(id, tremor(3.7), PLAYER, allowed, now)
	local again = false
	hold(id, t0, 16, function(t)
		if not again and t >= 4 then again = true; Attacks.start(id, tremor(3.7), PLAYER, allowed, now) end
	end)
	check("Hold: a second released hazard runs beside the first", #hits == 4)
end
do -- Rest and Hold together: he walks after the Hold, not after the rings
	local id = fresh(FAR)
	local starts, ends = run(bossDef({ tremor(3.7) }, 3), id, 12)
	check("Rest counts from when a Hold lets him go", #starts >= 2 and #ends >= 1 and near(ends[1] - starts[1], 3.7, 2 * THINK) and near(starts[2] - ends[1], 3, THINK))
end

-- 3. A boss body's own speed cap and turn limit (CharacterService functions cut from its source)
local service = fs.readFile("src/server/CharacterService.luau")
local function section(first: string, after: string): string
	local start = assert(string.find(service, first, 1, true), first)
	return string.sub(service, start, assert(string.find(service, after, start + #first, true), after) - 1)
end
local sEntities = {}
local speedScale = 1
local env = {
	Service = {}, entities = sEntities, simTime = 10, TICK = 1 / 60, DEFAULT_JUMP = 7.2, MOVE_RENEW = 4,
	Settings = { Movement = { WalkSpeed = 22.4 } },
	Combat = { speedMultiplier = function() return speedScale end },
	Strike = Strike, Schema = { isStunned = function(state) return state == "Blockstun" end, isLocked = function() return false end },
	alive = function() return true end,
	flatUnit = function(v) local f = V3.new(v.X, 0, v.Z); return if f.Magnitude < 1e-5 then V3.zero else f / f.Magnitude end,
	yawOf = function(cf) local look = cf.LookVector; return Strike.yaw(look.X, look.Z) or 0 end,
	reportMarks = function() end, mirrorHealth = function() end,
	Vector3 = V3, CFrame = CF, math = math, type = type,
}
local applyLocomotion = luau.load(section("local FACE_KEEP", "-- The attacker's frame for the current swing")
	.. section("local function applyLocomotion(e: Entity)", "local function replicate(")
	.. section("function Service.MoveTo", "-- A boss body's own limits")
	.. section("function Service.SetMotionLimits", "function Service.Face") -- SetPace and StopMoving with it
	.. section("function Service.Face", "function Service.Teleport")
	.. "\nreturn applyLocomotion", { debugName = "CharacterService locomotion and facing", environment = env })()
local function body(id: number, kind: string)
	local attributes = {}
	local model = {}
	function model:SetAttribute(key, value) attributes[key] = value end
	function model:GetAttribute(key) return attributes[key] end
	local e = { Id = id, Kind = kind, Fighter = { State = "Idle", StateStart = 0, RootUntil = 0, WardUntil = 0 }, Model = model,
		Humanoid = { WalkSpeed = 0, JumpHeight = 0, AutoRotate = true, MoveTo = function() end },
		Root = { Position = V3.new(0, 3, 0), CFrame = CF.new(0, 3, 0) }, WalkSpeed = 0, Pace = 1, JumpHeight = 0,
		LastMoveTo = V3.new(math.huge, 0, 0), Omni = { LastFace = env.simTime - 0.1 } }
	sEntities[id] = e
	return e
end
local SetMotionLimits, Face = env.Service.SetMotionLimits, env.Service.Face
check("CharacterService exposes SetMotionLimits", type(SetMotionLimits) == "function")
do -- speed cap
	local titan, mob, player = body(-1, "Enemy"), body(-2, "Enemy"), body(5, "Player")
	speedScale = 1.575
	applyLocomotion(mob)
	check("no cap: a foe runs at the shared speed", near(mob.Humanoid.WalkSpeed, 22.4 * 1.575, 1e-3))
	SetMotionLimits(-1, 17, nil)
	applyLocomotion(titan)
	check("cap: the boss moves no faster than its cap", near(titan.Humanoid.WalkSpeed, 17, 1e-3))
	titan.Pace = 0.5
	speedScale = 1
	applyLocomotion(titan)
	check("cap: a speed under the cap is left alone", near(titan.Humanoid.WalkSpeed, 11.2, 1e-3))
	titan.Fighter.RootUntil = env.simTime + 1
	applyLocomotion(titan)
	check("cap: a rooted boss still stands", titan.Humanoid.WalkSpeed == 0)
	SetMotionLimits(5, 5, 50)
	check("limits are for foes only: a player takes none", player.MoveCap == nil and player.TurnLimit == nil)
	SetMotionLimits(-1, nil, nil)
	check("nil clears the limits", titan.MoveCap == nil and titan.TurnLimit == nil)
	SetMotionLimits(-1, 0, -3)
	check("zero or negative is no limit", titan.MoveCap == nil and titan.TurnLimit == nil)
end
do -- a player eases between the speeds of a cut; a stand, and the first step out of one, are at once; a foe never eases
	local player, mob = body(5, "Player"), body(-2, "Enemy")
	local function step(scale) speedScale = scale; env.simTime += env.TICK; applyLocomotion(player); applyLocomotion(mob); return player.Humanoid.WalkSpeed end
	check("ease: from a stand he walks at once", near(step(1), 22.4, 1e-3))
	local last, most, ticks = 22.4, 0, 0
	for _, scale in { 0.35, 0.25, 0.5, 1 } do -- windup, cut, recovery, free
		for _ = 1, 8 do
			local speed = step(scale)
			most = math.max(most, math.abs(speed - last))
			last = speed
			if scale == 1 and speed < 22.39 then ticks += 1 end
			if scale == 0.35 then check("ease: a foe's speed is not eased", near(mob.Humanoid.WalkSpeed, 22.4 * 0.35, 1e-3)) end
		end
		check("ease: he reaches each speed", near(last, 22.4 * scale, 1e-3))
	end
	check("ease: no tick jumps more than a sixth of a walk", most > 1 and most <= 22.4 / 6 + 1e-3)
	check("ease: half speed to a full walk takes 0.05 s", ticks <= 3)
	check("ease: a stand is at once", step(0) == 0 and near(step(1), 22.4, 1e-3))
	speedScale = 1
end
do -- turn limit: he starts facing -Z; the target is straight to his left, a 90 degree turn; the last Face was 0.1 s ago
	-- A turn-limited body turns tick by tick after Face names the target; `ticks` sim ticks are run for it.
	local function turned(setup: (any) -> (), ticks: number?, state: string?): number
		local e = body(-3, "Enemy")
		setup(e)
		Face(-3, V3.new(-50, 3, 0))
		if state then e.Fighter.State = state end -- the state changes after the think that faced it
		for _ = 1, ticks or 0 do env.simTime += env.TICK; applyLocomotion(e) end
		return math.abs(math.deg(env.yawOf(e.Root.CFrame)))
	end
	check("no limit: a body in neutral snaps to its target", near(turned(function() end), 90, 0.01))
	check("skin rate only: 220 degrees a second", near(turned(function(e) e.Model:SetAttribute("AsuraTurnRate", 220) end), 22, 0.01))
	local limited = function() SetMotionLimits(-3, nil, 100) end
	check("turn limit: 100 degrees a second (six ticks, 0.1 s)", near(turned(limited, 6), 10, 0.01))
	check("turn limit replaces the skin's rate, slower or faster", near(turned(function(e)
		e.Model:SetAttribute("AsuraTurnRate", 220); SetMotionLimits(-3, nil, 100)
	end, 6), 10, 0.01) and near(turned(function(e)
		e.Model:SetAttribute("AsuraTurnRate", 60); SetMotionLimits(-3, nil, 100)
	end, 6), 10, 0.01))
	check("turn limit: Face alone turns nothing; the turn runs tick by tick", near(turned(limited, 0), 0, 0.01))
	check("turn limit: one tick turns 100 / 60 degrees, not a think's worth", near(turned(limited, 1), 100 / 60, 0.01))
	local kept = turned(limited, 40)
	check("turn limit: the turn runs on for 0.25 s after the last Face, then stops", kept > 23 and kept < 25.1)
	check("turn limit: a swing or a blocked hit after the Face stops the turn",
		near(turned(limited, 6, "Active"), 0, 0.01) and near(turned(limited, 6, "Blockstun"), 0, 0.01))
	local e = body(-3, "Enemy")
	SetMotionLimits(-3, nil, 100)
	for i = 1, 80 do -- faced every fourth tick, as a 15 Hz think does
		if i % 4 == 1 then Face(-3, V3.new(-50, 3, 0)) end
		env.simTime += env.TICK
		applyLocomotion(e)
	end
	check("turn limit: faced every think it comes round to its target and stays", near(math.abs(math.deg(env.yawOf(e.Root.CFrame))), 90, 0.05))
end

do -- a body with a turn limit is turned only by Face, and turns before it walks
	local function walker(limit: number?, goal, state: string?)
		local e = body(-4, "Enemy")
		if limit then SetMotionLimits(-4, nil, limit) end
		if goal then e.LastMoveTo = goal end
		e.Fighter.State = state or "Idle"
		speedScale = 1
		applyLocomotion(e)
		return e
	end
	check("no turn limit: the Humanoid may turn a foe in neutral", walker(nil).Humanoid.AutoRotate == true)
	check("turn limit: the Humanoid never turns it", walker(100).Humanoid.AutoRotate == false)
	check("no turn limit: a foe in a windup is still turned only by Face", walker(nil, nil, "Startup").Humanoid.AutoRotate == false)
	-- He faces -Z. Goals: ahead, 45 degrees off, 75 degrees off, straight to the side, behind.
	check("turn limit: walks when its goal is ahead", near(walker(100, V3.new(0, 3, -40)).Humanoid.WalkSpeed, 22.4, 1e-3))
	check("turn limit: walks when its goal is 45 degrees off", near(walker(100, V3.new(-40, 3, -40)).Humanoid.WalkSpeed, 22.4, 1e-3))
	check("turn limit: stands while its goal is 75 degrees off", walker(100, V3.new(-40 * math.tan(math.rad(75)), 3, -40)).Humanoid.WalkSpeed == 0)
	check("turn limit: stands while its goal is to its side", walker(100, V3.new(40, 3, 0)).Humanoid.WalkSpeed == 0)
	check("turn limit: stands while its goal is behind it", walker(100, V3.new(0, 3, 40)).Humanoid.WalkSpeed == 0)
	check("turn limit: a goal it already stands on does not stop it", near(walker(100, V3.new(0.2, 3, 0.2)).Humanoid.WalkSpeed, 22.4, 1e-3))
	check("turn limit: no goal, no stop", near(walker(100).Humanoid.WalkSpeed, 22.4, 1e-3))
	check("turn limit: a windup's own walk is left alone", near(walker(100, V3.new(0, 3, 40), "Startup").Humanoid.WalkSpeed, 22.4, 1e-3))
	check("no turn limit: a foe walks to a goal behind it as before", near(walker(nil, V3.new(0, 3, 40)).Humanoid.WalkSpeed, 22.4, 1e-3))
	local e = walker(100, V3.new(0, 3, 40)) -- nothing turns him: the stand is capped
	for _ = 1, 84 do env.simTime += env.TICK; applyLocomotion(e) end
	check("turn limit: still standing 1.4 s into a pivot nothing completes", e.Humanoid.WalkSpeed == 0)
	for _ = 1, 12 do env.simTime += env.TICK; applyLocomotion(e) end
	check("turn limit: after 1.5 s it walks as it stands", near(e.Humanoid.WalkSpeed, 22.4, 1e-3))
	e.LastMoveTo = V3.new(0, 3, -40); applyLocomotion(e)
	e.LastMoveTo = V3.new(0, 3, 40); applyLocomotion(e)
	check("turn limit: once it has been on its path, a new pivot stands again", e.Humanoid.WalkSpeed == 0)
	local e = walker(100, V3.new(0, 3, 40))
	for _ = 1, 96 do env.simTime += env.TICK; applyLocomotion(e) end
	e.Fighter.State = "Startup"; applyLocomotion(e)
	e.Fighter.State = "Idle"; applyLocomotion(e)
	check("turn limit: an attack ends the stand, so the next pivot is timed afresh", e.Humanoid.WalkSpeed == 0)
end
do -- MotionRamp, by behaviour (20 Dec review: StopMoving leaves WalkSpeed at full, so the ramp never restarted after a stand)
	local function ramped(): any
		local e = body(-7, "Enemy")
		SetMotionLimits(-7, nil, nil, nil, nil, 0.3)
		e.LastMoveTo = V3.new(0, 3, -60)
		for _ = 1, 60 do env.simTime += env.TICK; applyLocomotion(e) end
		return e
	end
	local e = ramped()
	check("ramp: a second into a walk it is at full speed", near(e.Humanoid.WalkSpeed, 22.4, 1e-3))
	e.LastMoveTo = e.Root.Position -- StopMoving: the goal on its feet, WalkSpeed left as it was
	for _ = 1, 60 do env.simTime += env.TICK; applyLocomotion(e) end
	e.LastMoveTo = V3.new(0, 3, -60); env.simTime += env.TICK; applyLocomotion(e)
	check("ramp: walking off after a StopMoving stand starts slow, not at full", e.Humanoid.WalkSpeed < 22.4 * 0.2, e.Humanoid.WalkSpeed)
	for _ = 1, 18 do env.simTime += env.TICK; applyLocomotion(e) end
	check("ramp: and reaches full speed by the ramp's end (0.3 s)", near(e.Humanoid.WalkSpeed, 22.4, 1e-3), e.Humanoid.WalkSpeed)
	e = ramped()
	e.Fighter.State = "Startup"
	for _ = 1, 60 do env.simTime += env.TICK; applyLocomotion(e) end
	e.Fighter.State = "Idle"; env.simTime += env.TICK; applyLocomotion(e)
	check("ramp: walking off after an attack starts slow", e.Humanoid.WalkSpeed < 22.4 * 0.2, e.Humanoid.WalkSpeed)
	local t = body(-8, "Enemy")
	SetMotionLimits(-8, nil, 100, nil, nil, 0.3)
	t.TurnedAt = env.simTime -- what a windup turn leaves: stepTurn skips the ramp in a windup, so TurnedAt is set and TurnSince is not
	Face(-8, V3.new(-50, 3, 0))
	check("ramp: a neutral turn just after a windup turn does not fault on TurnSince",
		pcall(function() env.simTime += env.TICK; applyLocomotion(t) end))
end
do -- StopRamp (orchestrator 20 Dec, Drust's stop step): a neutral stop brakes to zero over StopRamp instead of halting dead
	local StopMoving = env.Service.StopMoving
	local FULL, T = 22.4, 0.35
	local function braker(id: number, stopRamp: number?): any
		local e = body(id, "Enemy")
		SetMotionLimits(id, nil, nil, nil, nil, nil, stopRamp)
		e.Root.AssemblyLinearVelocity = V3.zero
		return e
	end
	local function speedAt(e, distance: number, state: string?): number
		e.Fighter.State = state or "Idle"
		e.LastMoveTo = e.Root.Position + V3.new(distance, 0, 0)
		env.simTime += env.TICK; applyLocomotion(e)
		e.Fighter.State = "Idle"
		return e.Humanoid.WalkSpeed
	end
	local e = braker(-20, T)
	check("brake: far from its goal it walks at full speed", near(speedAt(e, 60), FULL, 1e-3))
	check("brake: inside its braking distance its speed is what stops it at the goal over StopRamp",
		near(speedAt(e, 0.4), math.sqrt(2 * 0.4 * FULL / T), 1e-2), e.Humanoid.WalkSpeed)
	check("brake: a windup's own walk is never braked (attack timing and reach unchanged)", near(speedAt(e, 0.4, "Startup"), FULL, 1e-3))
	check("brake: no StopRamp, no change: it walks at full speed onto its goal", near(speedAt(braker(-21, nil), 0.4), FULL, 1e-3))
	-- A walked stop, integrated tick by tick: from full speed he comes to rest on the goal in about StopRamp, never past it.
	local function walkedStop(e): (number, number)
		local goal = e.Root.Position + V3.new(FULL * T / 2, 0, 0)
		e.LastMoveTo, e.WalkSpeed, e.Humanoid.WalkSpeed = goal, FULL, FULL
		local t, overshoot = 0, 0
		while t < 2 do
			env.simTime += env.TICK; t += env.TICK
			applyLocomotion(e)
			local left = goal.X - e.Root.Position.X
			local step = math.min(e.Humanoid.WalkSpeed * env.TICK, math.max(left, 0))
			e.Root.Position += V3.new(step, 0, 0)
			overshoot = math.max(overshoot, e.Root.Position.X - goal.X)
			if goal.X - e.Root.Position.X < 0.05 then break end
		end
		return t, overshoot
	end
	local took, over = walkedStop(braker(-22, T))
	check("brake: from full speed he stops on the goal in about StopRamp (0.35 s)", took > T - 0.1 and took < T + 0.15, took)
	check("brake: and never walks past it", over <= 1e-6, over)
	-- StopMoving(id, true): the AI's neutral halt places the goal at his braking distance along his travel.
	local m = braker(-23, T)
	speedAt(m, 60) -- one walking tick: StopMoving brakes from the speed it walks at
	m.Root.AssemblyLinearVelocity = V3.new(FULL, 0, 0)
	StopMoving(-23, true)
	check("eased StopMoving: the goal goes FULL * StopRamp / 2 ahead along his travel", near(m.LastMoveTo.X - m.Root.Position.X, FULL * T / 2, 1e-3)
		and near(m.LastMoveTo.Z, m.Root.Position.Z, 1e-6), m.LastMoveTo.X - m.Root.Position.X)
	StopMoving(-23)
	check("a plain StopMoving mid-brake (an attack's start) stops him at once: goal on his feet, speed 0",
		m.LastMoveTo == m.Root.Position and speedAt(m, 0) == 0)
	local d = braker(-24, nil)
	speedAt(d, 60)
	d.Root.AssemblyLinearVelocity = V3.new(FULL, 0, 0)
	StopMoving(-24, true)
	check("eased StopMoving on a body without StopRamp is today's dead stop", d.LastMoveTo == d.Root.Position)
end
do -- AsuraGaitIntent: the speed the server is taking a ramped body to (0 standing), so its client starts the right gait from a stand
	local function intentBody(id: number, ramp: number?): (any, () -> number)
		local e = body(id, "Enemy")
		SetMotionLimits(id, nil, nil, nil, nil, ramp)
		local writes, set = 0, e.Model.SetAttribute
		function e.Model:SetAttribute(key, value) if key == "AsuraGaitIntent" then writes += 1 end; set(self, key, value) end
		return e, function() return writes end
	end
	local e, writes = intentBody(-25, 0.3)
	e.LastMoveTo = e.Root.Position
	for _ = 1, 10 do env.simTime += env.TICK; applyLocomotion(e) end
	check("intent: standing, it reads 0", e.Model:GetAttribute("AsuraGaitIntent") == 0, e.Model:GetAttribute("AsuraGaitIntent"))
	e.LastMoveTo = e.Root.Position + V3.new(0, 0, -60)
	env.simTime += env.TICK; applyLocomotion(e)
	check("intent: on its first ramped tick it already names full speed, not the ramp's", near(e.Model:GetAttribute("AsuraGaitIntent") or 0, 22.4, 0.05)
		and e.Humanoid.WalkSpeed < 22.4 * 0.2, e.Model:GetAttribute("AsuraGaitIntent"))
	for _ = 1, 30 do env.simTime += env.TICK; applyLocomotion(e) end
	e.LastMoveTo = e.Root.Position
	for _ = 1, 10 do env.simTime += env.TICK; applyLocomotion(e) end
	check("intent: written only when the intent changes (stand, walk, stand: 3 writes over 51 ticks)", writes() == 3, writes())
	local n, nwrites = intentBody(-26, nil)
	n.LastMoveTo = n.Root.Position + V3.new(0, 0, -60)
	for _ = 1, 20 do env.simTime += env.TICK; applyLocomotion(n) end
	check("intent: a body with no MotionRamp never gets it", nwrites() == 0 and n.Model:GetAttribute("AsuraGaitIntent") == nil)
	-- AsuraGaitDir, beside it: his facing is -Z (CF.new looks down -Z); a goal to his right, then behind, then standing
	local g = intentBody(-29, 0.3)
	local function dirTo(offset)
		g.LastMoveTo = g.Root.Position
		env.simTime += env.TICK; applyLocomotion(g)
		g.LastMoveTo = g.Root.Position + offset
		env.simTime += env.TICK; applyLocomotion(g)
		return g.Model:GetAttribute("AsuraGaitDir")
	end
	local ahead, right, back = dirTo(V3.new(0, 0, -40)), dirTo(V3.new(40, 0, 0)), dirTo(V3.new(0, 0, 40))
	check("gait dir: ahead reads forward (0, 0, 1)", ahead and ahead.X == 0 and ahead.Z == 1, ahead)
	check("gait dir: to his right reads (1, 0, 0)", right and right.X == 1 and right.Z == 0, right)
	check("gait dir: behind reads (0, 0, -1)", back and back.X == 0 and back.Z == -1, back)
	g.LastMoveTo = g.Root.Position
	env.simTime += env.TICK; applyLocomotion(g)
	local still = g.Model:GetAttribute("AsuraGaitDir")
	check("gait dir: standing reads zero", still and still.X == 0 and still.Z == 0, still)
	check("gait dir: a body with no MotionRamp never gets it", n.Model:GetAttribute("AsuraGaitDir") == nil)
end
do -- BrakeTo (orchestrator 20 Dec, lead-in brake): a move's windup brakes him on to the cast's end point for StopRamp, then stops
	local FULL, T = 22.4, 0.35
	local e = body(-27, "Enemy")
	SetMotionLimits(-27, nil, nil, nil, nil, nil, T)
	e.LastMoveTo = e.Root.Position + V3.new(60, 0, 0)
	env.simTime += env.TICK; applyLocomotion(e) -- walking at full speed when the move is cast
	local goal = e.Root.Position + V3.new(FULL * T / 2, 0, 0)
	env.Service.BrakeTo(-27, goal)
	e.Fighter.State = "Startup"
	env.simTime += env.TICK; applyLocomotion(e)
	check("windup brake: in the windup he still brakes, from the speed he had at the cast", near(e.Humanoid.WalkSpeed, FULL, 1e-3), e.Humanoid.WalkSpeed)
	e.Root.Position = goal - V3.new(0.4, 0, 0)
	env.simTime += env.TICK; applyLocomotion(e)
	check("windup brake: an even brake onto the end point", near(e.Humanoid.WalkSpeed, math.sqrt(2 * 0.4 * FULL / T), 1e-2), e.Humanoid.WalkSpeed)
	env.simTime += T
	applyLocomotion(e)
	check("windup brake: it ends after StopRamp", e.BrakeUntil == nil)
	e.Fighter.State = "Idle"
	env.Service.BrakeTo(-27, goal)
	env.Service.StopMoving(-27)
	check("windup brake: a plain StopMoving ends it at once", e.BrakeUntil == nil and e.LastMoveTo == e.Root.Position)
	local n = body(-28, "Enemy")
	SetMotionLimits(-28, nil, nil, nil, nil, nil, nil)
	local before = n.LastMoveTo
	env.Service.BrakeTo(-28, V3.new(9, 3, 9))
	check("windup brake: a body without a StopRamp ignores BrakeTo", n.BrakeUntil == nil and n.LastMoveTo == before)
	check("BrakeEnd: no StopRamp, no end", env.Service.BrakeEnd(-28) == nil)
end
do -- walked without being faced (the walk home), it turns toward where it is going
	local MoveTo = env.Service.MoveTo
	local function walked(limit: number?, facedAgo: number): (number, number)
		local e = body(-5, "Enemy")
		if limit then SetMotionLimits(-5, nil, limit) end
		e.Omni.LastFace = env.simTime - facedAgo
		local issued = 0
		e.Humanoid.MoveTo = function() issued += 1 end
		MoveTo(-5, V3.new(-50, 3, 0))
		for _ = 1, 6 do env.simTime += env.TICK; applyLocomotion(e) end
		return math.abs(math.deg(env.yawOf(e.Root.CFrame))), issued
	end
	local yaw, issued = walked(100, 1)
	check("turn limit: MoveTo turns it toward its goal at the limit when nothing faced it lately", near(yaw, 10, 0.01)) -- 100 degrees a second over six ticks
	check("turn limit: the walk is kept going through that turn", issued >= 2)
	check("turn limit: MoveTo leaves the turning to a Face from this think", near((walked(100, 0.05)), 0, 0.01))
	check("no turn limit: MoveTo never turns a foe", near((walked(nil, 1)), 0, 0.01))
end

do -- a turn cap outside attacks only (NeutralTurnRate; Baize, 15 Dec): his paws skated at the skin's 220 deg/s
	local function capped(state: string, ticks: number, cap: number?): (number, any)
		local e = body(-6, "Enemy")
		e.Model:SetAttribute("AsuraTurnRate", 220)
		SetMotionLimits(-6, nil, nil, nil, cap)
		e.Fighter.State, e.Fighter.StateStart = state, env.simTime
		if state ~= "Idle" then e.Fighter.Move = { Timing = { StartupSeconds = 0.6 } } end
		Face(-6, V3.new(-50, 3, 0))
		for _ = 1, ticks do env.simTime += env.TICK; applyLocomotion(e) end
		return math.abs(math.deg(env.yawOf(e.Root.CFrame))), e
	end
	local yaw, e = capped("Idle", 6, 70)
	check("neutral cap: in neutral it turns at 70 deg/s, tick by tick (six ticks, 7 degrees)", near(yaw, 7, 0.01))
	check("neutral cap: in neutral the Humanoid never turns it", e.Humanoid.AutoRotate == false)
	check("neutral cap: it is not a TurnLimit", e.TurnLimit == nil and e.NeutralTurnLimit == 70)
	check("neutral cap: a windup turns exactly as an uncapped body's", near((capped("Startup", 6, 70)), (capped("Startup", 6, nil)), 1e-6))
	check("neutral cap: and that windup turn is not the cap's", (capped("Startup", 0, 70)) > 7.5)
	SetMotionLimits(-6, nil, nil, nil, nil)
	check("neutral cap: nil clears it", sEntities[-6].NeutralTurnLimit == nil)
end

-- 4. Wiring
local ai = fs.readFile("src/server/Services/AIService.luau")
check("AIService sets the limits from the boss definition at spawn",
	string.find(ai, "local moveCap, turnRate, neutralTurn = (boss :: any).MoveSpeedCap, (boss :: any).TurnRate, (boss :: any).NeutralTurnRate", 1, true) ~= nil
		and string.find(ai, "Characters.SetMotionLimits(id, moveCap, turnRate, (boss :: any).Colossal == true, neutralTurn, (boss :: any).MotionRamp, (boss :: any).StopRamp)", 1, true) ~= nil
		and string.find(ai, "Characters.StopMoving(agent.Id, true) -- in reach, in neutral", 1, true) ~= nil)
-- The Bulwark's six ordinary blows were swept a stud over his own root, above a player's head (HIT_AREAS.md, row 9): his partner's spawn
-- lowers them as a colossus's are.
do
	local spawned = assert(string.find(ai, 'BossAppearance.apply(partnerEntity.Model, "IronBull", partner.Scale)', 1, true), "the partner's body")
	local lowered = string.find(ai, "Characters.SetMotionLimits(partnerId, nil, nil, true)", spawned, true)
	check("the partner strikes at a standing player's height, set once his body has its size", lowered ~= nil and lowered - spawned < 200)
	local Strike = require("../src/simulation/StrikeGeometry")
	local drop = Strike.drop
	local tall = { StrikeLow = true, Humanoid = { HipHeight = 3.4 }, Root = { Size = { Y = 3.4 } } }
	check("by as much as his root stands over a player's", math.abs(drop(tall) - 2.1) < 1e-6)
	tall.StrikeLow = nil
	check("and nobody else's blows move", drop(tall) == 0 and drop({ StrikeLow = true, Humanoid = { HipHeight = 1 }, Root = { Size = { Y = 2 } } }) == 0)
	local _, hilt = Strike.segment({ Arc = 100, Reach = 9.5, Lunge = 1.5 }, 0.5, 0)
	local root, standing = (2 + 1) * 1.7 + 0.33, 3 -- his root at scale 1.7 over the court, a player's over the same stone
	check("from his own root it passes over them", root + hilt > standing + 2.5 + 0.3)
	local body = { StrikeLow = true, Humanoid = { HipHeight = root - 1.7 }, Root = { Size = { Y = 3.4 } } }
	check("lowered, it meets the chest", math.abs(root - drop(body) + hilt - standing) < 1.5)
end
local cs = fs.readFile("src/server/CharacterService.luau")
check("CharacterService: a MotionRamp eases walk speed and turn rate up from a stand (text)",
	string.find(cs, "e.MotionRamp = if type(ramp) == \"number\" and ramp > 0 then ramp else nil", 1, true) ~= nil
		and string.find(cs, "math.rad(limit) * TICK * ramp", 1, true) ~= nil
		and string.find(cs, "if e.MotionRamp and Strike.turnStep(f.State, 0, 0, 1) == math.huge then", 1, true) ~= nil -- windups keep full tracking
		and string.find(cs, "> e.MotionRamp then e.TurnSince = simTime end", 1, true) ~= nil -- small corrections do not restart it
		and string.find(cs, "speed *= math.clamp((simTime - (e.MoveSince :: number) + TICK) / e.MotionRamp, 0, 1)", 1, true) ~= nil)
check("BossRoster: Baize eases to full speed and turn rate over 0.3 s (MotionRamp)",
	string.find(fs.readFile("src/shared/BossRoster.luau"), "world.Bosses.VenerableBaize.MotionRamp = 0.3", 1, true) ~= nil)
local _, plantedGuards = string.gsub(ai, "if not planted and ", "")
check("AIService: a Planted boss neither recomposes, dashes away nor strafes; a turn cap alone leaves them (text)",
	string.find(ai, "local planted = agent.Boss ~= nil and (agent.Boss :: any).Planted == true", 1, true) ~= nil and plantedGuards == 4)
do -- the roster: the Titan keeps his turn limit and his planted feet; Baize gets a neutral cap his turn clips cover
	local W = require("../src/shared/WorldDefinitions")
	local titan, baize = W.Bosses.SlumberingTitan :: any, W.Bosses.VenerableBaize :: any
	check("roster: the Titan still turns at 60 and is Planted", titan.TurnRate == 60 and titan.Planted == true)
	local AnimRules = require("../src/shared/BossAnimationRules")
	local clip = AnimRules.TurnRates.VenerableBaize
	check("roster: Baize turns no faster than his turn clips cover (50 x 1.4) outside attacks, keeps strafe, no TurnRate",
		baize.NeutralTurnRate ~= nil and baize.NeutralTurnRate <= clip * 1.4 + 1e-6 and baize.TurnRate == nil and baize.Planted ~= true)
	for id, def in W.Bosses do
		if id ~= "SlumberingTitan" and id ~= "VenerableBaize" then
			check("roster: " .. id .. " takes no new turn cap and stays unplanted", (def :: any).NeutralTurnRate == nil and (def :: any).Planted == nil)
		end
	end
end
do -- a boss hears only a fight its own roster is in (Titan's take 4: an empty-roster Baize heard his frost field's hit)
	local from = assert(string.find(ai, "\tif heard == nil then\n", 1, true), "noise read")
	local read = luau.load("return function(agent, noises, now, origin, profile, NOISE_LIFETIME, heard)\n"
		.. string.sub(ai, from, assert(string.find(ai, "\treturn best, heard", from, true), "noise read end") - 1)
		.. "\treturn heard\nend", { debugName = "AIService noise read" })()
	local noise = { { Position = V3.new(0, 3, 10), Time = 9.5, Source = -2, Target = 5 } }
	local function hears(allowed, list): boolean
		return read({ Allowed = allowed }, list or noise, 10, V3.new(0, 3, 0), { HearingRange = 60 }, 1.5, nil) ~= nil
	end
	check("noise: a foe with no roster (a mob) hears any fight, as before", hears(nil))
	check("noise: a boss hears a fight its roster player is in", hears({ [5] = true }))
	check("noise: an empty-roster boss hears nothing", not hears({}))
	check("noise: a boss does not hear another fight", not hears({ [7] = true }))
	check("noise: an old noise is not heard", not hears(nil, { { Position = V3.new(0, 3, 10), Time = 8, Source = -2, Target = 5 } }))
end
do -- Alert walks to a heard or last-seen point a body short of it (Titan's take 4: Baize rose 0.8 studs onto the held player)
	local Spacing = require("../src/shared/MobSpacing")
	local Bodies = require("../src/shared/BossBodies")
	local from = assert(string.find(ai, "\t\telseif known then\n", 1, true), "alert walk")
	local walk = luau.load("return function(agent, self, known, profile, Spacing, Bodies, Characters, moveTo, flat, fitBody, Vector3)\n\tif false then\n"
		.. string.sub(ai, from, assert(string.find(ai, "\t\tif not seen and now", from, true), "alert walk end") - 1)
		.. "end", { debugName = "AIService alert walk" })()
	local function goes(position, standoff: number?): (any, boolean)
		local goal, stopped = nil, false
		local self = { Root = { Position = position }, Model = { GetScale = function() return 1.5 end } }
		walk({ Id = 8, Suspicion = 0 }, self, V3.new(0, 3, 0), { ThinkRate = 10, AlertTime = 1 }, Spacing, Bodies,
			{ StopMoving = function() stopped = true end }, function(_, to) goal = to end,
			function(v) return V3.new(v.X, 0, v.Z) end, function() return standoff end, V3)
		return goal, stopped
	end
	local stop = Spacing.ContactRadius * 2.5 + Spacing.MinGap
	local goal = goes(V3.new(0, 3, -20))
	check("alert: it walks to a point a body short of where it heard the player", goal ~= nil and near(goal.Z, -stop, 1e-6) and near(goal.X, 0, 1e-6), goal)
	local _, stopped = goes(V3.new(0, 3, -2))
	check("alert: already that close, it stops", stopped)
	goal = goes(V3.new(0, 3, -20), 7)
	check("alert: a clawed boss stops at its fight standoff when that is further", goal ~= nil and near(goal.Z, -7, 1e-6), goal)
end
local Catalog = require("../src/shared/BossAttackCatalog")
local stray = {}
for name, list in Catalog do
	if type(list) ~= "table" then continue end
	for _, move in list do
		if type(move) == "table" and move.Hold ~= nil and (type(move.Hold) ~= "number" or move.Hold < (move.Windup or 0)) then table.insert(stray, tostring(move.Id)) end
	end
end
check("every catalogue Hold is a number no shorter than its move's windup (" .. table.concat(stray, ", ") .. ")", #stray == 0)

-- 5. The floor a boss fights on (Studio c19, 9 Dec 2026: the Titan's rings were drawn at Y 0, 154 studs under his hall, and
-- his waves and ritual read every player as far up in the air and never hit).
do
	local wake = { Id = "Wake", Kind = "Ritual", Radius = 30, Damage = 10, Posture = 10, Windup = 2, Duration = 4, Height = 9 }
	WorldStub.FogGates.LakeGate = { Summons = true }
	local function def(name: string, extra)
		local boss = { Id = name, Archetype = "Colossus", Spawn = { X = 0, Y = 159, Z = 0 }, Arena = { Center = V3.new(0, 159, 0) },
			Phases = { { Attacks = { wake }, AttackInterval = 3.2 } } }
		for key, value in extra do boss[key] = value end
		WorldStub.Bosses[name] = boss
		return boss
	end
	def("SiteProbe", { Inactive = true })
	def("ArenaProbe", {})
	def("LakeProbe", { FogGate = "LakeGate" })
	-- A body of the Titan's build: root 6 tall, hips 6.5 up, so it stands 9.5 over its floor.
	local function body(encounter: string, rootY: number, ground: string, anchored: boolean?, playerY: number?): number
		local id = fresh(V3.new(8, playerY or 157, 0))
		local e = entities[id]
		e.Root.Position, e.Root.Size, e.Root.Anchored = V3.new(0, rootY, 0), V3.new(6, 6, 3), anchored == true
		e.Humanoid = { HipHeight = 6.5, FloorMaterial = { Name = ground } }
		e.Model:SetAttribute("AsuraEncounter", encounter)
		return id
	end
	-- Starts the ritual and runs it out; returns the floor the warning was drawn on and whether the player was hit.
	local function cast(id: number): (number?, boolean)
		local before = #cues
		Attacks.start(id, wake, PLAYER, allowed, now)
		local y = nil
		for c = before + 1, #cues do
			if cues[c].Kind == "Telegraph" and y == nil then y = cues[c].Data.y end
		end
		local t0 = now
		for i = 1, math.floor(7 / THINK) do
			now = t0 + i * THINK
			Attacks.step(id, now)
		end
		local struck = false
		for _, h in hits do if h.Boss == id and h.Victim == PLAYER then struck = true end end
		Attacks.cancel(id)
		table.clear(hits)
		return y, struck
	end
	do
		local y, struck = cast(body("SiteProbe", 163.5, "Slate"))
		check("site boss: the warning is drawn on the floor he stands on (154)", y ~= nil and near(y, 154, 1e-3))
		check("site boss: his ritual hits a player standing on that floor", struck)
	end
	do
		local _, struck = cast(body("SiteProbe", 163.5, "Slate", false, 157 + 12))
		check("site boss: a player 12 studs up clears a 9-stud ritual", not struck)
	end
	do
		local id = body("SiteProbe", 170, "Air")
		local y, struck = cast(id)
		check("site boss in the air: the spawn's guess stands in (156), and still hits", y ~= nil and near(y, 156, 1e-3) and struck)
		entities[PLAYER].Root.Position = V3.new(8, 157, 0)
		entities[id].Root.Position, entities[id].Humanoid.FloorMaterial = V3.new(0, 163.5, 0), { Name = "Slate" }
		check("site boss: the guess is not kept; standing, he is measured (154)", near((cast(id)) or -1, 154, 1e-3))
		entities[id].Root.Position, entities[id].Humanoid.FloorMaterial = V3.new(0, 175, 0), { Name = "Air" }
		check("site boss: the measured floor is kept for the fight", near((cast(id)) or -1, 154, 1e-3))
	end
	check("site boss perched 26 studs up: the guess, not the perch", near((cast(body("SiteProbe", 191.5, "Slate"))) or -1, 156, 1e-3))
	check("site boss anchored (a scripted motion): the guess", near((cast(body("SiteProbe", 163.5, "Slate", true))) or -1, 156, 1e-3))
	do
		local y, struck = cast(body("ArenaProbe", 3, "Slate", false, 3))
		check("old arena: the floor is Y 0 as before, and the ritual hits", y ~= nil and near(y, 0, 1e-3) and struck)
	end
	check("lake or court: the spawn's height as before (156)", near((cast(body("LakeProbe", 163.5, "Slate"))) or -1, 156, 1e-3))
	-- A weapon-art wave (AIService.releaseShockwave, its height rule cut from the source) reaches a root up to 6 studs over
	-- the thrower's standing height. A site boss stands on his own floor here too.
	local from = assert(string.find(ai, "\tlocal standY = if boss and gate", 1, true), "standY rule")
	local standRule = luau.load("return function(boss, gate, origin, agent, self, BossAttacks)\n"
		.. string.sub(ai, from, assert(string.find(ai, "\t-- A thrown wave keeps", from, true), "standY rule end") - 1)
		.. "\treturn standY\nend", { debugName = "AIService wave standing height" })()
	local function standY(encounter: string?, id: number): number
		local boss = if encounter then WorldStub.Bosses[encounter] else nil
		return standRule(boss, if boss then WorldStub.FogGates[boss.FogGate] else nil, entities[id].Root.Position, { Id = id }, entities[id], Attacks)
	end
	check("wave from a site boss: his own floor's standing height (157), not an arena's 3",
		near(standY("SiteProbe", body("SiteProbe", 163.5, "Slate")), 157, 1e-3))
	check("wave from a site boss in the air: the spawn's guess (159)", near(standY("SiteProbe", body("SiteProbe", 170, "Air")), 159, 1e-3))
	check("wave in an old arena: 3 as before", near(standY("ArenaProbe", body("ArenaProbe", 3, "Slate")), 3, 1e-3))
	check("wave on the lake or a court: the spawn's height as before (159)", near(standY("LakeProbe", body("LakeProbe", 163.5, "Slate")), 159, 1e-3))
	check("wave from an overworld foe: its own root as before", near(standY(nil, body("ArenaProbe", 140, "Slate")), 140, 1e-3))
end

-- 6. Twins: the idle one re-spaces from where its partner WILL stand (BossMotion.standing: the landing mark while a lunge is
-- planned or under way), not from the partner's take-off point. Both blocks are cut from AIService and run on stubs.
do
	local Bodies = require("../src/shared/BossBodies")
	local GAP = 2.5 * (1.2 + 1.6) -- BossMotion.duoGap for Zhao 1.2 and the Ox 1.6
	local REACH = 12
	local takeOff, mark = V3.new(40, 3, 0), V3.new(0, 3, 0)
	local partner = { Id = 9, Root = { Position = takeOff }, Fighter = { State = "Attack" }, Model = { GetScale = function() return 1.6 end } }
	local landing = true -- is the partner's lunge planned or under way?
	local MotionStub = {
		partner = function() return partner end,
		duoGap = function() return GAP end,
		standing = function(e) return if landing then mark else e.Root.Position end,
	}
	local function me(position)
		return { Id = 8, Root = { Position = position }, Model = { GetScale = function() return 1.2 end, GetAttribute = function() return "Twins" end } }
	end
	local target = { Root = { Position = V3.new(0, 3, 8) } }

	-- A swing whose clip carries its own warning: the body stands until it is thrown.
	do
		local rule = assert(string.find(ai, "local function stands(agent: Agent, self: Entity): boolean", 1, true), "which swing he stands for")
		local at = assert(string.find(ai, "\tif stands(agent, self) then", 1, true), "warned swing stands")
		local walked, stood = false, false
		local stand = luau.load("return function(agent, self, target, distance, reach, AnimationRules, Characters, closeIn)\n"
			.. string.gsub(string.sub(ai, rule, select(2, string.find(ai, "\nend", rule, true)) :: number), "%(agent: Agent, self: Entity%): boolean", "(agent, self)") .. "\n"
			.. string.sub(ai, at, assert(string.find(ai, "\t-- An ordinary foe left on top", at, true), "warned swing end") - 1)
			.. "\nend", { debugName = "AIService warned swing" })()
		local function far(look, pending)
			walked, stood = false, false
			stand({ Boss = {}, Pending = pending, Id = 8 }, { Model = { GetAttribute = function() return look end } }, {}, 30, 10,
				{ MeleeLead = { Slow = 1.47 } }, { StopMoving = function() stood = true end }, function() walked = true end)
		end
		far("Slow", {})
		check("a boss whose clip is already swinging stands when the player steps out of reach", stood and not walked)
		far("Slow", nil)
		check("with no swing under way he closes in", walked and not stood)
		far("Quick", {})
		check("a boss warned in the usual way still follows", walked and not stood)
		local chase = assert(string.find(ai, "\tif agent.Mode == \"Engage\" then", 1, true), "the chase")
		check("and he stands so too when the player has run out of the fight", string.find(ai, "if stands(agent, self) then", chase, true) < string.find(ai, "closeIn(agent, self, target, reach)", chase, true))
	end

	-- The idle check.
	local from = assert(string.find(ai, "\tlocal partner = if agent.Boss and f.State == \"Idle\"", 1, true), "idle re-spacing")
	local stepped = false
	local idle = luau.load("return function(agent, self, target, f, reach, BossMotion, BossRules, closeIn, flat)\n"
		.. string.sub(ai, from, assert(string.find(ai, "\tif not planted and f.Stamina", from, true), "idle re-spacing end") - 1)
		.. "\nend", { debugName = "AIService idle re-spacing" })()
	local function crowdedAt(position): boolean
		stepped = false
		idle({ Boss = {}, Pending = nil }, me(position), target, { State = "Idle" }, REACH, MotionStub, Rules,
			function() stepped = true end, function(v) return V3.new(v.X, 0, v.Z) end)
		return stepped
	end
	local beside = V3.new(2, 3, 0) -- 2 studs from the landing mark, 38 from the take-off point, 8.2 from the player
	check("idle Twin beside its partner's landing mark steps out before the lunge lands", crowdedAt(beside))
	landing = false
	check("the same spot with the partner standing 38 studs away is not crowded", not crowdedAt(beside))
	partner.Root.Position = V3.new(3, 3, 0)
	check("a partner standing 1 stud away is crowded as before", crowdedAt(beside))

	-- The engage point (closeIn's boss branch).
	from = assert(string.find(ai, "\tlocal x, z = Bodies.closeIn(at.X, at.Z, to.X, to.Z, math.max(reach * 0.6", 1, true), "boss engage point")
	local goal = nil
	local engage = luau.load("return function(agent, self, target, reach, at, to, Bodies, BossDuo, Characters, BossMotion, fitBody, moveTo, Vector3)\n"
		.. string.sub(ai, from, assert(string.find(ai, "\tmoveTo(agent, Vector3.new(x, to.Y, z))\n", from, true), "boss engage point end") - 1)
		.. "\tmoveTo(agent, Vector3.new(x, to.Y, z))\nend", { debugName = "AIService boss engage point" })()
	local function engageFrom(position)
		local self = me(position)
		engage({ Id = 8, Boss = {} }, self, target, REACH, position, target.Root.Position, Bodies, { members = function() return { 8, 9 } end },
			{ GetEntity = function(id) return if id == 9 then partner else self end }, MotionStub, function() return nil end,
			function(_, to) goal = to end, V3)
		return goal
	end
	-- Walking in from the south, the plain engage point is (0, 0.8): 0.8 studs from a landing mark at the origin.
	partner.Root.Position, landing = takeOff, true
	local point = engageFrom(V3.new(0, 3, -20))
	check("walker's engage point keeps the duo gap from the partner's landing mark",
		point ~= nil and V3.new(point.X - mark.X, 0, point.Z - mark.Z).Magnitude >= GAP - 1e-3, point)
	check("and still stands at its engage distance from the player", point ~= nil
		and near(V3.new(point.X - target.Root.Position.X, 0, point.Z - target.Root.Position.Z).Magnitude, REACH * 0.6, 1e-3))
	landing = false
	point = engageFrom(V3.new(0, 3, -20))
	check("with the partner standing 40 studs off, the plain engage point is kept", point ~= nil and near(point.X, 0, 1e-3) and near(point.Z, 0.8, 1e-3), point)
end

print(string.format("boss pacing: %d passed, %d failed (Rest, Hold, speed cap, turn limit, the fight floor and Twin re-spacing on stubs; no Studio)", passed, failed))
if failed > 0 then error("boss pacing checks failed") end
