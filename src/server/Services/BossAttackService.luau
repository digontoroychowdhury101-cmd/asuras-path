--!strict
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Types = require(Shared.Shared.BossTypes)
local World = require(Shared.Shared.WorldDefinitions)
local Rules = require(Shared.Shared.BossEncounterRules)
local Characters = require(script.Parent.CharacterService)
local Motion = require(script.Parent.BossMotion)
local Bodies = require(Shared.Shared.BossBodies)
local Hazards = require(script.Parent.BossHazards)
local Handoff = require(script.Parent.EncounterHandoff)
local Catalog = require(Shared.Shared.BossAttackCatalog)
local Service = {}
type WyrmMove = typeof(Catalog.Wyrm[1])
local wyrmMoves: { [string]: WyrmMove } = {}
-- An offline suite may load this service without the catalog; then no move is the Wyrm's.
local attackLists = (Catalog :: any) or {}
for _, attack in attackLists.Wyrm or {} do wyrmMoves[attack.Id] = attack end
type WyrmAttack = {
	Move: WyrmMove, Stage: number, Forward: Vector3, Floor: number, Stand: number,
	Points: { Vector3 }, Hit: { [number]: boolean }, Sweep: number, Ends: number?,
	Departure: number?, ProtectedUntil: number?, PriorProtection: number?, Gusts: { Attachment },
}
type Active = { Attack: Types.Attack, Impact: number, Origin: Vector3, Aim: Vector3, Target: number,
	Allowed: { [number]: boolean }?, Hazard: Hazards.Hazard?, Pulse: number, LastWave: number?, Wyrm: WyrmAttack?, Started: number?,
	Release: number?, Pillar: boolean?, -- a Hurl: when he lets go (nil once he has), and whether a pillar took the stone
	BrakeUntil: number?, -- a moving StopRamp body's lead-in brake: StopMoving waits until then
	From: Vector3?, -- a lunge's lane hurts from here on, by his feet where he lands, and a later thrust from where he stands
	Ahead: number?, -- a Front move with its switch on: studs from his root to the front of his body, where the blow is centred
	Ground: number?, -- the height his marks are drawn at: a court's stone lies over the height his blows are measured from
	Open: number? } -- the strike is spent and he stands in its follow-through until then (a move's Recovery)
local active: { [number]: Active } = {}
-- A move with Hold lets go of its boss that many seconds after it started, while its hazard runs on: the Titan's rings travel for
-- nine seconds and his clip lasts under four. Only a move that sets Hold changes. A released hazard is not ended by the next attack
-- or by a flinch; it ends, as a held one does, with his stance break, deathblow, KO or the fight's reset (Service.cancel).
type Released = { Hazard: Hazards.Hazard, Move: string, LastWave: number?, Last: number }
local released: { [number]: { Released } } = {}
-- Clients queue a later ring for each extra Repeat; BossEffects draws Breath, Gravity, Ritual and a frost Leap as one shape instead,
-- and a Pattern as its own parts (their Delays, not Repeats, time it).
local function queuesWaves(a: Types.Attack): boolean
	return (a.Repeats or 1) > 1 and a.Kind ~= "Breath" and a.Kind ~= "Gravity" and a.Kind ~= "Ritual" and a.Kind ~= "Pattern"
		and not (a.Kind == "Leap" and a.Element == "Frost")
end
-- A Firm move (Hester's spells; Combat's yes, 24 Dec 2026): while it is warned a single blow no longer stops it. A broken stance, a finisher, a
-- spell that interrupts (the palm) and the fight's end still do. Combat reads fighter.Firm only where a blow is weighed against poise, so her stance
-- breaks as easily as ever. It is worked out anew from the move and the clock, so nothing can leave it on. AsuraFirm tells the clients to show it.
local FIRM = 0.9 -- CombatSettings.Poise.HeavyThreshold
local function brace(id: number, current: Active?, now: number)
	local e = Characters.GetEntity(id)
	if not e then return end
	local firm = current ~= nil and now < current.Impact
	local fighter = e.Fighter :: any
	fighter.Firm = if firm then FIRM else nil
	e.Model:SetAttribute("AsuraFirm", if firm then true else nil)
end
-- Ends the attack in progress and nothing else: hazards already released keep running. `spent`: it ran its course. Cut short, its marks go too.
local function finish(id: number, spent: boolean?)
	local current = active[id]
	active[id] = nil
	if current and (current.Attack :: any).Firm then brace(id, nil, 0) end
	Motion.cancel(id)
	local e = Characters.GetEntity(id)
	if e then e.Model:SetAttribute("AsuraBossAttack", nil) end
	local wyrm = current and current.Wyrm
	if wyrm then
		if e and wyrm.ProtectedUntil and e.Fighter.InvulnerableUntil == wyrm.ProtectedUntil then
			e.Fighter.InvulnerableUntil = wyrm.PriorProtection or -math.huge
		end
		for _, gust in wyrm.Gusts do gust:Destroy() end
		if not wyrm.Ends or Characters.Now() < wyrm.Ends then
			if e then e.Model:SetAttribute("AsuraTelegraph", nil) end
			Characters.Cue("BossHazardCancel", id, { move = wyrm.Move.Id, boss = "AzureWyrm" })
		end
	end
	-- What clients still show or have queued for an attack that stopped early is retracted once: rings, a lane, a floor on fire (24 Dec 2026).
	-- Never while a hazard he released still runs: a client takes back all that is his, and those rings go on hurting.
	if current and not wyrm and not released[id] and (current.Attack.Kind :: any) ~= "Feint" and (not spent or current.LastWave and Characters.Now() < current.LastWave) then
		Characters.Cue("BossHazardCancel", id, { move = current.Attack.Id, boss = if e then e.Model:GetAttribute("AsuraEncounter") else nil })
	end
end
-- The last blow is spent. A move with Recovery holds him in its follow-through, unable to guard, deflect or swing, for that many
-- seconds from the blow: the opening the right answer earns (Anselm, 23 Dec 2026). Without it he is free at once, as he always was.
local function spent(id: number, current: Active, now: number)
	local a = current.Attack
	local free = current.Impact + Rules.pulseOffset(a, Rules.pulseCount(a) - 1) + ((a :: any).Recovery or 0)
	if now < free then current.Open = free else finish(id, true) end
end
local function dropReleased(id: number)
	local list = released[id]
	if not list then return end
	released[id] = nil
	local e = Characters.GetEntity(id)
	for _, r in list do
		if r.LastWave and Characters.Now() < r.LastWave then
			Characters.Cue("BossHazardCancel", id, { move = r.Move, boss = if e then e.Model:GetAttribute("AsuraEncounter") else nil })
		end
	end
end
-- Everything of his stops: the attack in progress and any hazard a Hold released.
function Service.cancel(id: number)
	dropReleased(id) -- first: while one still runs, finish leaves his marks alone
	finish(id)
end
-- The floor a boss fights on: its warnings are drawn there, and a hazard measures a player's height from it.
-- Shen's lake and a court (expansion M4-01) stand at the spawn's height, and the old arenas at Y 0. A boss on a reserved
-- site (Inactive: the Titan's hall floor is at Y 154, Baize's slab at 376) is measured where he stands, because a site's
-- spawn sits 2 to 5 studs over its floor. Before this his rings were drawn at Y 0, under the hall, and his waves and ritual
-- read every player as 150 studs in the air and never hit (Studio c19, 9 Dec 2026). The first standing measure is kept
-- for the fight; in the air, anchored or perched (more than 8 studs from the spawn's guess) the guess stands in.
local SITE_FLOOR_SLACK = 8
-- A court's stone floor (BossArenas.FloorLift) lies this far over that height. Its marks are drawn on the stone: until 24 Dec 2026 every ring and
-- lane of the Twins and of Hester lay one stud under it, and only the banner warned. The heights that hurt stay as they are.
local COURT_STONE = 1
local function ground(current: Active): number return current.Ground or current.Origin.Y - 3 end
local siteFloors: { [number]: { Boss: string, Y: number } } = {}
local function fightFloor(id: number, e: any, boss: World.BossDef?, gate: any): number
	if not boss then return 0 end
	if gate and (gate.Summons or gate.Court) then return boss.Spawn.Y - 3 end
	if not boss.Inactive then return 0 end
	local known = siteFloors[id]
	if known and known.Boss == boss.Id then return known.Y end
	local guess = boss.Spawn.Y - 3
	local root, humanoid = e.Root, e.Humanoid
	local ground = humanoid and humanoid.FloorMaterial
	if not root.Size or root.Anchored or not ground or ground.Name == "Air" then return guess end
	local measured = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
	if math.abs(measured - guess) > SITE_FLOOR_SLACK then return guess end
	siteFloors[id] = { Boss = boss.Id, Y = measured }
	return measured
end
-- Where a thrown stone lands when aimed at `point`: no farther than `travel` from his floor point, and never pulled into his
-- walking box (BossMotion.clamp), so it reaches cover he cannot walk to.
local function throwAim(origin: Vector3, point: Vector3, travel: number): Vector3
	local offset = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
	if offset.Magnitude > travel then offset = offset.Unit * travel end
	return origin + offset
end
local PILLAR_BURST = 8
local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end
-- strike() measures these from his own feet, not from the foe: `cx`, `cz` in the warning say where he will stand, `yaw` and `arc`
-- the part of the circle a cut covers, so BossEffects marks the ground that is really hit (24 Dec 2026; the shockwaves' rule of 11 Dec).
local AROUND = table.freeze({ PerilousSweep = true, PerilousCut = true, PerilousGrab = true })
local function direction(vector: Vector3, fallback: Vector3): Vector3
	local horizontal = flat(vector)
	return if horizontal.Magnitude > 0.01 then horizontal.Unit else fallback
end
-- Where a lunge's lane begins: LANE studs ahead of his feet, since the lane is that wide round its line, and never quite at the mark, so it
-- keeps a direction.
local LANE = 5
local function from(feet: Vector3, aim: Vector3): Vector3
	local on = flat(aim - feet)
	return if on.Magnitude > 0.2 then feet + on.Unit * math.min(LANE, on.Magnitude - 0.1) else aim
end
-- Pure: how far (studs, at most `gust`) a push along unit (dx, dz) from offset (x, z) can carry a fighter before it meets the
-- edge of a box of half sizes (hx, hz) centred on the origin. 0 when the fighter already stands at or past that edge.
local function gustReach(x: number, z: number, dx: number, dz: number, hx: number, hz: number, gust: number): number
	local reach = gust
	if dx > 1e-6 then reach = math.min(reach, (hx - x) / dx) elseif dx < -1e-6 then reach = math.min(reach, (-hx - x) / dx) end
	if dz > 1e-6 then reach = math.min(reach, (hz - z) / dz) elseif dz < -1e-6 then reach = math.min(reach, (-hz - z) / dz) end
	return math.max(0, reach)
end
local function rotate(vector: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(vector.X * c - vector.Z * s, 0, vector.X * s + vector.Z * c)
end
local function wyrmCue(id: number, name: string, current: Active, w: WyrmAttack, point: Vector3, when: number, stage: string?)
	local a = w.Move
	Characters.Cue(name, id, { move = a.Id, kind = a.Kind, element = a.Element, stage = stage,
		class = Rules.warning(a.Kind), counter = select(2, Rules.classify(a.Kind)), target = current.Target,
		impact = when, start = when, radius = a.Radius, duration = a.Duration, arc = a.Arc, width = a.HalfWidth,
		x = point.X, y = w.Floor, z = point.Z, fx = w.Forward.X, fz = w.Forward.Z,
		ox = current.Origin.X, oy = current.Origin.Y, oz = current.Origin.Z, height = a.OrbitHeight, gust = a.Gust })
end
local function wyrmTell(id: number, e: any, current: Active, w: WyrmAttack, point: Vector3, impact: number, stage: string?)
	e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", Rules.warning(w.Move.Kind), w.Move.Id, impact))
	wyrmCue(id, "Telegraph", current, w, point, impact, stage)
end
local function markThunder(id: number, e: any, current: Active, w: WyrmAttack, center: Vector3)
	local aim = current.Aim
	table.insert(w.Points, aim)
	local inward = direction(center - aim, Vector3.zAxis)
	for _, spread in { 32, 56 } do
		for i = 0, 11 do
			if #w.Points >= (w.Move.Count or 7) then break end
			local point = Motion.clamp(id, aim + rotate(inward, i * math.pi / 6) * spread)
			local clear = true
			for _, marked in w.Points do
				if (marked - point).Magnitude < w.Move.Radius * 2 then clear = false; break end
			end
			if clear then table.insert(w.Points, point) end
		end
	end
	for i, point in w.Points do
		local impact = current.Impact + (i - 1) * (w.Move.Interval or 0)
		if i == 1 then wyrmTell(id, e, current, w, point, impact, "mark")
		else wyrmCue(id, "BossHazard", current, w, point, impact, "mark") end
	end
end
local function startWyrm(id: number, e: any, victim: any, current: Active, a: WyrmMove, boss: World.BossDef, now: number)
	local floor = boss.Spawn.Y - 3
	local root = e.Root.Position
	local forward = direction(victim.Root.Position - root, e.Root.CFrame.LookVector)
	local w: WyrmAttack = { Move = a, Stage = 0, Forward = forward, Floor = floor,
		Stand = floor + 1 + e.Humanoid.HipHeight + e.Root.Size.Y / 2, Points = {}, Hit = {}, Sweep = -1, Gusts = {} }
	current.Wyrm = w
	current.Origin = root
	current.Aim = Motion.clamp(id, Vector3.new(victim.Root.Position.X, floor, victim.Root.Position.Z))
	Characters.StopMoving(id)
	Characters.SetGuard(id, false)
	e.Model:SetAttribute("AsuraBossAttack", if a.Id == "WingSweep" then "WingSweep" else a.Kind)
	local arena = boss.Arena
	local center = Vector3.new(arena.Center.X, floor, arena.Center.Z)
	if a.Id == "Orbit" then
		local radius = math.min(a.OrbitRadius or 200, math.min(arena.Size.X, arena.Size.Z) / 2)
		current.Impact = Motion.orbit(id, center + Vector3.yAxis * (a.OrbitHeight or 50), radius, a.Laps or 1, a.Speed or 60, now, a.Crouch)
		-- The lap has no warning of its own: this is its start and end, for the wake a client draws along the circle.
		-- It names no stage, so the staged-cue route to WyrmEffects leaves it alone until something draws it.
		Characters.Cue("BossOrbit", id, { move = a.Id, start = now, finish = current.Impact, radius = radius,
			height = a.OrbitHeight or 50, laps = a.Laps or 1, speed = a.Speed or 60, x = center.X, y = floor, z = center.Z })
	elseif a.Id == "StormVanish" then
		w.Departure = now + (a.Duration or 1.2)
		current.Impact = math.max(current.Impact, w.Departure + a.Windup)
		local outward = direction(current.Aim - center, direction(center - root, Vector3.zAxis))
		local left, right = rotate(outward, math.pi / 4), rotate(outward, -math.pi / 4)
		local side = if left:Dot(root - center) < right:Dot(root - center) then left else right
		current.Aim = Motion.clamp(id, center + side * a.Radius)
		local rise = Vector3.new(root.X, floor + (a.OrbitHeight or 52), root.Z)
		Motion.begin(id, "Aerial", rise, now, w.Departure, 0, forward, now + (a.Crouch or 0))
		Motion.turn(id)
		wyrmCue(id, "BossTeleport", current, w, root, current.Impact, "depart")
	elseif a.Id == "DescendingThunder" then
		markThunder(id, e, current, w, center)
	elseif a.Id == "HeavenlyBreathRun" then
		local hover = Vector3.new(root.X, floor + (a.OrbitHeight or 30), root.Z)
		current.Origin = hover
		Motion.begin(id, "Aerial", hover, now, current.Impact, a.AerialHeight, rotate(forward, -math.rad(a.Arc or 100) / 2), now + (a.Crouch or 0))
		Motion.turn(id)
		wyrmTell(id, e, current, w, hover, current.Impact, "mark")
	else
		-- He comes round on the floor through the windup. Face turned him up to 55 degrees in one frame and then stopped, and the
		-- wing sweep's 3-stud hop hung his planted paws in the air (23 Dec 2026).
		Motion.begin(id, "Aerial", root, now, current.Impact, 0, forward)
		Motion.turn(id)
		wyrmTell(id, e, current, w, root, current.Impact, "mark")
	end
end
function Service.start(id: number, attack: Types.Attack, target: number, allowed: { [number]: boolean }?, now: number)
	finish(id)
	local e, victim = Characters.GetEntity(id), Characters.GetEntity(target)
	if not e or not victim or not allowed or not allowed[target] then return end
	local encounter = e.Model:GetAttribute("AsuraEncounter")
	-- No impact inside an encounter handoff: the windup stretches to the readable lead (#16).
	local impact = Rules.impact(now, attack.Windup)
	if type(encounter) == "string" then impact = Handoff.defer(encounter, impact) end
	local boss = if type(encounter) == "string" then World.Bosses[encounter] else nil
	local wyrm = if encounter == "AzureWyrm" then wyrmMoves[attack.Id] else nil
	if boss and wyrm then
		local current: Active = { Attack = attack, Impact = impact, Origin = e.Root.Position, Aim = victim.Root.Position,
			Target = target, Allowed = allowed, Pulse = 0 }
		active[id] = current
		startWyrm(id, e, victim, current, wyrm, boss, now)
		return
	end
	local gate = if boss then World.FogGates[boss.FogGate] else nil
	local rootY = fightFloor(id, e, boss, gate) + 3
	-- A moving StopRamp body brakes through the windup's first StopRamp seconds (his stop step); everything is cast from where the
	-- brake ends, fixed now, so the warning stands where he will from the first frame. Standing, or no StopRamp: from his feet.
	local brake = if (e :: any).StopRamp then Motion.brakeEnd(id, victim.Root.Position) else nil
	local brakeUntil = if brake then now + (e :: any).StopRamp else nil
	local stand = brake or e.Root.Position
	local origin = Vector3.new(stand.X, rootY, stand.Z)
	local aim = Motion.clamp(id, Vector3.new(victim.Root.Position.X, e.Root.Position.Y, victim.Root.Position.Z))
	-- A charge reaches its listed distance and no farther (expansion R-01): the marked lane, the strike and the body all stop there.
	-- A bound with Travel (the Twins' Pursuit leap) lands short of a far target and walks the rest; its hit centres on the
	-- capped aim, where the body lands.
	local limit = if attack.Kind == "ShieldCharge" then attack.Radius else (attack :: any).Travel
	-- A running charge (Run): the bound still covers no more than Radius; the run before it adds Run studs of reach.
	local run = if attack.Kind == "ShieldCharge" and attack.Depart then (attack :: any).Run else nil
	-- Only a body whose own running clip is in the game runs. Voss borrows Iron Charge on the oath and has none, so he keeps the planted one.
	if run and not e.Model:GetAttribute("AsuraBossAnimation_" .. tostring(e.Model:GetAttribute("AsuraLookKey")) .. "_P1_" .. attack.Id .. "Run") then run = nil end
	if limit and run then limit += run end
	if limit then
		local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
		if flat.Magnitude > limit then aim = Vector3.new(origin.X, aim.Y, origin.Z) + flat.Unit * limit end
	end
	-- A thrown stone: the windup ends at his release, which his clip and the warning time; it lands Flight seconds later.
	local release = if attack.Kind == "Hurl" then impact else nil
	if release then
		aim = throwAim(origin, victim.Root.Position, limit or attack.Radius)
		impact = release + ((attack :: any).Flight or 1)
	end
	-- A pillar pounce to a far landing dives for longer (BossMotion's plunge limit), so it lands later and is warned for that time.
	if attack.Motion == "Pillar" then impact = Motion.plungeImpact(id, aim, now, impact) end
	active[id] = { Attack = attack, Impact = impact, Origin = origin, Aim = aim, Target = target, Allowed = allowed, Hazard = nil, Pulse = 0, Started = now,
		Release = release, BrakeUntil = brakeUntil, Ground = rootY - 3 + (if gate and gate.Court then COURT_STONE else 0) }
	-- Off until the creator has seen it: Workspace attribute AsuraTrueBlows. A claw or a bite is warned, lands and is drawn at the
	-- front of the body he wears (each form has its own), so nobody behind him is hurt by a paw.
	local shape = if (attack :: any).Front and boss and workspace:GetAttribute("AsuraTrueBlows") then Bodies.shapeFor(e.Model, boss.Archetype) else nil
	local ahead = if shape then Bodies.front(shape, e.Model:GetScale()) else nil
	if ahead then -- he turns toward the foe himself: the clamped aim can lie behind him when both stand at the court's edge
		aim = Vector3.new(victim.Root.Position.X, aim.Y, victim.Root.Position.Z)
		active[id].Ahead, active[id].Aim = ahead, aim
	end
	local counter = (attack :: any).Counter or select(2, Rules.classify(attack.Kind))
	if brake then Characters.BrakeTo(id, brake) else Characters.StopMoving(id) end
	Characters.SetGuard(id, false)
	if attack.Kind ~= "Tail" then Characters.Face(id, aim) end
	e.Model:SetAttribute("AsuraBossAttack", attack.Kind)
	local warning = Rules.warning(attack.Kind)
	e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", warning, attack.Id, release or impact))
	-- A ritual burns around the arena's centre wherever its target stands (see the hazard below), so it is warned there.
	local mark = if attack.Kind == "Ritual" and boss then Vector3.new(boss.Arena.Center.X, aim.Y, boss.Arena.Center.Z)
		elseif ahead then origin + direction(aim - origin, e.Root.CFrame.LookVector) * ahead else aim
	-- He strikes this way (strike reads his facing): a leap turns to it whatever side of him it lands on, a cut from a stand goes on
	-- turning to it (Service.step), so the marked ground is the ground he hits.
	local look = direction(aim - origin, e.Root.CFrame.LookVector)
	local running = false
	if attack.Motion then
		-- A move with Depart (the Twins' lunges and Pursuit) holds its root through the planted anticipation. The client
		-- plays the clip at windup / (impact - now) so its contact lands on the impact; Depart scales the same way.
		local depart = if attack.Depart then now + attack.Depart * (impact - now) / math.max(attack.Windup, 0.01) else nil
		-- A lunge strikes at its mark from where it lands. Facing the way he slid, he turned his back on a foe who stood inside his stop.
		local land = Motion.clamp(id, Motion.approach(id, attack.Motion, aim, limit))
		local lunge = attack.Motion == "Lunge" and not AROUND[attack.Kind]
		running = Motion.begin(id, attack.Motion, land, now, impact, (attack :: any).AerialHeight,
			if AROUND[attack.Kind] then look elseif lunge then direction(aim - land, look) else nil, depart,
			if run then { Bound = attack.Radius, Speed = (attack :: any).RunSpeed or 16 } else nil) == true
		if lunge then Motion.plant(id, look) end
		-- His lane hurts from where he lands to his mark, never where he passed long before (the lane is LANE studs round this line).
		if lunge and (attack.Kind == "PerilousThrust" or attack.Kind == "ShieldCharge") then active[id].From = from(land, aim) end
		if brake then Motion.brakeFirst(id, brake, brakeUntil :: number) end -- the leap leaves from the brake's end
	end
	-- run: the charge runs before its bound (BossMotion.begin), so the client plays the running clip (IronChargeRun) over the planted one.
	local feet = if AROUND[attack.Kind] and not ahead then (if attack.Motion then Motion.standing(e) else origin) else nil
	-- Every blow of a move of several, from its first warning on: the warning of a later one leaves only as the one before it lands, too late for a
	-- sound on a slow connection (24 Dec 2026). Waves and bolts have their own cues.
	local cuts = nil
	if Rules.pulseCount(attack) > 1 and (string.find(attack.Kind, "^Perilous") or attack.Kind == "Tail") then
		cuts = {}
		for n = 0, Rules.pulseCount(attack) - 1 do cuts[n + 1] = impact + Rules.pulseOffset(attack, n) end
	end
	Characters.Cue("Telegraph", id, { class = warning, move = attack.Id, kind = attack.Kind, counter = counter, impact = release or impact,
		radius = if ahead then (attack :: any).Front else attack.Radius, ox = (active[id].From or origin).X, oz = (active[id].From or origin).Z, x = mark.X, y = ground(active[id]), z = mark.Z,
		cx = feet and feet.X, cz = feet and feet.Z, yaw = feet and math.atan2(look.X, look.Z), arc = feet and (attack.Arc or if attack.Kind == "PerilousCut" then 150 else nil), duration = attack.Duration, element = attack.Element,
		motion = attack.Motion, pulse = 1, cuts = cuts, land = if release then impact else nil, run = if running then true else nil,
		height = if attack.Kind == "Shockwave" then (attack.Height or 6) - (ground(active[id]) - (rootY - 3)) else nil, -- over the mark, where the wave stops hurting
		parts = if attack.Kind == "Pattern" then Hazards.partsCue(attack, origin, aim, release or impact) else nil, -- every spot and lane, warned from the cast
		finale = if (attack :: any).Finale then true else nil }) -- a phase's Once move (BossTactics): BossEffects flashes before contact
	if (attack :: any).Firm then brace(id, active[id], now) end
end
-- A body feint or a flourish of the glaive: the motion only, no warning, no impact. He stands for it and any hit interrupts it like a real move.
function Service.feint(id: number, name: string, now: number)
	local spec = Rules.FeintMoves[name]
	local e = Characters.GetEntity(id)
	if not spec or not e then return end
	finish(id)
	active[id] = { Attack = { Id = name, Kind = "Feint", Windup = spec.Length, Radius = 0, Damage = 0, Posture = 0 } :: any, Impact = now + spec.Length, Origin = e.Root.Position, Aim = e.Root.Position, Target = id, Allowed = nil, Hazard = nil, Pulse = 0 }
	Characters.StopMoving(id)
	Characters.Cue("BossSwing", id, { move = name, impact = now + spec.Contact })
end
-- The final pulse of an attack in progress (the Twins' one-perilous-at-a-time rule), else nil. A hazard a Hold left
-- running still counts until it ends: the boss is free, but his rings are not spent.
-- The floor a boss fights on (fightFloor), for a weapon-art wave thrown outside this service (AIService).
function Service.floor(id: number, e: any, boss: World.BossDef?, gate: any): number
	return fightFloor(id, e, boss, gate)
end
function Service.lastImpact(id: number): number?
	local pending: number? = nil
	for _, r in released[id] or {} do
		if not pending or r.Last > pending then pending = r.Last end
	end
	local current = active[id]
	if not current then return pending end
	local w = current.Wyrm
	local last: number
	if not w then
		last = current.Impact + Rules.pulseOffset(current.Attack, Rules.pulseCount(current.Attack) - 1)
	elseif w.Ends then
		last = w.Ends
	else
		last = current.Impact + (if w.Move.Id == "DescendingThunder" then (#w.Points - 1) * (w.Move.Interval or 0)
			elseif w.Move.Id == "HeavenlyBreathRun" then w.Move.Duration or 3 else 0)
	end
	return if pending and pending > last then pending else last
end
local function wyrmHits(id: number, current: Active, w: WyrmAttack, point: Vector3, sweep: number?)
	local a = w.Move
	for target in current.Allowed or {} do
		local victim = Characters.GetEntity(target)
		if not victim or not victim.Model.Parent or victim.Respawning or victim.Fighter.State == "KO" then continue end
		local p = victim.Root.Position
		if p.Y < w.Floor or p.Y > w.Floor + (a.Height or 8) then continue end
		local offset = flat(p - point)
		local hit: boolean
		if sweep then
			if w.Hit[target] then continue end
			local angle = math.atan2(w.Forward.X * offset.Z - w.Forward.Z * offset.X, w.Forward:Dot(offset))
			local ray = rotate(w.Forward, math.clamp(angle, w.Sweep, sweep))
			local tip = point + ray * a.Radius
			hit = Rules.segmentHit(p.X, p.Z, point.X, point.Z, tip.X, tip.Z, a.HalfWidth or 7)
		elseif a.Id == "WingSweep" then
			hit = Rules.cutHit(w.Forward.X, w.Forward.Z, offset.X, offset.Z, a.Radius, a.Arc or 120)
		else
			hit = offset.Magnitude <= a.Radius
		end
		if not hit then continue end
		if sweep then w.Hit[target] = true end
		if a.Gust then
			-- Resolve defense before the gust owns any movement.
			if Characters.ApplyArea(id, target, a.Damage, a.Posture, true) ~= "Hit" then continue end
			local arena = World.Bosses.AzureWyrm.Arena
			local c = arena.Center
			local outward = direction(p - point, w.Forward) -- away from him, as the wind is drawn, not from the court's middle
			-- The gust stops at the fight box's edge, 42 studs short of the open rim: a hit near the edge staggers the
			-- fighter but never throws them off the summit (PLACIDUSAX_STUDY.md 6.8). Only a fighter's own step goes over.
			local reach = gustReach(p.X - c.X, p.Z - c.Z, outward.X, outward.Z, arena.Size.X / 2, arena.Size.Z / 2, a.Gust)
			if reach < 1 then continue end
			local span = 0.4
			local attachment = Instance.new("Attachment")
			attachment.Name = "AzureWyrmGust"
			local velocity = Instance.new("LinearVelocity")
			velocity.Attachment0 = attachment
			velocity.RelativeTo = Enum.ActuatorRelativeTo.World
			velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
			velocity.PrimaryTangentAxis, velocity.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
			velocity.PlaneVelocity = Vector2.new(outward.X, outward.Z) * (reach / span)
			velocity.MaxForce = victim.Root.AssemblyMass * 1500
			velocity.Parent = attachment
			attachment.Parent = victim.Root
			table.insert(w.Gusts, attachment)
			game:GetService("Debris"):AddItem(attachment, span)
		else
			Characters.ApplyBossAttack(id, target, a.Damage, a.Posture, a.Kind)
		end
	end
end
local function stepWyrm(id: number, e: any, current: Active, w: WyrmAttack, now: number)
	if not current.Allowed or next(current.Allowed) == nil then Service.cancel(id); return end
	if w.Ends then
		if now >= w.Ends then Service.cancel(id) end
		return
	end
	local a = w.Move
	if a.Id == "StormVanish" and w.Stage == 0 and now >= (w.Departure or math.huge) then
		w.Stage = 1
		current.Impact = math.max(current.Impact, now + a.Windup)
		w.PriorProtection = e.Fighter.InvulnerableUntil
		w.ProtectedUntil = current.Impact
		e.Fighter.InvulnerableUntil = math.max(e.Fighter.InvulnerableUntil, current.Impact)
		Motion.begin(id, "Aerial", e.Root.Position, now, current.Impact, 0, w.Forward)
		wyrmCue(id, "BossTeleport", current, w, current.Aim, current.Impact, "warn")
	end
	if now < current.Impact then return end
	if a.Id == "Orbit" and w.Stage == 0 then
		local target = Characters.GetEntity(current.Target)
		if not (target and current.Allowed[current.Target] and target.Fighter.State ~= "KO" and not target.Respawning) then
			for other in current.Allowed do
				local candidate = Characters.GetEntity(other)
				if candidate and candidate.Fighter.State ~= "KO" and not candidate.Respawning then
					current.Target, target = other, candidate
					break
				end
			end
		end
		local mark = if target and current.Allowed[current.Target] then target.Root.Position else current.Aim
		local aim = Motion.clamp(id, Vector3.new(mark.X, w.Stand, mark.Z))
		current.Aim = Motion.clamp(id, Motion.approach(id, "Aerial", aim, nil))
		current.Origin = e.Root.Position
		current.Impact = Rules.impact(now, a.Windup)
		w.Stage = 1
		wyrmTell(id, e, current, w, current.Aim, current.Impact, "dive")
		local heading = e.Root.CFrame.LookVector -- the lap's tangent as it ends
		Motion.begin(id, "Aerial", current.Aim, now, current.Impact, a.AerialHeight)
		Motion.carry(id, Vector3.new(heading.X, 0, heading.Z).Unit * (a.Speed or 60))
	elseif a.Id == "StormVanish" then
		local point = Vector3.new(current.Aim.X, w.Stand, current.Aim.Z)
		Characters.Teleport(id, CFrame.lookAt(point, point + direction(current.Origin - point, w.Forward)))
		wyrmCue(id, "BossTeleport", current, w, current.Aim, now, "arrive")
		w.Ends = now + 0.75
	elseif a.Id == "DescendingThunder" then
		local interval = a.Interval or 0
		while current.Pulse < #w.Points and now >= current.Impact + current.Pulse * interval do
			current.Pulse += 1
			local point = w.Points[current.Pulse]
			wyrmHits(id, current, w, point)
			wyrmCue(id, "BossHazard", current, w, point, now, "strike")
		end
		if current.Pulse == #w.Points then w.Ends = now + 1.2 end
	elseif a.Id == "HeavenlyBreathRun" then
		local duration = a.Duration or 3
		local halfArc = math.rad(a.Arc or 100) / 2
		if w.Stage == 0 then
			w.Stage, w.Sweep = 1, -halfArc
			Motion.begin(id, "Aerial", current.Origin, now, current.Impact + duration, 0, w.Forward)
			wyrmCue(id, "BossHazard", current, w, current.Origin, current.Impact, "sweep")
		end
		local progress = math.clamp((now - current.Impact) / duration, 0, 1)
		local angle = (2 * progress - 1) * halfArc
		local facing = rotate(w.Forward, angle)
		e.Model:PivotTo(CFrame.lookAt(current.Origin, current.Origin + facing))
		wyrmHits(id, current, w, current.Origin, angle)
		w.Sweep = angle
		if progress == 1 then
			local landing = Vector3.new(current.Origin.X, w.Stand, current.Origin.Z)
			Motion.begin(id, "Aerial", landing, now, now + 0.65, 0, facing)
			w.Ends = now + 1.8
		end
	else
		local point = if a.Id == "Orbit" then current.Aim else current.Origin
		wyrmHits(id, current, w, point)
		wyrmCue(id, "BossHazard", current, w, point, now, "strike")
		w.Ends = now + (a.Recovery or 1.35) -- open from the strike; Orbit's dive leaves him 2.5 s (catalog Recovery)
	end
end
-- What a strike reached, for the client's burst at the moment of contact (VFX kit: BossStrike). The point is on the
-- ground: around the boss for a sweep, a grab or a tail, half the radius ahead for a cut, the aim for a thrust or a charge.
-- `hits` are the fighters the shape caught. What each of them made of it (hit, deflected, dodged) follows on the event
-- stream, after the lag grace a contact may wait out.
local function strikeCue(a: Types.Attack, current: Active, root: CFrame, now: number, hits: { number }): { [string]: any }
	local ahead = direction(root.LookVector, Vector3.zAxis)
	local lane = a.Kind == "PerilousThrust" or a.Kind == "ShieldCharge"
	local point = if lane or a.Kind == "Hurl" then current.Aim elseif a.Kind == "PerilousCut" then root.Position + ahead * (a.Radius * 0.5)
		elseif current.Ahead then root.Position + ahead * current.Ahead else root.Position
	return { move = a.Id, kind = a.Kind, element = a.Element, at = now, pulse = current.Pulse + 1,
		x = point.X, y = ground(current), z = point.Z, ox = (if current.From then root.Position else current.Origin).X, oz = (if current.From then root.Position else current.Origin).Z,
		yaw = math.atan2(ahead.X, ahead.Z), radius = if current.Ahead then (a :: any).Front else a.Radius, ahead = current.Ahead,
		-- The sizes the hit test below uses, defaults included.
		arc = if a.Kind == "PerilousCut" then a.Arc or 150 else a.Arc, width = if lane then 5 else nil,
		height = if a.Kind == "PerilousSweep" or a.Kind == "Tail" then a.Height or 5 else a.Height, hits = hits }
end
local function strike(id: number, current: Active, now: number)
	local e = Characters.GetEntity(id)
	if not e then return end
	local a = current.Attack
	local hits: { number } = {}
	-- A stone a pillar took bursts there, smaller, for its Burst damage only.
	local radius, damage = a.Radius, a.Damage
	if current.Pillar then radius, damage = PILLAR_BURST, (a :: any).Burst or 0 end
	for target in current.Allowed or {} do
		local victim = Characters.GetEntity(target)
		if not victim or victim.Fighter.State == "KO" then continue end
		local delta = victim.Root.Position - e.Root.Position
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local within = flat.Magnitude <= a.Radius
		if current.Ahead then
			within = (flat - direction(e.Root.CFrame.LookVector, Vector3.zAxis) * current.Ahead).Magnitude <= (a :: any).Front and math.abs(delta.Y) < 8
		elseif a.Kind == "PerilousGrab" then
			local look, arc = e.Root.CFrame.LookVector, a.Arc -- with an Arc he seizes only in front of him, as his warning draws
			within = delta.Magnitude <= a.Radius and (arc == nil or Rules.cutHit(look.X, look.Z, flat.X, flat.Z, a.Radius, arc))
		end
		if a.Kind == "PerilousThrust" or a.Kind == "ShieldCharge" then
			local p, origin, aim = victim.Root.Position, current.From or current.Origin, current.Aim
			within = Rules.segmentHit(p.X, p.Z, origin.X, origin.Z, aim.X, aim.Z, 5) and math.abs(delta.Y) < 8
		elseif a.Kind == "PerilousCut" then
			local look = e.Root.CFrame.LookVector
			within = Rules.cutHit(look.X, look.Z, flat.X, flat.Z, a.Radius, a.Arc or 150) and math.abs(delta.Y) < 8
		elseif a.Kind == "PerilousSweep" or a.Kind == "Tail" then
			within = within and victim.Root.Position.Y - current.Origin.Y <= (a.Height or 5)
			if a.Kind == "Tail" and flat.Magnitude > 0.01 then within = within and e.Root.CFrame.LookVector:Dot(flat.Unit) < 0.3 end
			local arc = (a :: any).Arc -- a sweep with an Arc covers only that much of the circle in front of him, as its warning draws
			if a.Kind == "PerilousSweep" and arc then
				local look = e.Root.CFrame.LookVector
				within = within and Rules.cutHit(look.X, look.Z, flat.X, flat.Z, a.Radius, arc)
			end
		elseif a.Kind == "Hurl" then
			local d = victim.Root.Position - current.Aim
			within = Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) < 8
		end
		if within then
			Characters.ApplyBossAttack(id, target, damage, a.Posture * damage / math.max(a.Damage, 1), a.Kind)
			table.insert(hits, target)
		end
	end
	table.sort(hits)
	local cue = strikeCue(a, current, e.Root.CFrame, now, hits)
	if current.Pillar then cue.radius, cue.pillar = radius, true end
	Characters.Cue("BossStrike", id, cue)
end
-- He lets go of a thrown stone: its landing is fixed now and never follows anyone. Anything solid but a fighter between his
-- hands and that spot (a pillar) takes it: it bursts at the struck part's centre, or where it struck a wider one. Clients get
-- the landing for the flight on ShockwaveLock, as a foe's thrown wave sends it (AIService).
local function letGo(id: number, current: Active)
	local a = current.Attack
	local from = current.Origin + Vector3.yAxis * 3
	local to = Vector3.new(current.Aim.X, from.Y, current.Aim.Z)
	local fighters = {}
	for _, other in Characters.Entities() do table.insert(fighters, other.Model) end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = fighters
	local hit = workspace:Raycast(from, to - from, params)
	if hit then
		local centre = if hit.Instance:IsA("BasePart") then hit.Instance.Position else hit.Position
		if flat(centre - hit.Position).Magnitude > PILLAR_BURST then centre = hit.Position end
		current.Aim, current.Pillar = Vector3.new(centre.X, current.Origin.Y, centre.Z), true
	end
	Characters.Cue("ShockwaveLock", id, { kind = a.Kind, move = a.Id, impact = current.Impact, target = current.Target,
		radius = if current.Pillar then PILLAR_BURST else a.Radius, pillar = current.Pillar,
		x = current.Aim.X, y = ground(current), z = current.Aim.Z, ox = current.Origin.X, oz = current.Origin.Z })
end
function Service.step(id: number, now: number): boolean
	local current, e = active[id], Characters.GetEntity(id)
	local list = released[id]
	if list then
		if not e or e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" or e.Fighter.State == "DeathblowVictim" then
			dropReleased(id)
		else
			for i = #list, 1, -1 do
				if not Hazards.step(id, list[i].Hazard, now) then table.remove(list, i) end
			end
			if #list == 0 then released[id] = nil end
		end
	end
	if not current then return false end
	if not e or e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" or e.Fighter.State == "DeathblowVictim"
		or e.Fighter.State == "Hitstun" or e.Fighter.State == "GuardBroken" then finish(id); return false end
	if (current.Attack :: any).Firm then brace(id, current, now) end -- it ends as the spell lands
	if not (current.BrakeUntil and now < current.BrakeUntil) then Characters.StopMoving(id) end -- the lead-in brake runs its course
	Motion.step(id, now)
	if current.Wyrm then
		stepWyrm(id, e, current, current.Wyrm, now)
		return true
	end
	if current.Open then
		if now >= current.Open then finish(id, true) end
		return true
	end
	if current.Release then
		if now < current.Release then -- until he lets go, the stone is aimed at his target where it stands
			local victim = Characters.GetEntity(current.Target)
			if victim and victim.Fighter.State ~= "KO" then
				current.Aim = throwAim(current.Origin, victim.Root.Position, (current.Attack :: any).Travel or current.Attack.Radius)
				Characters.Face(id, current.Aim)
			end
			return true
		end
		current.Release = nil
		letGo(id, current)
	end
	if now < current.Impact then
		-- A claw, a bite or a cut lands where he faces, so he goes on turning to its warning (a Face order is spent after 0.25 s). The
		-- aim was fixed with the warning: a player who has moved since is not followed.
		if current.Ahead or (AROUND[current.Attack.Kind] and not current.Attack.Motion) then Characters.Face(id, current.Aim) end
		return true
	end
	local a = current.Attack
	local kind = a.Kind
	if kind == "Feint" then -- a move that was never going to land: nothing to answer, nothing to deflect
		finish(id)
		return false
	elseif kind == "PerilousSweep" or kind == "PerilousThrust" or kind == "PerilousCut" or kind == "PerilousGrab" or kind == "Tail" or kind == "ShieldCharge"
		or kind == "Hurl" then
		if now >= current.Impact + Rules.pulseOffset(a, current.Pulse) then
			strike(id, current, now)
			current.Pulse += 1
			if current.Pulse < Rules.pulseCount(a) then
				if current.From then current.From = from(e.Root.Position, current.Aim) end -- the next thrust leaves his own feet
				-- Every later pulse carries the shape the first warning did, so it is drawn in the same place and colour.
				local feet = if AROUND[kind] and not current.Ahead then e.Root.Position else nil
				local look = e.Root.CFrame.LookVector
				Characters.Cue("Telegraph", id, { class = Rules.warning(kind), kind = kind, counter = select(2, Rules.classify(kind)),
					move = a.Id, element = a.Element, radius = a.Radius, pulse = current.Pulse + 1,
					ox = (current.From or current.Origin).X, oz = (current.From or current.Origin).Z, x = current.Aim.X, y = ground(current), z = current.Aim.Z,
					cx = feet and feet.X, cz = feet and feet.Z, yaw = feet and math.atan2(look.X, look.Z), arc = feet and (a.Arc or if kind == "PerilousCut" then 150 else nil),
					impact = current.Impact + Rules.pulseOffset(a, current.Pulse) })
			else spent(id, current, now); return true end
		end
	else
		if not current.Hazard then
			local rootY = current.Origin.Y
			local origin = if kind == "Leap" then Vector3.new(current.Aim.X, rootY, current.Aim.Z) else current.Origin
			if kind == "Ritual" then
				local encounter = e.Model:GetAttribute("AsuraEncounter")
				local boss = if type(encounter) == "string" then World.Bosses[encounter] else nil
				if boss then origin = Vector3.new(boss.Arena.Center.X, rootY, boss.Arena.Center.Z) end
			end
			current.Hazard = Hazards.new(a, origin, current.Aim, current.Impact, current.Allowed)
			if kind == "Breath" then
				local direction = current.Aim - current.Origin
				local endpoint = current.Aim + (if direction.Magnitude > 0.1 then direction.Unit * 70 else Vector3.zAxis * 70)
				Motion.begin(id, "Aerial", endpoint, now, now + (a.Duration or 3))
			end
			Characters.Cue("BossHazard", id, { move = a.Id, start = current.Impact, kind = kind, radius = a.Radius, speed = a.Speed or 36, duration = a.Duration,
				repeats = a.Repeats or 1, interval = a.Interval or 1, element = a.Element, x = origin.X, y = ground(current) + 0.3, z = origin.Z,
				height = if kind == "Shockwave" then (a.Height or 6) - (ground(current) - (rootY - 3)) else nil,
				ax = current.Aim.X, az = current.Aim.Z })
			-- Timed from this cue, not the impact: each client counts its intervals from receiving it.
			if queuesWaves(a) then current.LastWave = now + ((a.Repeats or 1) - 1) * (a.Interval or 1) end
		end
		local hold = (a :: any).Hold
		if not Hazards.step(id, current.Hazard :: Hazards.Hazard, now) then
			spent(id, current, now)
		elseif type(hold) == "number" and current.Started and now >= current.Started + hold then
			local list = released[id] or {}
			released[id] = list
			table.insert(list, { Hazard = current.Hazard :: Hazards.Hazard, Move = a.Id, LastWave = current.LastWave,
				Last = current.Impact + Rules.pulseOffset(a, Rules.pulseCount(a) - 1) })
			current.LastWave = nil -- the rings queued on clients are still coming, so finishing the attack does not retract them
			finish(id, true)
		end
	end
	return true
end
return Service
