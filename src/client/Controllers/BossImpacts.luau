--!strict
-- What a boss's blow does to the ground when it lands, for seven moves that only had a warning. Drawn from the server's own
-- contact cues (BossStrike, BossHazard), so an attack that is cut short leaves nothing. Looks only: no hit, no warning.
-- Switches, both attributes on Workspace: AsuraNewSpellLooks true turns these on with the new spell looks;
-- AsuraHammerImpact true adds the Ox's hammer, which stays off until the creator has seen it.
-- The Twins' impact sounds are TwinsPresentation's; Drust's three blows bring their own.
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Sfx = require(script.Parent.SkillAudio)
local Impacts = {}

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP = Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel
local RANGE = 260 -- studs; the hammer's own wave runs 65
local BOLT = { Mid = rgb(208, 170, 70), Edge = rgb(255, 224, 130), Core = rgb(255, 250, 228) } -- Zhao's gold lightning
local FROST = { Mid = rgb(92, 158, 190), Edge = rgb(150, 220, 245), Core = rgb(232, 250, 255) }
local DUST, SOOT = rgb(112, 98, 84), rgb(26, 22, 20)

local function fade(a: Color3, b: Color3): ColorSequence return ColorSequence.new(a, b) end

local function between(a: number, b: number): number return a + (b - a) * math.random() end
-- A way out from the blow, oftenest on its heavy side: nothing here is spaced evenly (creator's rule: no rigid shapes).
local function lean(toward: Vector3, spread: number): Vector3 return Fx.turn(toward, (math.random() + math.random() - 1) * spread) end

local function boulder(cast: any, size: Vector3): BasePart return Fx.boulder(cast.Bag.Folder, size) end
local function rough(size: number, tall: number): Vector3 return Vector3.new(size * between(0.65, 1.15), size * tall, size * between(0.6, 1)) end

-- A piece of the floor forced up out of it, tipped away from the blow: fast up, a heavy settle, and in the end it sinks.
local function heave(cast: any, at: Vector3, away: Vector3, size: number, tip: number, tall: number?)
	local dims = rough(size, tall or between(1, 1.7))
	local p = boulder(cast, dims)
	local pose = CFrame.lookAt(at, at + away) * CFrame.Angles(-math.rad(tip), 0, math.rad(between(-20, 20))) * CFrame.Angles(0, between(0, 6.28), 0)
	local late, stay = between(0, 0.09), between(1.5, 2.3)
	Fx.drive(cast, late + stay, function(k)
		local t = k * (late + stay) - late
		local up = 1 - (1 - math.clamp(t / 0.1, 0, 1)) ^ 2 - 0.14 * math.clamp((t - 0.1) / 0.2, 0, 1) - math.clamp((t - stay + 0.6) / 0.6, 0, 1) ^ 2
		p.CFrame = pose - UP * dims.Y * (0.75 - up)
		p.Transparency = math.clamp((t - stay + 0.35) / 0.35, 0, 1)
	end)
end

-- Stones torn loose and thrown, most of them the way the blow went.
local function thrown(cast: any, floor: Vector3, toward: Vector3, n: number, speed: number)
	for _ = 1, Fx.count(n) do
		local size = 0.4 + 1.5 * math.random() ^ 2.5
		local p = boulder(cast, rough(size, between(0.7, 1.1)))
		local v = lean(toward, 130) * speed * between(0.25, 0.8) + UP * speed * between(0.5, 1.05)
		local spin, air = Vector3.new(between(-8, 8), between(-8, 8), between(-8, 8)), 2 * v.Y / 70
		Fx.drive(cast, air + 0.5, function(k)
			local t = k * (air + 0.5)
			local f = math.min(t, air)
			p.CFrame = CFrame.new(floor + Vector3.new(v.X * f, math.max(size * 0.3, v.Y * f - 35 * f * f), v.Z * f)) * CFrame.Angles(spin.X * f, spin.Y * f, spin.Z * f)
			local camera = workspace.CurrentCamera
			local near = if camera then 1 - math.clamp(((camera.CFrame.Position - p.Position).Magnitude - 6) / 7, 0, 1) else 0 -- never fills the screen
			p.Transparency = math.max(near, math.clamp((t - air) / 0.5, 0, 1))
		end)
	end
end

-- One jagged split running over the floor, dark, with light in it that dies first.
local function fissure(cast: any, h: Instance, from: Vector3, way: Vector3, long: number, wide: number, glow: Color3?)
	local bent, picture = Fx.turn(way, between(-34, 34)), TEX.Bolt[math.random(1, 3)]
	for n = 1, if glow then 2 else 1 do
		local dark = n == 1
		local s = Fx.strip(h, "Fissure", picture, ColorSequence.new(if dark then rgb(9, 8, 8) else glow :: Color3), { FaceCamera = false, Segments = 8, LightEmission = if dark then 0 else 1, LightInfluence = if dark then 1 else 0 })
		s.Beam.Width0, s.Beam.Width1 = wide * (if dark then 1.5 else 0.75), wide * (if dark then 0.5 else 0.2)
		local seconds = if dark then 2.7 else 1
		Fx.drive(cast, seconds, function(k)
			local grown = 1 - (1 - math.min(1, k * seconds / 0.16)) ^ 2
			Fx.bend(s, from + UP * n * 0.02, from + way * long * math.max(grown, 0.02) + UP * n * 0.02, way, bent, UP, long * 0.3 * grown)
			Fx.show(s, 1 - k ^ (if dark then 4 else 1.6), 0, 0.7)
		end)
	end
end

-- The floor breaks: a scorch with no round edge, one great crack off to the heavy side, and splits of every length from it.
local function ruin(cast: any, floor: Vector3, toward: Vector3, size: number, glow: Color3, splits: number)
	local h = Fx.holder(cast, "Ruin", floor)
	for n = 1, 4 do
		local at = Fx.holder(cast, "Scorch", floor + lean(toward, 180) * size * between(0.05, 0.3) + UP * n * 0.015)
		local s = size * between(0.45, 0.95)
		Fx.mark(at, TEX.Smoke, SOOT, seq({ { 0, s * 0.6 }, { 0.05, s }, { 1, s * 1.05 } }), between(2.1, 2.8), seq({ { 0, 0.45 }, { 0.6, 0.55 }, { 1, 1 } }))
	end
	local heart = floor + lean(toward, 50) * size * 0.14
	local great = Fx.holder(cast, "Break", heart + UP * 0.08)
	Fx.mark(great, TEX.Crack, rgb(8, 7, 7), seq({ { 0, size * 0.35 }, { 0.04, size * 0.72 }, { 1, size * 0.72 } }), 2.8, seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }))
	Fx.mark(great, TEX.Crack, glow, seq({ { 0, size * 0.3 }, { 0.1, size * 0.6 }, { 1, size * 0.62 } }), 0.9, seq({ { 0, 0.15 }, { 1, 1 } }), 1)
	for n = 1, Fx.count(splits) do
		local way = if n == 1 then lean(toward, 14) else lean(toward, 190)
		fissure(cast, h, heart + way * size * between(0.02, 0.16), way, size * (if n == 1 then 0.95 else between(0.22, 0.65)), if n == 1 then size * 0.2 else size * between(0.07, 0.15), if n % 3 == 0 then nil else glow)
	end
end

-- Dust and broken bits: a leaning wall of it on the heavy side, a little let out behind.
local function plume(cast: any, floor: Vector3, toward: Vector3, reach: number, tone: Color3, n: number)
	local look = { Texture = TEX.Smoke, Color = fade(tone:Lerp(Color3.new(1, 1, 1), 0.08), tone:Lerp(SOOT, 0.35)), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 1.8 }, { 0.4, 5.5 }, { 1, 9.5 } }),
		Transparency = seq({ { 0, 0.25 }, { 0.25, 0.12 }, { 0.6, 0.5 }, { 1, 1 } }), Lifetime = range(0.6, 1.5), Speed = range(reach * 0.7, reach * 2.7), Drag = 2.5, SpreadAngle = Vector2.new(17, 12), RotSpeed = range(-45, 45) }
	Fx.spray(Fx.fan(cast, "Plume", floor + UP * 0.8, toward, { -61, -27, -9, 14, 43 }), n, look)
	Fx.spray(Fx.fan(cast, "Backdraft", floor + UP * 0.8, toward, { 112, 205 }), math.max(1, n // 3), look)
	local up = Fx.holder(cast, "Column", floor, (toward * 0.45 + UP).Unit)
	Fx.burst(up, n * 3, { Texture = TEX.Smoke, Color = fade(tone, SOOT), LightEmission = 0.05, LightInfluence = 0.8, SpreadAngle = Vector2.new(20, 20), Size = seq({ { 0, 2 }, { 1, 8 } }),
		Transparency = seq({ { 0, 0.3 }, { 0.4, 0.45 }, { 1, 1 } }), Lifetime = range(0.7, 1.6), Speed = range(reach * 0.4, reach * 1.6), Drag = 2.6, RotSpeed = range(-60, 60) })
	Fx.burst(up, n * 4, { Texture = TEX.Spark, Color = ColorSequence.new(rgb(30, 26, 24)), LightEmission = 0, LightInfluence = 1, SpreadAngle = Vector2.new(44, 44), Size = seq({ { 0, 1.5 }, { 1, 0.8 } }), Orientation = ALONG, Rotation = range(0),
		Transparency = seq({ { 0, 0.05 }, { 0.8, 0.1 }, { 1, 1 } }), Lifetime = range(0.6, 1.3), Speed = range(18, 52), Acceleration = Vector3.new(0, -66, 0) })
end

local function sparks(host: Instance, colors: any, n: number, speed: number, spread: number)
	Fx.burst(host, n, { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, 1.2 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.25, 0.6), Speed = range(speed * 0.4, speed), Drag = 2.5, SpreadAngle = Vector2.new(spread, spread), Acceleration = Vector3.new(0, -26, 0) })
end

-- One bolt with real kinks in it, thickening from w0 to w1, and forks torn off one side of it only.
local function bolt(cast: any, h: Instance, from: Vector3, to: Vector3, kinks: number, wander: number, w0: number, w1: number, seconds: number, side: Vector3, forks: number)
	local points = { from }
	for n = 1, kinks do table.insert(points, from:Lerp(to, (n + between(-0.3, 0.3)) / (kinks + 1)) + Vector3.new(between(-1, 1), between(-0.7, 0.7), between(-1, 1)) * wander) end
	table.insert(points, to)
	local function limb(a: Vector3, b: Vector3, wa: number, wb: number, late: number, tail: number)
		for n, layer in { { BOLT.Mid, 1.9, 0.4 }, { BOLT.Core, 1, 1 } } do
			local s = Fx.strip(h, "Bolt", TEX.Bolt[math.random(1, 3)], fade(layer[1] :: any, if n == 1 then BOLT.Mid else BOLT.Edge), { ZOffset = n * 0.15 })
			Fx.drive(cast, seconds + late, function(k)
				local t = math.clamp((k * (seconds + late) - late) / seconds, 0, 1)
				Fx.span(s, a, b, wa * (layer[2] :: number) * (1 - t * 0.6), wb * (layer[2] :: number) * (1 - t * 0.6))
				Fx.show(s, if t <= 0 and late > 0 then 0 else (layer[3] :: number) * (1 - t * t), 0, tail)
			end)
		end
	end
	for n = 1, #points - 1 do
		local a, b = (n - 1) / (#points - 1), n / (#points - 1)
		limb(points[n], points[n + 1], w0 + (w1 - w0) * a, w0 + (w1 - w0) * b, 0, 0)
	end
	for n = 1, forks do
		local at = points[1 + (n * 2 - 1) % (#points - 1)]
		local long = (to - from).Magnitude * between(0.12, 0.3)
		limb(at, at + (side * between(0.6, 1.2) + (to - from).Unit * between(0.4, 1) + UP * between(-0.5, 0.3)).Unit * long, w1 * 0.6, w1 * 0.25, n * 0.02, 0.9)
	end
end

-- Lightning Spear: the lance goes in as a kinked bolt and the sky answers it, slanted, all its forks on one side.
local function spear(cast: any, from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local side = forward:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	local tip = Fx.holder(cast, "SpearTip", floor + UP * 3, (UP - forward * 0.5 + side * 0.4).Unit)
	bolt(cast, tip, Fx.floor(cast, from) + UP * 3.6, floor + UP * 2.6 + forward * 2, 3, 1.5, 1.4, 5.2, 0.32, side, 2)
	bolt(cast, tip, floor + UP * 44 - side * 17 - forward * 9, floor + UP * 0.4, 4, 4.5, 3, 7, 0.38, side, 4)
	Fx.burst(tip, 1, { Texture = TEX.Burst, Color = fade(BOLT.Core, BOLT.Edge), Size = seq({ { 0, 5 }, { 0.5, 9 }, { 1, 10 } }), Lifetime = range(0.22), Speed = range(0), Transparency = seq({ { 0, 0.15 }, { 0.5, 0.4 }, { 1, 1 } }), ZOffset = 3.5 })
	sparks(tip, BOLT, 26, 64, 46)
	ruin(cast, floor, (forward + side * 0.7).Unit, 11, BOLT.Edge, 7)
	thrown(cast, floor, side, 4, 34)
end

-- Quickstep: a kinked tear of light the way he came, thin where he left and thick where he stands; the air behind it splits to one side.
local function quickstep(cast: any, from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local side = forward:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	local mid = floor + UP * 3.4
	local h = Fx.holder(cast, "Tear", mid, (UP * 0.6 + side).Unit)
	bolt(cast, h, Fx.floor(cast, from) + UP * 2.2, mid + forward, 4, 1.7, 0.5, 6.4, 0.36, side, 4)
	bolt(cast, h, from:Lerp(to, 0.45) - side * 1.8, mid - side * 0.8 - UP * 1.4, 2, 1.2, 0.3, 2.6, 0.46, -side, 1)
	for n, layer in { { BOLT.Mid, 4, 0.4 }, { BOLT.Core, 2, 0.95 } } do -- the air closes on him: one swept blade of light, not a pair
		local s = Fx.strip(h, "Sweep", if n == 1 then TEX.Band else TEX.Streak, ColorSequence.new(layer[1] :: any), { Segments = 12, ZOffset = n * 0.1 })
		Fx.drive(cast, 0.34, function(k)
			local grown = 1 - (1 - math.min(1, k * 4)) ^ 2
			Fx.bend(s, mid + forward * 1.5 - side * 1.5 - UP, mid + (side * 7.5 + UP * 5.5) * grown - forward * 5, (side + UP * 0.2).Unit, (UP * 0.8 - forward).Unit, forward, 3.4 * grown)
			s.Beam.Width0, s.Beam.Width1 = (layer[2] :: number) * (1 - k * 0.7), 0.05
			Fx.show(s, (layer[3] :: number) * (1 - k * k), 1)
		end)
	end
	sparks(h, BOLT, 18, 50, 38)
	fissure(cast, h, floor - forward * 2, -Fx.turn(forward, between(-12, 12)), 8, 1.6, BOLT.Edge)
	plume(cast, floor, side, 9, DUST, 2)
end

-- Iron Charge: he ploughs the floor open on his way in, and when the shield stops the ground in front of it does not.
local function charge(cast: any, from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local side = forward:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	local run = math.min(16, Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude)
	local h = Fx.holder(cast, "Furrow", floor)
	for n = 1, 3 do fissure(cast, h, floor - forward * run * (1.1 - n * 0.32) + side * between(-1.6, 1.6), Fx.turn(forward, between(-9, 9)), run * between(0.5, 0.75), 1.6 + n * 0.7, rgb(230, 140, 70)) end
	for n = 1, Fx.count(8) do -- turned earth, piled higher on one side
		local heavy = n % 3 ~= 0
		local along = run * (1 - (n / 8) ^ 0.7)
		heave(cast, floor - forward * along + side * (if heavy then between(2.4, 4.4) else -between(2.2, 3.4)), (side * (if heavy then 1 else -1) + forward * 0.5).Unit, (if heavy then between(1.2, 2) else between(0.6, 1.1)) * (1.4 - along / run * 0.7), 34)
	end
	ruin(cast, floor + forward * 3, forward, 15, rgb(230, 150, 80), 7)
	heave(cast, floor + forward * 7 + side * 1.4, forward, 2.2, 40)
	heave(cast, floor + forward * 8.4 + side * 3.1, Fx.turn(forward, -24), 1.2, 30)
	heave(cast, floor + forward * 9 - side * 3, Fx.turn(forward, 30), 0.9, 48)
	plume(cast, floor + forward * 2, Fx.turn(forward, between(-10, 10)), 22, DUST, 6)
	sparks(Fx.holder(cast, "ShieldSparks", floor + UP * 3.4, (forward + UP * 0.3 + side * 0.4).Unit), { Mid = rgb(214, 110, 50), Core = rgb(255, 226, 180) }, 22, 62, 38)
	thrown(cast, floor + forward * 2, forward, 7, 36)
end

-- Colossal Hammer: the floor breaks under the maul and most of it goes one way. The rolling wave out to 65 studs stays BossEffects' own.
local function hammer(cast: any, _from: Vector3, to: Vector3, forward: Vector3)
	local floor = Fx.floor(cast, to)
	local toward = lean(forward, 40)
	ruin(cast, floor, toward, 32, rgb(230, 150, 80), 12)
	plume(cast, floor, toward, 30, DUST, 9)
	for n = 1, Fx.count(9) do
		local way = lean(toward, if n < 4 then 45 else 170)
		heave(cast, floor + way * between(5, if n < 4 then 13 else 9), way, if n == 1 then 6.2 elseif n < 4 then between(3, 4.4) else between(1.1, 2.4), between(18, 50))
	end
	thrown(cast, floor, toward, 11, 44)
end

-- Meteor Pounce: Drust's landing. A crater dug to one side of him, earth over the far lip, and cold creeping out to the zone's true edge.
local function pounce(cast: any, _from: Vector3, to: Vector3, forward: Vector3, radius: number)
	local floor = Fx.floor(cast, to)
	local toward = lean(forward, 40)
	Sfx.play(cast, "PounceLand")
	ruin(cast, floor, toward, 34, FROST.Edge, 13)
	plume(cast, floor, toward, 30, rgb(136, 144, 150), 8)
	for _ = 1, Fx.count(16) do
		local way = lean(toward, 180)
		local h = Fx.holder(cast, "Cold", floor + UP * 0.6, way)
		Fx.burst(h, 1, { Texture = TEX.Smoke, Color = fade(rgb(170, 188, 198), FROST.Mid), LightEmission = 0.12, LightInfluence = 0.7, Size = seq({ { 0, 3 }, { 0.5, between(7, 12) }, { 1, between(12, 18) } }),
			Transparency = seq({ { 0, 1 }, { 0.2, between(0.45, 0.7) }, { 1, 1 } }), Lifetime = range(1, 1.8), Speed = range(radius * between(0.5, 1.1)), Drag = 0.9, SpreadAngle = Vector2.new(6, 2), RotSpeed = range(-25, 25) })
	end
	for n = 1, Fx.count(9) do
		local way = lean(toward, if n < 5 then 50 else 175)
		heave(cast, floor + way * between(6, if n < 5 then 14 else 10), way, if n == 1 then 5.6 elseif n < 5 then between(2.4, 4) else between(1, 2.2), between(24, 55))
	end
	sparks(Fx.holder(cast, "Ice", floor + UP, (UP + toward * 0.6).Unit), FROST, 26, 58, 48)
	thrown(cast, floor, toward, 9, 42)
end

-- Feral Claws: one great rent torn slantwise through the air with two lesser ones trailing it, and the stone splitting under them.
local function claws(cast: any, _from: Vector3, to: Vector3, _forward: Vector3, radius: number)
	local look = Fx.flatUnit(cast.Entity.Root.CFrame.LookVector, -Vector3.zAxis)
	local floor = Fx.floor(cast, to)
	local side = look:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	Sfx.play(cast, "ClawTear")
	local h = Fx.holder(cast, "Claws", floor + look * radius * 0.7 + UP * 2, (look + UP * 0.4 - side * 0.5).Unit)
	for n, c in { { 0.98, 9.2, 0.4, 5.6 }, { 0.5, 4.6, 0.9, 2.4 }, { 0.3, 9.6, 5.8, 1.5 } } do -- half-length, height it starts and ends, width
		local wide, y0, y1, thick = radius * c[1], c[2], c[3], c[4]
		local at = floor + look * radius * (0.5 + n * 0.13) + side * (if n == 1 then 0 else (n * 5 - 12.5) + between(-1.2, 1.2))
		local a, b = at + side * wide * 0.75 + UP * y0 - look * 3, at - side * wide * 0.6 + UP * y1 - look * 1.5
		for l, layer in { { TEX.Band, FROST.Mid:Lerp(rgb(12, 16, 20), 0.55), 1.25, 0.6, 0.2 }, { TEX.Streak, FROST.Mid, 1.5, 0.75, 1 }, { TEX.Streak, FROST.Core, 0.8, 1, 1 } } do
			local function half() return Fx.strip(h, "Rent", layer[1] :: any, ColorSequence.new(layer[2] :: any), { Segments = 12, LightEmission = layer[5], ZOffset = l * 0.1 }) end
			local near, far = half(), half()
			Fx.drive(cast, 0.34 + n * 0.05, function(k)
				local open = 1 - (1 - math.min(1, k * 3.6)) ^ 2
				Fx.lens(near, far, a, a:Lerp(b, math.max(open, 0.03)), (look - side * 0.7).Unit, (-look - side * 0.8).Unit, UP, wide * 0.42 * open,
					thick * (layer[3] :: number) * (1 - k * 0.65), (layer[4] :: number) * (1 - k * k))
			end)
		end
		local from, way = floor + look * radius * (0.42 + n * 0.14) + side * wide * 0.6, (-side + look * between(-0.35, 0.2)).Unit
		fissure(cast, h, from, way, wide * 1.35, thick * 0.9, FROST.Edge) -- where the claw bit: jagged, never a ruled line
		fissure(cast, h, from + way * wide * between(0.3, 0.8), Fx.turn(way, between(25, 60)), radius * between(0.15, 0.32), 1.3, if n == 1 then FROST.Edge else nil)
	end
	plume(cast, floor + look * radius * 0.5, -side, 15, rgb(140, 146, 150), 3)
	sparks(h, FROST, 20, 52, 46)
	thrown(cast, floor + look * radius * 0.6, -side, 5, 30)
end

-- Ridge Maw: the stone itself bites. Two broken ridges of it stab up either side of where his jaws meet, no tooth like
-- another, and breath bursts out between them.
local function maw(cast: any, _from: Vector3, to: Vector3, _forward: Vector3, radius: number)
	local look = Fx.flatUnit(cast.Entity.Root.CFrame.LookVector, -Vector3.zAxis)
	local side = look:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	local at = Fx.floor(cast, to + look * radius * 0.65)
	Sfx.play(cast, "MawSnap")
	for _, tooth in { { -4.3, -1, 1.5 }, { -2.2, -1.5, 2.7 }, { 0.3, -1.9, 3.6 }, { 2.4, -1.2, 1.9 }, { -3.2, 1.7, 2 }, { -0.7, 2.1, 1.4 }, { 1.6, 1.8, 3 }, { 4, 1.2, 1.6 } } do
		local row = if tooth[2] < 0 then -1 else 1
		heave(cast, at + side * (tooth[1] + between(-0.5, 0.5)) + look * (tooth[2] * 1.5), (-look * row + side * between(-0.4, 0.4)).Unit, tooth[3] * 0.78, between(12, 28), between(2.5, 3.4))
	end
	Kit.after(cast.Trove, 0.08, function() -- they meet
		ruin(cast, at, side, 17, FROST.Edge, 10)
		local h = Fx.holder(cast, "MawBreath", at + UP * 2.4, (UP + side * 0.8).Unit)
		sparks(h, FROST, 18, 48, 44)
		plume(cast, at, side, 14, rgb(176, 192, 200), 3)
		thrown(cast, at, side, 6, 30)
	end)
end

type Draw = (cast: any, from: Vector3, to: Vector3, forward: Vector3, radius: number) -> ()
local STRIKES: { [string]: Draw } = { LightningSpear = spear, ThunderQuickstep = quickstep, IronCharge = charge, FeralClaws = claws :: any, RidgeMaw = maw }
local HAZARDS: { [string]: Draw } = { ColossalHammer = hammer :: any, MeteorPounce = pounce }

Impacts.heave = heave

-- An ordinary foe's blow on the ground, or a boss's surge: the hammer's broken floor, sized to `radius`. A boss's own slam has more `force`.
function Impacts.breakGround(cast: any, at: Vector3, toward: Vector3, radius: number, glow: Color3, tone: Color3, force: number?)
	local f = force or 1
	local floor = Fx.floor(cast, at)
	ruin(cast, floor, toward, radius * 1.1 * f, glow, math.ceil(6 * f))
	plume(cast, floor, toward, radius * f, tone, math.ceil(3 * f * f))
	for n = 1, Fx.count(math.ceil(4 * f)) do
		local way = Fx.turn(toward, (if n == 3 then -1 else 1) * between(55, 150)) -- off to the sides: never a wall between the blow and whoever it was meant for
		heave(cast, floor + way * radius * between(0.25, 0.55), way, math.min(radius * (if n == 1 then 0.14 else between(0.05, 0.1)), 1.9) * f, between(20, 50))
	end
	thrown(cast, floor, toward, math.ceil(4 * f * f), 32 * f)
end

-- Every other boss slam, leap or thrown stone: the floor gives where it lands, in its element's light. A wave's own radius is how far
-- it runs, not how big the blow was, so the size is held to a boss's own.
-- shortcut: World Tremor's second blow (1.6 s later) breaks no new floor; draw it from its own cue once Cairn can be fought.
local GLOWS: { [string]: Color3 } = { Blood = rgb(206, 40, 44), Magma = rgb(255, 130, 50), Frost = FROST.Edge, Thunder = BOLT.Edge }
local function slam(cast: any, _from: Vector3, to: Vector3, forward: Vector3, radius: number, element: any)
	Impacts.breakGround(cast, to, lean(forward, 40), math.clamp(radius * 0.55, 8, 17), GLOWS[tostring(element)] or rgb(226, 150, 84), if element == "Blood" then rgb(84, 52, 50) else DUST, 1.5)
end
local function lands(cue: any, d: any): boolean -- Skarn's stages, Shen's landing and lasting areas are drawn elsewhere
	return d.stage == nil and d.move ~= "GuandaoSkyfall" and ((cue.Kind == "BossHazard" and (d.kind == "Shockwave" or d.kind == "Leap")) or (cue.Kind == "BossStrike" and d.kind == "Hurl"))
end

function Impacts.cue(cue: any, state: any)
	local d = cue.Data
	if type(d) ~= "table" then return end
	local ahead = tonumber(d.ahead) -- a claw or bite that lands at the front of his body (switch AsuraTrueBlows on the server) is always drawn
	if not ahead and not workspace:GetAttribute("AsuraNewSpellLooks") then return end
	local draw = if cue.Kind == "BossStrike" then STRIKES[tostring(d.move)] elseif cue.Kind == "BossHazard" then HAZARDS[tostring(d.move)] else nil
	if not draw and lands(cue, d) then draw = slam :: any end
	if not draw or type(d.x) ~= "number" or type(d.y) ~= "number" or type(d.z) ~= "number" then return end
	if d.move == "ColossalHammer" and not workspace:GetAttribute("AsuraHammerImpact") then return end
	local entity, own = state:Get(cue.Source), state:Own()
	local to = Vector3.new(d.x, d.y + 3, d.z)
	if not entity or not entity.Root or (own and own.Root and (own.Root.Position - to).Magnitude > RANGE) then return end
	local from = if type(d.ox) == "number" and type(d.oz) == "number" then Vector3.new(d.ox, d.y + 3, d.oz) else entity.Root.Position
	local cast = { Trove = Kit.trove(), Entity = entity, Own = false, Bag = {} :: any }
	cast.Bag.Folder = Kit.folder(cast.Trove, "BossImpact")
	Kit.after(cast.Trove, 3.2, function() Kit.clean(cast.Trove) end)
	local radius = tonumber(d.radius) or 20
	if ahead then -- the drawings reach out from him: the rake through the paw, the jaws at the muzzle
		to -= Fx.flatUnit(entity.Root.CFrame.LookVector, -Vector3.zAxis) * ahead
		radius = if d.move == "RidgeMaw" then ahead * 1.6 else ahead + radius * 0.7 -- the rake runs out through most of the ring he warned
	end
	draw(cast, from, to, Fx.flatUnit(to - from, entity.Root.CFrame.LookVector), radius, d.element)
end

return table.freeze(Impacts)
