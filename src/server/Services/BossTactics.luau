--!strict
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local World = require(Shared.Shared.WorldDefinitions)
local Types = require(Shared.Shared.BossTypes)
local Rules = require(Shared.Shared.BossEncounterRules)
local Combat = require(Shared.Simulation.CombatRules)
local Characters = require(script.Parent.CharacterService)
local Attacks = require(script.Parent.BossAttackService)
local Motion = require(script.Parent.BossMotion)
local Bodies = require(Shared.Shared.BossBodies)
-- nil in test_boss_runtime.py, which binds a require only when its line ends there
local Hunt = require(script.Parent.DrustHunt)
local Anselm = require(script.Parent.AnselmMind)
local Tactics = {}
-- Every gap closer (Pursuit) is a Leap, so unblockable: it gets Combat's 1.2 s floor for unblockables (19 Dec; it was 1).
local PURSUIT = 1.2
Tactics.PursuitWindup = PURSUIT
type Schedule = { Next: number, Cursor: number, FarSince: number, NextClose: number, Extra: { Types.Attack }, Kneeling: boolean, StandHip: number?,
	Busy: boolean?, Blink: { At: number, To: Vector3 }?, OutSince: number?, Taunted: number?, RestFrom: number?, Once: boolean?, WalkFrom: number? }
-- Sovereign Wu's blink has two beats: she gathers where she stands for this long, then vanishes (the vanish frame of her
-- TeleportGather clip; Wu session, 10 Dec 2026).
local BLINK_GATHER = 0.5
-- A colossus answers a foe in cover he cannot walk into once it has stayed there this long (orchestrator, 10 Dec 2026).
local OUT_OF_REACH = 3
-- BossTaunt (orchestrator, 11 Dec 2026): a voice line in his rest only, never in a telegraph, at most one per TAUNT_GAP
-- seconds, and only TAUNT_CLEAR seconds after his special ended with none of its rings still due, so it does not talk over a hit.
-- shortcut: fists thrown in his rest are not seen here; track the last melee contact if a taunt is heard over one.
local TAUNT_GAP, TAUNT_CLEAR = 15, 2
-- With the switch AsuraTrueBlows on, a claw or bite (a move with Front) starts only at a foe it can reach and no further off his
-- front than he can turn in its windup, so the ring and the blow never part. When one is next in his order he takes up to WALK_IN
-- seconds to walk in and turn, then goes on to his next move: he does not pounce again and again at a player who keeps his
-- distance, nor turn on the spot for ever.
local WALK_IN, FACING = 3, math.cos(math.rad(45))
local function clawReach(e: any, boss: any, move: any): number?
	if not move.Front or not workspace:GetAttribute("AsuraTrueBlows") then return nil end
	local shape = Bodies.shapeFor(e.Model, boss.Archetype)
	return if shape then Bodies.front(shape, e.Model:GetScale()) + move.Front else nil
end
local function clawReady(e: any, target: any, reach: number): boolean
	local to = Vector3.new(target.Root.Position.X - e.Root.Position.X, 0, target.Root.Position.Z - e.Root.Position.Z)
	return to.Magnitude <= reach and (to.Magnitude < 0.1 or e.Root.CFrame.LookVector:Dot(to.Unit) >= FACING)
end

-- Whether an attack started now reaches a foe at `point`: a ring runs out from him to its radius, a ritual fills the arena
-- from its centre, a grab closes round his root. Other shapes are not counted.
function Tactics.reaches(attack: Types.Attack, from: Vector3, point: Vector3, centre: Vector3): boolean
	if attack.Kind == "Shockwave" then return Vector3.new(point.X - from.X, 0, point.Z - from.Z).Magnitude <= attack.Radius end
	if attack.Kind == "Ritual" then return Vector3.new(point.X - centre.X, 0, point.Z - centre.Z).Magnitude <= attack.Radius end
	if attack.Kind == "PerilousGrab" then return (point - from).Magnitude <= attack.Radius end
	if attack.Kind == "Hurl" then return Vector3.new(point.X - from.X, 0, point.Z - from.Z).Magnitude <= ((attack :: any).Travel or 0) + attack.Radius end
	return false
end
local schedules: { [number]: Schedule } = {}
function Tactics.reset(id: number)
	Attacks.cancel(id, true)
	if Hunt then Hunt.reset(id) end
	if Anselm then Anselm.reset(id) end
	schedules[id] = nil
end
function Tactics.enrage(id: number, inherited: { Types.Attack })
	Attacks.cancel(id)
	local schedule = schedules[id]
	if not schedule then
		schedule = { Next = Characters.Now() + 1, Cursor = 0, FarSince = Characters.Now(), NextClose = Characters.Now() + 3, Extra = {}, Kneeling = false }
		schedules[id] = schedule
	end
	schedule.Extra = inherited; schedule.Next = Characters.Now() + 1
end
-- Encounter handoff: nothing is scheduled to start before control returns at `untilTime`.
function Tactics.hold(id: number, untilTime: number)
	local schedule = schedules[id]
	if not schedule then
		schedule = { Next = untilTime, Cursor = 0, FarSince = untilTime, NextClose = untilTime, Extra = {}, Kneeling = false }
		schedules[id] = schedule
	end
	schedule.Next, schedule.NextClose = math.max(schedule.Next, untilTime), math.max(schedule.NextClose, untilTime)
	schedule.FarSince = math.max(schedule.FarSince, untilTime)
end
-- Everyone has skipped the scene he was held for: what waited for its end (`was`) comes forward.
function Tactics.sooner(id: number, was: number, untilTime: number)
	local schedule = schedules[id]
	if not schedule then return end
	local function at(t: number): number return if t == was then untilTime else t end
	schedule.Next, schedule.NextClose, schedule.FarSince = at(schedule.Next), at(schedule.NextClose), at(schedule.FarSince)
end
-- Whether his own mind chooses for him, and the cut of his weapon it wants now (AnselmMind). AIService throws it.
-- Whether he comes nearer by himself before the fight begins (AIService.StalkBoss).
function Tactics.stalks(boss: World.BossDef, phase: number?): boolean return Anselm ~= nil and Anselm.on(boss, phase) end
-- Whether his fight opens with a walk: no health bar before the cue BossRoused. In the round ring that walk lies before the fight.
function Tactics.quiet(boss: World.BossDef): boolean? return if Tactics.stalks(boss) and not (boss.Arena :: any).Radius then true else nil end
-- How much more stance his mind gives him than his form has by itself.
function Tactics.stance(boss: World.BossDef, phase: number): number return if Anselm ~= nil and Anselm.on(boss, phase) then Anselm.Stance else 1 end
function Tactics.leads(id: number): boolean return Anselm ~= nil and Anselm.leads(id) end
function Tactics.spares(id: number, prey: any): boolean return Anselm ~= nil and Anselm.spares(id, prey) end
function Tactics.cut(id: number): any? return if Anselm then Anselm.cut(id) else nil end
function Tactics.step(id: number, boss: World.BossDef, phase: number, targetId: number, allowed: { [number]: boolean }?, now: number, waits: boolean?): boolean
	local e, target = Characters.GetEntity(id), Characters.GetEntity(targetId)
	if not e then return false end
	if Hunt then
		if Hunt.on(boss) then return Hunt.step(id, boss, phase, allowed, now) end
		Hunt.reset(id) -- the switch went off in the middle of a fight: he does not stay hanging in a leap
	end
	if Anselm then
		if Anselm.on(boss, phase) then return Anselm.step(id, phase, targetId, allowed, now, waits) end
		Anselm.reset(id)
	end
	local schedule = schedules[id]
	if not schedule then
		schedule = { Next = now + 2, Cursor = 0, FarSince = now, NextClose = now, Extra = {}, Kneeling = false }
		schedules[id] = schedule
	end
	if e.Fighter.State == "StanceBroken" and boss.Archetype == "Colossus" then
		if not schedule.Kneeling then
			schedule.Kneeling = true
			Attacks.cancel(id)
			e.Model:SetAttribute("AsuraVisceralTarget", "Head")
			Characters.Cue("BossKneel", id, { duration = 2.5 })
			schedule.StandHip = e.Humanoid.HipHeight
			if e.Model:GetAttribute("AsuraBody") ~= nil then
				-- A sculpt welded to the root would sink its legs into the floor: it keeps its height and bows its head
				-- (BossBones), and the deathblow reaches it from its body's front (BossBodies.deathblowDistance).
				e.Model:SetAttribute("AsuraKneeling", true)
			else
				-- Lower the head into the normal deathblow reach, then restore when posture recovers.
				e.Humanoid.HipHeight = 0
			end
		end
		return true
	elseif schedule.Kneeling then
		schedule.Kneeling = false
		e.Model:SetAttribute("AsuraVisceralTarget", "Ankles")
		e.Model:SetAttribute("AsuraKneeling", nil)
		-- The scaled standing height, not a constant (F11: 6 sank the scale-3 Titan's feet 0.58 studs).
		e.Humanoid.HipHeight = schedule.StandHip or e.Humanoid.HipHeight
	end
	local blink = schedule.Blink
	if blink then
		-- A hit during the gather lands and she still goes; only a knockout or a broken stance keeps her here.
		if e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" then schedule.Blink = nil; return false end
		if now < blink.At then return true end
		schedule.Blink = nil
		local destination = blink.To
		-- ox, oy, oz: where she leaves from, read before the move so the departure mark cannot race the teleport.
		local left = e.Root.Position
		Characters.Cue("BossTeleport", id, { x = destination.X, y = destination.Y, z = destination.Z, ox = left.X, oy = left.Y, oz = left.Z, stage = "arrive" })
		-- She arrives facing the one she fled; CFrame.new(destination) turned her to -Z whatever she faced.
		local face = if target then Vector3.new(target.Root.Position.X, destination.Y, target.Root.Position.Z) else destination
		Characters.Teleport(id, if (face - destination).Magnitude > 0.1 then CFrame.lookAt(destination, face) else CFrame.new(destination))
		Combat.cinematic(e.Fighter, now, 0.4)
		return true
	end
	if Attacks.step(id, now) then schedule.Busy = true; return true end
	if schedule.Busy then
		-- A phase's Rest: free seconds after an attack ends, however it ended, before the next may start. AttackInterval counts from an
		-- attack's start, so a move longer than the interval was followed at once by the next and the boss never walked (the Titan,
		-- 8 Dec 2026). A phase with no Rest keeps the interval alone.
		schedule.Busy, schedule.OutSince, schedule.RestFrom = false, nil, now
		local rest = (boss.Phases[phase] :: any).Rest
		if type(rest) == "number" and rest > 0 then
			schedule.Next, schedule.NextClose = math.max(schedule.Next, now + rest), math.max(schedule.NextClose, now + rest)
		end
	end
	if not target or not allowed or not allowed[targetId] or target.Fighter.State == "KO" or e.Fighter.State ~= "Idle" then return false end
	local rested = schedule.RestFrom
	if rested and now < schedule.Next and now - rested >= TAUNT_CLEAR and Attacks.lastImpact(id) == nil
		and now - (schedule.Taunted or -math.huge) >= TAUNT_GAP then
		schedule.Taunted = now
		Characters.Cue("BossTaunt", id, { boss = boss.Id, phase = phase }) -- phase picks a "Taunt:<n>" voice row (BossVoiceCues)
	end
	local distance = (target.Root.Position - e.Root.Position).Magnitude
	local p = boss.Phases[phase]
	-- Cover a colossus cannot walk into: the foe stands further beyond where he may walk (Motion.clamp) than his fist reaches
	-- (about 4 studs per unit of scale, BossBodies.bonusCap). After OUT_OF_REACH seconds there his next special comes.
	local cover = false
	if (boss :: any).Colossal then
		local tp = target.Root.Position
		local inside = Motion.clamp(id, tp)
		cover = Vector3.new(tp.X - inside.X, 0, tp.Z - inside.Z).Magnitude > 4 * e.Model:GetScale()
		schedule.OutSince = if cover then schedule.OutSince or now else nil
		if cover then schedule.Next = math.min(schedule.Next, (schedule.OutSince :: number) + OUT_OF_REACH) end
	end
	local closer = p.GapCloser
	if distance <= (closer and closer.Range or 40) then schedule.FarSince = now end
	local twin = Motion.partner(e)
	local partnerBusy = twin ~= nil and not Rules.perilousClear(Rules.impact(now, PURSUIT), Attacks.lastImpact(twin.Id))
	if closer and not partnerBusy and now >= schedule.NextClose and Rules.shouldClose(distance, schedule.FarSince, now, closer.Range, closer.Delay) then
		schedule.NextClose = now + closer.Cooldown
		schedule.Next, schedule.WalkFrom = now + 2, nil
		Attacks.start(id, { Id = "Pursuit", Kind = "Leap", Motion = closer.Motion, Windup = PURSUIT, Radius = 18, Damage = 22, Posture = 30, Height = 4,
			-- A gap closer with Depart flies only from Depart to the impact; at most 50 studs/s keeps the bound heavy
			-- (orchestrator 9 Dec). It lands short of a far target and walks the rest; its trigger (closer.Range) is unchanged.
			-- Depart is authored on the 1 s clip, so it stretches with the windup as the client stretches the clip.
			Depart = if closer.Depart then closer.Depart * PURSUIT else nil, Travel = if closer.Depart then 50 * (1 - closer.Depart) else nil }, targetId, allowed, now)
		return true
	end
	-- A cornered oracle marks a destination before shadow-stepping away.
	if boss.Archetype == "Sorcerer" and distance < 16 and now >= schedule.NextClose then
		schedule.NextClose = now + 7
		local away = e.Root.Position - target.Root.Position
		local direction = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
		local destination = Motion.clamp(id, e.Root.Position + direction * 35)
		schedule.Blink = { At = now + BLINK_GATHER, To = destination }
		Characters.StopMoving(id)
		-- The gather names where she will land as tx, ty, tz and when as at. It carries no x, y, z, so a client that does not
		-- read the stage draws its one bloom at her feet, and the arrival cue below keeps today's fields.
		Characters.Cue("BossTeleport", id, { stage = "gather", at = now + BLINK_GATHER, tx = destination.X, ty = destination.Y, tz = destination.Z })
		return true
	end
	if now < schedule.Next then return false end
	local once = p.Once
	if once and not schedule.Once and e.Fighter.ActiveHP <= e.Fighter.MaxHP * once.AtHP
		and (not once.Enraged or e.Model:GetAttribute("AsuraBossEnraged") == true) then
		schedule.Once = true
		schedule.Next = now + (p.AttackInterval or 3)
		schedule.LastMove = once.Move.Id
		local finale = table.clone(once.Move) :: any
		finale.Finale = true -- its warning ends in a white flash FINALE_FLASH before contact, the dodge-through (BossEffects)
		Attacks.start(id, finale, targetId, allowed, now)
		return true
	end
	local order: { Types.Attack } = {}
	schedule.Used = schedule.Used or {} -- move id -> when it last started, for a move's own Cooldown (Drust P2 Shard Volley, 20 Dec)
	for _, list in { p.Attacks or {}, schedule.Extra } do
		for _, move in list do
			local wait = (move :: any).Cooldown
			if not (wait and now - (schedule.Used[move.Id] or -math.huge) < wait) then table.insert(order, move) end
		end
	end
	local mix = p.MixUp
	local moves: { Types.Attack } = {} -- those he may use now, in his order
	if cover then -- only what reaches the foe, with no feint; a thrown stone when he has one (BossAttackCatalog.TitanRock)
		local thrown: { Types.Attack } = {}
		for _, move in order do
			if Tactics.reaches(move, e.Root.Position, target.Root.Position, boss.Arena.Center) then
				table.insert(moves, move)
				if move.Kind == "Hurl" then table.insert(thrown, move) end
			end
		end
		if #thrown > 0 then moves = thrown end
		mix = nil
	else -- MinRange and MaxRange gate a move on the ground distance to the foe; RingRange where his ground is round (the wide lake)
		local ground = Vector3.new(target.Root.Position.X - e.Root.Position.X, 0, target.Root.Position.Z - e.Root.Position.Z).Magnitude
		for _, move in order do
			local gate = move :: any
			if ground >= (gate.MinRange or 0) and ground <= (gate.MaxRange or gate.RingRange and (boss.Arena :: any).Radius and gate.RingRange or math.huge)
				and ground <= (clawReach(e, boss, gate) or math.huge) then table.insert(moves, move) end
		end
	end
	if #moves == 0 then return false end
	if cover then schedule.OutSince = now end
	if mix then -- no fixed order and no fixed beat: a read of the pattern never holds, and every real attack still carries its full warning
		local choice = Rules.mixChoice(mix, schedule.Feinted == true, math.random())
		schedule.Feinted = choice == "Feint"
		if choice ~= "Attack" and not twin then
			Attacks.feint(id, choice, now)
			schedule.Next = now + Rules.FeintMoves[choice].Length + (if choice == "Feint" then 0 else math.random() * 0.4)
			return true
		end
	end
	-- Cursor counts in his whole order, so a move out of range is skipped and the rotation goes on from where it was.
	local cursor = if mix then table.find(order, moves[Rules.pickMove(moves, schedule.LastMove, math.random())]) :: number else 0
	if not mix then
		for step = 1, #order do
			local i = (schedule.Cursor + step - 1) % #order + 1
			local reach = clawReach(e, boss, order[i])
			if reach and not clawReady(e, target, reach) then
				schedule.WalkFrom = schedule.WalkFrom or now
				if now - schedule.WalkFrom < WALK_IN then
					Characters.Face(id, target.Root.Position)
					return false
				end
			elseif table.find(moves, order[i]) then
				cursor = i
				break
			end
		end
	end
	if cursor == 0 then return false end
	-- Twins: one perilous at a time; this one waits (melee goes on) until the partner's last pulse
	-- plus the readable lead (Rules.perilousClear, post-F26 Step 4).
	if twin and not Rules.perilousClear(Rules.impact(now, order[cursor].Windup), Attacks.lastImpact(twin.Id)) then
		schedule.Next = now + 0.2
		return false
	end
	schedule.WalkFrom = nil
	schedule.Cursor = cursor
	schedule.Next = now + (if mix then Rules.mixInterval(p.AttackInterval or 3, mix.Jitter, math.random()) else p.AttackInterval or 3)
	schedule.LastMove = order[cursor].Id
	schedule.Used[order[cursor].Id] = now
	local attack = table.clone(order[schedule.Cursor])
	if e.Model:GetAttribute("AsuraBossEnraged") then
		attack.Element, attack.Damage, attack.Posture = "Lightning+Iron", attack.Damage * 1.2, attack.Posture * 1.2
	end
	Attacks.start(id, attack, targetId, allowed, now)
	return true
end
return Tactics
