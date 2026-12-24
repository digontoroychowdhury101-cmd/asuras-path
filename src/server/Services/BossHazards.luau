--!strict
local Replicated = game:GetService("ReplicatedStorage").AsurasPath
local Types = require(Replicated.Shared.BossTypes)
local Rules = require(Replicated.Shared.BossEncounterRules)
local Characters = require(script.Parent.CharacterService)
type Entity = Characters.Entity
type Projectile = { Position: Vector3, Target: number, Hit: boolean }
export type Hazard = { Attack: Types.Attack, Origin: Vector3, Aim: Vector3, Start: number, Previous: number,
	Allowed: { [number]: boolean }?, Hits: { [string]: boolean }, Projectiles: { Projectile }, LastTick: number, Instance: number, Zoned: { [number]: boolean } }
local Hazards = {}
-- A zone (Gravity, Ritual, Breath, Frost Leap) hits each 0.8 s a player stays inside; after the first, a tick deals this share, so
-- no zone chains to a kill (Combat's no-chain-kill limit, 19 Dec: MeteorPounce landed 4 x 32 on 100 health).
Hazards.ZoneTick = 0.25
local instances = 0
-- Where a barrage's i-th of n projectiles starts. A Fan attack spreads them across the aim at the hand that releases them.
function Hazards.projectileStart(attack: Types.Attack, origin: Vector3, aim: Vector3, i: number, n: number): Vector3
	if not (attack :: any).Fan then return origin + Vector3.new((i - 3) * 2, 8, 0) end
	local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local across = Vector3.new(-forward.Z, 0, forward.X)
	return origin + across * ((i - (n + 1) / 2) * 1.4) + Vector3.yAxis * ((attack :: any).Rise or 8)
end
function Hazards.new(attack: Types.Attack, origin: Vector3, aim: Vector3, now: number, allowed: { [number]: boolean }?): Hazard
	local projectiles: { Projectile } = {}
	if attack.Kind == "Barrage" then
		local targets = {}
		for id in allowed or {} do table.insert(targets, id) end
		table.sort(targets)
		local count = attack.Count or 5
		for i = 1, count do
			table.insert(projectiles, { Position = Hazards.projectileStart(attack, origin, aim, i, count), Target = targets[(i - 1) % math.max(#targets, 1) + 1] or 0, Hit = false })
		end
	end
	instances += 1
	return { Attack = attack, Origin = origin, Aim = aim, Start = now, Previous = 0, Allowed = allowed,
		Hits = {}, Projectiles = projectiles, LastTick = -1, Instance = instances, Zoned = {} }
end
-- Pattern (Combat 19 Dec): Spot parts burst at their Delay; a Lane part's front runs out from its Delay at Speed over Length,
-- HalfWidth wide. Each part sits in its anchor's frame (Origin, or Aim with At = "Aim"), facing from origin to aim: Forward and
-- Right in studs, Angle (degrees) turning a lane off that facing. One hit per player per cast, whichever part lands it.
function Hazards.patternEnd(attack: Types.Attack): number
	local last = 0
	for _, part in attack.Parts or {} do
		last = math.max(last, (part.Delay or 0) + (if part.Lane then (part.Length or 0) / (part.Speed or 36) else 0))
	end
	return last + 0.1
end
function Hazards.partFrame(h: Hazard, part: any): (Vector3, Vector3)
	local flat = Vector3.new(h.Aim.X - h.Origin.X, 0, h.Aim.Z - h.Origin.Z)
	local forward = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local anchor = if part.At == "Aim" then h.Aim else h.Origin
	local turn = math.rad(part.Angle or 0)
	return anchor + forward * (part.Forward or 0) + right * (part.Right or 0), forward * math.cos(turn) + right * math.sin(turn)
end
-- Each Pattern part where and when it lands, for the warning the client draws from the cast (BossEffects): a spot's centre and
-- radius, or a lane's start, direction, length and width, with the server instant it bursts or sets off.
function Hazards.partsCue(attack: Types.Attack, origin: Vector3, aim: Vector3, start: number): { any }?
	if attack.Kind ~= "Pattern" then return nil end
	local list = {}
	for _, part in attack.Parts or {} do
		local at, direction = Hazards.partFrame({ Origin = origin, Aim = aim } :: any, part)
		table.insert(list, { x = at.X, z = at.Z, t = start + (part.Delay or 0), r = part.Radius or 4, lane = part.Lane == true or nil,
			dx = direction.X, dz = direction.Z, length = part.Length, width = part.HalfWidth or 2, speed = part.Speed or 36 })
	end
	return list
end
local function hit(id: number, hazard: Hazard, e: Entity, key: string, share: number?)
	if hazard.Hits[key] then return end
	hazard.Hits[key] = true
	local a, s = hazard.Attack, share or 1
	Characters.ApplyBossAttack(id, e.Id, a.Damage * s, a.Posture * s, a.Kind)
end
function Hazards.step(id: number, h: Hazard, now: number): boolean
	local a = h.Attack
	local elapsed, dt = now - h.Start, math.max(0, now - h.Start - h.Previous)
	local kind, height = a.Kind, a.Height or 6
	local speed = a.Speed or 36
	local sendProjectiles = math.floor(elapsed * 10) > h.LastTick
	local duration = a.Duration or (if kind == "Barrage" then a.Radius / speed + 1 else a.Radius / speed)
	if kind == "Pattern" and not a.Duration then duration = Hazards.patternEnd(a) end
	local repeats, interval = a.Repeats or 1, a.Interval or 1
	for _, e in Characters.Entities() do
		if e.Kind ~= "Player" or not h.Allowed or not h.Allowed[e.Id] or e.Fighter.State == "KO" then continue end
		local p = e.Root.Position
		local delta = p - h.Origin
		local distance, altitude = Vector3.new(delta.X, 0, delta.Z).Magnitude, delta.Y
		if kind == "Barrage" then
			for i, projectile in h.Projectiles do
				if projectile.Hit or projectile.Target ~= e.Id then continue end
				local old = projectile.Position
				local direction = p - old
				local held = elapsed < (i - 1) * ((a :: any).Each or 0) -- still at the hand, waiting for its beat
				local travel = if held then 0 else math.min(direction.Magnitude, speed * dt)
				projectile.Position += if direction.Magnitude > 0.01 then direction.Unit * travel else Vector3.zero
				if not held and (p - projectile.Position).Magnitude <= 3 then hit(id, h, e, tostring(i) .. ":" .. e.Id); projectile.Hit = true end
				if sendProjectiles or projectile.Hit then -- attack, move, target, state identify the projectile for a client that draws it (ShenPresentation)
					Characters.Cue("BossProjectile", id, { index = i, x = projectile.Position.X, y = projectile.Position.Y, z = projectile.Position.Z,
						attack = h.Instance, move = a.Id, target = e.Id, state = if projectile.Hit then "hit" else "fly" })
				end
			end
		elseif kind == "Pattern" then
			local first = h.LastTick < 0
			for _, part in a.Parts or {} do
				local delay = part.Delay or 0
				if elapsed < delay or altitude > height then continue end
				local start, direction = Hazards.partFrame(h, part)
				local landed = false
				if part.Lane then
					local speed, length = part.Speed or 36, part.Length or 0
					local from = if first then 0 else math.clamp((h.Previous - delay) * speed, 0, length)
					local to = math.clamp((elapsed - delay) * speed, 0, length)
					local a0, b0 = start + direction * from, start + direction * to
					landed = (to > from or first) and Rules.segmentHit(p.X, p.Z, a0.X, a0.Z, b0.X, b0.Z, part.HalfWidth or 2)
				elseif first or h.Previous < delay then
					local d = p - start
					landed = Vector3.new(d.X, 0, d.Z).Magnitude <= (part.Radius or 4)
				end
				if landed then hit(id, h, e, "pattern:" .. e.Id); break end
			end
		elseif kind == "Gravity" or kind == "Ritual" or kind == "Breath" or (kind == "Leap" and a.Element == "Frost") then
			local center = if kind == "Gravity" then h.Aim else h.Origin
			local d = p - center
			local inside = Vector3.new(d.X, 0, d.Z).Magnitude <= a.Radius and altitude <= height
			if kind == "Breath" then
				local endPoint = h.Aim + (h.Aim - h.Origin) * 2
				inside = altitude <= height and Rules.segmentHit(p.X, p.Z, h.Origin.X, h.Origin.Z, endPoint.X, endPoint.Z, 14)
			end
			if inside then
				local flat = Vector3.new(d.X, 0, d.Z) -- over the ground: a player straight above its middle has no way to be pulled
				if kind == "Gravity" and flat.Magnitude > 2 then
					local pull = -flat.Unit * 18
					e.Root.AssemblyLinearVelocity = Vector3.new(pull.X, e.Root.AssemblyLinearVelocity.Y, pull.Z)
				end
				local key = tostring(math.floor(elapsed / 0.8)) .. ":" .. e.Id
				if not h.Hits[key] then hit(id, h, e, key, if h.Zoned[e.Id] then Hazards.ZoneTick else 1); h.Zoned[e.Id] = true end
			end
		else
			for pulse = 0, repeats - 1 do
				local age, previous = elapsed - pulse * interval, h.Previous - pulse * interval
				if age >= 0 and previous <= duration and Rules.waveHit(distance, altitude, age, previous, speed, a.Radius, height) then
					hit(id, h, e, tostring(pulse) .. ":" .. e.Id)
				end
			end
		end
	end
	h.Previous = elapsed
	h.LastTick = math.floor(elapsed * 10)
	return elapsed < duration + (repeats - 1) * interval
end
return Hazards
