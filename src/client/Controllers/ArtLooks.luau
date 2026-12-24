--!strict
-- Weapon arts, one look for each weapon whose art is no spell of its own (those are drawn by SpellShows). The strike the server
-- already sends gives the weapon, the aim, the reach and the moment. Two parts to each: qi is drawn into the weapon until the
-- blow opens, then the blow. On the switch of HitLooks (AsuraNewHitLooks, off). Looks only.
-- Creator's rule: no rigid shapes. A blow here is a mass of torn cloud laid along its path, heavy on one side.
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Impacts = require(script.Parent.BossImpacts)
local Parts = require(script.Parent.HitLooks).Parts
local Arts = {}

local rgb, range, seq, TEX, UP = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX, Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel
local between, either = Parts.between, Parts.either
local DUST = rgb(118, 104, 90)

-- Hot is the core, Hue the colour, Dark the body under it.
type Tone = { Hot: Color3, Hue: Color3, Dark: Color3 }
local function tone(hot: Color3, hue: Color3, dark: Color3): Tone return { Hot = hot, Hue = hue, Dark = dark } end

local function mass(h: Instance, t: Tone, size: number, long: number): ParticleEmitter -- thick torn cloud, longer than wide
	return Fx.burst(h, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(t.Hue:Lerp(t.Hot, 0.2), t.Dark), LightEmission = 0.3, LightInfluence = 0.35, Orientation = ALONG, Rotation = range(-25, 25), Squash = NumberSequence.new(long),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.55, size * 0.25), NumberSequenceKeypoint.new(0.4, size, size * 0.4), NumberSequenceKeypoint.new(1, size * 1.25, size * 0.5) }),
		Transparency = seq({ { 0, 0.3 }, { 0.35, 0.42 }, { 1, 1 } }), Lifetime = range(0.22, 0.62), Speed = range(size * 1.2, size * 6), Drag = 4, SpreadAngle = Vector2.new(24, 24) })
end
local function heart(h: Instance, t: Tone, size: number): ParticleEmitter -- the bright rags inside it
	return Fx.burst(h, 0, { Texture = TEX.Fire, Color = ColorSequence.new(t.Hot, t.Hue), LightEmission = 0.75, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.9),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5, size * 0.3), NumberSequenceKeypoint.new(1, size * 0.15) }), Transparency = seq({ { 0, 0.4 }, { 0.5, 0.55 }, { 1, 1 } }),
		Lifetime = range(0.12, 0.34), Speed = range(size * 2, size * 8), Drag = 3, SpreadAngle = Vector2.new(17, 17) })
end

-- Qi drawn in to the weapon hand from all round it, thicker as the blow nears, and the ground's dust with it.
local function gather(cast: any, model: Model, root: BasePart, t: Tone, seconds: number, size: number, holds: () -> boolean)
	local hands = Kit.hands(model)
	local hand = hands[#hands] or root
	local span = 3.2 * size
	local h = Fx.holder(cast, "Gather", hand.Position, UP, Vector3.one * span)
	local function inward(texture: string, wide: number, light: number, colour: ColorSequence): ParticleEmitter
		return Fx.burst(h, 0, { Texture = texture, Color = colour, LightEmission = light, Orientation = ALONG, Rotation = range(0), Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, wide, wide * 0.5), NumberSequenceKeypoint.new(1, wide * 0.15) }),
			Transparency = seq({ { 0, 1 }, { 0.3, 0.45 }, { 1, 0.2 } }), Lifetime = range(0.14, 0.24), Speed = range(span * 1.7, span * 3), SpreadAngle = Vector2.new(14, 14) })
	end
	local fog, motes = inward(TEX.Smoke, 1.5 * size, 0.3, ColorSequence.new(t.Dark, t.Hue)), inward(TEX.Spark, 0.55, 0.9, ColorSequence.new(t.Hue, t.Hot))
	Fx.glow(cast, h, t.Hue, 11 * size, 1.6, seconds, 0.3)
	Fx.drive(cast, seconds, function(k)
		if hand.Parent then h.Position = hand.Position end
		local on = k < 1 and holds()
		fog.Rate, motes.Rate = if on then Fx.count(math.ceil(20 + 60 * k * k)) else 0, if on then Fx.count(math.ceil(10 + 50 * k * k)) else 0
	end)
	local side = Fx.turn(Vector3.zAxis, between(0, 360))
	for n = 1, 3 do -- the dust slides in along the floor from three unequal sides
		local from = Fx.floor(cast, root.Position) + Fx.turn(side, n * n * 47) * between(3, 6) * size
		Parts.breath(Fx.holder(cast, "Draw", from, (root.Position - UP * 2.4 - from).Unit), 3 + n, DUST:Lerp(t.Dark, 0.3), between(1.8, 3) * size, 11 * size, 12, 0.4)
	end
end

-- One torn stroke: a dark thick body with a thin bright core, tapered at both ends. `place(open, age)` says where it lies as it is
-- drawn out (open 0 to 1) and after (age in seconds).
type Place = (open: number, age: number) -> (Vector3, Vector3, Vector3, Vector3, Vector3, number)
local function stroke(cast: any, h: Instance, t: Tone, width: number, late: number, grow: number, life: number, place: Place)
	local seed = between(0, 90)
	local layers = {}
	for n, l in { { TEX.Band, 0.4, 1.9, 0.75 }, { TEX.Streak, 0.95, 0.75, 1 } } do
		local mid, tip = if n == 1 then t.Hue else t.Hot, if n == 1 then t.Dark else t.Hue -- both halves meet in the same colour, or there is a hard seam
		local props = { Segments = 14, LightEmission = l[2], ZOffset = n * 0.12 }
		table.insert(layers, { Near = Fx.strip(h, "Stroke", l[1] :: any, ColorSequence.new(tip, mid), props), Far = Fx.strip(h, "Stroke", l[1] :: any, ColorSequence.new(mid, tip), props), Wide = l[3] :: number, Seen = l[4] :: number })
	end
	Fx.drive(cast, late + life, function(k)
		local age = k * (late + life) - late
		if age < 0 then return end
		local open, gone = 1 - (1 - math.min(1, age / grow)) ^ 2, math.clamp((age - grow * 0.6) / (life - grow * 0.6), 0, 1)
		local p0, p1, o0, o1, normal, pull = place(math.max(open, 0.05), age)
		local long = (p1 - p0).Magnitude
		for n, l in layers do
			-- Never wide for its length: a short wide strip is a hard shard, not a stroke.
			Fx.lens(l.Near, l.Far, p0, p1, o0, o1, normal, pull, math.min(width * l.Wide * (if n == 1 then 1 + gone * 0.35 else 1 - gone * 0.7), long * (if n == 1 then 0.32 else 0.15)), 1)
			local seen = l.Seen * (1 - gone ^ (if n == 1 then 1.6 else 0.8))
			l.Near.Beam.Transparency, l.Far.Beam.Transparency = Fx.rags(seen, seed + n * 3.3, age * 2.6, 1), Fx.rags(seen, seed + n * 3.3, age * 2.6, 2)
		end
	end)
end

-- A blow along a path round him: from one bearing to another (0 is ahead), its reach and height running from first to last.
-- `Bite`: where along it (0 to 1) it is heaviest. Broken strokes of unequal length lie over each other; torn cloud rides on them.
type Path = { From: number, To: number, Near: number, Far: number, Low: number, High: number, Bite: number, Size: number, Grind: boolean? }
local function sweep(cast: any, centre: Vector3, main: Vector3, t: Tone, p: Path, seconds: number)
	local h = Fx.holder(cast, "Sweep", centre, main)
	local turn = if p.To > p.From then 1 else -1
	local total = math.abs(p.To - p.From)
	local count = math.max(2, math.ceil(total / 68))
	local function heavy(k: number): number return 1 - math.min(1, math.abs(k - p.Bite) * 1.9) end
	local function lay(k0: number, k1: number, out: number, up: number, width: number, late: number, life: number)
		local a0, a1 = p.From + (p.To - p.From) * k0, p.From + (p.To - p.From) * k1
		local mid = (k0 + k1) / 2
		local r = (p.Near + (p.Far - p.Near) * math.sqrt(math.clamp(mid, 0, 1))) * out
		local y0, y1 = p.Low + (p.High - p.Low) * k0 + up, p.Low + (p.High - p.Low) * k1 + up * 0.3
		stroke(cast, h, t, width, late, math.max(seconds / count * 1.4, 0.06), life, function(open, age)
			local far, now = r * (1 + age * 0.55), a0 + (a1 - a0) * open
			local d0, d1 = Fx.turn(main, a0), Fx.turn(main, now)
			return centre + d0 * far * 0.9 + UP * y0, centre + d1 * far + UP * (y0 + (y1 - y0) * open), Fx.turn(d0, turn * 90), Fx.turn(d1, turn * 90), UP, far * 4 / 3 * math.tan(math.rad(math.abs(now - a0)) / 4)
		end)
	end
	for n = 1, count do
		local k0, k1 = (n - 1) / count, n / count
		local weight = heavy((k0 + k1) / 2)
		local late = seconds * k0
		lay(k0 - between(0, 0.05), k1 + between(0.02, 0.09), between(0.92, 1.06), between(-0.3, 0.3), p.Size * (0.4 + 0.75 * weight), late, 0.3 + 0.14 * weight)
		if n % 2 == 1 or weight > 0.6 then lay(k0 + between(0.04, 0.1), k1 - between(0, 0.05), between(1.08, 1.26), between(-1.1, 1), p.Size * between(0.16, 0.32), late + 0.03, 0.26) end -- torn off it, further out
		if weight > 0.45 then lay(k0 + between(0, 0.08), k1, between(0.66, 0.8), between(-0.9, 0.5), p.Size * between(0.3, 0.5), late + 0.02, 0.3) end
	end
	local steps = math.clamp(math.ceil(total / 24), 5, 18)
	local long = math.rad(total / steps) * p.Far
	local lead = Fx.holder(cast, "Lead", centre, main, Vector3.new(p.Size * 0.25, p.Size * 0.35, long)) -- cloud all along the stretch just cut, not from one point
	local body, core = mass(lead, t, p.Size * 0.62, 1.3), heart(lead, t, p.Size * 0.5)
	local grit = Fx.burst(lead, 0, { Texture = TEX.Spark, Color = ColorSequence.new(t.Hot, if p.Grind then rgb(214, 96, 36) else t.Hue), Size = seq({ { 0, 0.8 }, { 1, 0.1 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.16, 0.5), Speed = range(10, 46), Drag = 3, SpreadAngle = Vector2.new(24, 24), Acceleration = Vector3.new(0, -40, 0) })
	local done = 0
	Fx.drive(cast, seconds, function(k)
		while done < steps and k * steps >= done do
			local at01 = (done + 0.5) / steps
			done += 1
			local out = Fx.turn(main, p.From + (p.To - p.From) * at01)
			local weight = heavy(at01)
			local at = centre + out * (p.Near + (p.Far - p.Near) * math.sqrt(at01)) * between(0.9, 1.05) + UP * (p.Low + (p.High - p.Low) * at01)
			local way = (Fx.turn(out, turn * 90) + out * between(0.15, 0.6) + UP * between(-0.05, 0.25)).Unit
			lead.CFrame = CFrame.lookAt(at, at + way)
			body:Emit(Fx.count(math.ceil(3 + 7 * weight)))
			core:Emit(Fx.count(math.ceil(1 + 4 * weight)))
			grit:Emit(Fx.count(math.ceil(2 + 7 * weight)))
			if p.Grind and done % 3 == 1 then -- it scrapes the floor as it comes round
				Parts.breath(Fx.holder(cast, "Grind", Fx.floor(cast, at), (way + UP * 0.6).Unit), 5, DUST, p.Size * 1.1, 14, 26, 0.5)
			end
		end
	end)
end

-- Blows one after another into the ground ahead, out of step and out of size; the last is the great one. `cut`: they cross him
-- instead of running him through.
local function flurry(cast: any, from: Vector3, main: Vector3, t: Tone, count: number, spread: number, reach: number, seconds: number, cut: boolean, bloom: number)
	for n = 1, count do
		local last = n == count
		Kit.after(cast.Trove, if last then seconds else seconds * 0.86 * ((n - 1) / count) ^ 0.85 + between(0, 0.02), function()
			local side = if n % 2 == 0 then 1 else -1
			local aim = (Fx.turn(main, if last then between(-4, 4) else side * between(0.18, 0.5) * spread) + UP * (if last then 0 else between(-0.14, 0.42))).Unit
			local size = if last then 1.8 else between(0.55, 1.05)
			local far = reach * (if last then 1.2 else between(0.7, 1.05))
			local tip = from + aim * far
			local h = Fx.holder(cast, "Blow", if cut then tip - aim * 1.5 else from + aim * reach * 0.3, aim)
			local across = (Fx.turn(aim, 90 * side) + UP * between(-0.9, 0.9)).Unit
			local a, b, bow = from + aim * reach * 0.18 + across * between(0, 0.5), tip, across * 0.16
			if cut then a, b, bow = tip - across * 2.6 * size, tip + across * 3.3 * size, aim * 0.5 end
			local along = (b - a).Unit
			local normal = along:Cross(bow).Unit
			stroke(cast, h, t, (if cut then 1.5 else 1.35) * size, 0, 0.05, 0.22 + 0.1 * size, function(open, age)
				local tail = a + (b - a) * math.min(0.55, age * 2.2) -- the near end is dragged after the point
				return tail, a:Lerp(b, open) + along * age * 6, (along + bow).Unit, (along - bow).Unit, normal, (b - tail).Magnitude * 0.3 * open
			end)
			mass(h, t, 2.3 * size, 1.2):Emit(Fx.count(math.ceil(8 * size)))
			heart(h, t, 1.5 * size):Emit(Fx.count(math.ceil(4 * size)))
			local burst = Fx.holder(cast, "Burst", tip, (aim + UP * between(0, 0.5)).Unit)
			Parts.slivers(burst, math.ceil(9 * size * bloom), t.Hot, t.Hue, 32 * size, 58, 0.7 * size)
			Parts.breath(burst, math.ceil(4 * size * bloom), t.Dark:Lerp(t.Hue, 0.3), 2.2 * size * bloom, 12 * size, 60, 0.5)
		end)
	end
end

-- The floor gives where it comes down, and the earth goes up ahead of it.
local function slam(cast: any, at: Vector3, main: Vector3, t: Tone, radius: number, force: number)
	Impacts.breakGround(cast, at, Fx.turn(main, between(-18, 18)), radius, t.Hue, DUST, force)
	for n, lean in { 0, either() * 34, either() * -58 } do
		local out = Fx.turn(main, lean + between(-8, 8))
		mass(Fx.holder(cast, "Heave", at + out * radius * 0.15, (UP * between(0.8, 1.5) + out).Unit), t, radius * (0.52 - 0.12 * n), 0.7):Emit(Fx.count(16 - n * 4))
	end
end

type Art = { Tone: Tone, Size: number, Kick: number, Blow: (cast: any, root: BasePart, at: Vector3, main: Vector3, t: Tone, reach: number, seconds: number) -> (), Sounds: { { any } } }
local ARTS: { [string]: Art } = {
	Unarmed = { Tone = tone(rgb(255, 240, 210), rgb(222, 160, 84), rgb(86, 62, 44)), Size = 1, Kick = 0.4, Sounds = { { "GithubShockwave", 0, 0.5 } }, -- Sundering Qi Palm: one packed blow, and the floor behind it gives
		Blow = function(cast, _, at, main, t, reach)
			local h = Fx.holder(cast, "Palm", at + main * 1.6, main)
			mass(h, t, 6.4, 1.1):Emit(Fx.count(24))
			heart(h, t, 5.6):Emit(Fx.count(18))
			Parts.slivers(h, 32, t.Hot, t.Hue, 74, 26, 1.3)
			slam(cast, Fx.floor(cast, at + main * reach * 0.8), main, t, 6, 0.8)
		end },
	Jian = { Tone = tone(rgb(244, 250, 255), rgb(132, 178, 236), rgb(46, 58, 92)), Size = 0.9, Kick = 0.25, Sounds = { { "GithubWhooshLight", 0, 0.3 }, { "GithubWhooshLight", 0.07, 0.3 }, { "GithubSpark", 0.2, 0.4 } }, -- Seven Star Flurry
		Blow = function(cast, _, at, main, t, reach, seconds) flurry(cast, at, main, t, 7, 78, reach, seconds, false, 1.3) end },
	TwinDaggers = { Tone = tone(rgb(240, 222, 255), rgb(146, 70, 230), rgb(34, 16, 52)), Size = 0.8, Kick = 0.2, Sounds = { { "GithubSwordLight", 0, 0.3 }, { "GithubSwordLight", 0.06, 0.3 }, { "GithubSwordLight", 0.13, 0.35 } }, -- Nightfall Flurry
		Blow = function(cast, _, at, main, t, reach, seconds) flurry(cast, at, main, t, 9, 96, reach, math.max(seconds, 0.2), true, 0.7) end },
	Catalyst = { Tone = tone(rgb(226, 255, 240), rgb(60, 196, 150), rgb(16, 56, 50)), Size = 1.1, Kick = 0.25, Sounds = { { "GithubMagic", 0, 0.45 } }, -- Resonant Seal: clots of jade air that burst one after another
		Blow = function(cast, _, at, main, t, reach, seconds) flurry(cast, at, main, t, 5, 110, reach, math.max(seconds, 0.3), false, 2.6) end },
	Dao = { Tone = tone(rgb(255, 206, 176), rgb(206, 34, 34), rgb(58, 10, 14)), Size = 1, Kick = 0.3, Sounds = { { "GithubSwordHeavy", 0, 0.4 }, { "GithubSwordHeavy", 0.14, 0.45 } }, -- Crimson Gale Massacre: out and back, the second lower and heavier
		Blow = function(cast, _, at, main, t, reach, seconds)
			sweep(cast, at, main, t, { From = -98, To = 86, Near = reach * 0.6, Far = reach * 0.9, Low = 1.6, High = 0.2, Bite = 0.6, Size = 3 }, math.max(seconds * 0.6, 0.12))
			Kit.after(cast.Trove, math.max(seconds * 0.6, 0.13), function()
				sweep(cast, at, main, t, { From = 100, To = -70, Near = reach * 0.7, Far = reach, Low = -1.2, High = 1, Bite = 0.45, Size = 4.2 }, 0.16)
			end)
		end },
	Guandao = { Tone = tone(rgb(236, 250, 255), rgb(96, 184, 204), rgb(26, 52, 70)), Size = 1.2, Kick = 0.45, Sounds = { { "GithubWind", 0, 0.5 }, { "GithubWhooshHeavy", 0.12, 0.45 } }, -- Crescent Moon Cyclone: once and a third round, climbing
		Blow = function(cast, _, at, main, t, reach, seconds)
			sweep(cast, at, main, t, { From = -150, To = 330, Near = reach * 0.45, Far = reach * 0.92, Low = -1.8, High = 3.4, Bite = 0.36, Size = 3.4 }, math.max(seconds, 0.3))
		end },
	ChainScythe = { Tone = tone(rgb(255, 224, 180), rgb(184, 116, 74), rgb(52, 36, 32)), Size = 1, Kick = 0.3, Sounds = { { "GithubWhooshHeavy", 0, 0.4 }, { "GithubSwordHeavy", 0.16, 0.4 } }, -- Reaper's Orbit: low and wide, the blade grinding the floor
		Blow = function(cast, _, at, main, t, reach, seconds)
			sweep(cast, at, main, t, { From = 60, To = -330, Near = reach * 0.55, Far = reach * 0.92, Low = -2.1, High = -1, Bite = 0.24, Size = 4, Grind = true }, math.max(seconds, 0.32))
		end },
	Odachi = { Tone = tone(rgb(240, 236, 226), rgb(150, 164, 190), rgb(48, 50, 60)), Size = 1.4, Kick = 0.7, Sounds = { { "GithubHeavyImpact", 0.05, 0.7 }, { "GithubWind", 0, 0.4 } }, -- Qi Release: the mountain comes down
		Blow = function(cast, _, at, main, t, reach, seconds)
			sweep(cast, at, main, t, { From = -64, To = 60, Near = reach * 0.5, Far = reach * 0.85, Low = 5, High = -2, Bite = 0.8, Size = 4 }, math.max(seconds, 0.12))
			Kit.after(cast.Trove, 0.08, function() slam(cast, Fx.floor(cast, at + main * reach * 0.55), main, t, math.min(reach, 13), 1.2) end)
		end },
	IronBullMaul = { Tone = tone(rgb(255, 222, 170), rgb(222, 104, 44), rgb(60, 32, 24)), Size = 1.5, Kick = 0.7, Sounds = { { "GithubHeavyImpact", 0, 0.8 } }, -- Bell-Breaker
		Blow = function(cast, _, at, main, t, reach) slam(cast, Fx.floor(cast, at + main * reach * 0.6), main, t, 12, 1.4) end },
	SeventhClapper = { Tone = tone(rgb(250, 230, 190), rgb(168, 124, 66), rgb(46, 34, 28)), Size = 1.5, Kick = 0.7, Sounds = { { "GithubShockwave", 0, 0.6 }, { "GithubHeavyImpact", 0.03, 0.7 } }, -- Unrung Hour: the blow no bell answers goes out on every side, unevenly
		Blow = function(cast, _, at, main, t, reach, seconds)
			slam(cast, Fx.floor(cast, at + main * 3), main, t, math.min(reach, 12), 1.2)
			sweep(cast, at, main, t, { From = -200, To = 170, Near = reach * 0.5, Far = reach * 0.95, Low = -1.9, High = -1, Bite = 0.55, Size = 3.6, Grind = true }, math.max(seconds, 0.24))
		end },
}

function Arts.known(weapon: string): boolean return ARTS[weapon] ~= nil end

-- `facing`: which way the strike goes. `wait`: seconds until its blade is live, `seconds`: how long it stays so. `holds()` is asked just
-- before the blow, so an art knocked out of his hands never lands. `heard(key, volume)` plays a sound at him; `felt(strength)` is the camera's.
function Arts.strike(parent: Instance, weapon: string, model: Model, root: BasePart, facing: Vector3, reach: number, wait: number, seconds: number, holds: () -> boolean, heard: (string, number) -> (), felt: (number) -> ())
	local art = ARTS[weapon]
	if not art then return end
	wait = math.max(wait, 0)
	local cast = Parts.alone(parent, "ArtLook", wait + seconds + 3)
	reach = math.clamp(reach, 4, 18)
	if wait > 0.08 then
		gather(cast, model, root, art.Tone, wait, art.Size, holds)
		heard("GithubMagic", 0.22)
	end
	Kit.after(cast.Trove, wait, function()
		if not root.Parent or not holds() then return end
		art.Blow(cast, root, root.Position, Parts.flat(facing), art.Tone, reach, math.clamp(seconds, 0.05, 0.6))
		felt(art.Kick)
		for _, s in art.Sounds do Kit.after(cast.Trove, s[2], function() heard(s[1], s[3]) end) end
	end)
end

return table.freeze(Arts)
