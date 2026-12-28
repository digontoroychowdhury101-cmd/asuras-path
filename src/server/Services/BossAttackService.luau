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
	Hush: number?, Tugs: { number }?, Resting: boolean?, -- the storm's own (BossAttackCatalog.WyrmStorm)
	Bite: { Impact: number, Prey: number, Point: Vector3, Locked: boolean?, Done: boolean?, Met: { [number]: number }, Turned: number? }?,
	Snap: number?, -- when he may bite at the earliest
	Met: boolean?, -- the gale has its bolt
}
type Active = { Attack: Types.Attack, Impact: number, Origin: Vector3, Aim: Vector3, Target: number,
	Allowed: { [number]: boolean }?, Hazard: Hazards.Hazard?, Pulse: number, LastWave: number?, Wyrm: WyrmAttack?, Started: number?,
	Release: number?, Pillar: boolean?, -- a Hurl: when he lets go (nil once he has), and whether a pillar took the stone
	BrakeUntil: number?, -- a moving StopRamp body's lead-in brake: StopMoving waits until then
	From: Vector3?, -- a lunge's lane hurts from here on, by his feet where he lands, and a later thrust from where he stands
	Ahead: number?, -- a Front move with its switch on: studs from his root to the front of his body, where the blow is centred
	Ground: number?, -- the height his marks are drawn at: a court's stone lies over the height his blows are measured from
	Locks: number?, -- a mark that goes with its target (Follow): when it stops and he picks his landing
	Turned: boolean?, -- his pounce was deflected: he has had the longer opening
	Look: Vector3?, Off: number?, -- a movement of several cuts: his look as the last one landed, and how far off they stood then
	Ended: string?, -- and the way it ends, once he has chosen it
	Walked: number?, -- and how many parts of its Walk he has begun
	Open: number? } -- the strike is spent and he stands in its follow-through until then (a move's Recovery)
local active: { [number]: Active } = {}
local turnedAside: { [number]: boolean } = {} -- his last blow was deflected (a move with Turned; DrustHunt asks)
local soared: { [number]: boolean } = {} -- he swept up by himself: the next move he is given is no flight again (AIService.updateWyrm)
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
local BOUND = 60 -- in a round ring (Arena.Radius) no flight of his carries further: he lands short of whoever is further off, and walks the rest
-- A movement of several different cuts (a row with Cuts): each has its own time after the first, way, reach, height and weight, and one step towards them.
-- Ends: how it may end. He chooses CHOSEN seconds after the last cut that is fixed, by where they are then, and only then is that cut told to anybody:
-- told with the first warning it would give the ending away. Between two cuts he comes round after them, TURN at most, and not at all in the last LOCKED seconds.
local CHOSEN, LOCKED, TURN, SWIFT = 0.07, 0.2, math.rad(110), math.rad(400) -- SWIFT: how fast, a second
local endings: { [number]: { string } } = {} -- the last two ways his movements ended
-- He plays it from a copy of his own: the cuts of its ending are added to it. Every cut is a whole row, so what strikes and warns reads it like any other.
local function add(own: any, cuts: { any })
	for _, one in cuts do
		local row = table.clone(own)
		row.Cuts, row.Pulses, row.Ends = nil, nil, nil
		for key, value in one do row[key] = value end
		table.insert(own.Cuts, row)
		table.insert(own.Pulses, one.At)
	end
end
local function unfold(attack: any): any
	if not attack.Cuts then return attack end
	local own = table.clone(attack)
	own.Cuts, own.Pulses = {}, {}
	add(own, attack.Cuts)
	return own
end
local function row(current: Active): any -- what he strikes with next
	local a = current.Attack :: any
	return if a.Cuts then a.Cuts[current.Pulse + 1] or a.Cuts[current.Pulse] else a
end
local function lastCut(current: Active, latest: boolean?): number -- of those told so far. latest: while its ending is open, the latest it can be
	local a = current.Attack :: any
	local last = Rules.pulseOffset(a, Rules.pulseCount(a) - 1)
	if latest and a.Ends and not current.Ended then
		for _, one in a.Ends do last = math.max(last, one.Cuts[#one.Cuts].At) end
	end
	return current.Impact + last
end
local function brace(id: number, current: Active?, now: number)
	local e = Characters.GetEntity(id)
	if not e then return end
	local w = current and current.Wyrm
	local bite = w and w.Bite
	local firm = current ~= nil and (now < current.Impact or w ~= nil and w.Move.Id == "DescendingThunder" and not w.Ends -- all seven bolts, not the first
		or bite ~= nil and not bite.Done)
	local fighter = e.Fighter :: any
	fighter.Firm = if firm then FIRM else nil
	-- Skarn has a sign of his own: FirmLook's stones would be boulders beside a body 55 studs long.
	e.Model:SetAttribute("AsuraFirm", if firm and not w then true else nil)
	e.Model:SetAttribute("AsuraStormFirm", if firm and w then true else nil)
end
-- The storm's sky (BossAttackCatalog.WyrmStorm, SKY): bolts of its own beside his attacks. It lives from his first attack to the fight's end.
type Sky = { Next: number, Turn: number, Left: number, Live: { { At: Vector3, Impact: number } }, Allowed: { [number]: boolean }, Floor: number, Spec: any,
	Told: boolean?, Struck: { [number]: number }, Caught: { { Player: number, Lands: number? } }, Knows: { [number]: boolean } }
local skies: { [number]: Sky } = {}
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
-- A bolt of the sky that a player deflects is caught, and goes back to him in the next step (never inside the event it is heard in).
local HELD = 0.5 -- seconds a contact may wait for a late press before it is told
if (Characters :: any).Subscribe then
	(Characters :: any).Subscribe(function(event: any)
		local deflected = event.Kind == "DeflectSpark"
		if event.Kind == "Hit" or event.Kind == "CounterHit" then -- whoever his blade itself struck still reels: what it opens in the ground does not strike them again
			local current = active[event.Source]
			local opens = current and (current.Attack :: any).Opens
			for _, one in opens and released[event.Source] or {} do
				if one.Move == opens.Id and Characters.Now() < one.LastWave - opens.Last + opens.Parts[1].Delay then one.Hazard.Hits["pattern:" .. event.Target] = true end
			end
			return
		end
		if not deflected and event.Kind ~= "Block" then return end
		local boss, player = if deflected then event.Target else event.Source, if deflected then event.Source else event.Target
		local current = active[boss]
		local bite = current and current.Wyrm and current.Wyrm.Bite
		if bite and deflected and bite.Met[player] and Characters.Now() - bite.Met[player] <= HELD then -- the bite turned aside: he stands open longer
			bite.Met, bite.Turned = {}, player
			local spec, w = (current :: any).Attack.Bite, (current :: any).Wyrm
			w.Ends = math.max(w.Ends, bite.Impact + spec.Open) + spec.Turned
			return
		end
		local turned = current and (current.Attack :: any).Turned
		-- A movement of several cuts pays for the last one.
		local met = current and (if (current.Attack :: any).Cuts then lastCut(current, true) else current.Impact)
		if turned and deflected and not current.Turned and Characters.Now() >= met and Characters.Now() - met <= HELD and current.Allowed and current.Allowed[player] then
			current.Turned = true
			turnedAside[boss] = true
			if current.Open then current.Open += turned end
			if (current.Attack :: any).Opens then dropReleased(boss) end -- the blade was met: it never reached the ground
			return
		end
		local sky = skies[boss]
		local at = sky and sky.Struck[player]
		if not sky or not at or Characters.Now() - at > HELD then return end
		if not deflected then
			local catcher = Characters.GetEntity(player)
			local pressed = catcher and catcher.Fighter.LastDeflectPress or -math.huge
			if sky.Knows[player] or at - pressed > sky.Spec.Learn then return end -- once he has caught one, only a true deflect does it
		end
		sky.Struck[player], sky.Knows[player] = nil, true
		table.insert(sky.Caught, { Player = player })
	end)
end
-- Ends the attack in progress and nothing else: hazards already released keep running. `spent`: it ran its course. Cut short, its marks go too.
local function finish(id: number, spent: boolean?)
	local current = active[id]
	active[id] = nil
	if current and (current.Attack :: any).Firm then brace(id, nil, 0) end
	Motion.cancel(id)
	local e = Characters.GetEntity(id)
	if e then e.Model:SetAttribute("AsuraBossAttack", nil); e.Model:SetAttribute("AsuraNextCut", nil) end
	local wyrm = current and current.Wyrm
	if wyrm then
		if e then e.Model:SetAttribute("AsuraResting", nil) end
		if e and wyrm.ProtectedUntil and e.Fighter.InvulnerableUntil == wyrm.ProtectedUntil then
			e.Fighter.InvulnerableUntil = wyrm.PriorProtection or -math.huge
		end
		for _, gust in wyrm.Gusts do gust:Destroy() end
		if not wyrm.Ends or Characters.Now() < wyrm.Ends and not wyrm.Resting or wyrm.Bite and not wyrm.Bite.Done then
			if e then e.Model:SetAttribute("AsuraTelegraph", nil) end
			Characters.Cue("BossHazardCancel", id, { move = wyrm.Move.Id, boss = "AzureWyrm" })
			if skies[id] then skies[id].Live = {} end -- the clients drop every mark of his: none of them may still strike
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
	local free = lastCut(current) + ((a :: any).Recovery or 0) + (if current.Turned then (a :: any).Turned else 0)
	if now < free then current.Open = free else finish(id, true) end
end
-- Everything of his stops: the attack in progress and any hazard a Hold released. gone: how his last movements ended is forgotten too.
function Service.cancel(id: number, gone: boolean?)
	if gone then endings[id] = nil end
	skies[id] = nil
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
-- When the i-th bolt of the volley falls. The storm's last one waits longer than the beat.
local function volley(current: Active, w: WyrmAttack, i: number): number
	return current.Impact + (i - 1) * (w.Move.Interval or 0) + (if i > 1 and i == #w.Points then (w.Move :: any).Late or 0 else 0)
end
local function wyrmCue(id: number, name: string, current: Active, w: WyrmAttack, point: Vector3, when: number, stage: string?)
	local a = w.Move
	Characters.Cue(name, id, { move = a.Id, kind = a.Kind, element = a.Element, stage = stage,
		class = Rules.warning(a.Kind), counter = (a :: any).Counter or select(2, Rules.classify(a.Kind)), target = current.Target,
		impact = when, start = when, radius = a.Radius, duration = a.Duration, arc = a.Arc, width = a.HalfWidth,
		x = point.X, y = w.Floor, z = point.Z, fx = w.Forward.X, fz = w.Forward.Z,
		ox = current.Origin.X, oy = current.Origin.Y, oz = current.Origin.Z, height = a.OrbitHeight, gust = a.Gust,
		gale = (a :: any).Gale, safe = (a :: any).Safe, tugs = w.Tugs,
		last = if not (a :: any).Sky then nil elseif a.Id == "DescendingThunder" then volley(current, w, #w.Points)
			elseif a.Id == "HeavenlyBreathRun" then current.Impact + (a.Duration or 3) else nil }) -- how long the banner's order holds
end
local function wyrmTell(id: number, e: any, current: Active, w: WyrmAttack, point: Vector3, impact: number, stage: string?)
	e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", Rules.warning(w.Move.Kind), w.Move.Id, impact))
	wyrmCue(id, "Telegraph", current, w, point, impact, stage)
end
local function thunderPoints(id: number, current: Active, w: WyrmAttack, center: Vector3)
	local aim, victim = current.Aim, Characters.GetEntity(current.Target)
	if (w.Move :: any).Hush and victim then -- the storm's first bolt finds him up to 30 studs beyond the fight box too: the rim is no shelter
		local size, p = World.Bosses.AzureWyrm.Arena.Size, victim.Root.Position -- the court's numbers are a plain table, no Vector3
		local hx, hz = size.X / 2 + 30, size.Z / 2 + 30
		aim = Vector3.new(math.clamp(p.X, center.X - hx, center.X + hx), center.Y, math.clamp(p.Z, center.Z - hz, center.Z + hz))
	end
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
end
local function markThunder(id: number, e: any, current: Active, w: WyrmAttack)
	for i, point in w.Points do
		local impact = volley(current, w, i)
		if i == 1 then wyrmTell(id, e, current, w, point, impact, "mark")
		else wyrmCue(id, "BossHazard", current, w, point, impact, "mark") end
	end
end
-- The flight just begun is one through the air: in the storm his body points along it.
local function aloft(id: number, w: WyrmAttack)
	if (w.Move :: any).Lean then Motion.lean(id, (w.Move :: any).Lean) end
end
local function startWyrm(id: number, e: any, victim: any, current: Active, a: WyrmMove, boss: World.BossDef, now: number)
	local floor = boss.Spawn.Y - 3
	local root = e.Root.Position
	local forward = direction(victim.Root.Position - root, e.Root.CFrame.LookVector)
	local w: WyrmAttack = { Move = a, Stage = 0, Forward = forward, Floor = floor,
		Stand = floor + 1 + e.Humanoid.HipHeight + e.Root.Size.Y / 2, Points = {}, Hit = {}, Sweep = -1, Gusts = {} }
	current.Wyrm = w
	if (a :: any).Sky then
		local sky = skies[id] or { Next = now + 2, Turn = 0, Left = 0, Live = {}, Allowed = current.Allowed :: any, Floor = floor, Spec = (a :: any).Sky,
			Struck = {}, Caught = {}, Knows = {} }
		sky.Allowed = current.Allowed :: any
		skies[id] = sky
	end
	current.Origin = root
	current.Aim = Motion.clamp(id, Vector3.new(victim.Root.Position.X, floor, victim.Root.Position.Z))
	Characters.StopMoving(id)
	Characters.SetGuard(id, false)
	e.Model:SetAttribute("AsuraBossAttack", if a.Id == "WingSweep" then "WingSweep" else a.Kind)
	local arena = boss.Arena
	local center = Vector3.new(arena.Center.X, floor, arena.Center.Z)
	if a.Id == "Orbit" then
		local radius = math.min(a.OrbitRadius or 200, math.min(arena.Size.X, arena.Size.Z) / 2)
		if (a :: any).Over then center = Motion.clamp(id, Vector3.new(victim.Root.Position.X, floor, victim.Root.Position.Z)) end -- round his target, not round the court
		current.Impact = Motion.orbit(id, center + Vector3.yAxis * (a.OrbitHeight or 50), radius, a.Laps or 1, a.Speed or 60, now, a.Crouch, (a :: any).Swell)
		aloft(id, w)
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
		aloft(id, w)
		Motion.turn(id)
		wyrmCue(id, "BossTeleport", current, w, root, current.Impact, "depart")
	elseif a.Id == "DescendingThunder" then
		local hush = (a :: any).Hush
		thunderPoints(id, current, w, center)
		if hush then -- wind and rain stand still first; the marks, his clip and the banner wait for its end (stepWyrm), but the seven places are told
			w.Hush = now + hush
			current.Impact = math.max(current.Impact, now + hush + a.Windup)
			e.Model:SetAttribute("AsuraBossAttack", nil)
			local points = {}
			for i, point in w.Points do points[i] = { x = point.X, y = w.Floor, z = point.Z, impact = volley(current, w, i) } end
			Characters.Cue("BossHush", id, { move = a.Id, start = now, finish = w.Hush, radius = a.Radius, points = points })
		else markThunder(id, e, current, w) end
	elseif a.Id == "HeavenlyBreathRun" then
		if (a :: any).Tugs then
			w.Tugs = {}
			for _, before in (a :: any).Tugs do table.insert(w.Tugs :: { number }, current.Impact - before) end
		end
		local hover = Vector3.new(root.X, floor + (a.OrbitHeight or 30), root.Z)
		current.Origin = hover
		Motion.begin(id, "Aerial", hover, now, current.Impact, a.AerialHeight, rotate(forward, -math.rad(a.Arc or 100) / 2), now + (a.Crouch or 0))
		aloft(id, w)
		Motion.turn(id)
		wyrmTell(id, e, current, w, hover, current.Impact, "mark")
	else
		-- He comes round on the floor through the windup. Face turned him up to 55 degrees in one frame and then stopped, and the
		-- wing sweep's 3-stud hop hung his planted paws in the air (23 Dec 2026).
		local storm = (a :: any).Rest ~= nil
		Motion.begin(id, "Aerial", root, now, current.Impact, 0, if storm and a.Id == "AzureTail" then direction(e.Root.CFrame.LookVector, forward) else forward) -- the storm's tail needs no aim
		Motion.turn(id, if storm then a.Windup * 0.9 else nil)
		wyrmTell(id, e, current, w, root, current.Impact, "mark")
	end
end
-- Skarn's rest on the ground, after a blow struck from it, cut short because he saw a spell coming (SpellDodge). Its first `least` seconds are the
-- player's, and all of it is after a flight (he never flies twice running) and once he has begun to bite.
function Service.rouse(id: number, now: number, least: number): boolean
	local current = active[id]
	local w = current and current.Wyrm
	local rest = w and (w.Move :: any).Rest
	if not w or not rest or not w.Resting or w.Bite or now < (w.Ends or math.huge) - rest + least then return false end
	if w.Move.Id == "StormVanish" or w.Move.Id == "HeavenlyBreathRun" or w.Move.Id == "Orbit" then return false end
	local sky = skies[id]
	if sky and #sky.Live > 0 then return false end -- his marks still lie on the floor
	finish(id)
	return true
end
-- Where a step of his sets him down: towards where they are now, no further than it may go and never into them.
local function toward(id: number, e: any, current: Active, studs: number?, leads: number?): Vector3
	local victim = Characters.GetEntity(current.Target)
	if not victim or victim.Fighter.State == "KO" then return e.Root.Position end
	local them = flat(victim.Root.Position + victim.Root.AssemblyLinearVelocity * (leads or 0))
	return Motion.clamp(id, Motion.approach(id, "Lunge", Vector3.new(them.X, e.Root.Position.Y, them.Z), studs or 0))
end
-- The step into the next cut of a movement; a row with a Walk has its own times for all of them (walk).
local function stride(id: number, e: any, current: Active, now: number)
	local cut = row(current)
	local lands = current.Impact + cut.At
	local victim = Characters.GetEntity(current.Target)
	local at = e.Root.Position
	local look = flat(e.Root.CFrame.LookVector)
	current.Look = look
	if victim and victim.Fighter.State ~= "KO" and not cut.Back then current.Off = flat(victim.Root.Position - at).Magnitude end
	if current.Walked then return end
	Motion.begin(id, "Lunge", if cut.Back then Motion.clamp(id, at) else toward(id, e, current, cut.Step, cut.Leads), now, if cut.Till then current.Impact + cut.Till else lands, cut.Rise or 0, look,
		if cut.Rise then now + cut.Crouch elseif cut.From then current.Impact + cut.From else nil)
end
local function walk(id: number, e: any, current: Active, now: number)
	local n = (current.Walked or 0) + 1
	local part = (current.Attack :: any).Walk[n]
	if not part or now < current.Impact + part.From then return end
	current.Walked = n
	Motion.begin(id, "Lunge", toward(id, e, current, part.Step), now, current.Impact + part.Till, 0, flat(e.Root.CFrame.LookVector))
end
-- Where he will stand as this cut lands: where the step under way sets him down, and what his Walk still adds until then.
local function stands(id: number, e: any, current: Active, cut: any): Vector3
	local at, parts, more = Motion.standing(e), (current.Attack :: any).Walk or {}, 0
	for n = (current.Walked or 0) + 1, #parts do
		more += parts[n].Step * math.clamp((cut.At - parts[n].From) / (parts[n].Till - parts[n].From), 0, 1)
	end
	return if more > 0 then toward(id, e, current, flat(at - e.Root.Position).Magnitude + more) else at
end
-- He comes round after them until the blade is on its way (Aim: so far past them to his left).
local function follow(id: number, e: any, current: Active, now: number)
	local cut, victim = row(current), Characters.GetEntity(current.Target)
	if cut.Back or not current.Look or now > current.Impact + cut.At - LOCKED or not victim or victim.Fighter.State == "KO" then return end
	local off = flat(victim.Root.Position - e.Root.Position)
	if off.Magnitude < 0.5 then return end
	local function apart(from: Vector3, to: Vector3): number return (math.atan2(to.X, to.Z) - math.atan2(from.X, from.Z) + math.pi) % (2 * math.pi) - math.pi end
	local from, look = current.Look :: Vector3, flat(e.Root.CFrame.LookVector)
	local wanted, turned = math.clamp(apart(from, off) + math.rad(cut.Aim or 0), -TURN, TURN), apart(from, look)
	local yaw = math.atan2(from.X, from.Z) + turned + math.clamp(wanted - turned, -SWIFT / 60, SWIFT / 60)
	Motion.look(id, Vector3.new(math.sin(yaw), 0, math.cos(yaw)))
end
-- The warning of one cut of a movement but the first, with that cut's own shape.
local function told(id: number, e: any, current: Active)
	local a, cut = current.Attack, row(current)
	local at = if cut.From and cut.From >= cut.At then e.Root.Position else stands(id, e, current, cut) -- or from where he strikes and then steps
	local look, before = flat(e.Root.CFrame.LookVector) * (if cut.Back then -1 else 1), (a :: any).Cuts[current.Pulse] -- he still stands as that one left him
	Characters.Cue("Telegraph", id, { class = Rules.warning(cut.Kind), kind = cut.Kind, counter = select(2, Rules.classify(cut.Kind)), move = a.Id, element = a.Element,
		radius = cut.Radius, arc = cut.Arc, pulse = current.Pulse + 1, moves = true, ends = current.Ended, ox = at.X, oz = at.Z, x = current.Aim.X, y = ground(current), z = current.Aim.Z,
		cx = at.X, cz = at.Z, lx = at.X, lz = at.Z, back = cut.Back, yaw = math.atan2(look.X, look.Z) + math.rad((cut.Aim or 0) - (before and before.Aim or 0)), impact = current.Impact + cut.At })
end
-- The next of a movement's later cuts beside AsuraTelegraph, which only knows the first: "move|which|impact", from the moment it is fixed until it lands.
-- Whoever turns the blade before it aside is shown where it goes from there.
local function follows(id: number, e: any, current: Active)
	local a = current.Attack :: any
	local n = math.max(current.Pulse, 1) + 1
	e.Model:SetAttribute("AsuraNextCut", if a.Cuts[n] and active[id] == current then string.format("%s|%d|%.3f", a.Id, n, current.Impact + a.Cuts[n].At) else nil)
end
-- How it ends: by where they are, not by what they press.
local function choose(id: number, e: any, current: Active, now: number)
	local a, victim = current.Attack :: any, Characters.GetEntity(current.Target)
	local past = endings[id] or {}
	local off = if victim then victim.Root.Position - e.Root.Position else flat(e.Root.CFrame.LookVector) * 5
	local look, away = e.Root.CFrame.LookVector, flat(off).Magnitude
	local one = Rules.ending(a.Ends, Rules.place(look.X, look.Z, off.X, off.Z, off.Y, away - (current.Off or away), a.Near), past, math.random())
	current.Ended, a.Recovery, a.Turned = one.Id, one.Recovery, one.Turned
	add(a, one.Cuts)
	table.insert(past, one.Id)
	if #past > 2 then table.remove(past, 1) end
	endings[id] = past
	follows(id, e, current)
	stride(id, e, current, now)
	told(id, e, current)
end
function Service.start(id: number, attack: Types.Attack, target: number, allowed: { [number]: boolean }?, now: number)
	finish(id)
	local e, victim = Characters.GetEntity(id), Characters.GetEntity(target)
	if not e or not victim or not allowed or not allowed[target] then return end
	attack = unfold(attack)
	local encounter = e.Model:GetAttribute("AsuraEncounter")
	-- No impact inside an encounter handoff: the windup stretches to the readable lead (#16).
	local seen = Characters.Now(true)
	local impact = Rules.impact(seen, attack.Windup)
	if type(encounter) == "string" then impact = Handoff.defer(encounter, impact) end
	local boss = if type(encounter) == "string" then World.Bosses[encounter] else nil
	local wyrm = if encounter == "AzureWyrm" and wyrmMoves[attack.Id] then attack :: any else nil -- the move as his fight lists it: today's or the storm's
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
	local aim = Vector3.new(victim.Root.Position.X, e.Root.Position.Y, victim.Root.Position.Z)
	if not (attack :: any).Follow then aim = Motion.clamp(id, aim) end -- a mark that goes with him goes to the wall too; the body lands inside (land)
	-- A charge reaches its listed distance and no farther (expansion R-01): the marked lane, the strike and the body all stop there.
	-- A bound with Travel (the Twins' Pursuit leap) lands short of a far target and walks the rest; its hit centres on the
	-- capped aim, where the body lands.
	local limit = if attack.Kind == "ShieldCharge" then attack.Radius else (attack :: any).Travel
	if attack.Motion and boss and (boss.Arena :: any).Radius then limit = math.min(limit or BOUND, BOUND) end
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
	if attack.Motion == "Pillar" then impact = Motion.plungeImpact(id, aim, now, impact, (attack :: any).Climb) end
	turnedAside[id] = nil
	active[id] = { Attack = attack, Impact = impact, Origin = origin, Aim = aim, Target = target, Allowed = allowed, Hazard = nil, Pulse = 0, Started = now,
		Release = release, BrakeUntil = brakeUntil, Ground = rootY - 3 + (if gate and gate.Court then COURT_STONE else 0) }
	-- Off until the creator has seen it: Workspace attribute AsuraTrueBlows. A claw or a bite is warned, lands and is drawn at the
	-- front of the body he wears (each form has its own), so nobody behind him is hurt by a paw.
	local shape = if (attack :: any).Front and boss and ((attack :: any).True or workspace:GetAttribute("AsuraTrueBlows")) then Bodies.shapeFor(e.Model, boss.Archetype) else nil
	local ahead = if shape then Bodies.front(shape, e.Model:GetScale()) else nil
	if ahead then -- he turns toward the foe himself: the clamped aim can lie behind him when both stand at the court's edge
		aim = Vector3.new(victim.Root.Position.X, aim.Y, victim.Root.Position.Z)
		active[id].Ahead, active[id].Aim = ahead, aim
	end
	local counter = (attack :: any).Counter or select(2, Rules.classify(attack.Kind))
	if brake then Characters.BrakeTo(id, brake) else Characters.StopMoving(id) end
	Characters.SetGuard(id, false)
	local one = (attack :: any).Cuts and (attack :: any).Cuts[1]
	if attack.Kind ~= "Tail" and not (one and one.Back) then Characters.Face(id, aim) end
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
		local depart = if attack.Depart then seen + attack.Depart * (impact - seen) / math.max(attack.Windup, 0.01) else nil
		-- A lunge strikes at its mark from where it lands. Facing the way he slid, he turned his back on a foe who stood inside his stop.
		local land = Motion.clamp(id, Motion.approach(id, attack.Motion, aim, limit))
		local lunge = attack.Motion == "Lunge" and not AROUND[attack.Kind]
		running = Motion.begin(id, attack.Motion, land, now, impact, (attack :: any).AerialHeight,
			if AROUND[attack.Kind] then look elseif lunge then direction(aim - land, look) else nil, depart,
			if run then { Bound = attack.Radius, Speed = (attack :: any).RunSpeed or 16 } else nil, (attack :: any).Climb) == true
		if lunge then Motion.plant(id, look) end
		-- The hunt's leaps (DrustHunt): he comes round, no snap; before his pounce while he slows down, so that nothing moves in his stillness.
		if (attack :: any).Follow then Motion.turn(id, 0.35) elseif (attack :: any).Climb then Motion.turn(id, 0.9) end
		-- His lane hurts from where he lands to his mark, never where he passed long before (the lane is LANE studs round this line).
		if lunge and (attack.Kind == "PerilousThrust" or attack.Kind == "ShieldCharge") then active[id].From = from(land, aim) end
		if (attack :: any).Round then active[id].From = nil end -- a circle round his mark, no lane
		if brake then Motion.brakeFirst(id, brake, brakeUntil :: number) end -- the leap leaves from the brake's end
	end
	-- run: the charge runs before its bound (BossMotion.begin), so the client plays the running clip (IronChargeRun) over the planted one.
	if (attack :: any).Follow then active[id].Locks = impact - (attack :: any).Follow end
	if (attack :: any).Cuts then follows(id, e, active[id]); stride(id, e, active[id], now) end
	local feet = if AROUND[attack.Kind] and not ahead then (if one then stands(id, e, active[id], one) elseif attack.Motion then Motion.standing(e) else origin) else nil
	-- Every blow of a move of several, from its first warning on: the warning of a later one leaves only as the one before it lands, too late for a
	-- sound on a slow connection (24 Dec 2026). Waves and bolts have their own cues.
	local cuts = nil
	if Rules.pulseCount(attack) > 1 and (string.find(attack.Kind, "^Perilous") or attack.Kind == "Tail") then
		cuts = {}
		for n = 0, Rules.pulseCount(attack) - 1 do cuts[n + 1] = impact + Rules.pulseOffset(attack, n) end
	end
	local back = one and one.Back
	if back then look = -flat(e.Root.CFrame.LookVector) end -- he does not turn for it: behind him, wherever they are
	Characters.Cue("Telegraph", id, { class = warning, move = attack.Id, kind = attack.Kind, counter = counter, impact = release or impact, back = back,
		radius = if ahead then (attack :: any).Front else attack.Radius, ox = (active[id].From or origin).X, oz = (active[id].From or origin).Z, x = mark.X, y = ground(active[id]), z = mark.Z,
		cx = feet and feet.X, cz = feet and feet.Z, yaw = feet and math.atan2(look.X, look.Z) + math.rad(one and one.Aim or 0), arc = feet and (attack.Arc or if attack.Kind == "PerilousCut" then 150 else nil), duration = attack.Duration, element = attack.Element,
		moves = if (attack :: any).Cuts then true else nil, -- he steps and turns until the blade falls: a mark on the ground must go with him
		lx = if feet and (attack :: any).Cuts then feet.X else nil, lz = if feet and (attack :: any).Cuts then feet.Z else nil, -- and lies where this step sets him down
		motion = attack.Motion, pulse = 1, cuts = cuts, land = if release then impact else nil, run = if running then true else nil,
		height = if attack.Kind == "Shockwave" then (attack.Height or 6) - (ground(active[id]) - (rootY - 3)) else nil, -- over the mark, where the wave stops hurting
		parts = if attack.Kind == "Pattern" then Hazards.partsCue(attack, origin, aim, release or impact) else nil, -- every spot and lane, warned from the cast
		target = if active[id].Locks then target else nil, lock = active[id].Locks, -- the mark goes with this player until then
		finale = if (attack :: any).Finale then true else nil }) -- a phase's Once move (BossTactics): BossEffects flashes before contact
	if (attack :: any).Firm then brace(id, active[id], now) end
end
-- A body feint or a flourish of the glaive: the motion only, no warning, no impact. He stands for it and any hit interrupts it like a real move.
function Service.feint(id: number, name: string, now: number)
	local spec = Rules.FeintMoves[name]
	local e = Characters.GetEntity(id)
	if not spec or not e then return end
	finish(id)
	local seen = Characters.Now(true)
	active[id] = { Attack = { Id = name, Kind = "Feint", Windup = spec.Length, Radius = 0, Damage = 0, Posture = 0 } :: any, Impact = seen + spec.Length, Origin = e.Root.Position, Aim = e.Root.Position, Target = id, Allowed = nil, Hazard = nil, Pulse = 0 }
	Characters.StopMoving(id)
	Characters.Cue("BossSwing", id, { move = name, impact = seen + spec.Contact })
end
-- The final pulse of an attack in progress (the Twins' one-perilous-at-a-time rule), else nil. A hazard a Hold left
-- running still counts until it ends: the boss is free, but his rings are not spent.
-- The floor a boss fights on (fightFloor), for a weapon-art wave thrown outside this service (AIService).
function Service.floor(id: number, e: any, boss: World.BossDef?, gate: any): number
	return fightFloor(id, e, boss, gate)
end
function Service.soared(id: number): boolean
	local did = soared[id] == true
	soared[id] = nil
	return did
end
function Service.turnedAside(id: number): boolean return turnedAside[id] == true end
-- His follow-through ends here, and what he does next runs out of it; not while a deflect holds him open. True: he is free.
function Service.runOn(id: number): boolean
	local current = active[id]
	if not current or not current.Open or current.Turned then return false end
	finish(id, true)
	return true
end
function Service.lastImpact(id: number, own: boolean?): number? -- own: of his body alone, not of what he has let go
	local pending: number? = nil
	for _, r in (if own then {} else released[id] or {}) do
		if not pending or r.Last > pending then pending = r.Last end
	end
	local current = active[id]
	if not current then return pending end
	local w = current.Wyrm
	local last: number
	if not w then
		last = lastCut(current, true)
			+ (if current.Attack.Kind == "Shockwave" then current.Attack.Radius / (current.Attack.Speed or 36) else 0) -- a ring is his blow until it has run out
	elseif w.Ends then
		last = w.Ends
	else
		last = if w.Move.Id == "DescendingThunder" then volley(current, w, #w.Points)
			elseif w.Move.Id == "HeavenlyBreathRun" then current.Impact + (w.Move.Duration or 3) else current.Impact
	end
	return if pending and pending > last then pending else last
end
-- Wind on a fighter: up to `studs` along `way` within `span` seconds. It stops at the fight box's edge, 42 studs short of the open rim: a hit near
-- the edge staggers the fighter but never throws them off the summit (PLACIDUSAX_STUDY.md 6.8). Only a fighter's own step goes over.
local function carried(p: Vector3, way: Vector3, studs: number): number
	local arena = World.Bosses.AzureWyrm.Arena
	return gustReach(p.X - arena.Center.X, p.Z - arena.Center.Z, way.X, way.Z, arena.Size.X / 2, arena.Size.Z / 2, studs)
end
function Service.push(victim: any, way: Vector3, reach: number, span: number): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = "AzureWyrmGust"
	local velocity = Instance.new("LinearVelocity")
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	velocity.PrimaryTangentAxis, velocity.SecondaryTangentAxis = Vector3.xAxis, Vector3.zAxis
	velocity.PlaneVelocity = Vector2.new(way.X, way.Z) * (reach / span)
	velocity.MaxForce = victim.Root.AssemblyMass * 1500
	velocity.Parent = attachment
	attachment.Parent = victim.Root
	game:GetService("Debris"):AddItem(attachment, span)
	return attachment
end
local function push(w: WyrmAttack, victim: any, way: Vector3, studs: number, span: number)
	local reach = carried(victim.Root.Position, way, studs)
	if reach >= 1 then table.insert(w.Gusts, Service.push(victim, way, reach, span)) end
end
-- The storm's breath in: everyone within his reach is drawn a few studs towards him. It hurts nobody.
local function tug(current: Active, w: WyrmAttack)
	for target in current.Allowed or {} do
		local victim = Characters.GetEntity(target)
		if not victim or not victim.Model.Parent or victim.Respawning or victim.Fighter.State == "KO" then continue end
		local inward = flat(current.Origin - victim.Root.Position)
		if inward.Magnitude > w.Move.Radius then continue end
		-- on top of his own way in: a wind that draws you must never slow you down
		local way = direction(inward, w.Forward)
		local own = math.max(0, (victim.Root.AssemblyLinearVelocity or Vector3.zero):Dot(way)) * 0.3
		push(w, victim, way, math.min((w.Move :: any).Tug + own, inward.Magnitude), 0.3)
	end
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
			if offset.Magnitude < ((a :: any).Safe or 0) then continue end -- under him: the storm goes out over their heads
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
			local result = Characters.ApplyArea(id, target, a.Damage, a.Posture, true)
			if result ~= "Hit" and (result == "KO" or not (a :: any).Gale) then continue end -- a gale also carries whoever it could not hurt
			push(w, victim, direction(p - point, w.Forward), a.Gust, 0.4) -- away from him, as the wind is drawn, not from the court's middle
		else
			Characters.ApplyBossAttack(id, target, a.Damage, a.Posture, a.Kind)
		end
	end
end
-- One mark or bolt of the sky's own: drawn as his thunder's. It can be met like any thrown thing (Barrage: guard, deflect or dodge), which
-- the seven of the volley cannot. Only the first of a fight has a banner.
local function boltCue(id: number, sky: Sky, point: Vector3, when: number, stage: string, order: boolean?)
	Characters.Cue(if order then "Telegraph" else "BossHazard", id, { move = "DescendingThunder", kind = "Barrage", element = "Thunder", stage = stage, stray = true, class = Rules.warning("Barrage"),
		counter = "Catch", target = nil, impact = when, start = when, radius = sky.Spec.Radius, x = point.X, y = sky.Floor, z = point.Z, fx = 0, fz = -1, ox = point.X, oy = sky.Floor, oz = point.Z })
end
-- When the sky may mark: never in the hush, the volley or the breath, whose answers it would spoil; never while he is down; and only so that its bolt
-- lands at least 0.9 s from any blow of his, so nobody has to answer two things at once or is struck while the wind still carries them.
local CLEAR = 0.9
local MOST = 4 -- bolts of one beat
local function skyMay(current: Active?, now: number, impact: number): boolean
	local w = current and current.Wyrm
	if not current or not w then return false end
	local id = w.Move.Id
	if w.Ends then -- spent: until his next attack can land, and after the gale only once the feet are back on the ground
		if w.Bite and not w.Bite.Done and math.abs(impact - w.Bite.Impact) < CLEAR then return false end
		local free = w.Ends + (if w.Resting then 0 else (w.Move :: any).Rest or 0)
		return impact <= free and (id ~= "WingSweep" or now >= current.Impact + CLEAR)
	end
	if id == "Orbit" then return w.Stage == 0 and impact <= current.Impact + w.Move.Windup - CLEAR end
	return id == "StormVanish"
end
-- Whom he is on: his target while that fighter is up and in the fight, else any other who is.
local function quarry(current: Active): any?
	local allowed = current.Allowed or {}
	local function up(id: number): any?
		local victim = Characters.GetEntity(id)
		return if victim and allowed[id] and victim.Fighter.State ~= "KO" and not victim.Respawning then victim else nil
	end
	local victim = up(current.Target)
	if victim then return victim end
	for other in allowed do
		victim = up(other)
		if victim then current.Target = other; return victim end
	end
	return nil
end
local function stepSky(id: number, e: any, now: number)
	local sky = skies[id]
	if not sky then return end
	local state = if e then e.Fighter.State else "KO"
	if state == "KO" or state == "StanceBroken" or state == "DeathblowVictim" then
		if #sky.Live > 0 then
			sky.Live = {}
			Characters.Cue("BossHazardCancel", id, { move = "DescendingThunder", boss = "AzureWyrm" })
		end
		if state == "KO" then skies[id] = nil end
		return
	end
	local spec = sky.Spec
	for i = #sky.Live, 1, -1 do
		local bolt = sky.Live[i]
		if now < bolt.Impact then continue end
		table.remove(sky.Live, i)
		for target in sky.Allowed do
			local victim = Characters.GetEntity(target)
			if not victim or not victim.Model.Parent or victim.Respawning or victim.Fighter.State == "KO" then continue end
			if sky.Struck[target] == now then continue end -- friends who stand together: one beat strikes each of them once
			local p = victim.Root.Position
			if p.Y >= sky.Floor and p.Y <= sky.Floor + spec.Height and flat(p - bolt.At).Magnitude <= spec.Radius then
				sky.Struck[target] = now
				;(Characters :: any).ApplyBossAttack(id, target, spec.Damage, spec.Posture, "Barrage", true) -- from above: met whichever way the player looks
			end
		end
		boltCue(id, sky, bolt.At, now, "strike")
	end
	for i = #sky.Caught, 1, -1 do -- caught: it gathers in the raised guard and goes home
		local caught = sky.Caught[i]
		local catcher = Characters.GetEntity(caught.Player)
		if not catcher or catcher.Fighter.State == "KO" then table.remove(sky.Caught, i)
		elseif not caught.Lands then
			local p = catcher.Root.Position
			caught.Lands = now + spec.Return
			Characters.Cue("BossBoltBack", id, { source = caught.Player, start = now, impact = caught.Lands, x = p.X, y = p.Y, z = p.Z })
		elseif now >= caught.Lands then
			table.remove(sky.Caught, i)
			Characters.ApplyArea(caught.Player, id, spec.Back, spec.BackPosture, true)
		end
	end
	local current = active[id]
	local gale = current and current.Wyrm
	if current and gale and (gale.Move :: any).Meet and not gale.Met and sky.Told and now < current.Impact then
		-- Two of his things meet: a bolt is marked, before the wind comes, where it would carry his target, and falls CLEAR after it. Whoever has
		-- stepped aside by then, or stands behind him, is carried elsewhere or not at all.
		gale.Met = true
		local prey = quarry(current)
		local from = if prey then flat(prey.Root.Position - e.Root.Position) else nil
		if prey and from and from.Magnitude <= gale.Move.Radius then
			local way = direction(from, gale.Forward)
			local to = prey.Root.Position + way * carried(prey.Root.Position, way, gale.Move.Gust or 0)
			local bolt = { At = Vector3.new(to.X, sky.Floor, to.Z), Impact = current.Impact + CLEAR }
			table.insert(sky.Live, bolt)
			boltCue(id, sky, bolt.At, bolt.Impact, "mark")
			sky.Next = math.max(sky.Next, bolt.Impact)
		end
	end
	local windup, seen = if sky.Told then spec.Windup else spec.First, Characters.Now(true)
	if now < sky.Next or not skyMay(current, now, seen + windup) then return end
	local standing = {}
	for target in sky.Allowed do
		local victim = Characters.GetEntity(target)
		if victim and victim.Model.Parent and not victim.Respawning and victim.Fighter.State ~= "KO" then table.insert(standing, target) end
	end
	if #standing == 0 then return end
	table.sort(standing)
	-- Everyone has the sky to answer that a single player has. More than MOST at once and it goes round, so no one of a group is left out or hunted.
	for _ = 1, math.min(#standing, MOST) do
		sky.Turn = sky.Turn % #standing + 1
		local p = Characters.GetEntity(standing[sky.Turn]).Root.Position
		local bolt = { At = Vector3.new(p.X, sky.Floor, p.Z), Impact = seen + windup }
		table.insert(sky.Live, bolt)
		boltCue(id, sky, bolt.At, bolt.Impact, "mark", not sky.Told)
		sky.Told = true
	end
	sky.Left = (if sky.Left > 0 then sky.Left else spec.Chain) - 1
	local w = (current :: Active).Wyrm :: WyrmAttack
	local up = not w.Ends and (w.Move.Id == "Orbit" or w.Move.Id == "StormVanish")
	local life = math.clamp((e.Fighter.ActiveHP or 1) / math.max(e.Fighter.MaxHP or 1, 1), 0, 1)
	sky.Next = seen + (if sky.Left > 0 then spec.Gap elseif up then spec.Flight else spec.Low + (spec.Every - spec.Low) * life)
end
-- The bite in his rest (BossAttackCatalog BITE). It is met like a thrown thing (Barrage): guard, deflect or dodge.
local function biteCue(id: number, bite: any, w: WyrmAttack, spec: any, kind: string, stage: string, when: number, root: Vector3)
	Characters.Cue(kind, id, { move = "Strike", kind = "Barrage", stage = stage, bite = true, class = Rules.warning("Barrage"), counter = "Deflect", target = bite.Prey,
		impact = when, start = when, lock = bite.Impact - spec.Lock, radius = spec.Radius, x = bite.Point.X, y = w.Floor, z = bite.Point.Z,
		fx = w.Forward.X, fz = w.Forward.Z, ox = root.X, oy = root.Y, oz = root.Z })
end
local function stepBite(id: number, e: any, current: Active, w: WyrmAttack, now: number)
	local spec, bite = (w.Move :: any).Bite, w.Bite
	if not spec then return end
	if bite and bite.Done then
		if bite.Turned then -- told in the next step, never inside the event it was heard in
			bite.Prey, bite.Turned = bite.Turned, nil
			biteCue(id, bite, w, spec, "BossHazard", "turned", now, e.Root.Position)
		end
		return
	end
	local root = e.Root.Position
	local function face(prey: any, by: number) -- his head goes with its prey, but never past the angle he snaps in
		local look = direction(e.Root.CFrame.LookVector, w.Forward)
		local to = direction(prey.Root.Position - root, look)
		local turn = math.atan2(look.X * to.Z - look.Z * to.X, look:Dot(to))
		w.Forward = rotate(look, math.clamp(turn, -math.acos(spec.Front), math.acos(spec.Front)))
		local over = math.max(by, now + 0.45)
		Motion.begin(id, "Aerial", root, now, over, 0, w.Forward)
		Motion.turn(id, over - now)
		return root + w.Forward * spec.Ahead
	end
	if not bite then
		if root.Y > w.Stand + 3 or e.Fighter.State == "Hitstun" then return end
		local look = direction(e.Root.CFrame.LookVector, w.Forward)
		local prey, near = nil, spec.Sight
		for target in current.Allowed or {} do
			local victim = Characters.GetEntity(target)
			if not victim or not victim.Model.Parent or victim.Respawning or victim.Fighter.State == "KO" then continue end
			local to = flat(victim.Root.Position - root)
			if to.Magnitude <= near and direction(to, look):Dot(look) >= spec.Front then prey, near = victim, to.Magnitude end
		end
		if not prey then return end
		local impact = Rules.impact(Characters.Now(true), spec.Windup)
		local sky = skies[id]
		for _, bolt in if sky then sky.Live else {} do -- never at one moment with a bolt that is already on its way: he waits, and warns no longer than ever
			if math.abs(bolt.Impact - impact) < CLEAR then return end
		end
		if not w.Snap then w.Snap = now + math.random() * spec.Wait end
		if now < w.Snap then return end
		w.Bite = { Impact = impact, Prey = prey.Id, Point = face(prey, impact - spec.Lock), Met = {} }
		w.Ends = impact + (if math.random() < spec.Brief then spec.Dash else spec.Open)
		e.Model:SetAttribute("AsuraTelegraph", string.format("%s|%s|%.3f", Rules.warning("Barrage"), "Strike", impact))
		biteCue(id, w.Bite, w, spec, "Telegraph", "mark", impact, root)
		return
	end
	if e.Fighter.State == "Hitstun" then -- the palm: it never comes
		bite.Done = true
		e.Model:SetAttribute("AsuraTelegraph", nil)
		Characters.Cue("BossHazardCancel", id, { move = "Strike", boss = "AzureWyrm" })
		if skies[id] then skies[id].Live = {} end -- it takes every mark of his off the screens: none of them may still strike
		return
	end
	if not bite.Locked and now >= bite.Impact - spec.Lock then
		bite.Locked = true
		local prey = Characters.GetEntity(bite.Prey)
		if prey then bite.Point = face(prey, bite.Impact) end
		biteCue(id, bite, w, spec, "BossHazard", "lock", bite.Impact, root)
	end
	if now < bite.Impact then return end
	bite.Done = true
	for target in current.Allowed or {} do
		local victim = Characters.GetEntity(target)
		if not victim or not victim.Model.Parent or victim.Respawning or victim.Fighter.State == "KO" then continue end
		local p = victim.Root.Position
		if p.Y >= w.Floor and p.Y <= w.Floor + spec.Height and flat(p - bite.Point).Magnitude <= spec.Radius then
			bite.Met[target] = now
			Characters.ApplyBossAttack(id, target, spec.Damage, spec.Posture, "Barrage")
		end
	end
	biteCue(id, bite, w, spec, "BossHazard", "strike", now, root)
end
-- In the storm he turns on the ground as fast as his paws can step round (his turning clips: 60 degrees in 1.1 s) and no faster: in a rest so far as
-- that gets him. Whoever stands further round is behind him, where his tail is (AIService.updateWyrm).
local STEP_ROUND = math.rad(50) -- a second; the eased turn is half as fast again in its middle
local function stepWyrm(id: number, e: any, current: Active, w: WyrmAttack, now: number)
	if not current.Allowed or next(current.Allowed) == nil then Service.cancel(id); return end
	if w.Ends then
		if w.Resting then stepBite(id, e, current, w, now) end
		if now < w.Ends then return end
		local rest = (w.Move :: any).Rest
		if rest and not w.Resting then -- he comes round to his target, a few steps closer, and can be hit
			local target = quarry(current)
			local look = direction(e.Root.CFrame.LookVector, w.Forward)
			local soar = (w.Move :: any).Soar
			if soar and target and e.Fighter.State ~= "Hitstun" and math.random() < soar.Chance then -- or he sweeps up out of the blow instead, unless he reels
				local allowed = current.Allowed
				finish(id, true)
				soared[id] = true
				Service.start(id, soar.Move, target.Id, allowed, now)
				return
			end
			w.Resting, w.Ends = true, now + rest
			e.Model:SetAttribute("AsuraBossAttack", nil)
			e.Model:SetAttribute("AsuraResting", true) -- anchored, but on his paws (BossFlight.standing)
			local to = if target then flat(target.Root.Position - e.Root.Position) else Vector3.zero
			local toward = direction(to, look)
			local off = math.atan2(look.X * toward.Z - look.Z * toward.X, look:Dot(toward))
			local way = rotate(look, math.clamp(off, -STEP_ROUND * rest, STEP_ROUND * rest))
			local closer = math.clamp(to.Magnitude - (if (w.Move :: any).Bite then (w.Move :: any).Bite.Ahead + 2 else math.huge), 0, (w.Move :: any).Prowl or 0)
			Motion.begin(id, "Aerial", e.Root.Position + way * closer, now, now + rest, 0, way)
			Motion.turn(id, math.max(math.min(math.abs(off) / STEP_ROUND, rest), 0.2))
		else finish(id) end
		return
	end
	local a = w.Move
	if w.Hush then
		if now < w.Hush then return end
		w.Hush = nil
		e.Model:SetAttribute("AsuraBossAttack", a.Kind)
		markThunder(id, e, current, w)
	end
	while w.Tugs and w.Tugs[current.Pulse + 1] and now >= w.Tugs[current.Pulse + 1] do
		current.Pulse += 1
		tug(current, w)
	end
	if a.Id == "StormVanish" and w.Stage == 0 and now >= (w.Departure or math.huge) then
		w.Stage = 1
		current.Impact = math.max(current.Impact, now + a.Windup)
		local near = (a :: any).Near
		local target = if near then quarry(current) else nil
		if target then -- the storm comes back beside where his target is now, on the side of the court's middle
			local c, root = World.Bosses.AzureWyrm.Arena.Center, e.Root.Position
			local mark = Vector3.new(target.Root.Position.X, w.Floor, target.Root.Position.Z)
			local inward = direction(Vector3.new(c.X, w.Floor, c.Z) - mark, w.Forward)
			local left, right = mark + rotate(inward, math.pi / 4) * near, mark + rotate(inward, -math.pi / 4) * near
			current.Aim = Motion.clamp(id, if flat(left - root).Magnitude > flat(right - root).Magnitude then left else right)
		end
		w.PriorProtection = e.Fighter.InvulnerableUntil
		w.ProtectedUntil = current.Impact
		e.Fighter.InvulnerableUntil = math.max(e.Fighter.InvulnerableUntil, current.Impact)
		Motion.begin(id, "Aerial", e.Root.Position, now, current.Impact, 0, w.Forward)
		wyrmCue(id, "BossTeleport", current, w, current.Aim, current.Impact, "warn")
	end
	if now < current.Impact then return end
	if a.Id == "Orbit" and w.Stage == 0 then
		local target = quarry(current) or (if current.Allowed[current.Target] then Characters.GetEntity(current.Target) else nil) -- nobody is up: where he fell
		local mark = if target then target.Root.Position else current.Aim
		local aim = Motion.clamp(id, Vector3.new(mark.X, w.Stand, mark.Z))
		current.Aim = Motion.clamp(id, Motion.approach(id, "Aerial", aim, nil))
		current.Origin = e.Root.Position
		current.Impact = Rules.impact(Characters.Now(true), a.Windup)
		w.Stage = 1
		wyrmTell(id, e, current, w, current.Aim, current.Impact, "dive")
		local heading = e.Root.CFrame.LookVector -- the lap's tangent as it ends
		Motion.begin(id, "Aerial", current.Aim, now, current.Impact, a.AerialHeight)
		aloft(id, w)
		Motion.carry(id, Vector3.new(heading.X, 0, heading.Z).Unit * (a.Speed or 60))
	elseif a.Id == "StormVanish" then
		local point = Vector3.new(current.Aim.X, w.Stand, current.Aim.Z)
		local prey = if (a :: any).Near then quarry(current) else nil -- the storm comes back looking at its target: he has no time to turn after
		Characters.Teleport(id, CFrame.lookAt(point, point + direction((if prey then prey.Root.Position else current.Origin) - point, w.Forward)))
		wyrmCue(id, "BossTeleport", current, w, current.Aim, now, "arrive")
		w.Ends = now + 0.75
	elseif a.Id == "DescendingThunder" then
		while current.Pulse < #w.Points and now >= volley(current, w, current.Pulse + 1) do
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
			aloft(id, w)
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
local function strikeCue(a: any, current: Active, root: CFrame, now: number, hits: { number }): { [string]: any }
	local ahead = direction(root.LookVector, Vector3.zAxis) * (if a.Back then -1 else 1)
	local lane = a.Kind == "PerilousThrust" or a.Kind == "ShieldCharge"
	local point = if lane or a.Kind == "Hurl" then current.Aim elseif a.Kind == "PerilousCut" then root.Position + ahead * (a.Radius * 0.5)
		elseif current.Ahead then root.Position + ahead * current.Ahead else root.Position
	return { move = a.Id, kind = a.Kind, element = a.Element, at = now, pulse = current.Pulse + 1,
		x = point.X, y = ground(current), z = point.Z, ox = (if current.From then root.Position else current.Origin).X, oz = (if current.From then root.Position else current.Origin).Z,
		yaw = math.atan2(ahead.X, ahead.Z), radius = if current.Ahead then (a :: any).Front else a.Radius, ahead = current.Ahead,
		-- The sizes the hit test below uses, defaults included.
		ends = current.Ended, arc = if a.Kind == "PerilousCut" then a.Arc or 150 else a.Arc, width = if lane and not (a :: any).Round then 5 else nil,
		height = if a.Kind == "PerilousSweep" or a.Kind == "Tail" then a.Height or 5 else a.Height, hits = hits }
end
-- What stands between two points, fighters aside. `solid`: only what a body would run into.
local function barrier(from: Vector3, to: Vector3, solid: boolean): RaycastResult?
	local fighters = {}
	for _, other in Characters.Entities() do table.insert(fighters, other.Model) end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = fighters
	if solid then params.RespectCanCollide = true end
	return workspace:Raycast(from, to - from, params)
end
local function strike(id: number, current: Active, now: number)
	local e = Characters.GetEntity(id)
	if not e then return end
	local a: any = row(current)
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
			within = (if (a :: any).Round then Vector3.new(p.X - aim.X, 0, p.Z - aim.Z).Magnitude <= a.Radius else Rules.segmentHit(p.X, p.Z, origin.X, origin.Z, aim.X, aim.Z, 5)) and math.abs(delta.Y) < 8
			if within and (a :: any).Round then within = barrier(e.Root.Position, p, true) == nil end -- a column he sprang against shields whoever stands behind it
		elseif a.Kind == "PerilousCut" then
			local look = e.Root.CFrame.LookVector * (if a.Back then -1 else 1)
			within = Rules.cutHit(look.X, look.Z, flat.X, flat.Z, a.Radius, a.Arc or 150) and delta.Y > -8 and delta.Y < (if a.At then a.Height else 8)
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
			Characters.ApplyBossAttack(id, target, damage, a.Posture * damage / math.max(a.Damage, 1), a.Kind, nil, nil,
				if a.At then { Light = a.Light, Began = current.Started :: number }
				elseif a.Whole then { Light = current.Pulse + 1 < Rules.pulseCount(a), Began = current.Started :: number } else nil)
			table.insert(hits, target)
		end
	end
	table.sort(hits)
	local cue = strikeCue(a, current, e.Root.CFrame, now, hits)
	if current.Pillar then cue.radius, cue.pillar = radius, true end
	Characters.Cue("BossStrike", id, cue)
end
-- What the last cut of a movement opens in the ground (a row's Opens): laid the way his target stands as the blade lands, never out of his back, and only then
-- told to anybody. It hurts by itself while he stands open. `stray`: his own body does nothing for it.
local function split(id: number, e: any, current: Active, now: number)
	local opens, victim = (current.Attack :: any).Opens, Characters.GetEntity(current.Target)
	local at, look = e.Root.Position, direction(e.Root.CFrame.LookVector, Vector3.zAxis)
	local way = if victim then direction(victim.Root.Position - at, look) else look
	if way:Dot(look) < 0.5 then way = look end
	local aim = at + way * opens.Radius
	local list = released[id] or {}
	table.insert(list, { Hazard = Hazards.new(opens, at, aim, now, current.Allowed), Move = opens.Id, LastWave = now + opens.Last, Last = now + opens.Last })
	released[id] = list
	Characters.Cue("Telegraph", id, { class = Rules.warning(opens.Kind), kind = opens.Kind, counter = select(2, Rules.classify(opens.Kind)), move = opens.Id, stray = true, pulse = 2,
		impact = now + opens.Parts[1].Delay, radius = opens.Radius, height = opens.Height, x = aim.X, y = ground(current), z = aim.Z, ox = at.X, oz = at.Z, parts = Hazards.partsCue(opens, at, aim, now) })
end
-- He lets go of a thrown stone: its landing is fixed now and never follows anyone. Anything solid but a fighter between his
-- hands and that spot (a pillar) takes it: it bursts at the struck part's centre, or where it struck a wider one. Clients get
-- the landing for the flight on ShockwaveLock, as a foe's thrown wave sends it (AIService).
local function letGo(id: number, current: Active)
	local a = current.Attack
	local from = current.Origin + Vector3.yAxis * 3
	local to = Vector3.new(current.Aim.X, from.Y, current.Aim.Z)
	local hit = barrier(from, to, false)
	if hit then
		local centre = if hit.Instance:IsA("BasePart") then hit.Instance.Position else hit.Position
		if flat(centre - hit.Position).Magnitude > PILLAR_BURST then centre = hit.Position end
		current.Aim, current.Pillar = Vector3.new(centre.X, current.Origin.Y, centre.Z), true
	end
	Characters.Cue("ShockwaveLock", id, { kind = a.Kind, move = a.Id, impact = current.Impact, target = current.Target,
		radius = if current.Pillar then PILLAR_BURST else a.Radius, pillar = current.Pillar,
		x = current.Aim.X, y = ground(current), z = current.Aim.Z, ox = current.Origin.X, oz = current.Origin.Z })
end
-- The mark that went with his target stops where the target is now: from here on he comes round to it, springs and lands short of it. What stands in
-- his way stops him, and then the blow lands there too, never on the far side of a column.
local function lock(id: number, e: any, current: Active, now: number)
	local a, victim = current.Attack, Characters.GetEntity(current.Target)
	current.Locks = nil
	if victim and victim.Fighter.State ~= "KO" then
		local way = flat(victim.Root.Position - current.Origin)
		local reach = math.min(way.Magnitude, (a :: any).Travel or math.huge)
		current.Aim = Vector3.new(current.Origin.X, current.Aim.Y, current.Origin.Z) + direction(way, e.Root.CFrame.LookVector) * reach
	end
	local spare = (a :: any).Spare
	if spare then
		local out = flat(current.Aim - Vector3.new(spare.X, 0, spare.Z))
		if out.Magnitude < spare.Radius then
			local edge = direction(out, direction(current.Origin - Vector3.new(spare.X, 0, spare.Z), Vector3.zAxis)) * spare.Radius
			current.Aim = Vector3.new(spare.X + edge.X, current.Aim.Y, spare.Z + edge.Z)
		end
	end
	local look = direction(current.Aim - current.Origin, e.Root.CFrame.LookVector)
	local land = Motion.clamp(id, Motion.approach(id, a.Motion :: any, current.Aim))
	local leaves = current.Impact - (a.Windup - (a.Depart or 0)) -- the spring keeps its time, however long he stood still
	Motion.begin(id, a.Motion :: any, land, now, current.Impact, (a :: any).AerialHeight, direction(current.Aim - land, look), leaves)
	Motion.plant(id, look)
	Motion.turn(id, (current.Impact - now) * 0.9)
	local short = flat(Motion.standing(e) - land)
	if short.Magnitude > 1 then current.Aim += short end
	Characters.Cue("ShockwaveLock", id, { kind = a.Kind, move = a.Id, impact = current.Impact, target = current.Target, radius = a.Radius,
		x = current.Aim.X, y = ground(current), z = current.Aim.Z, ox = current.Origin.X, oz = current.Origin.Z })
end
function Service.step(id: number, now: number): boolean
	stepSky(id, Characters.GetEntity(id), now)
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
	-- A blow into the storm's rest makes him flinch and no more: the opening is the player's to use, with a heavy too.
	local open = current.Turned or current.Wyrm and current.Wyrm.Ends and (current.Attack :: any).Rest
	if not e or e.Fighter.State == "KO" or e.Fighter.State == "StanceBroken" or e.Fighter.State == "DeathblowVictim"
		or e.Fighter.State == "Hitstun" and not open or e.Fighter.State == "GuardBroken" then finish(id); return false end
	if (current.Attack :: any).Firm then brace(id, current, now) end -- it ends as the spell lands
	if not (current.BrakeUntil and now < current.BrakeUntil) then Characters.StopMoving(id) end -- the lead-in brake runs its course
	if (current.Attack :: any).Cuts and not current.Open then follow(id, e, current, now) end
	if (current.Attack :: any).Walk then walk(id, e, current, now) end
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
	if current.Locks and now >= current.Locks then lock(id, e, current, now) end
	if now < current.Impact then
		-- A claw, a bite or a cut lands where he faces, so he goes on turning to its warning (a Face order is spent after 0.25 s), and so
		-- does whoever throws a volley: begun on his way back, it left him with his back to them. The aim was fixed with the warning: a
		-- player who has moved since is not followed.
		if (current.Attack :: any).Cuts then return true end
		if current.Ahead or ((AROUND[current.Attack.Kind] or current.Attack.Kind == "Barrage") and not current.Attack.Motion) then Characters.Face(id, current.Aim) end
		return true
	end
	local a = current.Attack
	local kind = a.Kind
	if kind == "Feint" then -- a move that was never going to land: nothing to answer, nothing to deflect
		finish(id)
		return false
	elseif kind == "PerilousSweep" or kind == "PerilousThrust" or kind == "PerilousCut" or kind == "PerilousGrab" or kind == "Tail" or kind == "ShieldCharge"
		or kind == "Hurl" then
		if (a :: any).Ends and not current.Ended and current.Pulse == Rules.pulseCount(a) then
			if now >= lastCut(current) + CHOSEN then choose(id, e, current, now) end
		elseif now >= current.Impact + Rules.pulseOffset(a, current.Pulse) then
			strike(id, current, now)
			current.Pulse += 1
			if (a :: any).Cuts then follows(id, e, current) end
			if (a :: any).Opens and current.Pulse == Rules.pulseCount(a) then split(id, e, current, now) end
			if (a :: any).Cuts and current.Pulse < Rules.pulseCount(a) then
				stride(id, e, current, now)
				told(id, e, current)
			elseif (a :: any).Ends and not current.Ended then
				return true
			elseif current.Pulse < Rules.pulseCount(a) then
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
			table.insert(list, { Hazard = current.Hazard :: Hazards.Hazard, Move = a.Id, LastWave = current.LastWave, Last = Service.lastImpact(id) :: number })
			released[id] = list
			current.LastWave = nil -- the rings queued on clients are still coming, so finishing the attack does not retract them
			finish(id, true)
		end
	end
	return true
end
return Service
