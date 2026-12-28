--!strict
-- The lights Anselm wakes under the lake (behind AsuraAnselmStrings). He walks on; they hunt. Each wakes ahead of the way its prey is going, swims at them,
-- gathers under them while the water lifts, and leaps at where they will be. Dodged, guarded or landed, it dives and comes back, LEAPS times in all;
-- parried it breaks and costs him stance. No clock ends one: whoever only gets out of its way has it with them until it is spent.
local World = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.WorldDefinitions)
local Rules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossEncounterRules)
local Characters = require(script.Parent.CharacterService)
local Motion = require(script.Parent.BossMotion)
local Lights = { Move = "HuntingLight" }

local AWAKE, LEAPS = 3, 3 -- so many at once, and leaps in each
local CLICK = 0.7 -- seconds between two beads he moves
local AHEAD, NEAREST = { 30, 40 }, 24 -- studs ahead of them that it wakes; at the edge of the lake there may be less water
local FAR, FAST, SLOW, GAINS, TURN = 30, 61, 26, 24, math.rad(360) -- further off than FAR it swims FAST; nearer SLOW, but always GAINS faster than they run: nobody outruns one; it turns so far in a second
local CLOSE, WAITS = 5, 7 -- studs from them it gathers; and goes round them, keeping up with them, while another blow is due
local GATHERS, LEAP, REACH, TOUCH = { 0.6, 0.9 }, 60, 24, 3 -- seconds it goes along with them, never the same twice; then studs a second, studs, and how near the light must pass
local BEND = math.rad(540) -- the leap bends after them so far in a second: a dash away or aside is caught where it ends, one towards the light lets it pass
local APART, EVEN = 0.9, 0.1 -- seconds between any two blows at least, his own counted; and three such gaps in a row differ by more than this
local JUDGED = 0.15 -- a touch waits 0.1 s at most for a late press (CharacterService): until then the leap is not over
local SINKS = 0.35 -- seconds after a leap before it swims again
local DAMAGE, POSTURE, COSTS = 19, 15.2, 30 -- and the stance a parried light costs him
local MOST = 3 -- so often one count may land: the lights it still has sink
local MET: { [string]: string } = { Whiff = "dodged", Deflected = "parried", Blocked = "guarded", GuardBroken = "guarded", Hit = "hit", KO = "hit" }
local DEEP = 4 -- studs from a standing body's middle down to where it swims

type Light = { Name: number, Prey: number, At: Vector3, Way: Vector3, Phase: string, Until: number, Off: Vector3, From: Vector3, High: number, Over: number,
	Struck: boolean, Leaps: number, Side: number, Gathers: number?, Lands: number? }
type Pack = { Awake: { Light }, Clicks: number, Next: number, Prey: number, Past: { number }, Names: number, Sent: number, At: number, Leapt: number, Landed: number, Of: number, Clicked: number, Open: boolean }
local packs: { [number]: Pack } = {}

local function level(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function depth(): number return World.Bosses.GrandmasterShen.Spawn.Y - DEEP end
local function turnedBy(v: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(v.X * c + v.Z * s, 0, v.Z * c - v.X * s)
end
local function tell(id: number, light: Light, state: string, impact: number?, n: number?, of: number?)
	Characters.Cue("HuntingLight", id, { move = Lights.Move, index = light.Name, target = light.Prey, state = state, x = light.At.X, y = light.At.Y, z = light.At.Z,
		wx = light.Way.X, wz = light.Way.Z, impact = impact, n = n, of = of })
end
local function lose(id: number, pack: Pack, light: Light, state: string)
	local i = table.find(pack.Awake, light)
	if not i then return end
	table.remove(pack.Awake, i)
	tell(id, light, state)
end

-- The count is over, or broken off with beads still to move; every player's machine is told once.
local function close(id: number, pack: Pack, at: number)
	pack.Clicks = 0
	if not pack.Open then return end
	pack.Open = false
	Characters.Cue("HuntingLight", id, { move = Lights.Move, state = "over", impact = at })
end

-- So many beads he moves from `from` on, one after the other; each wakes a light for `prey`.
function Lights.count(id: number, prey: number, beads: number, from: number)
	local pack = packs[id] or { Awake = {}, Clicks = 0, Next = from, Prey = prey, Past = {}, Names = 0, Sent = 0, At = from, Leapt = 0, Landed = 0, Of = 0, Clicked = from, Open = false } :: Pack
	packs[id] = pack
	pack.Clicks, pack.Next, pack.Prey, pack.Landed = beads, math.max(pack.Next, from), prey, 0
	pack.Of, pack.Open = beads, true
end
-- The blow it was for has landed at `at`, or will not come: the count is over, if every bead of it has been moved.
function Lights.over(id: number, at: number)
	local pack = packs[id]
	if pack and pack.Clicks == 0 and at >= pack.Clicked then close(id, pack, at) end
end
-- His great blow comes now: the beads he has not moved stay where they are, and what still swims goes down. The count itself is over when that blow lands.
function Lights.hush(id: number)
	local pack = packs[id]
	if not pack then return end
	pack.Clicks = 0
	for _, light in table.clone(pack.Awake) do lose(id, pack, light, "spent") end
end
function Lights.awake(id: number): number
	local pack = packs[id]
	return if pack then #pack.Awake + pack.Clicks else 0
end
-- When the last leap reaches them, or did. One that only gathers does not count: his own blow comes first, and the water settles again.
function Lights.last(id: number): number
	local pack = packs[id]
	return if pack then pack.Leapt else 0
end
function Lights.clear(id: number)
	local pack = packs[id]
	if not pack then return end
	close(id, pack, pack.At)
	local warned = false
	for _, light in table.clone(pack.Awake) do
		warned = warned or light.Phase == "Gather" or light.Phase == "Leap"
		lose(id, pack, light, "gone")
	end
	if warned then Characters.Cue("BossHazardCancel", id, { move = Lights.Move, boss = "GrandmasterShen" }) end -- it takes every mark of his off the ground, so only here, where nothing of his goes on
	packs[id] = nil
end

local function wake(id: number, e: any, prey: any, pack: Pack, now: number)
	pack.Clicked = now
	local at, going = level(prey.Root.Position), level(prey.Root.AssemblyLinearVelocity)
	local him = level(e.Root.Position) - at
	-- Whoever stands sees it wake beyond him, off to one side.
	local way = if going.Magnitude > 4 then going.Unit elseif him.Magnitude > 0.1 then turnedBy(him.Unit, math.rad(40) * (if pack.Names % 2 == 0 then 1 else -1)) else Vector3.zAxis
	local far = AHEAD[1] + math.random() * (AHEAD[2] - AHEAD[1])
	local bent, spot = (math.random() - 0.5) * math.rad(40), at
	for _, off in { 0, 50, -50, 100, -100, 150, 180 } do -- the lake may end before that: then further round
		spot = level(Motion.clamp(id, prey.Root.Position + turnedBy(way, bent + math.rad(off)) * far))
		if (spot - at).Magnitude >= NEAREST then break end
	end
	pack.Names += 1
	local to = at - spot
	local light: Light = { Name = pack.Names, Prey = prey.Id, At = Vector3.new(spot.X, depth(), spot.Z), Way = if to.Magnitude > 0.1 then to.Unit else way, Phase = "Swim", Until = now,
		Off = Vector3.zero, From = Vector3.zero, High = 0, Over = 0, Struck = false, Leaps = 0, Side = if pack.Names % 2 == 0 then 1 else -1 }
	table.insert(pack.Awake, light)
	tell(id, light, "wake", nil, pack.Of - pack.Clicks, pack.Of) -- which click it is, and of how many
end

-- May something reach them at `at`? Not within APART of the leap before, and never in the beat of the last two.
local function free(pack: Pack, at: number): boolean
	local n = #pack.Past
	local last = pack.Past[n]
	if not last then return true end
	if at - last < APART then return false end
	return n < 3 or math.abs((at - last) - (last - pack.Past[n - 1])) > EVEN or math.abs((last - pack.Past[n - 1]) - (pack.Past[n - 1] - pack.Past[n - 2])) > EVEN
end

local function leapt(id: number, pack: Pack, light: Light, now: number) -- the leap is over
	light.Leaps, light.Gathers = light.Leaps + 1, nil -- it went along with them until it leapt, so a miss is their doing
	if not light.Struck then tell(id, light, "dodged") end
	light.At, light.Phase, light.Until = Vector3.new(light.At.X, depth(), light.At.Z), "Swim", now + SINKS
	if light.Leaps >= LEAPS then lose(id, pack, light, "spent") else tell(id, light, "dive") end
end

local function swim(id: number, pack: Pack, light: Light, prey: any, now: number, dt: number, may: (number) -> boolean)
	local to = level(prey.Root.Position - light.At)
	local d = to.Magnitude
	light.Gathers = light.Gathers or GATHERS[1] + math.random() * (GATHERS[2] - GATHERS[1])
	local gathers = light.Gathers :: number
	local lands = now + gathers + math.max(0, math.sqrt(math.min(d, CLOSE) ^ 2 + DEEP ^ 2) - TOUCH) / LEAP
	local clear = may(lands) and free(pack, lands)
	if d <= CLOSE and clear and now >= light.Until then
		light.Phase, light.Until, light.Lands, light.Off = "Gather", now + gathers, lands, light.At - Vector3.new(prey.Root.Position.X, light.At.Y, prey.Root.Position.Z)
		table.insert(pack.Past, lands)
		if #pack.Past > 3 then table.remove(pack.Past, 1) end
		tell(id, light, "gather", lands)
		-- `stray`: not a blow of his own body. The word and the rim that say it can be parried come with it, as for a stray bolt of the storm.
		Characters.Cue("Telegraph", id, { move = Lights.Move, kind = "Barrage", class = Rules.warning("Barrage"), counter = "Deflect", stray = true, target = light.Prey, impact = lands,
			x = light.At.X, y = light.At.Y, z = light.At.Z, radius = TOUCH, index = light.Name })
		return
	end
	local waits = not clear and d < WAITS + 4
	if waits then to = level(Motion.clamp(id, prey.Root.Position + turnedBy(if d > 0.1 then -to.Unit else -light.Way, math.rad(40) * light.Side) * WAITS) - light.At) end -- a little further round them, on the lake's side of whoever hugs the wall
	local want = if to.Magnitude > 0.1 then to.Unit else light.Way
	local angle = (math.atan2(want.X, want.Z) - math.atan2(light.Way.X, light.Way.Z) + math.pi) % (2 * math.pi) - math.pi
	light.Way = turnedBy(light.Way, math.clamp(angle, -TURN * dt, TURN * dt)).Unit
	if now < light.Until then return end
	local pace = if d > FAR then FAST else math.clamp(level(prey.Root.AssemblyLinearVelocity).Magnitude + GAINS, if waits then GAINS else SLOW, FAST)
	if d < WAITS * 2 and math.abs(angle) > math.rad(45) then pace = math.min(pace, GAINS) end -- at full pace it could not turn in, and would swim round them for ever
	local on = light.At + light.Way * math.min(pace * dt, math.max(to.Magnitude, 1)) -- he keeps 12 studs from the edge, they need not: no clamp here
	light.At = Vector3.new(on.X, depth(), on.Z)
end

local function leap(id: number, pack: Pack, light: Light, prey: any, now: number, dt: number)
	local before = light.At
	light.Over = math.min(light.Over + LEAP * dt, REACH)
	local after = level(prey.Root.Position - light.At)
	if after.Magnitude > 0.1 then
		local angle = (math.atan2(after.X, after.Z) - math.atan2(light.Way.X, light.Way.Z) + math.pi) % (2 * math.pi) - math.pi
		light.Way = turnedBy(light.Way, math.clamp(angle, -BEND * dt, BEND * dt)).Unit
	end
	local flat = level(light.At) + light.Way * (LEAP * dt)
	local reached = math.max((light.Off).Magnitude, 1)
	light.At = Vector3.new(flat.X, depth() + light.High * math.clamp(light.Over / reached, 0, 1) * (1 - math.clamp((light.Over - REACH * 0.6) / (REACH * 0.4), 0, 1)), flat.Z)
	local body, step = prey.Root.Position, light.At - before
	local along = if step.Magnitude > 0.01 then math.clamp((body - before):Dot(step.Unit), 0, step.Magnitude) else 0
	local gap = (body - before - (if step.Magnitude > 0.01 then step.Unit * along else Vector3.zero)).Magnitude
	if gap <= TOUCH and not light.Struck then
		light.Struck, light.Until = true, now + JUDGED
		pack.Leapt = now -- the beat counts from the blow itself: a dash takes it a little further than was told
		if #pack.Past > 0 then pack.Past[#pack.Past] = math.max(pack.Past[#pack.Past], now) end
		-- It comes up from under them: met whichever way they look.
		Characters.ApplyBossAttack(id, light.Prey, DAMAGE, POSTURE, "Barrage", true, nil, { Began = now, Unpaid = true, Costs = COSTS, Met = function(result: string)
			local how = MET[result]
			light.Until = 0
			if packs[id] ~= pack then return end
			if how then tell(id, light, how) end
			if result == "Deflected" then lose(id, pack, light, "break")
			elseif how == "hit" then
				pack.Landed += 1
				if pack.Landed >= MOST then
					if pack.Clicks > 0 then close(id, pack, pack.At) end
					for _, other in table.clone(pack.Awake) do lose(id, pack, other, "spent") end
				end
			end
		end })
	end
	if light.Over >= REACH and not (light.Struck and now < light.Until) and table.find(pack.Awake, light) then leapt(id, pack, light, now) end
end

-- may(at): whether his own blows leave that moment free. prey: whoever he fights; a light keeps to the one it was woken for.
function Lights.step(id: number, e: any, now: number, may: (number) -> boolean)
	local pack = packs[id]
	if not pack then return end
	local dt = math.clamp(now - pack.At, 0, 0.1)
	pack.At = now
	local prey = Characters.GetEntity(pack.Prey)
	if pack.Clicks > 0 and (not prey or prey.Fighter.State == "KO") then close(id, pack, now) end
	if pack.Clicks > 0 and #pack.Awake < AWAKE and now >= pack.Next then
		pack.Clicks -= 1
		pack.Next = now + CLICK
		wake(id, e, prey, pack, now)
	end
	for _, light in table.clone(pack.Awake) do
		if not table.find(pack.Awake, light) then continue end -- the last one that landed took it along
		local them = Characters.GetEntity(light.Prey)
		if not them or them.Fighter.State == "KO" or not them.Model.Parent then lose(id, pack, light, "gone"); continue end
		local broken = them.Fighter.State == "StanceBroken" or them.Fighter.State == "DeathblowVictim" -- that is his to finish
		if light.Phase == "Gather" then
			local at = them.Root.Position
			light.At = Vector3.new(at.X, light.At.Y, at.Z) + light.Off
			if broken or not may(light.Until) or (light.Lands :: number) - pack.Leapt < APART - 0.02 then -- his own blow comes first: the water settles again
				light.Phase, light.Until = "Swim", now + SINKS
				table.remove(pack.Past)
				tell(id, light, "dive")
			elseif now >= light.Until then
				local away = at - light.At
				local aim = at + them.Root.AssemblyLinearVelocity * (away.Magnitude / LEAP)
				local flat = level(aim - light.At)
				light.Phase, light.From, light.Over, light.Struck = "Leap", level(light.At), 0, false
				light.Way = if flat.Magnitude > 0.1 then flat.Unit else light.Way
				light.Off, light.High = flat, math.max(aim.Y - depth(), DEEP)
				pack.Leapt = now + math.max(0, away.Magnitude - TOUCH) / LEAP
				tell(id, light, "leap", pack.Leapt)
			end
		elseif light.Phase == "Leap" then leap(id, pack, light, them, now, dt)
		else swim(id, pack, light, them, now, dt, function(at) return not broken and may(at) end) end
	end
	if math.floor(now * 10) > pack.Sent then
		pack.Sent = math.floor(now * 10)
		for _, light in pack.Awake do tell(id, light, "fly") end
	end
end

return Lights
