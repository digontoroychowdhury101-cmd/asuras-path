--!strict
-- Drust hunts like a great cat (24 Dec 2026). He circles whoever he hunts, nearer with every step, stops dead, and
-- springs. The stillness is the warning. Whoever stands close is clawed or bitten, from in front; then, or struck from his flank or back, he springs away,
-- comes round in the air and pounces from where he lands: whoever only runs at him must meet his leaps too. In his first form
-- he never leaps at anybody beside the sister he guards: he comes in, claws, bites and springs away again, and every circle bends back to her.
-- Once in a while he takes the nearest column and falls on them from there. When his second form begins he goes back and stands over her once; then he
-- leaves her, she shelters nobody any more, and his leaps come in pairs, unless the first is deflected.
-- The blows are BossAttackCatalog.BaizeHunt, struck by BossAttackService; this module only chooses. BossTactics hands him over to it while the Workspace
-- attribute AsuraDrustHunt is on (off: the fight of today, and nothing here runs).
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local World = require(Shared.Shared.WorldDefinitions)
local Overworld = require(Shared.Shared.Overworld)
local Catalog = require(Shared.Shared.BossAttackCatalog)
local WALK = require(Shared.Shared.CombatSettings).Movement.WalkSpeed
local Characters = require(script.Parent.CharacterService)
local Attacks = require(script.Parent.BossAttackService)
local Motion = require(script.Parent.BossMotion)
local Bodies = require(Shared.Shared.BossBodies)
local Hunt = { Switch = "AsuraDrustHunt" }

local FAR, NEAR = 34, 22 -- studs: the circle begins and ends this far from his prey
local LENGTH, APART = { 2, 3.5 }, 0.4 -- seconds a circle lasts, and by how much one differs from the one before it
local REACH, OVER = { 18, 34 }, 50 -- a pounce starts from here to there; the one across her, as his second form begins, from as far as this
local CLOSE = 16 -- whoever is nearer gets an answer at once
local FRONT, SPRING = math.cos(math.rad(60)), math.cos(math.rad(25)) -- he claws what lies in front of him, and springs once he has come round this far
local FLANK = 1.2 -- seconds whoever got round to his flank has of him while he turns to them; then he springs away
local LEASH = 45 -- first form: he circles no further than this from her, or only as far out as he must to reach whoever keeps away; a leap may end beyond it
local SHELTER = 14 -- and springs at nobody within this of her
local AWAY = { Studs = 26, Crouch = 0.15, Time = 0.6, Height = 3, Reach = { 8, 46 }, Once = 1 / 3 } -- the leap out of it starts from Reach[1] to Reach[2]; Once: how often one blow is enough for him
local HELD, HELD_FROM, HELD_ODDS = 0.6, 3, 1 / 3 -- from his third pounce on, one in three stays still this much longer, never two in a row
local GAP = 0.5 -- seconds between two blows at close quarters
-- Blows that run straight into each other: the claw may lead into the bite, in his second form into a second claw first. He stands open only after the last.
local STRING = { Odds = 0.5, Claw = 0.9, Bite = 1.15 } -- how often in his first form, always in his second; and what a blow within a string is warned for (never less than today: test_boss_phase_pieces)
local RUN_ON = 0.2 -- seconds after a leap nobody turned aside he runs on into his claws, in his second form into the bite as well
local SNAP = 0.025 -- this share of his life in one opening, and he snaps back at whoever stays; a deflect holds him open and spares them that
local GREAT = { First = 18, Every = 20 } -- seconds: the great leap from a column, the first of a fight and at most one in so many
local VIGIL = { Studs = 9, Still = 1.5, Speed = 70, Height = 6 } -- he stands this far from her, so long; the way there is one bound
-- His steps round his prey, studs per second in his first and second form (his clips' own paws: Boss rigs). Whoever is further off than RUN he gallops after.
local STALK, OUT, IN, RUN = { 9, 10.4 }, { 1.35, 1.5 }, { 2.4, 2.7 }, 42
local ONTO, ON = math.cos(math.rad(45)), math.cos(math.rad(30)) -- with his path further than ONTO from his nose he turns away from his prey, going slowly ahead, until it lies within ON
local EDGE = 8 -- studs: once he gallops, or comes round for a leap, he goes on with it this far past the distance it began at; or at the edge he would change his step with every tick
local WALL = 6 -- studs his circle may be pulled in, by the wall or by his leash, before he looks for the other way round
local PAIR = { Windup = 1.55, Depart = 1.05, Wait = 1.2 } -- the second leap of a pair: he is standing already, so its stillness is shorter

type Mind = { Act: "Circle" | "Blow" | "Away" | "Vigil", Since: number, Until: number, Length: number, Side: number, Prey: number, Leaps: number, Held: boolean,
	Next: number, Close: number, Then: { any }?, Flank: number?, Leapt: { [number]: number }, Great: number, Phase: number,
	Two: boolean, Again: boolean, Quick: boolean, Alone: boolean, Gait: string?, Studs: number?, Springs: number?, Caught: boolean?, Fast: boolean?, Runs: number?, Life: number?, Snaps: boolean?, Out: boolean?, In: boolean? } -- Two: another leap follows this one; Again: a leap comes now; Quick: it is the second of a pair; Alone: the next one stays single;
	-- Gait, Studs: this tick's step and its speed; Springs: when a spring away lands; Caught: the clip of a leap turned aside may still play
	-- Runs: when he runs on out of a leap; Life: what he had as this blow began; Snaps: the bite that follows is his answer to blows
local minds: { [number]: Mind } = {}
local moves: { [string]: any } = {}
for _, move in (Catalog :: any).BaizeHunt do moves[move.Id] = move end

local function level(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function living(id: number): any?
	local e = Characters.GetEntity(id)
	return if e and e.Model.Parent and not e.Respawning and e.Fighter.State ~= "KO" then e else nil
end
-- Where she lies: the arena's own data, else its centre.
local function sister(boss: World.BossDef): Vector3
	local court = (Overworld :: any).Courts[boss.Id]
	local at = court and court.Sister or { X = 0, Z = 0 }
	return Vector3.new(boss.Arena.Center.X + at.X, 0, boss.Arena.Center.Z + at.Z)
end
function Hunt.on(boss: World.BossDef): boolean
	return boss.Id == "VenerableBaize" and workspace:GetAttribute(Hunt.Switch) == true
end
function Hunt.reset(id: number)
	local m = minds[id]
	if not m then return end
	if m.Act == "Away" or m.Act == "Vigil" then Motion.cancel(id) end -- these two flights are his own; a blow's belong to BossAttackService
	minds[id] = nil
	Characters.SetPace(id, 1)
	local e = Characters.GetEntity(id)
	if e then
		e.Model:SetAttribute("AsuraBossGait", nil)
		e.Model:SetAttribute("AsuraBossClips", nil)
	end
end
-- The clips of a leap run into each other at the server's own times (BossAnimationRules.readSequence); an empty list ends whatever still plays.
local function clips(e: any, ...: { any })
	local list = {}
	for _, c in { ... } do table.insert(list, string.format("%s@%.3f@%.3f@%.3f", c[1], c[2], c[3] or 0, c[4] or 1)) end
	e.Model:SetAttribute("AsuraBossClips", table.concat(list, ";"))
end
local HELD_AT, LOADS, FLIES, LANDS = 0.35, 1.1, 0.55, 0.3 -- seconds: he may stay still this far into Coil; Coil's and Pounce's lengths; his paws are down this far into CoilLanded
local function leapClips(e: any, m: Mind, leave: number, hit: number, now: number)
	local again, still = leave - (LOADS - HELD_AT), nil
	local leap, land = { "Pounce", leave, 0, FLIES / math.max(hit - leave, 0.1) }, { "Catch", hit }
	if m.Springs and now - m.Springs < 0.2 then still = { "CoilLanded", m.Springs, 0 } end -- out of a spring away: the paws have just come down
	local from = if still then m.Springs :: number + LANDS else again - HELD_AT
	if not still and again - now > HELD_AT * 2 + 0.05 then still = { "Coil", math.max(leave - LOADS - HELD, now), 0 }; from = still[2] + HELD_AT end
	if not still then clips(e, { "Coil", leave - LOADS }, leap, land)
	elseif again - from < 0.05 then clips(e, still, leap, land)
	else clips(e, still, { "Freeze", from }, { "Coil", again, HELD_AT }, leap, land) end
end

local function circle(m: Mind, now: number)
	local length = LENGTH[1] + math.random() * (LENGTH[2] - LENGTH[1])
	if math.abs(length - m.Length) < APART then length = if m.Length + APART <= LENGTH[2] then m.Length + APART else m.Length - APART end
	m.Act, m.Since, m.Until, m.Length, m.Side, m.Close = "Circle", now, now + length, length, -m.Side, 0
	m.Fast, m.Out, m.In = false, false, false
end
-- The way to a point: round the columns, not into them (AIService.moveTo does the same for every other walk of his), and never past his arena.
local function onto(id: number, e: any, boss: World.BossDef, to: Vector3): Vector3
	local hull = Bodies.hullFor(e.Model, boss.Archetype)
	local at = e.Root.Position
	to = Motion.clamp(id, Vector3.new(to.X, at.Y, to.Z))
	local x, z = Bodies.steer(at.X, at.Z, to.X, to.Z, Bodies.pillars(boss), if hull then Bodies.clearance(hull, e.Model:GetScale()) else 4)
	return Vector3.new(x, at.Y, z)
end
-- On his own feet again: what is left of a list ends, but not before his paws have come down out of a spring.
local function landed(e: any, m: Mind, now: number): boolean
	if m.Springs and now < m.Springs + LANDS then return false end
	clips(e)
	return true
end
local function go(id: number, e: any, m: Mind, to: Vector3, now: number)
	if landed(e, m, now) then Characters.MoveTo(id, to) else Characters.StopMoving(id) end
end
local function blow(id: number, m: Mind, move: any, prey: any, allowed: { [number]: boolean }, now: number)
	m.Act, m.Next = "Blow", now
	Attacks.start(id, move, prey.Id, allowed, now)
	local e, hit = Characters.GetEntity(id), Attacks.lastImpact(id)
	m.Caught = move.Id == "Pounce" and hit ~= nil
	m.Runs = if m.Caught and m.Then then (hit :: number) + RUN_ON else nil
	if not e then return end
	m.Life = e.Fighter.ActiveHP
	local seen = Characters.Now(true)
	if m.Caught then leapClips(e, m, seen + move.Depart * (hit :: number - seen) / move.Windup, hit :: number, now) else clips(e) end
end
-- Back out of reach in one bound, off to a side, round in the air to whoever he fled: the landing furthest from them of a few, and not away from `home`.
local function spring(id: number, e: any, m: Mind, from: any, home: Vector3?, now: number)
	local at, foe = e.Root.Position, from.Root.Position
	local back = level(at - foe)
	back = if back.Magnitude > 0.1 then back.Unit else -level(e.Root.CFrame.LookVector).Unit
	local best, far = at, -math.huge
	for _, turn in { 35, -35, 80, -80, 125, -125 } do
		local angle = math.rad(turn * m.Side)
		local way = Vector3.new(back.X * math.cos(angle) - back.Z * math.sin(angle), 0, back.X * math.sin(angle) + back.Z * math.cos(angle))
		local to = Motion.clamp(id, at + way * AWAY.Studs)
		local d = level(to - foe).Magnitude - (if home then math.max(0, level(to - home).Magnitude - LEASH) else 0)
		if d > far + 2 then best, far = to, d end
	end
	local look = level(e.Root.CFrame.LookVector)
	m.Act, m.Until = "Away", now + AWAY.Time
	Characters.SetGuard(id, false)
	Motion.begin(id, "Lunge", best, now, m.Until, AWAY.Height, level(foe - best), now + AWAY.Crouch)
	Motion.plant(id, look)
	m.Springs = m.Until
	clips(e, { "SpringAway", now }, { "CoilLanded", m.Until })
end
-- One bound back to her, and he stands over her, looking across her at his prey: no blow, and whoever wants to strikes him now.
local function vigil(id: number, e: any, m: Mind, home: Vector3, prey: any, now: number)
	local at = e.Root.Position
	local out = level(home - prey.Root.Position)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	local to = Vector3.new(home.X, at.Y, home.Z) + out * VIGIL.Studs
	local way = level(to - at).Magnitude
	local time = AWAY.Crouch + math.max(way / VIGIL.Speed, 0.45)
	m.Act, m.Until, m.Then = "Vigil", now + time + VIGIL.Still, nil
	m.Two, m.Again, m.Quick, m.Alone = false, false, false, true
	Characters.SetGuard(id, false)
	Motion.begin(id, "Lunge", to, now, now + time, VIGIL.Height + way / 14, -out, now + AWAY.Crouch)
	Motion.plant(id, level(e.Root.CFrame.LookVector))
	clips(e, { "SpringAway", now }, { "SpringAway", now + AWAY.Crouch, AWAY.Crouch, (AWAY.Time - AWAY.Crouch) / (time - AWAY.Crouch) }, { "Vigil", now + time })
end

local function think(id: number, boss: World.BossDef, phase: number, allowed: { [number]: boolean }?, now: number): boolean
	local e = Characters.GetEntity(id)
	if not e then return false end
	local m = minds[id]
	if not m then -- a change of form wipes his memory (AIService.beginTransition): with Phase 1 a new one still sees the change, and he goes back to her
		m = { Act = "Circle", Since = now, Until = now + 3, Length = 3, Side = 1, Prey = 0, Leaps = 0, Held = false, Next = now, Close = 0, Leapt = {},
			Great = now + GREAT.First, Phase = 1, Two = false, Again = false, Quick = false, Alone = false } :: Mind
		minds[id] = m
	end
	m.Gait, m.Studs = nil, nil
	if m.Act == "Blow" and allowed then -- his follow-through ends early: he runs on out of his leap, or snaps back at whoever strikes on and on
		local runs = m.Runs ~= nil and now >= m.Runs
		local snaps = (not m.Then or #m.Then == 0) and m.Life ~= nil and m.Life - e.Fighter.ActiveHP >= SNAP * e.Fighter.MaxHP
		if runs or snaps then
			for target in allowed do
				local victim = living(target)
				if victim and level(victim.Root.Position - e.Root.Position).Magnitude <= CLOSE and Attacks.runOn(id) then
					if not runs then
						local bite = table.clone(moves.RidgeMaw)
						bite.Windup = STRING.Bite
						m.Then, m.Snaps = { bite }, true
					end
					break
				end
			end
		end
	end
	if Attacks.step(id, now) then
		if m.Caught and m.Act == "Blow" and Attacks.turnedAside(id) then
			m.Caught = false
			clips(e, { "Caught", now })
		end
		return true
	end
	if e.Fighter.State ~= "Idle" or not allowed then
		if m.Act == "Away" or m.Act == "Vigil" then Motion.cancel(id) end
		if m.Act ~= "Circle" then circle(m, now) end
		clips(e)
		m.Then, m.Two, m.Again, m.Quick = nil, false, false, false
		return false
	end
	if m.Act == "Away" or m.Act == "Vigil" then
		Characters.StopMoving(id)
		Motion.step(id, now)
		if now < m.Until then return true end
		local leap = m.Again or m.Act == "Vigil" -- and his first in this form, alone, beside her too
		circle(m, now)
		if leap then m.Until, m.Side = now, -m.Side end -- no circle comes of it: the next one goes the other way round
	end
	-- His prey: whoever he has sprung at least lately, and in between the same one. The nearest is answered first, whoever it is.
	local at, near, close = e.Root.Position, nil :: any, math.huge
	local prey = if allowed[m.Prey] then living(m.Prey) else nil
	for target in allowed do
		local victim = living(target)
		if not victim then continue end
		local d = level(victim.Root.Position - at).Magnitude
		if d < close then near, close = victim, d end
		if not prey then prey = victim end
	end
	if not near or not prey then
		clips(e)
		return false
	end
	m.Prey = prey.Id
	local home = sister(boss)
	if phase ~= m.Phase then
		m.Phase = phase
		vigil(id, e, m, home, prey, now)
		return true
	end
	local look = level(e.Root.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local function ahead(victim: any): number
		local to = level(victim.Root.Position - at)
		return if to.Magnitude < 0.1 then 1 else look:Dot(to.Unit)
	end
	local ties = if phase == 1 then home else nil -- in his second form she holds him no more
	local function turns(hunted: number) -- the next leap is for whoever has been spared the longest
		m.Prey, m.Leapt[hunted] = hunted, now
		for target in allowed :: any do
			if living(target) and (m.Leapt[target] or -math.huge) < (m.Leapt[m.Prey] or -math.huge) then m.Prey = target end
		end
	end
	local function sheltered(victim: any): boolean return phase == 1 and level(victim.Root.Position - home).Magnitude < SHELTER end

	if m.Act == "Blow" then -- it is over, however it ended
		local follow = if m.Then then table.remove(m.Then, 1) else nil
		m.Next = now + GAP
		if follow and close <= CLOSE and not Attacks.turnedAside(id) then
			blow(id, m, follow, near, allowed, now)
			if m.Snaps then m.Snaps, m.Life = false, nil end -- never twice running
			return true
		end
		m.Then = nil
		m.Quick, m.Two = m.Two and not Attacks.turnedAside(id), false -- the second of a pair, unless they turned him aside
		if m.Quick or (close <= CLOSE and (m.Close >= 2 or (m.Close == 1 and math.random() < AWAY.Once))) then
			m.Again = true
			spring(id, e, m, near, ties, now)
			if sheltered(near) then turns(near.Id) end -- a visit at her side counts as a leap: nobody keeps him there while the others wait
			return true
		end
		local count = m.Close
		clips(e)
		circle(m, now)
		m.Close = count
	end
	if m.Again and now > m.Since + PAIR.Wait then -- they are out of reach: he circles
		m.Again, m.Quick = false, false
	end
	if close > CLOSE then m.Flank = nil end
	if close <= CLOSE and now >= m.Next and not m.Again then
		local shape = Bodies.shapeFor(e.Model, boss.Archetype)
		local muzzle = if shape then Bodies.front(shape, e.Model:GetScale()) else 8
		local beside = sheltered(near)
		if ahead(near) >= FRONT then
			local bite = m.Close == 1 and close <= muzzle + moves.RidgeMaw.Front
			local move = if bite then moves.RidgeMaw else moves.FeralClaws
			if close <= muzzle + move.Front then
				m.Close += 1
				m.Flank = nil
				if not bite and (beside or phase ~= 1 or math.random() < STRING.Odds) then
					move = table.clone(move)
					move.Recovery = nil
					local last = table.clone(moves.RidgeMaw)
					last.Windup = STRING.Bite
					m.Then, m.Close = { last }, 2
					if phase ~= 1 then
						local second = table.clone(move)
						second.Windup = STRING.Claw
						table.insert(m.Then :: { any }, 1, second)
					end
				end
				blow(id, m, move, near, allowed, now)
				return true
			end
		elseif not beside and now > (m.Flank or now) + FLANK then
			m.Again, m.Flank = true, nil
			spring(id, e, m, near, ties, now)
			return true
		else m.Flank = m.Flank or now end
		if beside or m.Flank then -- he comes round to them, and in
			local to = level(near.Root.Position - at)
			if ahead(near) >= FRONT then
				go(id, e, m, onto(id, e, boss, near.Root.Position - to.Unit * (muzzle + 2)), now)
			else
				landed(e, m, now)
				Characters.StopMoving(id)
			end
			Characters.Face(id, near.Root.Position)
			return true
		end
	end
	local out = level(at - prey.Root.Position)
	local distance = out.Magnitude
	if sheltered(prey) and m.Again then -- no leap at her side: he keeps off for one circle, so that she is rest and no free blows
		m.Again, m.Until = false, now + m.Length
	elseif sheltered(prey) and now >= m.Until then
		go(id, e, m, onto(id, e, boss, prey.Root.Position + (if distance > 0.1 then out.Unit else -look) * 10), now)
		return true
	end
	if now >= m.Until and now >= m.Great and not m.Quick and not m.Alone and Motion.canPerch(id, prey.Root.Position, moves.MeteorPounce.Climb) then
		m.Great = now + GREAT.Every
		m.Close, m.Again = 0, false
		blow(id, m, moves.MeteorPounce, prey, allowed, now)
		return true
	end
	local function slow(gait: string, speed: { number }, to: Vector3) -- a few steps ahead while he turns that way
		m.Gait, m.Studs = gait .. (if m.Side > 0 then "Left" else "Right"), speed[phase] or speed[#speed]
		landed(e, m, now)
		Characters.MoveTo(id, Motion.clamp(id, at + look * 4))
		Characters.Face(id, to)
	end
	local reach = if m.Again then AWAY.Reach else REACH
	local furthest = if m.Alone then OVER else reach[2]
	local ready = now >= m.Until and distance >= reach[1]
	m.In = ready and distance <= furthest + (if m.In then EDGE else 0) and ahead(prey) < SPRING
	if m.In then -- he stops and comes round: the stillness has begun
		slow("TurnIn", IN, prey.Root.Position)
		return true
	end
	if ready and distance <= furthest then
		local move = table.clone(moves.Pounce)
		if m.Quick then
			move.Windup, move.Depart = PAIR.Windup, PAIR.Depart
		else
			m.Leaps += 1
			m.Held = not m.Held and m.Leaps >= HELD_FROM and math.random() < HELD_ODDS
			if m.Held then move.Windup += HELD; move.Depart += HELD; move.Held = HELD end
		end
		m.Two = phase ~= 1 and not m.Quick and not m.Alone
		m.Again, m.Quick, m.Alone = false, false, false
		if phase == 1 then move.Spare = { X = home.X, Z = home.Z, Radius = SHELTER + move.Radius } end -- the whole mark stays outside her place
		m.Close = 0
		local claw = table.clone(moves.FeralClaws)
		m.Then = { claw }
		if phase ~= 1 then
			claw.Recovery = nil
			local last = table.clone(moves.RidgeMaw)
			last.Windup = STRING.Bite
			table.insert(m.Then :: { any }, last)
		end
		blow(id, m, move, prey, allowed, now)
		turns(prey.Id)
		return true
	end
	-- The circle: a point of its ring a little ahead of him, drawn in from FAR to NEAR; with nobody near enough, the way between them and her.
	local ring = FAR + (NEAR - FAR) * math.clamp((now - m.Since) / m.Length, 0, 1)
	local ran = m.Fast
	m.Fast = distance > (if ran then RUN - EDGE else RUN)
	if ran and not m.Fast then m.Side = if look.X * out.Z - look.Z * out.X < 0 then 1 else -1 end -- out of the gallop he goes round on the side he already leans to
	local most = if phase == 1 then math.max(LEASH, level(prey.Root.Position - home).Magnitude - (FAR + NEAR) / 2) else math.huge
	local function round(side: number): (Vector3, number) -- the point, and how far his leash and the wall pull it in
		local angle = math.atan2(out.Z, out.X) + side * 10 / math.max(distance, 10)
		local to = prey.Root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring
		local tie = level(to - home)
		local held = Motion.clamp(id, if tie.Magnitude > most then home + tie.Unit * most else to)
		return held, level(held - to).Magnitude
	end
	local goal, pulled = round(m.Side)
	if pulled > WALL then -- no room that way: he turns and goes round the other side, if there is more of it there
		local other, less = round(-m.Side)
		if less < pulled - WALL then goal, m.Side = other, -m.Side end
	end
	goal = onto(id, e, boss, goal) -- where a wall or a column bends his way he turns along it once, not out and back again
	if not m.Fast then
		local way = level(goal - at)
		m.Out = way.Magnitude > 0.1 and look:Dot(way.Unit) < (if m.Out then ON else ONTO)
		if m.Out then
			slow("TurnOut", OUT, goal)
			return true
		end
		m.Gait, m.Studs = "Stalk" .. (if m.Side > 0 then "Left" else "Right"), STALK[phase] or STALK[#STALK]
	end
	go(id, e, m, goal, now)
	return true
end
-- True while he is his own master; false hands him back to the ordinary mind (no prey, a stun, a broken stance).
function Hunt.step(id: number, boss: World.BossDef, phase: number, allowed: { [number]: boolean }?, now: number): boolean
	local mine = think(id, boss, phase, allowed, now)
	local m, e = minds[id], Characters.GetEntity(id)
	if m and e then
		local gait = if mine then m.Gait else nil
		Characters.SetPace(id, if gait then (m.Studs :: number) / WALK else 1)
		if e.Model:GetAttribute("AsuraBossGait") ~= gait then e.Model:SetAttribute("AsuraBossGait", gait) end
	end
	return mine
end
return Hunt
