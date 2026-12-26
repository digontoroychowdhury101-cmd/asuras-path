--!strict
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Characters = require(script.Parent.CharacterService)
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local Bodies = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossBodies)
local Weapons = require(game:GetService("ReplicatedStorage").AsurasPath.Simulation.WeaponSchema)
local Motion = {}
type Orbit = { Center: Vector3, Radius: number, Angle: number, Radians: number, Launch: number, Hold: number, Face: Vector3, Swell: number }
type Flight = { From: Vector3, To: Vector3, Start: number, Impact: number, Height: number, Kind: string,
	Perch: Vector3, Anchored: boolean, Clear: number, Face: Vector3?, Planted: Vector3?, Orbit: Orbit?, Depart: number?, BrakeFrom: Vector3?, BrakeStart: number?,
	RunTo: Vector3?, RunStart: number?, -- a running charge's take-off point, and when the run to it starts
	Fall: number?, -- a pillar pounce: when it leaves the column's top
	Turn: number?, Facing: Vector3?, -- Motion.turn: seconds it takes to come round, and the facing it began with
	Carry: Vector3?, -- Motion.carry: the velocity it starts with times its flight time, eased to rest at the landing
	Lean: number?, Seen: Vector3?, SeenAt: number? } -- Motion.lean: how far the body may point up or down, and where it was last
-- A pillar pounce's dive crosses the floor at no more than this, studs per second (orchestrator, 10 Dec 2026): a plunging
-- dive is not a glide, so it has its own limit, not the 50 of a bound. A long dive takes longer; the rise and the hold on
-- the column keep their time.
local ASTRIDE = 45 -- studs: with `climb` the column he leaps to stands at least this far from his mark
local PLUNGE_SPEED = 100
local flights: { [number]: Flight } = {}
-- The server owns every boss root at all times (Studio queue 22c, 8 Dec 2026: the Titan's root was owned by the player's
-- client, moved in steps with no velocity, and froze his stride). Anchoring a part drops SetNetworkOwner(nil); unanchored
-- again, automatic ownership hands it to the nearest player, whose client could then move the boss. Every path that
-- unanchors a boss root calls Motion.own straight after, and AIService's tick calls Motion.holdOwner as the backstop.
function Motion.own(root: BasePart)
	if not root.Anchored then pcall(root.SetNetworkOwner, root, nil) end
end
-- The backstop: re-asserts server ownership of an unanchored boss root that a player owns or that is back on automatic
-- ownership, and counts each catch in the model's AsuraOwnerReasserts (0 once every unanchor path calls Motion.own).
function Motion.holdOwner(e: any): boolean
	local root = e.Root
	if root.Anchored or not root:IsDescendantOf(Workspace) then return false end
	local ok, owner = pcall(root.GetNetworkOwner, root)
	local okAuto, auto = pcall(root.GetNetworkOwnershipAuto, root)
	if ok and owner == nil and okAuto and not auto then return false end
	pcall(root.SetNetworkOwner, root, nil)
	local count = e.Model:GetAttribute("AsuraOwnerReasserts")
	e.Model:SetAttribute("AsuraOwnerReasserts", (if type(count) == "number" then count else 0) + 1)
	return true
end
function Motion.clamp(id: number, point: Vector3): Vector3
	local e = Characters.GetEntity(id)
	local bossId = e and e.Model:GetAttribute("AsuraEncounter")
	local boss = if type(bossId) == "string" then World.Bosses[bossId] else nil
	if not boss then return point end
	local c, s = boss.Arena.Center, boss.Arena.Size
	if boss.Arena.Radius then
		local off = Vector3.new(point.X - c.X, 0, point.Z - c.Z)
		local far = off.Magnitude
		return if far > boss.Arena.Radius - 12 then point - off * (1 - (boss.Arena.Radius - 12) / far) else point
	end
	return Vector3.new(math.clamp(point.X, c.X - s.X / 2 + 12, c.X + s.X / 2 - 12), point.Y,
		math.clamp(point.Z, c.Z - s.Z / 2 + 12, c.Z + s.Z / 2 - 12))
end
-- Whether the column is built: something solid stands at its top. BossArenas builds no columns for an inactive boss on a
-- reserved site (Baize staged in the Frostmere court, 4 Dec 2026, perched at Y 409.7 on four columns that were not there).
local function columnStands(e: any, pillar: any): boolean
	local ignore: { Instance } = { e.Model }
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(ignore, player.Character) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local top = pillar.Base + pillar.Top
	local hit = Workspace:Raycast(Vector3.new(pillar.X, top + 2, pillar.Z), Vector3.new(0, -5, 0), params)
	return hit ~= nil
end
-- The pillar across the arena from the target, perched on its top (feet just above it), plus the
-- horizontal radius within which the body must stay above the column. The third value is false when that column is
-- not built, so a pounce never holds on air. With `climb` (the catalog's Climb, studs a second: how fast he may go up) it is the column
-- nearest to him that stands clear of the mark: across a wide arena he would have to vanish, not leap.
local function pillarPerch(id: number, target: Vector3, climb: number?): (Vector3, number, boolean)
	local e = Characters.GetEntity(id)
	local bossId = e and e.Model:GetAttribute("AsuraEncounter")
	local boss = if type(bossId) == "string" then World.Bosses[bossId] else nil
	if boss and e then
		local scale = e.Model:GetScale()
		local c = boss.Arena.Center
		local columns = Bodies.pillars(boss)
		if climb then
			local near, least = nil, math.huge
			for _, pillar in columns do
				local way = Vector3.new(pillar.X - e.Root.Position.X, 0, pillar.Z - e.Root.Position.Z).Magnitude
				if way < least and Vector3.new(pillar.X - target.X, 0, pillar.Z - target.Z).Magnitude >= ASTRIDE then near, least = pillar, way end
			end
			columns = { near :: any }
		end
		for _, pillar in columns do
			if climb or (pillar.X < c.X) == (target.X >= c.X) and (pillar.Z < c.Z) == (target.Z >= c.Z) then
				if not columnStands(e, pillar) then break end
				local hull = Bodies.hullFor(e.Model, boss.Archetype) -- the attached skin's body when it has one
				local reach = if hull then math.max(hull[1], hull[3]) * 0.5 * scale else 2
				return Vector3.new(pillar.X, Bodies.perchY(pillar, scale), pillar.Z), pillar.Half * math.sqrt(2) + reach, true
			end
		end
	end
	return Motion.clamp(id, target + Vector3.new(50, 31, -50)), 0, false
end
-- Where a lunge or aerial landing should end: a body short of the marked point on the boss's
-- side, not inside the target (F10: Shen's Flowing Jian ended 0.2 studs from the player and
-- climbed onto them). Hits still resolve from the marked origin/aim, so reach and timing hold.
local function bodyStop(e: any): number
	local bossId = e.Model:GetAttribute("AsuraEncounter")
	local boss = if type(bossId) == "string" then World.Bosses[bossId] else nil
	local hull = if boss then Bodies.hullFor(e.Model, boss.Archetype) else nil
	local stop = (if hull then math.max(hull[1], hull[3]) * 0.5 else 1) * e.Model:GetScale() + 2
	-- a clawed beast lands with its muzzle short of the mark, as it stands when it walks in (BossBodies.bodyFight)
	local shape = if boss then Bodies.shapeFor(e.Model, boss.Archetype) else nil
	local standoff = Bodies.bodyFight(shape, e.Fighter.Weapon, e.Model:GetScale(), Weapons.get(e.Fighter.Weapon).Light[1].Reach)
	return math.max(stop, standoff or 0)
end
-- The living partner of a Twin (same encounter, another enemy body), and the spacing two bodies keep.
function Motion.partner(e: any): any?
	local encounter = e.Model:GetAttribute("AsuraEncounter")
	if type(encounter) ~= "string" then return nil end
	for _, other in Characters.Entities() do
		if other ~= e and other.Kind == "Enemy" and other.Fighter.State ~= "KO" and other.Model:GetAttribute("AsuraEncounter") == encounter then
			return other
		end
	end
	return nil
end
-- Where a body will stand: its landing mark while a flight is planned or under way, else where it stands now. Two Twins
-- lunging together each flanked the other's take-off point, so both landed on one spot (the 9 Dec Play recording:
-- Zhao's torso through the Ox's chest at 10.0 s and 18.5 s).
function Motion.standing(e: any): Vector3
	local flight = flights[e.Id]
	return if flight then flight.To else e.Root.Position
end
function Motion.duoGap(a: any, b: any): number
	return 2.5 * (a.Model:GetScale() + b.Model:GetScale())
end
function Motion.approach(id: number, kind: string, aim: Vector3, limit: number?): Vector3
	local e = Characters.GetEntity(id)
	if not e or (kind ~= "Lunge" and kind ~= "Aerial") then return aim end
	local at = e.Root.Position
	local x, z = Bodies.closeIn(at.X, at.Z, aim.X, aim.Z, bodyStop(e))
	-- A Twin's lunge ends on its engage point (the AI's closeIn stop), clear of its partner (post-F26
	-- Step 4: both ended 3 studs apart on the player). Hits still use the marked origin and aim.
	local partner = Motion.partner(e)
	if partner then
		local o = Motion.standing(partner)
		local stop = math.max(bodyStop(e), Weapons.get(e.Fighter.Weapon).Light[1].Reach * 0.6)
		x, z = Bodies.flank(at.X, at.Z, aim.X, aim.Z, stop, o.X, o.Z, Motion.duoGap(e, partner))
	end
	-- A charge travels no farther than its listed distance (expansion R-01), the flank swing included.
	if limit then x, z = Bodies.chargeStop(at.X, at.Z, x, z, 0, limit) end
	return Vector3.new(x, aim.Y, z)
end
-- A lunge is an anchored flight, so walls and pillars never stop it: it ends where the body's hull would first meet
-- collidable world geometry on the way (Play, 3 Dec 2026: the Titan lunged at a player behind a wall and stood 2.9
-- studs inside it). The hull is swept level at the body's own height; bodies, characters and decoration are ignored.
-- It lands standing on the ground there, not at the target's root height: the scale-3 Titan's root stands 6.6 studs
-- above a player's, so landing on the mark sank its legs into the floor until the Humanoid pushed it back up.
local function wallStop(e: any, from: Vector3, to: Vector3): Vector3
	local bossId = e.Model:GetAttribute("AsuraEncounter")
	local boss = if type(bossId) == "string" then World.Bosses[bossId] else nil
	local hull = if boss then Bodies.hullFor(e.Model, boss.Archetype) else nil
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flat.Magnitude
	if not hull or length < 0.5 then return to end
	local scale, direction = e.Model:GetScale(), flat / length
	local start = CFrame.lookAt(from, from + direction) * CFrame.new(Vector3.new(hull[4], hull[5], hull[6]) * scale)
	local ignore: { Instance } = { e.Model }
	local bodies = e.Model.Parent
	if bodies then table.insert(ignore, bodies) end
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(ignore, player.Character) end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = Workspace:Blockcast(start, Vector3.new(hull[1], hull[2], hull[3]) * scale, flat, params)
	local keep = if hit then math.max(0, hit.Distance - 0.5) else length
	local x, z = from.X + direction.X * keep, from.Z + direction.Z * keep
	local stand = e.Humanoid.HipHeight + e.Root.Size.Y / 2
	local ground = Workspace:Raycast(Vector3.new(x, from.Y + 2, z), Vector3.new(0, -(stand + 60), 0), params)
	return Vector3.new(x, if ground then ground.Position.Y + stand else from.Y, z)
end
-- `depart` (a server time before impact, BossAnimationRules.departAt): the root holds at its start until then, so a
-- travel clip's planted anticipation does not glide, and the whole move is flown between depart and impact.
-- `run` (a running charge, the catalog's Run): when the mark lies beyond run.Bound, he runs on the ground from the windup's
-- start to the depart at run.Speed, the whole window, so the running clip's feet plant (wu-hester-twins, 13 Dec: a run
-- starting late showed him sprinting on the spot); the bound covers the rest. Nearer marks get no run. Returns whether he runs.
-- When a pillar pounce aimed at `aim` must land so its dive keeps to PLUNGE_SPEED: `impact`, or later for a far landing.
-- The caller warns for the time this returns. A site with no built column leaps straight and keeps `impact`.
-- With `climb` the way up takes the time it needs too (it is the first 30% of the move).
function Motion.plungeImpact(id: number, aim: Vector3, now: number, impact: number, climb: number?): number
	local e = Characters.GetEntity(id)
	if not e then return impact end
	local target = Motion.clamp(id, aim)
	local perch, _, built = pillarPerch(id, target, climb)
	if not built then return impact end
	if climb then impact = math.max(impact, now + (perch - e.Root.Position).Magnitude / climb / 0.3) end
	local x, z = Bodies.closeIn(perch.X, perch.Z, target.X, target.Z, bodyStop(e))
	return math.max(impact, now + (impact - now) * 0.65 + Vector3.new(x - perch.X, 0, z - perch.Z).Magnitude / PLUNGE_SPEED)
end
-- Whether a column stands for a leap at `aim` (DrustHunt).
function Motion.canPerch(id: number, aim: Vector3, climb: number): boolean
	return select(3, pillarPerch(id, Motion.clamp(id, aim), climb))
end
function Motion.begin(id: number, kind: string, destination: Vector3, now: number, impact: number, aerialHeight: number?, face: Vector3?, depart: number?,
	run: { Bound: number, Speed: number }?, climb: number?)
	Motion.cancel(id, true)
	local e = Characters.GetEntity(id)
	if not e then return false end
	local target = Motion.clamp(id, destination)
	if kind == "Lunge" then target = wallStop(e, e.Root.Position, target) end
	local perch, clear, built = Vector3.zero, 0, false
	if kind == "Pillar" then perch, clear, built = pillarPerch(id, target, climb) end
	if kind == "Pillar" and not built then
		-- No built column on that side: leap straight at the mark instead, landing short of it on the boss's side.
		kind = "Aerial"
		local x, z = Bodies.closeIn(e.Root.Position.X, e.Root.Position.Z, target.X, target.Z, bodyStop(e))
		target = Vector3.new(x, target.Y, z)
	elseif kind == "Pillar" then -- the pounce comes down beside the mark, on the pillar's side (F11: it landed on the player)
		local x, z = Bodies.closeIn(perch.X, perch.Z, target.X, target.Z, bodyStop(e))
		target = Vector3.new(x, target.Y, z)
	end
	flights[id] = { From = e.Root.Position, To = target, Start = now, Impact = impact, Clear = clear,
		Kind = kind, Perch = perch,
		Height = if kind == "Pillar" then 34 elseif kind == "Aerial" then aerialHeight or 28 elseif kind == "Teleport" then 0 elseif kind == "Lunge" then aerialHeight or 4 else 4,
		Anchored = e.Root.Anchored, Face = face, Depart = if depart then math.clamp(depart, now, math.max(now, impact - 0.01)) else nil,
		-- The dive is the last 35% of the move, or longer where the landing lies far from the column (Motion.plungeImpact).
		Fall = if kind == "Pillar" then math.min(now + (impact - now) * 0.65,
			impact - Vector3.new(target.X - perch.X, 0, target.Z - perch.Z).Magnitude / PLUNGE_SPEED) else nil }
	local flight = flights[id]
	if kind == "Lunge" and run and flight.Depart then
		local from = flight.From
		local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
		if flat.Magnitude - run.Bound > 0.5 then
			local s = math.min(run.Speed * (flight.Depart - now), flat.Magnitude - 0.5) / flat.Magnitude
			flight.RunTo = Vector3.new(from.X + flat.X * s, from.Y + (target.Y - from.Y) * s, from.Z + flat.Z * s)
			flight.RunStart = now
		end
	end
	e.Root.Anchored = true
	Characters.StopMoving(id)
	return flight.RunTo ~= nil
end
-- The flight just begun leaves at `velocity` (studs/s) and eases to rest on its mark, its timing unchanged. Skarn's Orbit dive
-- (w29q, 11 Dec 2026): a straight lerp stopped his lap dead, crossed 213 studs at a steady 164 studs/s, then stopped in a frame.
function Motion.carry(id: number, velocity: Vector3)
	local flight = flights[id]
	if flight then flight.Carry = velocity * (flight.Impact - (flight.Depart or flight.Start)) end
end
-- A lunge just begun looks along `look`, at its mark, while it is planted, and comes round to where it strikes during the bound. Looking at once
-- the way he would face on landing, a Twin whose brother stood in the way stared past the player he warned.
function Motion.plant(id: number, look: Vector3)
	local flight = flights[id]
	if flight then flight.Planted = Vector3.new(look.X, 0, look.Z) end
end
-- The body of the flight under way looks along `look` from now on. False when he is in none.
function Motion.look(id: number, look: Vector3): boolean
	local flight = flights[id]
	if flight then flight.Face, flight.Planted = look, nil end
	return flight ~= nil
end
-- The body of the flight just begun comes round to its heading over a time that grows with the angle (180 degrees in 0.9 s), not in
-- its first frame. Skarn's ground moves and climbs (23 Dec 2026): he snapped up to 180 degrees on planted paws. `seconds` gives it another time.
function Motion.turn(id: number, seconds: number?)
	local e, flight = Characters.GetEntity(id), flights[id]
	if not e or not flight then return end
	local from, to = e.Root.CFrame.LookVector, flight.Face or (flight.To - flight.From)
	local flatFrom, flatTo = Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)
	if flatFrom.Magnitude < 1e-3 or flatTo.Magnitude < 1e-3 then return end
	flight.Turn, flight.Facing = seconds or 0.2 + 0.7 * math.acos(math.clamp(flatFrom.Unit:Dot(flatTo.Unit), -1, 1)) / math.pi, flatFrom
end
-- One eased yaw turn, the short way round.
local function comeRound(from: Vector3, to: Vector3, s: number): Vector3
	local a, b = math.atan2(from.X, from.Z), math.atan2(to.X, to.Z)
	local yaw = a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * s * s * (3 - 2 * s)
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end
-- The body of the flight just begun points along its way, nose up in a climb and down in a dive, at most `most` radians, and lies level again as it
-- lands (Skarn's storm: the creator wants him to move like a dragon, 24 Dec 2026). Without it a body stays level, as every boss's always has.
local LEAN_RATE = math.rad(140) -- a second
local leaned: { [number]: number } = {}
function Motion.lean(id: number, most: number)
	local flight = flights[id]
	if flight then flight.Lean = most end
end
local function lean(id: number, flight: any, point: Vector3, now: number): number
	local was, wanted = leaned[id] or 0, 0
	local dt = now - (flight.SeenAt or now)
	if flight.Lean and flight.Seen and dt > 0 then
		local v = (point - flight.Seen) / dt
		wanted = math.clamp(math.atan2(v.Y, math.max(Vector3.new(v.X, 0, v.Z).Magnitude, 12)), -flight.Lean, flight.Lean) * math.clamp((flight.Impact - now) / 0.4, 0, 1)
	end
	flight.Seen, flight.SeenAt = point, now
	local is = was + math.clamp(wanted - was, -LEAN_RATE * dt, LEAN_RATE * dt)
	leaned[id] = if math.abs(is) > 1e-4 then is else nil
	return is
end
-- hold: seconds he stays on the ground first (a take-off crouch), taken out of the launch so the impact keeps its time.
-- swell: studs the lap rises over its height by its middle, and sinks again.
function Motion.orbit(id: number, center: Vector3, radius: number, laps: number, speed: number, now: number, hold: number?, swell: number?): number
	Motion.cancel(id, true)
	local e = Characters.GetEntity(id)
	if not e then return now end
	local from = e.Root.Position
	local offset = Vector3.new(from.X - center.X, 0, from.Z - center.Z)
	if offset.Magnitude < 1 then offset = e.Root.CFrame.LookVector end
	local angle = math.atan2(offset.Z, offset.X)
	local entry = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
	local radians = math.pi * 2 * laps
	local launch = math.max(0.8, (entry - from).Magnitude / speed)
	local impact = now + launch + radians * radius / speed
	flights[id] = { From = from, To = entry, Start = now, Impact = impact, Height = 0, Kind = "Orbit",
		Perch = entry, Clear = 0, Anchored = e.Root.Anchored,
		Orbit = { Center = center, Radius = radius, Angle = angle, Radians = radians, Launch = launch, Hold = math.min(hold or 0, launch / 2), Swell = swell or 0,
			Face = e.Root.CFrame.LookVector } }
	e.Root.Anchored = true
	Characters.StopMoving(id)
	return impact
end
function Motion.step(id: number, now: number)
	local flight, e = flights[id], Characters.GetEntity(id)
	if not flight or not e then return end
	local leave = flight.Depart or flight.Start
	local t = math.clamp((now - leave) / math.max(flight.Impact - leave, 0.01), 0, 1)
	-- Hang above a pillar/ceiling, then commit to the marked landing point.
	local point = (flight.RunTo or flight.From):Lerp(flight.To, t) + Vector3.new(0, math.sin(math.pi * t) * flight.Height, 0)
	if flight.RunTo and now < leave then -- the run-up: on the ground, from a standing start to the take-off point
		local start = flight.RunStart or flight.Start
		point = flight.From:Lerp(flight.RunTo, math.clamp((now - start) / math.max(leave - start, 0.01), 0, 1))
	end
	if flight.Kind == "Teleport" then point = if t < 0.75 then flight.From else flight.To end
	if flight.Kind == "Pillar" then
		-- Rise before crossing the column, hold on its top, leave the top before falling (BossBodies.arc).
		local from, perch, to = flight.From, flight.Perch, flight.To
		local fall = flight.Fall or flight.Impact
		local risen = flight.Start + (fall - flight.Start) * (0.3 / 0.65)
		local p = if now < risen then Bodies.arc({ from.X, from.Y, from.Z }, { perch.X, perch.Y, perch.Z }, perch.Y, flight.Clear, false, true,
				math.clamp((now - flight.Start) / math.max(risen - flight.Start, 0.01), 0, 1))
			elseif now < fall then { perch.X, perch.Y, perch.Z }
			else Bodies.arc({ perch.X, perch.Y, perch.Z }, { to.X, to.Y, to.Z }, perch.Y, flight.Clear, true, false,
				math.clamp((now - fall) / math.max(flight.Impact - fall, 0.01), 0, 1))
		point = Vector3.new(p[1], p[2], p[3])
	end
	local direction = flight.To - flight.From
	local look = flight.Face or Vector3.new(direction.X, 0, direction.Z)
	if flight.Planted then
		local before = if flight.RunTo then Vector3.new(direction.X, 0, direction.Z) else flight.Planted -- he runs the way he goes
		look = if now < leave then before else comeRound(before, look, t)
	end
	local carry = flight.Carry
	if carry then -- a cubic Hermite: leaves at the carried velocity, comes to rest on the mark, faces along its path
		local u2, u3 = t * t, t * t * t
		point = flight.From * (2 * u3 - 3 * u2 + 1) + carry * (u3 - 2 * u2 + t) + flight.To * (3 * u2 - 2 * u3)
			+ Vector3.new(0, math.sin(math.pi * t) * flight.Height, 0)
		local tangent = carry * (3 * u2 - 4 * t + 1) + direction * (6 * t - 6 * u2)
		if Vector3.new(tangent.X, 0, tangent.Z).Magnitude > 1e-3 then look = tangent end
	end
	local orbit = flight.Orbit
	if orbit then
		local elapsed = now - flight.Start
		local progress = math.clamp((elapsed - orbit.Launch) / (flight.Impact - flight.Start - orbit.Launch), 0, 1)
		local angle = orbit.Angle + orbit.Radians * progress
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local tangent = Vector3.new(-radial.Z, 0, radial.X)
		local launch = math.clamp((elapsed - orbit.Hold) / (orbit.Launch - orbit.Hold), 0, 1)
		-- W41 (19 Dec): he rises before he travels. A straight lerp slid him across the floor at 78-111 studs/s while the
		-- Takeoff clip still crouched (its paws leave at 0.5 s); the climb keeps its even rate, and the run across starts
		-- from rest and meets the lap at its own pace (2u^2 - u^3: zero rate at the start, the mean rate at the end).
		local across = flight.From:Lerp(flight.To, launch * launch * (2 - launch))
		point = if launch < 1 then Vector3.new(across.X, flight.From.Y + (flight.To.Y - flight.From.Y) * launch, across.Z)
			else orbit.Center + radial * orbit.Radius + Vector3.new(0, math.sin(math.pi * progress) * orbit.Swell, 0)
		-- w38: one eased yaw turn from his facing at the cue onto the lap, across the crouch and climb. The take showed a one-frame
		-- 90-180 deg snap onto the launch line, and the climb's Y in that line froze the heading, then whipped it 44 deg a frame.
		look = comeRound(orbit.Face, tangent, math.clamp(elapsed / orbit.Launch, 0, 1))
	end
	if flight.Turn and flight.Facing then look = comeRound(flight.Facing, look, math.clamp((now - flight.Start) / flight.Turn, 0, 1)) end
	if flight.BrakeFrom and now < flight.Start then -- the lead-in brake (Motion.brakeFirst): an even stop onto the leap's start
		local u = math.clamp((now - (flight.BrakeStart :: number)) / math.max(flight.Start - (flight.BrakeStart :: number), 0.01), 0, 1)
		point = flight.BrakeFrom:Lerp(flight.From, u * (2 - u))
	end
	local nose = if flight.Lean or leaned[id] then lean(id, flight, point, now) else 0
	local level = if look.Magnitude > 0.1 then CFrame.lookAt(point, point + Vector3.new(look.X, 0, look.Z)) else CFrame.new(point)
	e.Model:PivotTo(if nose ~= 0 then level * CFrame.Angles(nose, 0, 0) else level)
	if t >= 1 then Motion.cancel(id) end
end
-- Where a moving boss's lead-in brake ends (CharacterService.BrakeEnd), held off his target by his body's stop and inside his
-- arena (Motion.clamp). A clamp only shortens the brake; nil when he has no StopRamp or stands.
function Motion.brakeEnd(id: number, target: Vector3): Vector3?
	local e, raw = Characters.GetEntity(id), Characters.BrakeEnd(id)
	if not e or not raw then return nil end
	local root = e.Root.Position
	local travel = Vector3.new(raw.X - root.X, 0, raw.Z - root.Z)
	if travel.Magnitude < 1e-3 then return nil end
	local dir = travel.Unit
	local along = (target.X - root.X) * dir.X + (target.Z - root.Z) * dir.Z
	local d = travel.Magnitude
	if along > 0 then d = math.min(d, math.max(0, along - bodyStop(e))) end -- never onto or past him
	return Motion.clamp(id, root + dir * d)
end
-- A flight begun this tick leaves from the brake's end once the brake is done: the root brakes evenly from where he stands
-- to `to` until `until`, then the move flies as begun, from `to`. Its impact is unchanged.
function Motion.brakeFirst(id: number, to: Vector3, untilTime: number)
	local flight = flights[id]
	if not flight then return end
	flight.BrakeFrom, flight.BrakeStart = flight.From, flight.Start
	flight.From, flight.Start = Vector3.new(to.X, flight.From.Y, to.Z), math.min(untilTime, flight.Impact - 0.01)
	if flight.Depart and flight.Depart < flight.Start then flight.Depart = flight.Start end
end
-- A felled body keeps the anchor settleCorpse gave it (F12: a Wyrm killed in flight was set on the
-- floor, then this restored its pre-flight unanchored root and it fell through the arena).
-- `on`: another flight follows at once, so a body that points up or down goes on from there. Otherwise it lies level again.
function Motion.cancel(id: number, on: boolean?)
	local flight, e = flights[id], Characters.GetEntity(id)
	if leaned[id] and not on then
		leaned[id] = nil
		local look = e and Vector3.new(e.Root.CFrame.LookVector.X, 0, e.Root.CFrame.LookVector.Z)
		if e and look.Magnitude > 1e-3 then e.Model:PivotTo(CFrame.lookAt(e.Root.Position, e.Root.Position + look)) end
	end
	if flight and e then
		if e.Fighter.State ~= "KO" then e.Root.Anchored = flight.Anchored end
		Motion.own(e.Root)
		e.Root.AssemblyLinearVelocity = Vector3.zero
	end
	flights[id] = nil
end
return Motion
