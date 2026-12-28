--!nonstrict
-- Test helper (not a test): hester_players.luau with the Starless Eclipse: who runs to which shelter, who casts out of her shadow, who never looks.
-- Scripted players for tools/eclipse_sim.luau. The lazy ones repeat one tactic and
-- never read an attack. The readers see a cue only after a human reaction, press with a human timing error and sometimes misread.
-- Everybody drinks: up to three draughts, below half health, with nothing warned to land inside the drink.
local Weapons = require("../src/simulation/WeaponSchema")
local Report = {}
local Vector3new

local RING = { Shockwave = 26, Leap = 36 } -- learned by eye: how fast the Bulwark's ring and a leap's ring run out
local LEAD = { Deflect = 0.05, Dash = 0.05, Jump = 0.27, DoubleJump = 0.3, Glide = 0.35 }
local BANNER = { Deflect = "Deflect", ["Double Jump"] = "DoubleJump", ["Slide Dash"] = "Dash", ["Air Glide"] = "Glide", Evade = "Dash" }

local function flat(a, bx, bz) return math.sqrt((a.X - bx) ^ 2 + (a.Z - bz) ^ 2) end

-- How far beside a marked lane he stands (its ends are round), and to which side.
local function offLane(part, p)
	local x, z = p.X - part.x, p.Z - part.z
	local along = x * part.dx + z * part.dz
	local aside, over = x * -part.dz + z * part.dx, along - math.clamp(along, 0, part.length)
	return math.sqrt(aside * aside + over * over), if aside < 0 then -1 else 1
end

-- When a warned blow reaches the player where he stands: rings run out from the impact, the breath turns to him.
local function arrival(d, player, flyer)
	local p = player.Root.Position
	if d.move == "Shockwave" then return d.impact end -- the blast of the change of form comes all at once
	if flyer then
		if d.kind ~= "Breath" then return d.impact end
		local ox, oz = p.X - d.ox, p.Z - d.oz
		local angle = math.deg(math.atan2(d.fx * oz - d.fz * ox, d.fx * ox + d.fz * oz))
		local edge = math.deg(math.atan2(7, math.max(math.sqrt(ox * ox + oz * oz), 7)))
		local half = (d.arc or 100) / 2
		return d.impact + math.clamp((angle + half - edge) / (2 * half), 0, 1) * (d.duration or 3)
	end
	if d.spear then -- what is left of its wait at her hand, then its flight, read from where it was last seen
		local one = d.listed.Spears and d.listed.Spears[d.spear]
		local x, y, z, at = d.ox, p.Y + 8, d.oz, d.leaves
		if one then
			if one.Hit then return -math.huge end
			x, y, z, at = one.P.X, one.P.Y, one.P.Z, math.max(one.At, d.leaves)
		end
		return at + math.max(0, math.sqrt((p.X - x) ^ 2 + (p.Y - y) ^ 2 + (p.Z - z) ^ 2) - 3) / d.speed
	end
	if d.kind == "Barrage" then
		if d.stray then return d.impact end -- a thing by itself, and its warning says when it lands
		local one = d.listed and d.listed.Spears and d.listed.Spears[math.ceil(d.count / 2)]
		if one then return one.At + (if one.Hit then 0 else math.max(0, math.sqrt((p.X - one.P.X) ^ 2 + (p.Y - one.P.Y) ^ 2 + (p.Z - one.P.Z) ^ 2) - 3) / d.speed) end
		return d.impact + math.max(0, math.sqrt(flat(p, d.ox, d.oz) ^ 2 + (d.rise or 0) ^ 2) - 3) / (d.speed or 36)
	end
	if d.kind == "Shockwave" then return d.impact + math.max(0, flat(p, d.ox, d.oz) - 3) / RING.Shockwave end
	if d.kind == "Leap" then return d.impact + math.max(0, flat(p, d.x, d.z) - 3) / RING.Leap end
	if d.kind == "Pattern" then -- the first of its marks he stands in; none, and there is nothing to answer
		local due = math.huge
		for _, part in d.parts do if part.lane and offLane(part, p) < part.width + 1 then due = math.min(due, part.t) end end
		return due
	end
	return d.impact
end

-- Where to stand to be out of a warned shape altogether, or nil when he is out already. The shape is the one the ground mark draws.
local function outOf(d, player, foe)
	local p = player.Root.Position
	local V = foe.Root.Position
	if d.kind == "PerilousThrust" or d.kind == "ShieldCharge" then -- a lane: sideways off it
		local lx, lz = d.x - d.ox, d.z - d.oz
		local m = math.max(math.sqrt(lx * lx + lz * lz), 1e-3)
		lx, lz = lx / m, lz / m
		local side = (p.X - d.ox) * -lz + (p.Z - d.oz) * lx
		if math.abs(side) > 6.5 then return nil end
		local s = (if side < 0 then -1 else 1) * 7.5 - side
		return Vector3new(p.X - lz * s, p.Y, p.Z + lx * s)
	elseif d.kind == "Breath" then -- round to his flank, past the end of the sweep nearest
		local ox, oz = p.X - d.ox, p.Z - d.oz
		local r = math.max(math.sqrt(ox * ox + oz * oz), 14)
		local angle = math.atan2(d.fx * oz - d.fz * ox, d.fx * ox + d.fz * oz)
		local past = math.rad((d.arc or 100) / 2) + math.asin(math.min(1, 9 / r))
		if math.abs(angle) > past then return nil end
		local to = (if angle < 0 then -1 else 1) * (past + 0.12)
		local mid = angle + math.clamp(to - angle, -0.5, 0.5) -- along the arc, not through him
		local c, s = math.cos(mid), math.sin(mid)
		return Vector3new(d.ox + (d.fx * c - d.fz * s) * r, p.Y, d.oz + (d.fx * s + d.fz * c) * r)
	end
	if d.kind == "Pattern" then -- sideways out of the one he stands in, and no further: the next lies beyond
		for _, part in d.parts do
			local off, side = offLane(part, p)
			if off < part.width + 1 then
				local s = side * (part.width + 1.5 - off)
				return Vector3new(p.X - part.dz * s, p.Y, p.Z + part.dx * s)
			end
		end
		return nil
	end
	local cx, cz, radius = d.x, d.z, d.radius
	if d.kind == "Tail" or d.kind == "PerilousSweep" or d.kind == "Shockwave" then cx, cz = d.ox, d.oz end
	if d.kind == "Leap" and d.move == "Pursuit" then radius = 18 end
	local dx, dz = p.X - cx, p.Z - cz
	local m = math.sqrt(dx * dx + dz * dz)
	if m > radius + 1.5 then return nil end
	if d.kind == "PerilousSweep" and d.fx then -- a wing's arc: round to the side when that is the shorter way
		local angle = math.atan2(d.fx * dz - d.fz * dx, d.fx * dx + d.fz * dz)
		local past = math.rad((d.arc or 120) / 2) + 0.1
		if math.abs(angle) > past then return nil end
		if m * (past - math.abs(angle)) < radius + 3 - m then
			local to = angle + (if angle < 0 then -1 else 1) * math.min(0.5, past + 0.1 - math.abs(angle))
			local c, s = math.cos(to), math.sin(to)
			return Vector3new(cx + (d.fx * c - d.fz * s) * m, p.Y, cz + (d.fx * s + d.fz * c) * m)
		end
	end
	if m < 0.5 then dx, dz, m = V.X - cx, V.Z - cz, math.max(flat(V, cx, cz), 1e-3) end -- stood on the mark's heart: step toward him
	return Vector3new(cx + dx / m * (radius + 3), p.Y, cz + dz / m * (radius + 3))
end

-- Round the edge of the court, 4 studs inside it, one way for as long as he does not stand in it; else the other way.
local function alongEdge(fight, player, foe, state)
	local p, c, h = player.Root.Position, fight.Boss.Arena.Center, foe.Root.Position
	local rim = math.min(fight.Boss.Arena.Size.X, fight.Boss.Arena.Size.Z) / 2 - 4
	local me, his = math.atan2(p.Z - c.Z, p.X - c.X), math.atan2(h.Z - c.Z, h.X - c.X)
	local ahead = (his - me + math.pi) % (2 * math.pi) - math.pi
	state.Way = state.Way or (if ahead > 0 then -1 else 1)
	if (h - p).Magnitude < 16 and ahead * state.Way > 0 then state.Way = -state.Way end
	local to = me + state.Way * 14 / rim
	return Vector3new(c.X + math.cos(to) * rim, p.Y, c.Z + math.sin(to) * rim)
end

-- Away from her, and along the edge of the court when he stands against it.
local function runFrom(fight, player, foe)
	local p, c, h = player.Root.Position, fight.Boss.Arena.Center, foe.Root.Position
	local dx, dz = p.X - h.X, p.Z - h.Z
	local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
	dx, dz = dx / m, dz / m
	local half = math.min(fight.Boss.Arena.Size.X, fight.Boss.Arena.Size.Z) / 2 - 20
	local ex, ez = p.X - c.X, p.Z - c.Z
	local r = math.sqrt(ex * ex + ez * ez)
	if r > half then
		ex, ez = ex / r, ez / r
		local s = if dx * -ez + dz * ex < 0 then -1 else 1
		dx, dz = -ez * s - ex * 0.3, ex * s - ez * 0.3
	end
	return Vector3new(p.X + dx * 12, p.Y, p.Z + dz * 12)
end

-- From the heart of the singularity: of eight ways, the one with the most floor before the court's edge, away from her when two are as good.
local function roomFor(fight)
	local c, size = fight.Boss.Arena.Center, fight.Boss.Arena.Size
	return function(p, V, need)
		local bx, bz, best = 1, 0, -math.huge
		for k = 0, 7 do
			local x, z = math.sin(k * math.pi / 4), math.cos(k * math.pi / 4)
			local free = need
			if math.abs(x) > 0.01 then free = math.min(free, ((if x > 0 then c.X + size.X / 2 - p.X else p.X - c.X + size.X / 2)) / math.abs(x)) end
			if math.abs(z) > 0.01 then free = math.min(free, ((if z > 0 then c.Z + size.Z / 2 - p.Z else p.Z - c.Z + size.Z / 2)) / math.abs(z)) end
			local hx, hz = p.X - V.X, p.Z - V.Z
			local score = free + 6 * (x * hx + z * hz) / math.max(math.sqrt(hx * hx + hz * hz), 1e-3)
			if score > best then bx, bz, best = x, z, score end
		end
		return bx, bz
	end
end

-- Whom he fights: the one he is on until it falls, then the other. `focus` names the first; nil takes the nearer.
local function pick(fight, player, state, focus)
	local held = state.Target and fight.Entities[state.Target]
	if held and held.Fighter.State ~= "KO" then return held end
	local best, least = nil, math.huge
	for id, foe in fight.Foes do
		if foe.E.Fighter.State ~= "KO" then
			local gap = (foe.E.Root.Position - player.Root.Position).Magnitude
			if id == focus then gap = -1 end
			if gap < least then best, least = foe.E, gap end
		end
	end
	state.Target = best and best.Id
	return best
end

-- How much further his weapon reaches than the Jian (studs), and how much longer its great blow takes: he stands and strikes by that.
local function further(player)
	return Weapons.get(player.Fighter.Weapon).Reach - 7.5
end
local function late(player)
	for _, move in Weapons.get(player.Fighter.Weapon).Moves do if move.Kind == "Heavy" then return move.Timing.StartupSeconds - 19 / 60 end end
	return 0
end
local function walk(fight, player, foe, x, z, gap, stand)
	local C = fight.Characters
	if gap > stand + 0.4 then
		local p = player.Root.Position
		C.MoveTo(player.Id, Vector3new(p.X + x * (gap - stand), p.Y, p.Z + z * (gap - stand)))
	else C.StopMoving(player.Id) end
end
-- While he flies: the player goes back to the middle of the floor and waits.
local function wait_(fight, player)
	local c = fight.Boss.Arena.Center
	local p = player.Root.Position
	if flat(p, c.X, c.Z) > 30 then fight.Characters.MoveTo(player.Id, Vector3new(c.X, p.Y, c.Z)) else fight.Characters.StopMoving(player.Id) end
end

-- Hester's Starless Eclipse -------------------------------------------------------------------------------------------
local HANGS = 3.9 -- her hem higher than this: no blade from the ground touches her (e_facts.luau)
local function hangs(foe) return foe.Root.Position.Y > foe.Stand + HANGS end
-- When he understands the words, or nil: too early, misread, or no eclipse. `eyes`: Reaction, ReactionSd, Misread.
local function told(state, eyes, fight, foe)
	local l = fight.Foes[foe.Id].Listed
	if not l or l.Kind ~= "Eclipse" or l.End then return nil end
	if state.Heard ~= l then
		state.Heard, state.Go = l, nil
		state.Told = if fight.Rng:NextNumber() < eyes.Misread then nil else l.Start + math.max(0.16, fight.Sim.gauss(fight.Rng, eyes.Reaction, eyes.ReactionSd))
	end
	return state.Told
end
-- The nearest ground that will be safe when the light comes: her lane as it will lie then (the drawn one, 2 studs inside its edge), or just past
-- the outer circle. `only` "Out": the circle, however far.
local function shelter(fight, p, only)
	local E, c = fight.Sim.Eclipse, fight.Boss.Arena.Center
	local a = E.angle(fight.Night.Angle, E.Burst)
	local ux, uz, x, z = math.cos(a), math.sin(a), p.X - c.X, p.Z - c.Z
	local r = math.max(math.sqrt(x * x + z * z), 1e-3)
	if r >= E.Reach + 1 then return p end
	local best, bx, bz = E.Reach + 2 - r, x / r * (E.Reach + 2), z / r * (E.Reach + 2)
	if only ~= "Out" then
		for out = 3, 50 do
			local wide = E.half(out) - 2
			local side = math.clamp(z * ux - x * uz, -wide, wide)
			local gx, gz = ux * (E.Stand + out) - uz * side, uz * (E.Stand + out) + ux * side
			local d = math.sqrt((gx - x) ^ 2 + (gz - z) ^ 2)
			if d < best then best, bx, bz = d, gx, gz end
		end
	end
	return Vector3new(c.X + bx, p.Y, c.Z + bz)
end
-- In her shadow, `out` studs in front of her as she stands now and is about to glide.
local function inShadow(fight, p, out, now)
	local E, c = fight.Sim.Eclipse, fight.Boss.Arena.Center
	local a = E.angle(fight.Night.Angle, now + 0.15 - fight.Night.Began)
	return Vector3new(c.X + math.cos(a) * (E.Stand + out), p.Y, c.Z + math.sin(a) * (E.Stand + out))
end
-- How many of a spell's pulses would touch her if he began it now, by SpellEffects' own shapes; while she hangs or glides, where she will be then.
local function pulses(fight, player, foe, id, now)
	local Sim, E = fight.Sim, fight.Sim.Eclipse
	local s, t = Sim.SpellSchema.get(id), Sim.SpellSchema.timing(Sim.SpellSchema.get(id), true)
	local p, h, night, c = player.Root.Position, foe.Root.Position, fight.Night, fight.Boss.Arena.Center
	local function at(when)
		if not night or when > night.Began + E.Closed then return h end
		local x, z = E.place(night.Angle, when - night.Began)
		return Vector3new(c.X + x, foe.Stand + E.hem(when - night.Began), c.Z + z)
	end
	local out, n = now + t.Startup, 0
	local seen = at(out)
	for i = 1, s.Pulses do
		local q = at(out + (if s.Shape == "Pillars" then i else i - 1) * s.Delay)
		local d = q - p
		local g = math.sqrt(d.X * d.X + d.Z * d.Z)
		local ok = false
		if s.Shape == "Cone" then ok = d.Magnitude <= s.Range and g >= d.Magnitude * math.cos(math.rad(s.Arc / 2))
		elseif s.Shape == "Aura" then ok = d.Magnitude <= s.Range
		elseif s.Shape == "Column" then ok = d.Magnitude <= s.Radius
		elseif s.Shape == "Pillars" then ok = (seen - p).Magnitude <= s.Range and (q - seen).Magnitude <= s.Radius
		elseif s.Shape == "Line" or s.Shape == "Impact" then ok = g <= s.Range and math.abs(d.Y) <= s.Radius + 1.5 end
		if ok then n += 1 end
	end
	return n, s
end
-- The first of his spells that is ready, paid for and lands with at least half its pulses. True also while his hands are still busy: then no new blow.
local function cast(fight, player, foe, spells, now)
	for _, id in spells do
		if (fight.Cooldowns[id] or 0) <= now and player.Fighter.Qi >= fight.Sim.SpellSchema.get(id).QiCost then
			local n, s = pulses(fight, player, foe, id, now)
			if n * 2 >= s.Pulses then fight.Characters.Cast(id); return true end
		end
	end
	return false
end
-- One tick of the attack for a player who looks. True: this is all he does. She is alone in it and strikes nobody before the light, so whoever is
-- near her and not hiding strikes; when the words come he goes where it will be safe, and stays until the light is out.
local function eclipse(state, skill, fight, player, foe, now)
	local night, s = fight.Night, foe.Fighter
	if not night or night.Over or night.Broke or s.State == "StanceBroken" or s.State == "DeathblowVictim" or not foe.Root.Anchored then return false end
	local E, C, f, p = fight.Sim.Eclipse, fight.Characters, player.Fighter, player.Root.Position
	local t = now - night.Began
	if t > E.Closed then return false end
	if state.NightOf ~= night then state.NightOf = night; table.clear(state.Plans) end -- all her other spells are gone
	if f.GuardHeld then C.SetGuard(player.Id, false) end
	C.Glide(player.Id, false)
	C.Face(player.Id, foe.Root.Position)
	local heard = told(state, skill, fight, foe)
	local go = nil
	if skill.Shadow then go = inShadow(fight, p, skill.Shadow, now)
	elseif heard and now >= heard and t < E.Burst then
		state.Go = state.Go or shelter(fight, p, skill.Hide)
		go = state.Go
	end
	local x, z, gap = fight.Sim.near(player, foe)
	local far = if go then flat(p, go.X, go.Z) else gap - 5.6
	local run = far > (if go then 1.5 else 8)
	if f.Sprinting ~= run then C.SetSprint(player.Id, run) end
	if go then if far > 0.3 then C.MoveTo(player.Id, go) else C.StopMoving(player.Id) end
	else walk(fight, player, foe, x, z, gap, 5.6 + further(player)) end
	if go and not skill.Shadow and far > 1 then return true end -- hiding first
	if skill.Spells and cast(fight, player, foe, skill.Spells, now) then return true end
	if gap > 7.6 + further(player) then return true end
	if skill.Air and not hangs(foe) then -- the best sword does not fight out of breath
		if f.Stamina < 8 then state.Rest = true elseif f.Stamina > 60 then state.Rest = false end
		if state.Rest then return true end
	end
	if hangs(foe) then
		if not skill.Air then return true end
		local up = p.Y - player.Stand -- one light in each jump, the most the game allows
		if up < 0.05 and f.State == "Idle" then C.Jump(player.Id); state.Cut = false
		elseif up > math.max(3, foe.Root.Position.Y - foe.Stand - 5.5) and not state.Cut then state.Cut = true; C.PushIntent(player.Id, "Light", nil, x, z) end
	elseif p.Y < player.Stand + 0.05 and now >= (state.Tap or 0) then state.Tap = now + 0.13; C.PushIntent(player.Id, "Light", nil, x, z) end
	return true
end

local function drinks(act, charges, Sim)
	return function(fight, player, now)
		local f = player.Fighter
		if charges > 0 and f.ActiveHP > 0 and f.ActiveHP < f.MaxHP * 0.5 and f.State == "Idle" and f.PendingHeal <= 0 and player.Root.Position.Y <= player.Stand + 0.05 then
			local due = false
			for i = #fight.Cues, math.max(1, #fight.Cues - 9), -1 do
				local d = fight.Cues[i].Data
				if d and d.impact and d.kind and arrival(d, player, fight.Flyer) > now - 0.1 and arrival(d, player, fight.Flyer) < now + 1.0 then due = true end
				if d and d.impact and not d.kind and d.impact > now - 0.1 and d.impact < now + 1.0 then due = true end
			end
			for _, foe in fight.Foes do -- nor with a spell of hers under way
				local l = foe.Listed
				if fight.Caster and l and not l.End and not l.Spent and now > l.Impact - 1 then due = true end
			end
			if not due and Sim.Combat.tryHeal(f, now) then charges -= 1; fight.Record.Drinks += 1; return end
		end
		act(fight, player, now)
	end
end

-- Lazy ---------------------------------------------------------------------------------------------------------------
local Lazy = {}
local function beat(state, key, now, every, r)
	if now < (state[key] or 0) then return false end
	state[key] = now + every * (0.9 + 0.2 * r:NextNumber())
	return true
end
-- `eyes`: he reads nothing but the great words of the eclipse. Without them not even those.
local function lazy(stand, act, eyes)
	return function(focus)
		local state = {}
		return function(fight, player, now)
			local C = fight.Characters
			local foe = pick(fight, player, state, focus)
			if not foe then return end
			C.Face(player.Id, foe.Root.Position)
			local x, z, gap = fight.Sim.near(player, foe)
			local stand = stand + further(player) -- a longer blade strikes from further off
			if not x then
				if player.Fighter.Sprinting then C.SetSprint(player.Id, false) end
				wait_(fight, player)
				return
			end
			local heard = eyes and told(state, eyes, fight, foe)
			if heard and now >= heard and now < fight.Foes[foe.Id].Listed.Impact and foe.Fighter.State ~= "StanceBroken" then
				state.Go = state.Go or shelter(fight, player.Root.Position)
				C.SetSprint(player.Id, true); C.MoveTo(player.Id, state.Go)
				return
			end
			if eyes and player.Fighter.Sprinting then C.SetSprint(player.Id, false) end
			walk(fight, player, foe, x, z, gap, stand)
			if foe.Fighter.State == "StanceBroken" and stand < 50 then
				walk(fight, player, foe, x, z, gap, 3.5)
				if gap <= 5 then C.PushIntent(player.Id, "Heavy", nil, x, z) end
				return
			end
			act(state, fight, player, foe, gap, x, z, now)
		end
	end
end
Lazy.DoNothing = function() return function() end end
Lazy.LightsOnly = lazy(5, function(s, fight, p, _, gap, x, z, now) if gap < 8 + further(p) and beat(s, "Tap", now, 0.13, fight.Rng) then fight.Characters.PushIntent(p.Id, "Light", nil, x, z) end end)
Lazy.HeaviesOnly = lazy(5, function(s, fight, p, _, gap, x, z, now) if gap < 8 + further(p) and beat(s, "Tap", now, 0.13, fight.Rng) then fight.Characters.PushIntent(p.Id, "Heavy", nil, x, z) end end,
	{ Reaction = 0.33, ReactionSd = 0.06, Misread = 0.2 })
-- The palm whenever it is ready and she within its 8 studs, through the eclipse as well, heavies otherwise. He reads nothing.
Lazy.PalmThrough = lazy(5, function(s, fight, p, foe, gap, x, z, now)
	if (fight.Cooldowns.ThunderclapPalm or 0) <= now and p.Fighter.Qi >= 18 and (foe.Root.Position - p.Root.Position).Magnitude < 7.8 then fight.Characters.Palm(); return end
	if gap < 8 + further(p) and beat(s, "Tap", now, 0.13, fight.Rng) then fight.Characters.PushIntent(p.Id, "Heavy", nil, x, z) end
end)
-- Combat's row, 24 Dec: palms every warned spell a quarter of a second after it shows, heavies in between, nothing else.
Lazy.PalmAndHeavies = lazy(5, function(s, fight, p, foe, gap, x, z, now)
	local listed = fight.Foes[foe.Id] and fight.Foes[foe.Id].Listed
	if listed and not listed.End and now < listed.Impact then
		if s.Seen ~= listed then s.Seen, s.At = listed, now end
		if now - s.At > 0.25 and gap < 7.6 and fight.Characters.Palm() then return end
	end
	if gap < 8 + further(p) and beat(s, "Tap", now, 0.13, fight.Rng) then fight.Characters.PushIntent(p.Id, "Heavy", nil, x, z) end
end)
Lazy.SprintLights = lazy(5, function(s, fight, p, _, gap, x, z, now)
	fight.Characters.SetSprint(p.Id, true)
	if gap < 9 + further(p) and beat(s, "Tap", now, 0.13, fight.Rng) then fight.Characters.PushIntent(p.Id, "Light", nil, x, z) end
end)
Lazy.GuardOnly = lazy(5, function(_, fight, p) if p.Fighter.State == "Idle" or p.Fighter.State == "Recovery" then fight.Characters.SetGuard(p.Id, true) end end)
-- Hold the guard, one light after each block: the lazy way to win behind a shield.
Lazy.GuardAndPoke = lazy(5, function(s, fight, p, _, _, x, z)
	local f = p.Fighter
	if f.State == "Blockstun" then s.Poke = true end
	if s.Poke and f.State == "Blocking" then
		fight.Characters.SetGuard(p.Id, false)
		fight.Characters.PushIntent(p.Id, "Light", nil, x, z)
		s.Poke = false
	elseif f.State == "Idle" then fight.Characters.SetGuard(p.Id, true) end
end)
-- Backs away from the nearest of them for the whole fight, round the edge of the court; never strikes.
Lazy.BackAwayOnly = function()
	return function(fight, player, now)
		local C, p, c = fight.Characters, player.Root.Position, fight.Boss.Arena.Center
		local foe, least = nil, math.huge
		for _, e in fight.Foes do
			local gap = (e.E.Root.Position - p).Magnitude
			if e.E.Fighter.State ~= "KO" and gap < least then foe, least = e.E, gap end
		end
		if not foe then return end
		C.Face(player.Id, foe.Root.Position)
		local dx, dz = p.X - foe.Root.Position.X, p.Z - foe.Root.Position.Z
		local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
		dx, dz = dx / m, dz / m
		local half = math.min(fight.Boss.Arena.Size.X, fight.Boss.Arena.Size.Z) / 2 - 20
		local ex, ez = p.X - c.X, p.Z - c.Z
		local r = math.sqrt(ex * ex + ez * ez)
		if r > half then -- against the wall: along it
			ex, ez = ex / r, ez / r
			local s = if dx * -ez + dz * ex < 0 then -1 else 1
			dx, dz = -ez * s - ex * 0.3, ex * s - ez * 0.3
		end
		C.MoveTo(player.Id, Vector3new(p.X + dx * 8, p.Y, p.Z + dz * 8))
	end
end
-- Combat's third player (24 Dec): backs away all the time and pokes once at whoever has just finished a blow beside them.
Lazy.BackAwayAndPoke = function()
	local back, state = Lazy.BackAwayOnly(), { Go = 0 }
	return function(fight, player, now)
		local foe, least = nil, math.huge
		for _, e in fight.Foes do
			local gap = (e.E.Root.Position - player.Root.Position).Magnitude
			if e.E.Fighter.State ~= "KO" and gap < least then foe, least = e, gap end
		end
		if foe then
			local body, last = foe.E, foe.Listed
			local x, z, gap = fight.Sim.near(player, body)
			local over = body.Fighter.State == "Recovery" or body.Fighter.State == "StanceBroken" or body.Fighter.State == "Hitstun"
				or last ~= nil and last.Spent and now - (last.LastBlow or last.Impact) < 1.6
			if x and over and gap < 40 then -- the blow is spent: in, one poke, and away again
				fight.Characters.Face(player.Id, body.Root.Position)
				walk(fight, player, body, x, z, gap, 3.6)
				if gap < 7 + further(player) and beat(state, "Poke", now, 0.6, fight.Rng) then
					fight.Characters.PushIntent(player.Id, if body.Fighter.State == "StanceBroken" then "Heavy" else "Light", nil, x, z)
				end
				return
			end
		end
		back(fight, player, now)
	end
end
-- Up and gliding from the first second to the last: jump, double jump, glide, one light in each jump when he is in reach. Reads nothing.
Lazy.StaysUp = lazy(4.5, function(s, fight, p, _, gap, x, z, now)
	local C, up = fight.Characters, p.Root.Position.Y - p.Stand
	if up < 0.05 then
		C.Glide(p.Id, false)
		if C.Jump(p.Id) then s.Up, s.Cut = now, false end
	elseif s.Up and now >= s.Up + 0.2 then C.Jump(p.Id); C.Glide(p.Id, true); s.Up = nil end
	if up > 0.3 and gap < 7.6 + further(p) and not s.Cut then s.Cut = true; C.PushIntent(p.Id, "Light", nil, x, z) end
end)
Report.Lazy = { "LightsOnly", "SprintLights", "HeaviesOnly", "GuardOnly", "GuardAndPoke", "BackAwayOnly" }

-- Somebody with good hands who has never met this foe. Of a blow he has not seen he misreads so many, presses so much less evenly and answers so much
-- later; one that hangs draws his press too early; every meeting leaves so much of all this. A guess of ours, not measured on people.
local NEW = { Misread = 0.55, Timing = 0.12, Reaction = 0.08, Held = 0.95, Early = 0.3, Keeps = 0.85 }
Report.New = NEW
-- Readers ------------------------------------------------------------------------------------------------------------
-- skill: { Reaction, ReactionSd, Timing, Misread, Answer(data, listed, rng, fight), Windup? (strikes first), Patient?, ProbeEvery?, UseHeavy?, Greed?, Passive?, Stay?, Zones? }
-- Answers: Deflect, Guard, Dash, Jump, DoubleJump, Glide, StepOut (leave the marked shape), SprintAway, None.
local function reader(skill, Sim, focus)
	local state = { Next = 1, Plans = {}, Zones = {}, Probe = 0, Tap = 0 }
	return function(fight, player, now)
		local C, r = fight.Characters, fight.Rng
		local him = pick(fight, player, state, focus)
		if not him then return end
		local f, s = player.Fighter, him.Fighter
		while fight.Cues[state.Next] do
			local cue = fight.Cues[state.Next]
			state.Next += 1
			local d = cue.Data
			if d and d.kind == "Eclipse" then continue end -- eclipse() has it
			if d and cue.Kind == "Telegraph" and d.kind == "Barrage" and not d.stray and not fight.Caster and not fight.Flyer then -- a fan thrown all at once: one answer for all of it
				d = table.clone(d)
				for _, phase in fight.Boss.Phases do for _, a in phase.Attacks do if a.Id == d.move then d.speed, d.rise, d.count, d.listed = a.Speed, a.Rise, a.Count, fight.Foes[cue.Source].Listed end end end
			end
			if (cue.Kind == "Telegraph" or cue.Kind == "BossSwing") and d.impact then
				local listed = cue.Kind == "Telegraph" and Sim.Rules.AttackKinds[d.kind] == true
				local answer, raw = if d.move == "Shockwave" then "StepOut" else skill.Answer(d, listed, r, fight), 0
				if skill.Met and d.move then -- 1 for a blow never seen, less with every meeting
					raw = NEW.Keeps ^ (skill.Met[d.move] or 0)
					if (d.pulse or 1) == 1 then skill.Met[d.move] = (skill.Met[d.move] or 0) + 1 end
				end
				local wrong = r:NextNumber() < skill.Misread + (NEW.Misread - skill.Misread) * raw
				if wrong then answer = if r:NextNumber() < 0.5 then "Guard" else "None" end
				local error = Sim.gauss(r, 0, skill.Timing + NEW.Timing * raw)
				if d.impact - cue.At > NEW.Held and r:NextNumber() < raw then error -= NEW.Early end -- it hangs longer than he thinks
				local plan = { Data = d, Listed = listed, Source = cue.Source, Answer = answer, Seen = cue.At + math.max(0.16, Sim.gauss(r, skill.Reaction + NEW.Reaction * raw, skill.ReactionSd)),
					Error = error, Side = if r:NextNumber() < 0.5 then 1 else -1, Wrong = wrong, Raw = raw, At = cue.At,
					Out = if d.stray and d.kind == "Barrage" then { d.x - player.Root.Position.X, d.z - player.Root.Position.Z } else nil } -- a thing by itself: it goes along with him, and he gets out of ITS way
				table.insert(state.Plans, plan)
				fight.Read = fight.Read or {}
				table.insert(fight.Read, plan)
			elseif cue.Kind == "BossHazard" and d.kind == "Barrage" and fight.Caster then -- five spears: each is answered by itself
				local parent = nil
				for i, plan in state.Plans do if plan.Data.kind == "Barrage" and not plan.Data.spear then parent = plan; table.remove(state.Plans, i); break end end
				local move = nil
				for _, a in fight.Boss.Phases[1].Attacks do if a.Id == d.move then move = a end end
				for i = 1, if parent then move.Count else 0 do
					local leaves = d.start + (i - 1) * (move.Each or 0)
					table.insert(state.Plans, { Data = { kind = "Barrage", spear = i, listed = fight.Foes[cue.Source].Listed, leaves = leaves, speed = d.speed, impact = d.start,
						ends = d.start + move.Radius / d.speed + 1, ox = parent.Data.ox, oz = parent.Data.oz },
						Listed = true, Source = cue.Source, Answer = parent.Answer, Seen = math.max(parent.Seen, leaves), Error = Sim.gauss(r, 0, skill.Timing), Side = parent.Side })
				end
			elseif cue.Kind == "BossHazard" and d.stage == "mark" and skill.Zones then
				table.insert(state.Zones, { X = d.x, Z = d.z, R = d.radius, Impact = d.impact, Seen = cue.At + math.max(0.16, Sim.gauss(r, skill.Reaction, skill.ReactionSd)) })
			end
		end
		if state.Second and now >= state.Second then C.Jump(player.Id); state.Second = nil end
		if fight.Night and eclipse(state, skill, fight, player, him, now) then return end

		local x, z, gap = Sim.near(player, him)
		local defending, guard, flee, windup, kind, faced, soonest = false, false, nil, nil, nil, nil, math.huge
		local soonDash = nil
		local back = false -- single casts only: between two spears the dasher walks away again, or his dash carries him past her
		for index = #state.Plans, 1, -1 do
			local plan = state.Plans[index]
			local source = fight.Entities[plan.Source]
			local due = arrival(plan.Data, player, fight.Flyer)
			local d = plan.Data
			local over = if d.kind == "Breath" then d.impact + 3 else due
			if d.kind == "Pattern" then over = d.impact; for _, part in d.parts do over = math.max(over, part.t) end end
			local bare = d.kind == "Barrage" and not d.spear and (fight.Caster or fight.Flyer) -- Hester's five and the storm's bolts are answered one by one
			if d.spear then over = math.min(due, d.ends)
			elseif fight.Caster and (d.kind == "Gravity" and plan.Answer == "StepOut" or d.kind == "Ritual" and (plan.Answer == "Glide" or plan.Answer == "StepOut")) then over = d.impact + (d.duration or 0)
			elseif bare then over = d.impact + 0.2 end
			-- in reach of her with over a second of warning left: time to strike her out of the spell before leaving it
			local fighting = skill.Windup and plan.Source == him.Id and gap and gap < 7.6 + further(player) and (skill.Brave or math.max(s.PoiseArmor, (s :: any).Firm or 0) < 0.9) and due - now > 1.05
			local ss = source.Fighter.State
			if now > over + 0.12 or ss == "KO" or ss == "Hitstun" or ss == "GuardBroken" or ss == "StanceBroken" or ss == "DeathblowVictim" then -- spent, or off: everyone can see it
				table.remove(state.Plans, index)
				if plan.Answer == "Glide" then C.Glide(player.Id, false) end
			elseif now >= plan.Seen then
				local a = plan.Answer
				local at = due - (LEAD[a] or 0) + plan.Error
				if a == "Dash" and not plan.Done then soonDash = math.min(soonDash or math.huge, at) end
				local sx, sz = source.Root.Position.X - player.Root.Position.X, source.Root.Position.Z - player.Root.Position.Z
				if plan.Out then sx, sz = plan.Out[1], plan.Out[2] end
				local m = math.max(math.sqrt(sx * sx + sz * sz), 1e-6)
				sx, sz = sx / m, sz / m
				if a == "Dash" and d.spear and skill.Passive then back = true end
				if a == "Guard" then
					guard = true
				elseif a == "StepOut" and d.kind == "Barrage" then
					flee = runFrom(fight, player, source); defending = true
				elseif a == "StepOut" and fight.Caster and d.kind == "Gravity" then
					if not fighting then
						local to = outOf(d, player, source)
						if to and not plan.Way then -- chosen once, from where he stands: on the way in he would otherwise run on into her
							local wx, wz = roomFor(fight)(player.Root.Position, source.Root.Position, d.radius + 3)
							plan.Way = { wx, wz }
						end
						if to then flee = Vector3new(d.x + plan.Way[1] * (d.radius + 3), player.Root.Position.Y, d.z + plan.Way[2] * (d.radius + 3)); defending = true
						elseif flat(him.Root.Position, d.x, d.z) < d.radius + 7 then flee = player.Root.Position end -- she stands in it: wait at its edge
					end
				elseif a == "StepOut" then
					local to = outOf(plan.Data, player, source)
					if to and due > now then flee = to; defending = true elseif due - now < 0.05 or plan.Data.kind == "Breath" then defending = to ~= nil end
				elseif a == "SprintAway" then
					flee = Vector3new(player.Root.Position.X - sx * 20, player.Root.Position.Y, player.Root.Position.Z - sz * 20)
					defending = true
				end
				if (a == "Deflect" or a == "Guard") and due - now < 0.4 and due < soonest then faced, soonest = source, due end
				if LEAD[a] and now >= at and not plan.Done and not bare then
					plan.Done = true
					if a == "Deflect" and d.spear then -- one press answers every spear due inside its window; no hand taps faster than eight a second
						if now < (state.Pressed or 0) + 0.12 then plan.Done = false else
							state.Pressed = now
							for _, other in state.Plans do if other.Data.spear and arrival(other.Data, player, false) <= now + 0.1 then other.Done = true end end
							C.PushIntent(player.Id, "Deflect", nil, sx, sz)
						end
					elseif a == "Deflect" then C.PushIntent(player.Id, "Deflect", nil, sx, sz)
					elseif a == "Dash" then
						if plan.Data.kind == "Shockwave" or plan.Data.kind == "Leap" and not fight.Flyer then C.PushIntent(player.Id, "Dash", nil, sx, sz) -- through the ring
						elseif d.spear then if now >= (state.Dashed or 0) + 0.3 then state.Dashed = now; C.PushIntent(player.Id, "Dash", nil, sx, sz) end -- through the spears
						elseif skill.Through or skill.Into and d.kind == "Barrage" then C.PushIntent(player.Id, "Dash", nil, sx, sz) -- past him, to his back; or through what flies at them
						else C.PushIntent(player.Id, "Dash", nil, -sz * plan.Side, sx * plan.Side) end
					else
						if C.Jump(player.Id) then
							if a ~= "Jump" then state.Second = now + 0.2 end
							if a == "Glide" then C.Glide(player.Id, true) end
						else plan.Done = now > due end -- still in a swing's recovery: try again next tick
					end
				end
				if LEAD[a] and not bare and now >= at - (if a == "Deflect" or a == "Dash" then 0.12 else 0.32) and now < due + 0.05 then defending = true end
				if plan.Listed and due > now and plan.Source == him.Id and due - now < (windup or math.huge) then windup, kind = due - now, plan.Data.kind end
			end
		end
		for index = #state.Zones, 1, -1 do -- the other marks of the falling thunder
			local zone = state.Zones[index]
			if now > zone.Impact then table.remove(state.Zones, index)
			elseif now >= zone.Seen and zone.Impact - now < 1 and not flee then
				local d = flat(player.Root.Position, zone.X, zone.Z)
				if d < zone.R + 1 then
					local k = (zone.R + 2) / math.max(d, 0.1)
					flee = Vector3new(zone.X + (player.Root.Position.X - zone.X) * k, player.Root.Position.Y, zone.Z + (player.Root.Position.Z - zone.Z) * k)
					defending = true
				end
			end
		end
		-- Her light staff swing sends no warning: the first one lands unseen, and whoever sees her arm move guards the rest of the string.
		if fight.Caster and not skill.Passive then
			if (s.State == "Startup" or s.State == "Active") and s.MoveStart ~= state.SwingOf then
				if now > (state.SwingLast or -math.huge) + 0.6 then state.SwingSeen = now + math.max(0.16, Sim.gauss(r, skill.Reaction, skill.ReactionSd)) end
				state.SwingOf, state.SwingLast = s.MoveStart, now
			end
			if state.SwingSeen and now >= state.SwingSeen and now < state.SwingLast + 0.45 and gap < 11 then guard = true end
		end
		C.Face(player.Id, (faced or him).Root.Position)
		if guard then
			if f.State == "Idle" or f.State == "Recovery" then C.SetGuard(player.Id, true) end
		elseif f.GuardHeld then C.SetGuard(player.Id, false) end

		if skill.Keep then -- never lets him near: backwards, or round the edge at a sprint for as long as his breath lasts
			local edge = skill.Keep == "Edge"
			if f.Stamina < 14 then state.Tired = true elseif f.Stamina > 60 then state.Tired = false end
			local run = edge and not state.Tired
			if f.Sprinting ~= run and not f.GuardHeld then C.SetSprint(player.Id, run) end
			C.MoveTo(player.Id, if edge then alongEdge(fight, player, him, state) else runFrom(fight, player, him))
			if skill.Spells and not defending then cast(fight, player, him, skill.Spells, now) end
			return
		end
		if s.State == "StanceBroken" and x and not skill.Passive and not (flee and defending) then
			walk(fight, player, him, x, z, gap, 3.6)
			if gap <= 4.9 then C.PushIntent(player.Id, "Heavy", nil, x, z) end
			return
		end
		if back and not flee and not defending then
			if f.Sprinting then C.SetSprint(player.Id, false) end
			C.MoveTo(player.Id, runFrom(fight, player, him))
			return
		end
		if flee then
			if not f.Sprinting then C.SetSprint(player.Id, true) end
			C.MoveTo(player.Id, flee)
			return
		end
		if f.Sprinting and not ((fight.Flyer or fight.Caster) and gap and gap > 14) then C.SetSprint(player.Id, false) end
		if skill.Space then -- keeps out of both blades' reach and goes in only behind a listed attack that is spent
			local px, pz, near, ax, az = player.Root.Position.X, player.Root.Position.Z, math.huge, 0, 0
			for id, foe in fight.Foes do
				if foe.E.Fighter.State ~= "KO" then
					local l, d = foe.Listed, flat(foe.E.Root.Position, px, pz)
					near = math.min(near, d - 1.2 * foe.E.Scale)
					ax += (px - foe.E.Root.Position.X) / (d * d); az += (pz - foe.E.Root.Position.Z) / (d * d)
					if l and l.Spent and l ~= state.Spent and not state.GoEnd then
						state.Spent, state.Target = l, id
						state.GoAt, state.GoEnd = now + math.max(0.05, Sim.gauss(r, skill.Reaction * 0.5, skill.ReactionSd)), now + skill.Space
					elseif (foe.E.Fighter.State == "StanceBroken" or foe.E.Fighter.State == "StaminaBroken" or foe.E.Fighter.State == "GuardBroken") then
						state.Target, state.GoAt, state.GoEnd = id, now, now + 0.3
					end
				end
			end
			if state.GoEnd and now > state.GoEnd then state.GoAt, state.GoEnd = nil, nil end
			if state.GoAt then
				if now < state.GoAt or defending or guard or player.Root.Position.Y > player.Stand + 0.05 then return end
				him = fight.Entities[state.Target]; x, z, gap = Sim.near(player, him)
				if not f.Sprinting and gap > 9 then C.SetSprint(player.Id, true) elseif f.Sprinting and gap <= 9 then C.SetSprint(player.Id, false) end
				walk(fight, player, him, x, z, gap, 5.6 + further(player))
				if gap < 7.6 + further(player) and now >= state.Tap then state.Tap = now + 0.13; C.PushIntent(player.Id, "Light", nil, x, z) end
			elseif near < 15 then
				local c = fight.Boss.Arena.Center
				local ex, ez = c.X - px, c.Z - pz
				local e = math.sqrt(ex * ex + ez * ez)
				local m = math.max(math.sqrt(ax * ax + az * az), 1e-6)
				ax, az = ax / m, az / m
				if e > math.min(85, math.min(fight.Boss.Arena.Size.X, fight.Boss.Arena.Size.Z) / 2 - 10) then -- near a wall: round it
					local side = if ax * -ez + az * ex < 0 then -1 else 1
					ax, az = -ez / e * side + ex / e * 0.35, ex / e * side + ez / e * 0.35
				end
				if near < 11 and not f.Sprinting then C.SetSprint(player.Id, true) end
				C.MoveTo(player.Id, Vector3new(px + ax * 8, player.Root.Position.Y, pz + az * 8))
			else C.StopMoving(player.Id) end
			return
		end
		local c = fight.Boss.Arena.Center
		if skill.Stay then C.StopMoving(player.Id)
		elseif skill.Middle and fight.Switch and not fight.Night and fight.Agents[him.Id].Phase == 2 and s.ActiveHP <= s.MaxHP * fight.Boss.Phases[2].Once.AtHP then -- keeps near the middle until night falls
			if flat(player.Root.Position, c.X, c.Z) > 16 then C.SetSprint(player.Id, true); C.MoveTo(player.Id, Vector3new(c.X, player.Root.Position.Y, c.Z)) else C.StopMoving(player.Id) end
		elseif not x then wait_(fight, player); return
		else
			if (fight.Flyer or fight.Caster) and gap > 14 and not f.Sprinting then C.SetSprint(player.Id, true) end
			local other = nil
			if skill.Line then for id, foe in fight.Foes do if id ~= him.Id and foe.E.Fighter.State ~= "KO" then other = foe.E end end end
			if other and not defending then -- round to the far side of his man, so both stand in front of him
				local h, o, p = him.Root.Position, other.Root.Position, player.Root.Position
				local dx, dz = h.X - o.X, h.Z - o.Z
				local m = math.max(math.sqrt(dx * dx + dz * dz), 1e-3)
				local far = 5.6 + 1.2 * him.Scale - 1.56
				C.MoveTo(player.Id, Vector3new(h.X + dx / m * far, p.Y, h.Z + dz / m * far))
			else walk(fight, player, him, x, z, gap, 5.6 + further(player)) end
		end
		local airborne = player.Root.Position.Y > player.Stand + 0.05
		if skill.Passive or defending or guard or airborne or not x then return end
		if s.InvulnerableUntil > now + 0.2 or s.State == "DeathblowVictim" or s.State == "CinematicLocked" then return end

		local function tap(action)
			if gap < 7.6 + further(player) and now >= state.Tap then state.Tap = now + 0.13; C.PushIntent(player.Id, action, nil, x, z) end
		end
		if fight.Flyer then -- he never guards, deflects or swings: any time on the ground with no blow due is time to strike
			if skill.Windup and windup and windup > 0.6 then tap("Heavy") -- a heavy turns him out of a move he is still winding up
			elseif not (skill.Patient and windup) then tap("Light") end
			return
		end
		if skill.Spells and (fight.Night or not fight.Switch or fight.Agents[him.Id].Phase == 1) and not (windup and windup < 1) and cast(fight, player, him, skill.Spells, now) then return end -- in her second form he keeps his Qi for the eclipse
		local listed = fight.Foes[him.Id].Listed
		local reeling = s.State == "Hitstun" or s.State == "GuardBroken" or s.State == "DeathblowVictim"
		local key = nil
		if reeling or s.State == "StaminaBroken" or (s.State == "Blockstun" and Sim.Combat.recoiling(s, now))
			or (s.State == "Recovery" and (Sim.Combat.dodgedOpen(s) or s.StateEnd - s.StateStart > 0.35)) then
			key = s.StateStart
		elseif listed and listed.Spent and listed ~= state.Spent then
			state.Spent = listed
			key = now
		end
		if key and key ~= state.OpenOf then
			state.OpenOf = key
			state.PunishAt = now + math.max(0.05, Sim.gauss(r, skill.Reaction * 0.5, skill.ReactionSd))
			state.PunishEnd = math.max(if s.State == "Idle" then 0 else s.StateEnd, now + 0.7) + (skill.Greed or 0)
		end
		if skill.Through and gap < 7.6 + further(player) and not (soonDash and soonDash - now < 0.3) then tap("Light"); return end -- behind him he strikes into whatever comes
		if skill.Patient and windup then return end
		if fight.Caster and listed and listed.Spent and fight.Busy[him.Id] then tap("Light"); return end -- the spears are spent and she still stands in the spell
		if skill.Windup and windup and kind ~= "Leap" then -- he stands in his warning and can neither guard nor deflect
			if math.max(s.PoiseArmor, (s :: any).Firm or 0) >= 0.9 and not skill.Brave then
				if windup > 0.5 then tap("Light") end -- nothing staggers the Bulwark: free lights, then answer
			else
				if gap < 7.6 and windup > 0.15 and C.Palm() then return end
				if windup > 0.75 + late(player) then tap("Heavy") end
			end
			return
		end
		if state.PunishAt and now >= state.PunishAt then
			if now <= state.PunishEnd then tap("Light"); return end
			state.PunishAt = nil
		end
		if gap < 7.4 + further(player) and f.State == "Idle" and now >= state.Probe then
			state.Probe = now + Sim.gauss(r, skill.ProbeEvery or 1.4, 0.3)
			C.PushIntent(player.Id, if s.State == "Blocking" and r:NextNumber() < (skill.UseHeavy or 0) then "Heavy" else "Light", nil, x, z)
		end
	end
end

local function sharp(answer, more)
	local skill = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, UseHeavy = 1, Answer = answer }
	for k, v in more or {} do skill[k] = v end
	return skill
end
local function banner(d, listed, r, fight)
	if fight.Caster and d.kind == "Barrage" then return if r:NextNumber() < 0.5 then "Deflect" else "Dash" end
	if fight.Caster and d.kind == "Gravity" then return "StepOut" end
	return if listed then BANNER[d.counter or ""] or "Deflect" elseif d.kind == nil then "Deflect" else BANNER[d.counter or ""] or "Deflect"
end
local MIXED = { PerilousThrust = "Deflect", ShieldCharge = "Dash", Shockwave = "Glide", Leap = "Glide" }
local MIXED_FLYER = { Orbit = "StepOut", AzureTail = "Jump", WingSweep = "DoubleJump", DescendingThunder = "StepOut", HeavenlyBreathRun = "StepOut" }
local HESTER = { Barrage = "Deflect", Gravity = "StepOut", Ritual = "Glide", Leap = "Glide" }
local function mixed(d, listed, r, fight)
	if fight.Flyer then return MIXED_FLYER[d.move] end
	if fight.Caster and listed then return HESTER[d.kind] end
	if listed then return MIXED[d.kind] end
	if d.class == "Heavy" then return if r:NextNumber() < 0.5 then "Dash" else "Deflect" end
	return "Deflect"
end
-- Two slots. A level 9 player can own them all but what her own soul and Skarn's give: every cache lies in a region meant for level 7 or less. From sword's
-- distance these two bring most: Ember 3 x 22 and its burning every 12 s, Thunderfall 38 every 6 s. Dragon's Maw brings more for its Qi, but only 13.5 to 18 studs
-- from her while she hangs. The job tries ten pairs; until it has run, this one is a reckoning and not a result.
Report.Spells = { "EmberCataclysm", "Thunderfall" }
Report.Skills = {
	OuterRunner = sharp(banner, { Zones = true, Hide = "Out" }), -- the safe way, always
	AlreadyInside = sharp(banner, { Zones = true, Middle = true }),
	ShadowCaster = sharp(mixed, { Zones = true, Misread = 0, Shadow = 6.5, Spells = Report.Spells }), -- knows the attack, keeps his Qi for it
	ShadowCutter = sharp(mixed, { Windup = true, Zones = true, Misread = 0, Shadow = 5.4, Air = true }), -- the best sword: never leaves her shadow, one light in each jump while she hangs
	-- a first evening with her: slower, and two warnings in five are read wrongly or not at all
	FirstTry = { Reaction = 0.42, ReactionSd = 0.08, Timing = 0.09, Misread = 0.4, ProbeEvery = 1.8, UseHeavy = 0.35, Greed = 0.2, Zones = true,
		Answer = function(d, listed, r, fight) return if listed then banner(d, listed, r, fight) else "Guard" end },
	FollowsWarnings = sharp(banner, { Zones = true }),
	AlwaysDeflects = sharp(function() return "Deflect" end),
	AlwaysDodges = sharp(function() return "Dash" end),
	Mixed = sharp(mixed, { Windup = true, Zones = true }),
	MixedBrave = sharp(mixed, { Windup = true, Zones = true, Brave = true }), -- goes on striking heavies into a warning she can't be knocked out of, and leaves in time
	StepsOut = sharp(function(_, listed) return if listed then "StepOut" else "Guard" end, { Zones = true }), -- positioning alone, no timed press
	-- Mixed play that also keeps the one it fights between itself and the other.
	LinesUp = sharp(mixed, { Windup = true, Line = true }),
	-- Keeps his distance from both, dodges what is warned, goes in behind a spent attack for 1.3 s, then out again.
	Spacer = sharp(function(d, listed) return if listed then (MIXED[d.kind] or "Dash") else "Dash" end, { Space = 1.3 }),
	-- Those who only keep out of his way (26 Dec 2026): what a fight costs whoever never answers it. Those with Passive never strike.
	OnlyDodges = sharp(function() return "Dash" end, { Passive = true }),
	OnlyDodgesIn = sharp(function() return "Dash" end, { Passive = true, Into = true }), -- towards whatever flies at them
	BacksAndDodgesIn = sharp(function() return "Dash" end, { Passive = true, Keep = "Back", Into = true }),
	BacksAndDodgesNew = { Reaction = 0.33, ReactionSd = 0.06, Timing = 0.075, Misread = 0.2, Passive = true, Keep = "Back", Answer = function() return "Dash" end }, -- slower hands
	BacksAndDodges = sharp(function() return "Dash" end, { Passive = true, Keep = "Back" }),
	RunsEdge = sharp(function() return "None" end, { Passive = true, Keep = "Edge" }),
	RunsEdgeDodges = sharp(function() return "Dash" end, { Passive = true, Keep = "Edge" }),
	FarMagic = sharp(function() return "Dash" end, { Passive = true, Keep = "Back", Spells = { "EmberCataclysm", "Thunderfall" } }),
	ThroughHim = sharp(function() return "Dash" end, { Through = true }),
	AlwaysGlides = sharp(function() return "Glide" end),
	-- They let every listed attack come, answer it, then strike: what each answer earns.
	PatientDeflects = sharp(function() return "Deflect" end, { Patient = true }),
	PatientDodges = sharp(function() return "Dash" end, { Patient = true }),
	PatientStepsOut = sharp(function(_, listed) return if listed then "StepOut" else "Deflect" end, { Patient = true, Zones = true }),
	PatientBanner = sharp(banner, { Patient = true, Zones = true }),
	-- A first fight: slow and loose, guards every swing, does what the banner says.
	Newcomer = { Reaction = 0.33, ReactionSd = 0.06, Timing = 0.075, Misread = 0.2, ProbeEvery = 1.8, UseHeavy = 0.35, Greed = 0.15, Zones = true,
		Answer = function(d, listed, r, fight) return if listed then banner(d, listed, r, fight) else "Guard" end },
}
-- The same trick in the hands of somebody new: slow and loose like the Newcomer.
Report.Skills.ThroughNew = { Reaction = 0.33, ReactionSd = 0.06, Timing = 0.075, Misread = 0.2, ProbeEvery = 1.8, UseHeavy = 0.35, Greed = 0.15, Zones = true, Through = true, Answer = function() return "Dash" end }
-- Mixed play that also knows an answer to the warned cuts, grabs and beads: Mixed has none for them and lives by stopping them with a heavy.
Report.Skills.Skilled = sharp(function(d, listed, r, fight) return mixed(d, listed, r, fight) or banner(d, listed, r, fight) end, { Windup = true, Zones = true })
-- The same hands with blade and spells. Two slots, and the two spells that are found first: whoever stands before any boss can own them.
Report.Skills.SpellMixer = table.clone(Report.Skills.Skilled)
Report.Skills.SpellMixer.Spells = { "HeavenlyLightningSpear", "EmberCataclysm" }
Report.Patient = { "PatientDeflects", "PatientDodges", "PatientStepsOut", "PatientBanner" }
Report.Readers = { "FollowsWarnings", "AlwaysDeflects", "AlwaysDodges", "Mixed", "Newcomer" }
Report.Eclipse = { "LightsOnly", "HeaviesOnly", "FollowsWarnings", "Mixed", "Newcomer", "FirstTry", "PalmThrough", "ShadowCaster", "ShadowCutter", "OuterRunner", "AlreadyInside" }
Report.Hester = { "LightsOnly", "SprintLights", "HeaviesOnly", "GuardOnly", "StepsOut", "AlwaysDeflects", "AlwaysDodges", "FollowsWarnings", "Mixed", "Newcomer" }
Report.All = { "LightsOnly", "SprintLights", "HeaviesOnly", "GuardOnly", "BackAwayOnly", "FollowsWarnings", "AlwaysDeflects", "AlwaysDodges", "Mixed", "Newcomer" }

function Report.make(name, Sim, focus, charges)
	Vector3new = Sim.Vector3new
	local act = if Report.Skills[name] then reader(Report.Skills[name], Sim, focus) else Lazy[name](focus)
	return if (charges or 0) > 0 and name ~= "DoNothing" then drinks(act, charges, Sim) else act
end

-- The best hands there are here, and what he has met of this foe so far (`met`, by move): empty at a first meeting, handed on from fight to fight.
function Report.meets(met, Sim, focus, charges, name)
	Vector3new = Sim.Vector3new
	local skill = table.clone(Report.Skills[name or "Skilled"])
	skill.Met = met
	return drinks(reader(skill, Sim, focus), charges, Sim)
end

-- One answer to one move cast alone: sharp timing, no misreads, no attacks but the strike under test.
function Report.probe(answer, Sim)
	Vector3new = Sim.Vector3new
	local strike = string.match(answer, "^Hit(%a+)")
	local act = reader(sharp(function() return if strike then "None" else answer end, { Misread = 0, Passive = true, Stay = strike == nil, Zones = answer == "StepOut" }), Sim)
	local seen, tapped = nil, 0
	return function(fight, player, now)
		act(fight, player, now)
		if not strike then return end
		local id, foe = next(fight.Foes)
		if not foe.Listed then return end
		seen = seen or foe.Listed.Start + math.max(0.16, Sim.gauss(fight.Rng, 0.25, 0.035))
		if now < seen or foe.Listed.End then return end
		local x, z, gap = Sim.near(player, foe.E)
		if not x or gap > 7.6 + further(player) then return end
		if strike == "Palm" then fight.Characters.Palm()
		elseif now >= tapped then tapped = now + 0.13; fight.Characters.PushIntent(player.Id, strike, nil, x, z) end
	end
end

return Report
