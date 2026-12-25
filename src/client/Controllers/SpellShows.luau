--!strict
-- The looks of the everyday spells, one table each, played by SkillShowcase. The server owns every hit; these only draw it,
-- at the true reach. Each spell is built the same way: a soft dark body, a bright core that is gone in a fifth of a second,
-- sparks, and a mark on the floor that outlives them.
-- One switch: these draw only while Workspace has the attribute AsuraNewSpellLooks = true; without it SpellVfx does.
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Sfx = require(script.Parent.SkillAudio)
local Assets = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.PresentationAssets)
local Shows: { [string]: any } = {}

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP = Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel

-- Dark body, mid, bright edge, core: one family for each discipline (VFX_STANDARD section 2).
local THUNDER = { Body = rgb(19, 32, 58), Mid = rgb(92, 158, 224), Edge = rgb(159, 208, 255), Core = rgb(240, 248, 255) }
local FLAME = { Body = rgb(37, 30, 30), Mid = rgb(214, 74, 36), Edge = rgb(255, 150, 72), Core = rgb(255, 226, 176) }
local ABYSS = { Body = rgb(26, 11, 14), Mid = rgb(158, 48, 62), Edge = rgb(255, 59, 78), Core = rgb(255, 214, 218) }
local JADE = { Body = rgb(26, 40, 40), Mid = rgb(74, 142, 122), Edge = rgb(95, 224, 185), Core = rgb(232, 255, 246), Gold = rgb(226, 184, 104) }
local STONE = rgb(98, 92, 86)
local SPINDLE = Assets.Textures.Ember -- a sliver, thin at both ends, about a sixth as wide as the picture

local function fade(a: Color3, b: Color3): ColorSequence return ColorSequence.new(a, b) end

local function open(cast: any, name: string, life: number): Folder
	cast.Bag.Released = true
	if not cast.Bag.Folder then cast.Bag.Folder = Kit.folder(cast.Trove, name) end
	Kit.after(cast.Trove, life, function() Kit.clean(cast.Trove) end)
	return cast.Bag.Folder
end

-- Power drawn into the hands for as long as the cast takes. Clears itself if no release ever comes.
local function gather(cast: any, name: string, colors: any)
	cast.Bag.Folder = Kit.folder(cast.Trove, name)
	Kit.after(cast.Trove, cast.Windup + 4, function() if not cast.Bag.Released then Kit.clean(cast.Trove) end end)
	for n, hand in Kit.hands(cast.Entity.Model) do
		local a = Kit.attach(cast.Trove, hand, Vector3.zero, "SpellGather")
		local motes = Fx.burst(a, 6, { Texture = TEX.Spark, Color = fade(colors.Mid, colors.Core), Size = seq({ { 0, 0.1 }, { 1, 0.5 } }), Orientation = ALONG,
			Lifetime = range(0.14, 0.24), Speed = range(-9, -6), SpreadAngle = Vector2.new(180, 180), Transparency = seq({ { 0, 1 }, { 0.5, 0.2 }, { 1, 0.6 } }) })
		motes.Rate = Fx.count(40)
		local heat = Fx.burst(a, 1, { Texture = TEX.Glow, Color = ColorSequence.new(colors.Mid), Size = seq({ { 0, 0.8 }, { 1, 1.8 } }), Speed = range(0),
			Lifetime = range(0.25), Transparency = seq({ { 0, 1 }, { 0.4, 0.55 }, { 1, 1 } }), LockedToPart = true })
		heat.Rate = 9
		-- the mass of it, so the wind-up is more than sparks: far more in the casting hand
		local hot, size = colors == FLAME, if n == 2 then 1 else 0.45
		local mass = Fx.burst(a, 1, { Texture = if hot then TEX.Fire else TEX.Smoke, Color = if hot then fade(rgb(255, 190, 130), rgb(150, 44, 20)) else fade(colors.Mid, colors.Body), LightEmission = 0.35, Size = seq({ { 0, size * 0.5 }, { 0.6, size * 2.1 }, { 1, size * 1.2 } }),
			Transparency = seq({ { 0, 1 }, { 0.3, 0.3 }, { 1, 1 } }), Lifetime = range(0.25, 0.5), Speed = range(0.5, 3), SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-260, 260), Acceleration = UP * 6, ZOffset = -0.2 })
		mass.Rate = Fx.count(16)
		Kit.after(cast.Trove, cast.Windup, function() motes.Enabled = false; heat.Enabled = false; mass.Enabled = false end)
	end
end

-- The cast's light: it starts with the cast, so it is up when the blow lands though it may never rise faster than MinRamp.
local function lead(cast: any, ahead: number, color: Color3, reach: number, peak: number, fall: number)
	local root = cast.Entity.Root
	if root then Fx.glow(cast, Fx.holder(cast, "Castlight", root.Position + root.CFrame.LookVector * ahead), color, reach, peak, 0.35, fall) end
end

local function between(a: number, b: number): number return a + (b - a) * math.random() end

-- A broken piece of stone: the Ox's boulder mesh pressed to size, so nothing thrown up is a clean solid. The tone tints its map.
local STONE_MESH, STONE_MAP, STONE_SPAN = "rbxassetid://83246825076375", "rbxassetid://101819035926952", 9.9
local function shard(name: string, tone: Color3, size: Vector3, parent: Instance): BasePart
	local p, mesh = Instance.new("Part"), Instance.new("SpecialMesh")
	mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, STONE_MESH, STONE_MAP
	mesh.VertexColor, mesh.Scale, mesh.Parent = Vector3.new(tone.R, tone.G, tone.B) * 2.4, size / STONE_SPAN, p
	p.Name, p.Color, p.Size, p.Material = name, tone, size, Enum.Material.Slate
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

-- One jagged split running over the floor: dark, wide at the root and thinning, with a hot thread inside it that dies first.
-- It goes in crooked legs, each no wider than its picture allows: one long picture laid wide is a letter Z.
local function split(cast: any, host: Instance, from: Vector3, way: Vector3, long: number, wide: number, seconds: number, glow: Color3?)
	local legs = if long > 4 then 3 else 2
	local at, side, parts = from, if math.random() < 0.5 then -1 else 1, {} :: { any }
	for n = 1, legs do
		local out = Fx.turn(way, side * between(8, 40))
		local z = at + out * long / legs * between(0.75, 1.3)
		local most = (z - at).Magnitude * 0.42
		local w0, w1 = math.min(most, wide * 1.5 * (1 - (n - 1) / legs * 0.75)), math.min(most, wide * 1.5 * (1 - n / legs * 0.75))
		local dark = Fx.strip(host, "Split", TEX.Bolt[math.random(3)], ColorSequence.new(rgb(8, 7, 7)), { FaceCamera = false, LightEmission = 0, ZOffset = 0.05 })
		local hot = if glow then Fx.strip(host, "SplitHeat", TEX.Streak, fade(glow:Lerp(rgb(20, 8, 6), (n - 1) / legs), glow:Lerp(rgb(20, 8, 6), n / legs)), { FaceCamera = false, ZOffset = 0.1 }) else nil
		parts[n] = { A = at, Way = out, Long = (z - at).Magnitude, W0 = w0, W1 = w1, Dark = dark, Hot = hot, Thin = between(0.35, 0.6) } -- the torn picture is hairline thin
		at = z
		if math.random() < 0.75 then side = -side end
	end
	Fx.drive(cast, seconds, function(k)
		local gone, cool = k * seconds / 0.16 * legs, math.min(1, k / 0.7)
		for n, p in parts do
			local run = math.clamp(gone - n + 1, 0.02, 1)
			local z = p.A + p.Way * p.Long * run
			Fx.bend(p.Dark, p.A - p.Way * p.W0 * 0.2, z, p.Way, p.Way, UP, 0)
			p.Dark.Beam.Width0, p.Dark.Beam.Width1 = p.W0, p.W1
			Fx.show(p.Dark, if gone > n - 1 then 1 - k ^ 4 else 0, nil, if n == legs then 0.7 else nil)
			if p.Hot then
				Fx.bend(p.Hot, p.A, z, p.Way, p.Way, UP, 0)
				p.Hot.Beam.Width0, p.Hot.Beam.Width1 = p.W0 * p.Thin, p.W1 * p.Thin * 0.8
				Fx.show(p.Hot, if gone > n - 1 then 1 - cool ^ 1.6 else 0, nil, if n == legs then 0.8 else nil)
			end
			if k >= 1 then p.Dark.Beam:Destroy(); if p.Hot then p.Hot.Beam:Destroy() end end
		end
	end)
end

-- A torn edge on the floor, never a ring: dabs of a dry brush that touch the true radius and peel away in from it, crowded
-- and heavy on one side, missing altogether in places on the other. `at` gives the radius and strength at each moment; each dab runs a little late of its own.
-- With `ahead` it stands upright instead, a front of air that way on, and `at` also gives how far it has gone. With `fan`
-- (way, half-angle in degrees) it keeps to that part of the circle.
local function brink(cast: any, floor: Vector3, colors: any, wide: number, seconds: number, at: (number) -> (number, number, number?), ahead: Vector3?, fan: { any }?)
	local normal = ahead or UP
	local across = if ahead then ahead:Cross(UP).Unit else Vector3.xAxis
	local over = across:Cross(normal)
	local function way(a: number): Vector3 return across * math.cos(a) + over * math.sin(a) end
	local host, count = Fx.holder(cast, "Brink", floor), math.clamp(math.floor(4 + at(seconds * 0.6) * 0.6), 7, 12)
	local one, three = between(0, 6.28), between(0, 6.28)
	local dabs: { any } = {}
	for i = 1, count do
		local x = (i + between(-0.4, 0.4)) / count * 2 * math.pi
		local a = x + 0.55 * math.sin(x + one) -- crowds them to the heavy side
		if fan then a = math.atan2(fan[1].Z, fan[1].X) + math.rad(fan[2]) * ((i - 0.5 + between(-0.35, 0.35)) / count * 1.7 - 0.85) end
		local press = math.clamp(0.55 - 0.42 * math.cos(x + one) + 0.26 * math.sin(3 * x + three), 0, 1)
		if press < 0.2 then continue end
		local dab = { A = a, Sweep = (between(0.3, 0.55) + 0.4 * press) * 12 / count * (if fan then fan[2] / 130 else 1), K = press, In0 = between(0, 0.05), In1 = between(0.1, 0.36), Bow = between(0.55, 1.15), Late = between(0, 0.08), W0 = between(0.2, 0.7), W1 = between(0.7, 1.4), Up = normal * i * 0.004,
			Edge = Fx.strip(host, "BrinkEdge", TEX.Streak, ColorSequence.new(colors.Edge, colors.Mid), { FaceCamera = false, Segments = 7, ZOffset = 0.05 }) } :: any
		-- the torn picture is hairline thin, so the heavy dabs lie on a soft mass of the darker colour
		if press > 0.45 then dab.Body = Fx.strip(host, "BrinkBody", TEX.Smoke, ColorSequence.new(colors.Mid:Lerp(colors.Body, 0.35)), { FaceCamera = false, LightEmission = 0.3, Segments = 7 }) end
		if math.random() < 0.35 then dab.W0, dab.W1, dab.In0, dab.In1 = dab.W1, dab.W0, dab.In1, dab.In0 end
		table.insert(dabs, dab)
	end
	Fx.drive(cast, seconds, function(k)
		for _, d in dabs do
			local r, o, gone = at(math.max(0, k * seconds - d.Late))
			local centre = floor + d.Up + normal * (gone or 0)
			local r0, r1 = math.max(0.2, r - math.min(r * d.In0, 1)), math.max(0.2, r - math.min(r * d.In1, 9 * d.In1)) -- never far in from the true edge, however wide it is
			for _, s in { d.Edge, d.Body } do
				local body = s == d.Body
				local w = math.min(wide, r * 0.6) * (0.3 + 1.3 * d.K ^ 1.6) * (if body then 2 else 1)
				local a0, a1 = d.A - d.Sweep / 2, d.A + d.Sweep / 2
				local out0, out1 = way(a0), way(a1)
				Fx.bend(s, centre + out0 * math.max(0.1, r0 - w * d.W0 * 0.42), centre + out1 * math.max(0.1, r1 - w * d.W1 * 0.42), out0:Cross(normal), out1:Cross(normal), -normal, (r0 + r1) / 2 * 4 / 3 * math.tan(d.Sweep / 4) * d.Bow)
				s.Beam.Width0, s.Beam.Width1 = w * d.W0, w * d.W1
				local seen = o * (if body then 0.65 * d.K else 0.25 + 0.75 * d.K)
				s.Beam.Transparency = seq({ { 0, 1 }, { 0.22, 1 - seen * 0.8 }, { 0.6, 1 - seen }, { 1, 1 } })
			end
		end
		if k >= 1 then host:Destroy() end
	end)
end

-- What a struck body shows, in place of the old flat ring.
local function struck(cast: any, at: Vector3, colors: any)
	if not cast.Bag.Folder then return end
	local root = cast.Entity.Root -- the blow goes on through, off to one side; it does not burst evenly all round
	local h = Fx.holder(cast, "Struck", at, (Fx.turn(if root then Fx.flatUnit(at - root.Position, -Vector3.zAxis) else -Vector3.zAxis, between(-40, 40)) + UP * between(-0.1, 0.5)).Unit)
	Fx.burst(h, 1, { Texture = TEX.Burst, Squash = NumberSequence.new(between(0.3, 1.1)), Color = fade(colors.Core, colors.Edge), Size = seq({ { 0, 3.4 }, { 0.4, 5 }, { 1, 5.6 } }), Lifetime = range(0.17), Speed = range(0), Transparency = seq({ { 0, 0.1 }, { 0.5, 0.45 }, { 1, 1 } }), ZOffset = 1.5 })
	Fx.burst(h, 9, { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, 0.9 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Lifetime = range(0.14, 0.4),
		Speed = range(10, 46), Drag = 3, SpreadAngle = Vector2.new(58, 58), Transparency = Fx.HOT })
end

-- Small fires left burning on the floor round a holder.
local function licks(host: Instance, n: number, size: number)
	for _, wait in { range(0.3, 0.6), range(0.7, 1.1) } do
		Fx.burst(host, n, { Texture = TEX.Fire, Color = fade(rgb(255, 190, 130), rgb(150, 40, 28)), LightEmission = 0.7, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(70, 70),
			Size = seq({ { 0, size * 0.4 }, { 0.3, size }, { 1, size * 0.2 } }), Squash = NumberSequence.new(0.5), Rotation = range(-20, 20), Transparency = seq({ { 0, 0.6 }, { 0.3, 0.2 }, { 1, 1 } }),
			Lifetime = wait, Speed = range(1, 6), Drag = 3, Acceleration = UP * 5 })
	end
end

-- Stone thrown up (most of it `toward` one side, when given), and slabs of floor that stand and sink back.
local function rocks(cast: any, floor: Vector3, count: number, speed: number, tone: Color3, toward: Vector3?)
	for _ = 1, Fx.count(count) do
		local a = if toward then math.atan2(toward.Z, toward.X) + (math.random() + math.random() - 1) * 1.9 else math.random() * 2 * math.pi
		local size = 0.25 + math.random() ^ 4 * 1.9 -- mostly chips, now and then a real lump
		local rock = shard("Rock", tone, Vector3.new(size * 0.7, size * 0.8, size * 1.3), cast.Bag.Folder)
		local v = Vector3.new(math.cos(a), 0, math.sin(a)) * speed * (0.25 + math.random() * 0.3) + UP * speed * (0.7 + math.random() * 0.5)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18
		local life = 2 * v.Y / 70 + 0.35
		Fx.drive(cast, life, function(k)
			local t = k * life
			local y = math.max(0.1, v.Y * t - 35 * t * t)
			local r = math.min(t, 2 * v.Y / 70)
			rock.CFrame = CFrame.new(floor + Vector3.new(v.X * r, y, v.Z * r)) * CFrame.Angles(spin.X * r, spin.Y * r, spin.Z * r)
			rock.Transparency = math.clamp((k - 0.75) * 4, 0, 1)
		end)
	end
end
local function slab(cast: any, at: Vector3, out: Vector3, forward: Vector3, size: number)
	local p = shard("Slab", rgb(62, 56, 52), Vector3.new(size * 0.7, size * 1.9, size * 1.2), cast.Bag.Folder)
	local pose = CFrame.lookAt(at, at + forward) * CFrame.Angles(math.rad(math.random(-18, 18)), math.rad(math.random(-32, 32)), math.rad(if out:Dot(forward:Cross(UP)) > 0 then -38 else 38))
	Fx.drive(cast, 1.7, function(k)
		local t = k * 1.7
		local up = 1 - (1 - math.min(1, t / 0.09)) ^ 2 - math.clamp((t - 1.1) / 0.6, 0, 1) ^ 2
		p.CFrame = (pose - UP * size * (1.25 - up * 1.35)) + out * up * 0.4
		p.Transparency = math.clamp((t - 1.35) / 0.35, 0, 1)
	end)
end
-- Lays a strip round an upright cylinder, its width standing: from angle a0 to a1, height y0 to y1.
local function wrap(s: Fx.Strip, centre: Vector3, r: number, a0: number, a1: number, y0: number, y1: number)
	local way = if a1 > a0 then 1 else -1
	for i, at in { s.A, s.B } do
		local a, y = if i == 1 then a0 else a1, if i == 1 then y0 else y1
		at.WorldCFrame = CFrame.fromMatrix(centre + Vector3.new(math.cos(a) * r, y, math.sin(a) * r), Vector3.new(-math.sin(a), 0, math.cos(a)) * way, UP)
	end
	local pull = r * 4 / 3 * math.tan(math.abs(a1 - a0) / 4) -- the curve that keeps to a circle
	s.Beam.CurveSize0, s.Beam.CurveSize1 = pull, pull
end

-- A main stroke and the mass under it: the same curve twice, because the torn picture alone is hairline thin.
type Stroke = { Fx.Strip }
local function stroke(host: Instance, name: string, lit: ColorSequence, under: Color3, props: { [string]: any }, mass: string?): Stroke
	local soft = table.clone(props)
	soft.LightEmission, soft.ZOffset = 0.25, (props.ZOffset or 0) - 0.1
	return { Fx.strip(host, name, TEX.Streak, lit, props), Fx.strip(host, name .. "Mass", mass or TEX.Smoke, ColorSequence.new(under), soft) }
end
-- Its widths and strength; the mass spreads wider and stays fainter, and both go to nothing at the ends named.
local function press(s: Stroke, w0: number, w1: number, o: number, head: number?, tail: number?)
	for i, strip in s do
		local wide = if i == 1 then 1 elseif strip.Beam.Texture == TEX.Smoke then 1.7 else 0.9 -- a cloud fills only the middle of its picture
		strip.Beam.Width0, strip.Beam.Width1 = w0 * wide, w1 * wide
		Fx.show(strip, if i == 1 then o else o * 0.6, head, tail)
	end
end

-- Grit and dust thrown off the floor one way.
local function dust(cast: any, at: Vector3, way: Vector3, n: number, size: number, speed: number, tone: Color3?)
	Fx.burst(Fx.holder(cast, "Dust", at, way.Unit), n, { Texture = TEX.Smoke, Color = ColorSequence.new(tone or STONE), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, size * 0.3 }, { 0.5, size * 0.8 }, { 1, size } }),
		Transparency = seq({ { 0, 0.3 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(0.6, 1.5), Speed = range(speed * 0.25, speed), Drag = 3, SpreadAngle = Vector2.new(32, 22), RotSpeed = range(-50, 50) })
end
local function sparks(host: Instance, colors: any, n: number, speed: number, spread: number)
	Fx.burst(host, n, { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, 1.6 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.2, 0.7), Speed = range(speed * 0.3, speed), Drag = 2, SpreadAngle = Vector2.new(spread, spread), Acceleration = Vector3.new(0, -30, 0) })
end

-- The floor gives under the caster as the power builds: a split at a time, each longer, crowding to one side.
local function brace(cast: any, colors: any)
	local root = cast.Entity.Root
	if not root then return end
	local floor = Fx.floor(cast, root.Position)
	local h = Fx.holder(cast, "Brace", floor)
	local toward = Fx.turn(Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis), between(20, 60) * (if math.random() < 0.5 then -1 else 1))
	for n, s in { { 0.05, 48, 2, 0.9 }, { 0.35, -30, 3.4, 1.5 }, { 0.68, 6, 6, 2.4 } } do
		Kit.after(cast.Trove, cast.Windup * s[1], function()
			local way = Fx.turn(toward, s[2] + between(-12, 12))
			split(cast, h, floor + way * 0.7 + UP * n * 0.005, way, s[3], s[4], cast.Windup * (1 - s[1]) + 0.9, colors.Edge)
			dust(cast, floor + way * s[3] * 0.6, way + UP * 1.4, n * 2, 1.5 + n * 0.8, 5 + n * 3)
		end)
	end
end

-- Corners between two points, uneven along the way and straying to every side.
local function crook(from: Vector3, to: Vector3, legs: number, stray: number): { Vector3 }
	local path = { from }
	for n = 1, legs - 1 do path[n + 1] = from:Lerp(to, (n + between(-0.28, 0.28)) / legs) + Vector3.new(between(-1, 1), between(-1, 1), between(-1, 1)) * stray end
	path[legs + 1] = to
	return path
end
-- A bolt through those corners, each leg with its own kinks, over a ragged mass of light. Never a wider copy of the same
-- picture behind it: that reads as a second bolt laid alongside. Cut once, it dies back toward the end it struck.
local KINK = { 1, 0.55, 1.3 } -- the trunk swells and thins from bend to bend
local function bolt(cast: any, host: Instance, path: { Vector3 }, w0: number, w1: number, seconds: number, colors: any, shade: boolean?)
	for leg = 1, #path - 1 do
		local a, z, x0, x1 = path[leg], path[leg + 1], (leg - 1) / (#path - 1), leg / (#path - 1)
		local over = (z - a) * 0.12
		local most = (z - a).Magnitude * 0.42 -- the picture is a long zigzag: laid wider than this it squashes into a letter Z
		local strips = { { Fx.strip(host, "Bolt", TEX.Bolt[math.random(3)], ColorSequence.new(colors.Core:Lerp(colors.Edge, x0), colors.Core:Lerp(colors.Edge, x1)), { ZOffset = 0.2 }), 1, 1 },
			{ Fx.strip(host, "BoltMass", TEX.Smoke, ColorSequence.new(colors.Mid), { LightEmission = 0.8 }), 1.5, 0.6 } } :: { any }
		-- a long leg also carries a bright trunk with kinks of its own, joined to the next leg's: a straight one is a glowing bar
		local trunk, bends = {} :: { any }, { a, z }
		if (z - a).Magnitude > 7 then
			local one = (z - a).Unit:Cross(Vector3.new(between(-1, 1), between(-1, 1), between(-1, 1)))
			local two = (z - a).Unit:Cross(one)
			bends = { a, a:Lerp(z, between(0.2, 0.38)) + one * most * between(0.25, 0.5), a:Lerp(z, between(0.52, 0.78)) - (one * 0.7 + two * between(-0.6, 0.6)) * most * between(0.2, 0.5), z }
			for i = 1, 3 do trunk[i] = Fx.strip(host, "BoltTrunk", TEX.Band, ColorSequence.new(colors.Core), { ZOffset = 0.25 }) end
		end
		if shade then table.insert(strips, { Fx.strip(host, "BoltShade", TEX.Smoke, ColorSequence.new(colors.Body), { LightEmission = 0, ZOffset = -0.3 }), 3, 0.6 }) end
		Fx.drive(cast, seconds, function(k)
			local live = math.clamp((1.25 - k * 1.25) * (0.6 + 0.5 * x1), 0, 1)
			for i, s in strips do
				if i == 1 then Fx.span(s[1], a, z, math.min(most, w0 + (w1 - w0) * x0), math.min(most, w0 + (w1 - w0) * x1)) else Fx.span(s[1], a - over, z + over, (w0 + (w1 - w0) * x0) * s[2], (w0 + (w1 - w0) * x1) * s[2]) end
				Fx.show(s[1], live * s[3], if i == 1 then nil else 0.4, if i > 1 then 0.4 elseif x1 == 1 then 0.7 else nil)
				if k >= 1 then s[1].Beam:Destroy() end
			end
			for i, s in trunk do
				local wide = math.min(most, w0 + (w1 - w0) * x0) * 0.2
				Fx.span(s, bends[i], bends[i + 1], wide * KINK[i], wide * (if i == 3 and x1 == 1 then 0.15 else KINK[i % 3 + 1]))
				Fx.show(s, live * 0.9)
				if k >= 1 then s.Beam:Destroy() end
			end
		end)
	end
end
-- What lightning leaves: short arcs that jump about the broken floor, fewer and weaker, and smoke that will not settle.
local function linger(cast: any, floor: Vector3, toward: Vector3, reach: number, seconds: number)
	local host = Fx.holder(cast, "Linger", floor)
	local at = 0.3
	while at < seconds do
		local left = 1.2 - at / seconds
		Kit.after(cast.Trove, at, function()
			local way = Fx.turn(toward, between(-55, 55))
			local from = floor + way * reach * between(0.1, 0.6)
			local to = from + Fx.turn(way, between(-80, 80)) * between(2, 5) * left + UP * between(0.3, 2.6) * left
			bolt(cast, host, crook(from, to, 2, 0.5), 2.4 * left, 1.2 * left, 0.24, THUNDER)
			sparks(Fx.holder(cast, "LingerSpark", from, UP), THUNDER, 3, 16, 40)
		end)
		at += between(0.36, 0.55)
	end
	Fx.burst(Fx.holder(cast, "LingerSmoke", floor + toward * reach * 0.3, (UP + toward * 0.4).Unit, Vector3.new(reach * 0.6, reach * 0.4, 0.2)), 7, { Texture = TEX.Smoke, Color = fade(rgb(58, 66, 82), rgb(30, 34, 42)), LightEmission = 0.05, LightInfluence = 0.6,
		Size = seq({ { 0, reach * 0.12 }, { 1, reach * 0.75 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.5 }, { 0.6, 0.7 }, { 1, 1 } }), Lifetime = range(1.2, 2.3), Speed = range(1, 6), Drag = 1.2, SpreadAngle = Vector2.new(30, 30), RotSpeed = range(-25, 25) })
end

-- The blow goes through a struck body: air and sparks leave by the far side, and small arcs run over it.
local function pierced(cast: any, at: Vector3)
	struck(cast, at, THUNDER)
	if not cast.Bag.Folder or not cast.Entity.Root then return end
	local through = Fx.flatUnit(at - (cast.Bag.From or cast.Entity.Root.Position), -Vector3.zAxis)
	local back = Fx.holder(cast, "Through", at + through * 1.2, through)
	Fx.burst(back, 9, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(120, 130, 146)), LightEmission = 0.1, LightInfluence = 0.6, Size = seq({ { 0, 1 }, { 1, 4 } }), Transparency = seq({ { 0, 0.25 }, { 0.4, 0.55 }, { 1, 1 } }),
		Lifetime = range(0.25, 0.5), Speed = range(18, 46), Drag = 4, SpreadAngle = Vector2.new(13, 13) })
	Fx.burst(back, 8, { Texture = TEX.Spark, Color = fade(THUNDER.Core, THUNDER.Mid), Size = seq({ { 0, 1.8 }, { 1, 0.3 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.16, 0.32), Speed = range(30, 60), Drag = 3, SpreadAngle = Vector2.new(20, 20) })
	local side = through:Cross(UP)
	for n, wait in { 0, 0.03, 0.42, 0.85 } do -- the last two find the body again after the blow is over
		Kit.after(cast.Trove, wait, function()
			local a, b = at + side * between(-1.3, 1.3) + UP * between(0.6, 2.2), at + side * between(-1.3, 1.3) - UP * between(0.8, 2.6)
			local arc = Fx.strip(back, "BodyArc", TEX.Bolt[math.random(3)], ColorSequence.new(THUNDER.Edge), { ZOffset = 1 })
			Fx.drive(cast, 0.24 + n * 0.05, function(k) Fx.span(arc, a:Lerp(b, k * 0.4), b:Lerp(a, k * 0.2), 2.6, 1.8); Fx.show(arc, 0.9 * (1 - k * k), 0.4, 0.6) end)
		end)
	end
end

-- The two lightning spells with no cue of their own in SkillAudio play the Cast and Impact SkillShowcase gives a spell
-- with no look, at the same two moments and from the same place.
local function voice(cast: any, spell: string, phase: string)
	local root = cast.Entity.Root
	local parent: Instance? = if cast.Own then SoundService else root
	local sound = if parent then Sfx.spell(spell, phase, parent) else nil
	if sound and phase == "Startup" then Kit.add(cast.Trove, sound) end -- a cast that is called off falls silent; the Impact rings out
end

------------------------------------------------------------------------------------------------------------------------
-- Dragon's Maw: a dragon's head of fire over the real cone (20 studs, 65 degrees). The first breath throws it out of the
-- hand, on the second it stands reared with its jaws open, on the third it comes down and they shut on the far end.
------------------------------------------------------------------------------------------------------------------------
local Maw = {}
local MAW_HALF = 32.5
local function along(a: Vector3, b: Vector3, c: Vector3, k: number): Vector3 return a:Lerp(b, k):Lerp(b:Lerp(c, k), k) end -- a bent way from a to c
-- Tongues of fire, torn and pointed, each lying along the way it flies. `more` overrides any of it.
local function pointed(w: number): NumberSequence return seq({ { 0, w * 0.6 }, { 0.3, w }, { 1, w * 0.15 } }) end
local function flames(host: Instance, n: number, tint: ColorSequence, light: number, w: number, life: NumberRange, speed: NumberRange, more: { [string]: any }?): ParticleEmitter
	local props: { [string]: any } = { Texture = TEX.Fire, Color = tint, LightEmission = light, Size = pointed(w), Squash = seq({ { 0, 0.4 }, { 0.4, 1 }, { 1, 1.6 } }), Orientation = ALONG, Rotation = range(-14, 14),
		Transparency = seq({ { 0, 0.2 }, { 0.15, 0.05 }, { 0.6, 0.25 }, { 1, 1 } }), Lifetime = life, Speed = speed, SpreadAngle = Vector2.new(10, 10) }
	for k, v in more or {} :: { [string]: any } do props[k] = v end
	return Fx.burst(host, n, props)
end
-- An emitter costs even when it is done, so what is spent is cleared before the cast ends.
local function spent(cast: any, seconds: number, h: Instance) Kit.after(cast.Trove, seconds, function() h:Destroy() end) end
-- What a fire is made of: tint, light, share of the width, how many a second, nearness to the eye.
local FIRES: { any } = { { fade(rgb(255, 206, 150), rgb(140, 40, 14)), 0.4, 1, 48, 0 }, { fade(rgb(255, 246, 220), rgb(255, 156, 76)), 0.8, 0.55, 26, 0.7 }, { ColorSequence.new(rgb(24, 14, 12)), 0, 1.3, 22, -0.9 } }
-- The wind-up as a mass: fire climbs out of the casting hand, higher and wider until the release, and embers are dragged in to it from all round.
local function kindle(cast: any, high: number, wide: number, lean: Vector3, layers: { any }, colors: any)
	local hands = Kit.hands(cast.Entity.Model)
	local hand = hands[#hands]
	if not hand then return end
	local h, far = Fx.holder(cast, "Kindled", hand.Position, nil, Vector3.new(wide * 0.3, wide * 0.3, 0.1)), Fx.holder(cast, "Drawn", hand.Position, nil, Vector3.new(10, 8, 10))
	local fires = {}
	for n, l in layers do
		fires[n] = flames(h, 3, l[1], l[2], wide * l[3] * 0.5, range(0.16, 0.3), range(6, 20), { ZOffset = l[5], SpreadAngle = Vector2.new(13, 13) })
		fires[n].Rate = Fx.count(l[4])
	end
	Fx.burst(far, 10, { Texture = TEX.Spark, Color = fade(colors.Mid, colors.Core), Orientation = ALONG, Rotation = range(0), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Size = seq({ { 0, 2 }, { 1, 0.4 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.1 }, { 1, 0.5 } }), Lifetime = range(0.18, 0.28), Speed = range(14, 22) }).Rate = Fx.count(64)
	Fx.drive(cast, cast.Windup, function(k)
		h.CFrame, far.Position = CFrame.lookAt(hand.Position, hand.Position + UP + lean * (0.3 + k)), hand.Position
		local up = high * (0.35 + 0.65 * k) / 0.28
		for n, e in fires do e.Size, e.Speed = pointed(wide * (0.5 + 0.5 * k) * layers[n][3]), range(up * 0.3, up) end
		if k >= 1 or cast.Bag.Released then for _, host in { h, far } do for _, e in host:GetChildren() do (e :: any).Enabled = false end end end
	end)
	spent(cast, cast.Windup + 0.35, h)
	spent(cast, cast.Windup + 0.35, far)
end
-- Fire left on the floor in one patch, lower and thinner until it goes out.
local function burn(cast: any, at: Vector3, wide: number, high: number, seconds: number, layers: { any })
	local h = Fx.holder(cast, "Burning", at, nil, Vector3.new(wide, 0.1, wide * 0.6))
	local fires = {}
	for n, l in layers do fires[n] = flames(h, 2, l[1], l[2], high * l[3], range(0.24, 0.46), range(1, 4), { ZOffset = l[5], EmissionDirection = Enum.NormalId.Top }) end
	Fx.drive(cast, seconds, function(k)
		local left = (1 - k) ^ 0.7
		for n, e in fires do e.Rate, e.Size, e.Speed = Fx.count(layers[n][4]) * left * 0.6, pointed(high * layers[n][3] * (0.35 + 0.65 * left)), range(high * left, high * 2.6 * left) end
	end)
	spent(cast, seconds + 0.5, h)
end
-- The floor blown open: fire thrown out low at uneven bearings, most of it `toward` one side, over a white-hot heart that is gone in a blink.
local BLAST: { any } = { { 0, 0.85, 10, 1 }, { 58, 1.2, 6, 0.75 }, { -72, 0.75, 7, 0.85 }, { 165, 1.6, 5, 0.6 } } -- bearing, how steep, how many, size
local function blast(cast: any, foot: Vector3, toward: Vector3, w: number, speed: number)
	for n, b in BLAST do
		local way = Fx.turn(toward, b[1] + between(-14, 14))
		local h = Fx.holder(cast, "Blast", foot + way * 1.2 + UP * 0.4, (way + UP * b[2]).Unit, Vector3.new(1.8, 1.2, 0.1))
		flames(h, b[3], FIRES[1][1], 0.4, w * b[4], range(0.2, 0.46), range(speed * 0.2, speed * b[4]), { Drag = 4.5, SpreadAngle = Vector2.new(22, 22) })
		if n == 1 then
			flames(h, 8, FIRES[2][1], 0.95, w * 0.85, range(0.1, 0.28), range(4, 24), { ZOffset = 2, SpreadAngle = Vector2.new(64, 64), Brightness = 1.5 })
			sparks(h, FLAME, 20, speed * 1.5, 46)
		end
		spent(cast, 0.8, h)
	end
end
-- Fire that climbs. Strands race up a leaning, twisting way, each to its own height, shedding tongues as they go, so the mass
-- widens and tears toward the top, and dies from the top down. Each: height, seconds, how far out, where it starts and how far it turns (radians), width, how many.
local function erupt(cast: any, foot: Vector3, lean: Vector3, strands: { any })
	for _, s in strands do
		local high, seconds, w, last = s[1], s[2], s[6], foot
		local h = Fx.holder(cast, "Strand", foot, UP + lean, Vector3.one * 1.8)
		local fire = flames(h, 4, FIRES[1][1], 0.4, w, range(0.4, 0.7), range(6, 30), { SpreadAngle = Vector2.new(28, 28), Drag = 2, Acceleration = lean * 14 + UP * 5 })
		local hot = flames(h, 2, FIRES[2][1], 0.8, w * 0.55, range(0.14, 0.28), range(4, 18), { SpreadAngle = Vector2.new(20, 20), ZOffset = 0.8, Brightness = 1.2 })
		local soot = Fx.burst(h, 1, { Texture = TEX.Smoke, Color = ColorSequence.new(FLAME.Body), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, w * 0.6 }, { 0.4, w * 1.1 }, { 1, w * 1.5 } }), Transparency = seq({ { 0, 1 }, { 0.12, 0.25 }, { 0.5, 0.6 }, { 1, 1 } }),
			Lifetime = range(0.7, 1.5), Speed = range(2, 12), Drag = 1.5, SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-50, 50), Acceleration = lean * 8 + UP * 5, ZOffset = -1.2 })
		fire.Rate, hot.Rate, soot.Rate = Fx.count(s[7]) / seconds, Fx.count(s[7] * 0.35) / seconds, Fx.count(5) / seconds
		Fx.drive(cast, seconds, function(k)
			local f = 1 - (1 - k) ^ 2
			local a = s[4] + s[5] * f
			local at = foot + (UP + lean * (0.5 + 0.5 * f)) * high * f + Vector3.new(math.cos(a), 0, math.sin(a)) * s[3] * (0.3 + 0.7 * f)
			if (at - last).Magnitude > 0.05 then h.CFrame = CFrame.lookAt(at, at * 2 - last) end
			last = at
			fire.Size, fire.Lifetime = pointed(w * (0.75 + 0.4 * f)), range(0.42 - 0.2 * f, 0.72 - 0.32 * f)
			if k >= 1 then fire.Enabled, hot.Enabled, soot.Enabled = false, false, false end
		end)
		spent(cast, seconds + 1.6, h)
	end
end
-- One length of a body made of fire: sprites run from its root to its tip and thin out there, so a few of these joined up
-- keep a shape, and churn, while they are moved about. Each layer: picture, tint, light, share of the width, opacity,
-- how many a second, nearness to the eye, whether it keeps to the body or is left behind.
local LIMB_TIME = 0.17
local function limb(cast: any, at: Vector3, long: number, w0: number, w1: number, layers: { any }): Part
	local h = Fx.holder(cast, "Limb", at, nil, Vector3.new(w0 * 0.3, w0 * 0.3, 0.1))
	for _, l in layers do
		local e = Fx.burst(h, 0, { Texture = l[1], Color = l[2], LightEmission = l[3], Size = seq({ { 0, w0 * l[4] * 0.8 }, { 0.3, w0 * l[4] }, { 1, w1 * l[4] } }), Transparency = seq({ { 0, 0.8 }, { 0.1, 1 - l[5] }, { 0.86, 1 - l[5] }, { 1, 1 } }),
			Lifetime = range(LIMB_TIME * 0.85, LIMB_TIME * 1.1), Speed = range(long / LIMB_TIME * 0.85, long / LIMB_TIME), SpreadAngle = Vector2.new(6, 6), Orientation = ALONG, Rotation = range(-30, 30), Squash = NumberSequence.new(0.35), ZOffset = l[7], LockedToPart = l[8] })
		e.Rate = Fx.count(l[6])
	end
	return h
end
-- It comes apart: what it was made of is thrown off in rags, and it makes no more.
local function loose(cast: any, h: Part, n: number, blown: Vector3)
	for _, e in h:GetChildren() do
		if not e:IsA("ParticleEmitter") then continue end
		local w = e.Size.Keypoints[2].Value
		e.Rate, e.Lifetime, e.Speed, e.SpreadAngle, e.Drag, e.Acceleration = 0, range(0.18, 0.6), range(3, 20), Vector2.new(70, 70), 2.4, blown
		e.Size, e.Squash = seq({ { 0, w * 0.8 }, { 0.4, w * 0.6 }, { 1, w * 0.12 } }), NumberSequence.new(0.9)
		e:Emit(Fx.count(n))
	end
	Kit.after(cast.Trove, 0.85, function() h:Destroy() end)
end
-- Fire drawn along a bent way for as long as the cast takes, and gone when it is let go. Layers: picture, tint, light, size, transparency, how many a second, nearness.
local function drawn(cast: any, a: Vector3, b: Vector3, c: Vector3, layers: { any })
	local h = Fx.holder(cast, "Drawn", a)
	for _, l in layers do
		Fx.burst(h, 2, { Texture = l[1], Color = l[2], LightEmission = l[3], Size = seq({ { 0, l[4] * 0.5 }, { 0.3, l[4] }, { 1, l[4] * 0.2 } }), Transparency = seq({ { 0, 0.6 }, { 0.2, l[5] }, { 1, 1 } }), Lifetime = range(0.16, 0.34), Speed = range(1, 6), SpreadAngle = Vector2.new(60, 60), Acceleration = UP * 8, ZOffset = l[7] }).Rate = Fx.count(l[6])
	end
	Fx.drive(cast, cast.Windup, function(k)
		h.Position = along(a, b, c, k ^ 0.8)
		if k >= 1 then for _, e in h:GetChildren() do (e :: any).Enabled = false end end
	end)
	Kit.after(cast.Trove, cast.Windup + 0.35, function() h:Destroy() end)
end

local SOOT: { any } = { TEX.Smoke, ColorSequence.new(rgb(15, 8, 7)), 0, 1.5, 0.55, 24, -1.4, false }
local HIDE: { any } = { TEX.Fire, ColorSequence.new(rgb(168, 56, 30)), 0.12, 1, 0.92, 46, 0, true }
local SCALE: { any } = { TEX.Fire, ColorSequence.new(rgb(104, 32, 20)), 0.05, 1, 0.92, 46, -0.5, true } -- the neck: darker, so the head stands out of it
local HEAT: { any } = { TEX.Fire, fade(rgb(255, 232, 190), rgb(255, 140, 64)), 0.5, 0.58, 0.75, 34, 0.6, true }
local GLOW: { any } = { TEX.Fire, fade(rgb(255, 170, 96), rgb(214, 84, 36)), 0.4, 0.45, 0.5, 26, 0.1, true }
local FANG: { any } = { TEX.Glow, fade(rgb(255, 214, 160), rgb(255, 150, 78)), 0.3, 1.2, 0.9, 54, 1.2, true }
local HORN: { any } = { TEX.Fire, ColorSequence.new(rgb(62, 26, 20)), 0, 1.15, 0.95, 60, -0.4, false }
local RAG: { any } = { TEX.Fire, fade(rgb(226, 92, 40), rgb(96, 26, 14)), 0.25, 1, 0.85, 40, -0.2, false }
local FLESH, BLAZE = { SOOT, HIDE, HEAT }, { HIDE, HEAT }
-- The head in studs, along the snout and up from the hinge of the jaw: from, to, how far aside, its widths, whether it swings with the jaw.
local HEAD: { any } = {
	{ -1.6, 0.4, 3.4, 1.2, 0, 6.4, 5.2, 0, FLESH }, { 2.2, 1.1, 6.4, 0.9, 0, 5.2, 4.2, 0, FLESH }, { 5.6, 0.9, 9.8, 0.5, 0, 4.2, 2.6, 0, { HIDE } }, { 0.2, 2.4, 4.6, 3, 0.3, 2.8, 1.5, 0, { HIDE } }, -- skull, snout, brow
	{ 6.8, 1.4, 9.7, 2.4, 0, 2.6, 1, 0, { HIDE } }, { 8.8, 0.8, 10, -2.2, 0, 2.8, 0.8, 0, BLAZE }, -- nostril, hooked lip
	{ 7.3, -0.3, 6.8, -3.8, 0.5, 2, 0.4, 0, { FANG } }, { 4.7, -0.1, 4.5, -2.5, -0.5, 1.6, 0.3, 0, { FANG } },
	{ -0.4, -0.9, 5, -1.7, 0, 5.4, 4.8, 1, FLESH }, { 3.8, -1.8, 8.8, -1.3, 0, 5, 2.4, 1, BLAZE }, { 7, -1.3, 7.6, 1.4, 0.3, 1.8, 0.3, 1, { FANG } }, { 4.2, -2.6, 2, -5.6, 0, 2.6, 0.7, 1, { RAG } }, -- jaw, its tip, a tooth, a beard
	{ -0.2, 2, -5.4, 4.9, 1, 3.3, 2.5, 0, { HORN } }, { -3.6, 3.9, -7.2, 7.4, 1, 2.8, 0.6, 0, { HORN } }, { -0.8, 1.6, -4.6, 2.6, -1.2, 2.6, 0.7, 0, { HORN } }, { -1, -0.6, -5.6, -3, 0, 3.4, 0.7, 0, { RAG } }, -- a long horn, a broken one, a frill
}
local NECK, HEAD_SIZE = { 2.4, 3, 3.6, 4.2, 4.6 }, 0.9
-- Where the head is (to its heavy side, up, ahead) and which way it looks: thrown from the hand, reared, drawn back, shut.
local BORN, SWING, REAR, DRAWN, OVER, SHUT = Vector3.new(0.9, 3.4, 3), Vector3.new(9, 1.5, 8), Vector3.new(7.2, 7.8, 8.5), Vector3.new(8.2, 9, 7.5), Vector3.new(8, 11, 10), Vector3.new(6.6, 5.4, 10)
local BORN_LOOK, SWING_LOOK, REAR_LOOK, SHUT_LOOK, CROWN = Vector3.new(0.35, 0.1, 0.93), Vector3.new(0.4, 1.3, 0.2), Vector3.new(-0.86, -0.1, 0.5), Vector3.new(-0.8, -0.38, 0.45), Vector3.new(0.9, 1, -0.5)
local function dragon(cast: any, floor: Vector3, forward: Vector3, side: Vector3, reach: number)
	local whole, shut = 1.5, nil :: number?
	local head, neck, gone = {} :: { Part }, {} :: { Part }, 0
	for n, w in NECK do neck[n] = limb(cast, floor, 3.6, w, NECK[n + 1] or w, if n % 2 == 0 then { SCALE, RAG } else { SOOT, SCALE, GLOW }) end
	for n, b in HEAD do head[n] = limb(cast, floor, Vector2.new(b[3] - b[1], b[4] - b[2]).Magnitude * HEAD_SIZE, b[6] * HEAD_SIZE, b[7] * HEAD_SIZE, b[9]) end
	local gullet = limb(cast, floor, 4.6, 3.4, 2.2, { { TEX.Smoke, ColorSequence.new(rgb(10, 4, 4)), 0, 1.4, 0.75, 30, -2.4, true }, { TEX.Fire, fade(rgb(255, 236, 200), rgb(255, 110, 44)), 0.7, 0.55, 0.7, 30, -1.6, true } })
	local eye = Fx.holder(cast, "Eye", floor)
	for _, l in { { TEX.Smoke, rgb(8, 4, 4), 2.6, 0, 2.6 }, { TEX.Glow, rgb(255, 160, 58), 1.1, 0.7, 3 } } :: { any } do
		Fx.burst(eye, 0, { Texture = l[1], Color = ColorSequence.new(l[2]), Size = NumberSequence.new(l[3]), LightEmission = l[4], ZOffset = l[5], Lifetime = range(0.1), Speed = range(0.01), Rotation = range(-20, 20), Squash = NumberSequence.new(-0.7), LockedToPart = true }).Rate = 30
	end
	local function to(v: Vector3): Vector3 return floor + side * v.X + UP * v.Y + forward * (v.Z * reach / 20) end
	Fx.drive(cast, whole, function(k)
		local t = k * whole
		if not shut and (cast.Pulses >= 3 or t > 0.85) then shut = t end
		local down = if shut then t - shut else -1
		local rise, back = 1 - (1 - math.min(1, t / 0.2)) ^ 2, math.clamp((t - 0.2) / 0.2, 0, 1) ^ 2
		local spot, look = along(BORN, SWING, REAR, rise):Lerp(DRAWN, back), along(BORN_LOOK, SWING_LOOK, REAR_LOOK, rise)
		local open = 10 + 46 * math.clamp((t - 0.1) / 0.2, 0, 1)
		if down >= 0 then -- slow, then all at once; the jaws meet as it lands
			local fall = math.min(1, down / 0.085) ^ 1.8
			spot, look, open = along(spot, OVER, SHUT, fall), look:Lerp(SHUT_LOOK, fall), open * (1 - math.clamp((down - 0.03) / 0.07, 0, 1) ^ 2)
			spot += Vector3.yAxis * 0.7 * math.exp(-math.max(0, down - 0.1) * 13) * math.sin(math.max(0, down - 0.1) * 48)
		end
		spot += Vector3.new(math.sin(t * 9) * 0.35, math.sin(t * 13) * 0.25, 0)
		look += Vector3.yAxis * open * 0.005 -- the snout lifts as the jaw drops
		local o, x = to(spot), (side * look.X + UP * look.Y + forward * look.Z).Unit
		local crown = side * CROWN.X + UP * CROWN.Y + forward * CROWN.Z -- its crown keeps to the heavy side, however it turns
		local y, grown = (crown - x * crown:Dot(x)).Unit, HEAD_SIZE * (0.35 + 0.65 * rise)
		local z = x:Cross(y)
		local function on(px: number, py: number, pz: number, turned: number): Vector3
			local a = math.rad(open * turned)
			local dx, dy = px - 0.6, py + 1
			if turned > 0 then px, py = 0.6 + dx * math.cos(a) + dy * math.sin(a), dy * math.cos(a) - dx * math.sin(a) - 1 end
			return o + (x * px + y * py + z * pz) * grown
		end
		local root, last = to(Vector3.new(0.3, 3.2, 2)), nil :: Vector3?
		local low, high = to(Vector3.new(spot.X * 1.1, spot.Y * 0.15, spot.Z * 0.2)), o - x * 5 * grown - UP * 2.5
		for n = 0, #NECK do
			local f = n / #NECK
			local at = along(root, low, high, f):Lerp(along(low, high, o - x * 0.8, f), f)
			if last and n > gone then neck[n].CFrame = CFrame.lookAt(last, at) end
			last = at
		end
		for n, b in HEAD do
			if #NECK + n > gone then head[n].CFrame = CFrame.lookAt(on(b[1], b[2], b[5], b[8]), on(b[3], b[4], b[5], b[8])) end
		end
		if gullet.Parent then
			gullet.CFrame = CFrame.lookAt(on(0.8, -1, 0, 0.5), on(6, -1, 0, 0.5))
			for _, e in gullet:GetChildren() do (e :: any).Enabled = open > 20 end
			eye.CFrame = CFrame.new(on(3.4, 1.7, 0, 0))
			cast.Bag.Mouth = on(5, -1.2, 0, 0.5)
		end
		-- the neck goes first, from the hand up, and the head last
		while shut and gone < #NECK + #HEAD and down > 0.2 + gone * 0.008 do
			gone += 1
			loose(cast, neck[gone] or head[gone - #NECK], if gone <= #NECK then 4 else 3, UP * 9 + forward * 7 - side * 3)
			if gone == #NECK then gullet:Destroy(); eye:Destroy() end
		end
	end)
end
function Maw.startup(cast: any)
	gather(cast, "DragonsMaw", FLAME)
	lead(cast, 7, FLAME.Mid, 17, 1.5, 0.9)
	Sfx.play(cast, "MawIntake")
	cast.Bag.Side = if math.random() < 0.5 then -1 else 1
	local root = cast.Entity.Root
	if not root then return end
	local forward = Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis)
	local side, floor = forward:Cross(UP) * cast.Bag.Side, Fx.floor(cast, root.Position)
	-- the breath drawn in: air and embers dragged back to the hand from out in front
	local ahead = Fx.holder(cast, "Intake", root.Position + forward * 9 + UP * 0.4, -forward, Vector3.new(5, 3, 0.1))
	Fx.burst(ahead, 7, { Texture = TEX.Smoke, Color = fade(FLAME.Body, rgb(120, 52, 30)), LightEmission = 0.1, Size = seq({ { 0, 3.4 }, { 1, 0.6 } }), Transparency = seq({ { 0, 1 }, { 0.4, 0.45 }, { 1, 1 } }), Lifetime = range(0.25, 0.42), Speed = range(18, 26), SpreadAngle = Vector2.new(9, 9) })
	Fx.burst(ahead, 9, { Texture = TEX.Spark, Color = fade(FLAME.Mid, FLAME.Core), Size = seq({ { 0, 0.4 }, { 1, 1.4 } }), Orientation = ALONG, Rotation = range(0), Transparency = seq({ { 0, 1 }, { 0.5, 0.1 }, { 1, 0.6 } }), Lifetime = range(0.2, 0.4), Speed = range(18, 28), SpreadAngle = Vector2.new(12, 12) })
	-- and the beast's own fire, up off the floor behind the caster and round the heavy side into the hand
	drawn(cast, floor - forward * 0.8 - side * 0.8 + UP * 0.3, floor + side * 6 + UP * 0.6 + forward * 0.5, root.Position + forward * 2.6 + side * 0.6 + UP * 0.8,
		{ { TEX.Smoke, ColorSequence.new(FLAME.Body), 0, 4.4, 0.5, 40, -1 }, { TEX.Fire, fade(rgb(255, 206, 150), rgb(150, 44, 20)), 0.45, 3.8, 0.1, 80, 0 } })
	Kit.after(cast.Trove, cast.Windup + 0.35, function() ahead:Destroy() end)
end
function Maw.release(cast: any)
	open(cast, "DragonsMaw", 3.2)
	cast.Bag.Side = cast.Bag.Side or 1
end
-- What the fire leaves along the cone: which breath burns it, share of the reach, how far to the heavy side, how wide.
local BURNT = { { 1, 0.24, 1.6, 7 }, { 2, 0.45, 2.6, 8.5 }, { 3, 0.6, 1.4, 8 }, { 3, 0.76, -0.4, 11.5 } }
function Maw.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 20
	local floor = Fx.floor(cast, at)
	local side = forward:Cross(UP) * (cast.Bag.Side or 1)
	Sfx.play(cast, "MawBreath", 0.85 + cast.Pulses * 0.08)
	if cast.Pulses == 1 then dragon(cast, floor, forward, side, reach) end
	if cast.Pulses < 3 then
		-- a gout of fire down the cone: the first out of the hand, the second out of the open jaws
		local from = if cast.Pulses == 2 and cast.Bag.Mouth then cast.Bag.Mouth else at + forward * 2 + UP * 0.3
		for n, g in { { -0.04, 0.72, 9 }, { 0.28, 0.5, 5 } } do
			local goal = floor + forward * reach * g[2] + side * reach * g[1] * (if cast.Pulses == 2 then -0.6 else 1) + UP
			local h = Fx.holder(cast, "Gout", from, (goal - from).Unit)
			Fx.burst(h, g[3], { Texture = TEX.Smoke, Color = ColorSequence.new(FLAME.Body), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, 1.4 }, { 0.4, 5 }, { 1, 8 - n } }), Transparency = seq({ { 0, 1 }, { 0.25, 0.4 }, { 0.6, 0.65 }, { 1, 1 } }),
				Lifetime = range(0.3, 0.6), Speed = range(14, 50), Drag = 2.6, SpreadAngle = Vector2.new(10, 10), Acceleration = UP * 7, RotSpeed = range(-60, 60), ZOffset = -0.6 })
			Fx.burst(h, g[3] + (if cast.Pulses == 1 then 3 else -1), { Texture = TEX.Fire, Color = fade(rgb(255, 218, 176), rgb(150, 42, 18)), LightEmission = 0.5, Size = seq({ { 0, 1.2 }, { 0.4, 5.4 - n }, { 1, 1.6 } }), Squash = NumberSequence.new(0.5), Orientation = ALONG, Rotation = range(-40, 40),
				Transparency = seq({ { 0, 0.1 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = range(0.2, 0.44), Speed = range(18, 72), Drag = 2.2, SpreadAngle = Vector2.new(9, 9), Acceleration = UP * 6 })
			if n == 1 then sparks(h, FLAME, 8, 62, 15) end
			Kit.after(cast.Trove, 0.62, function() h:Destroy() end)
		end
	end
	-- the far edge of the cone, torn, at the true reach
	if cast.Pulses ~= 2 then brink(cast, floor, FLAME, 3, 0.42, function(t) return 3 + (reach - 3) * (1 - (1 - math.min(1, t / 0.2)) ^ 2), 0.8 - 0.8 * math.clamp((t - 0.2) / 0.2, 0, 1) end, nil, { forward, MAW_HALF }) end
	-- one burnt gouge down the cone under it all, deepest where the jaws shut
	for n, b in BURNT do
		if b[1] ~= cast.Pulses then continue end
		Kit.after(cast.Trove, 0.09, function()
			local h = Fx.holder(cast, "Burnt", floor + forward * reach * b[2] + side * b[3] + UP * n * 0.008, nil, Vector3.new(b[4] * 0.7, 0.05, b[4] * 0.7))
			Fx.mark(h, TEX.Fire, rgb(20, 12, 10), seq({ { 0, b[4] * 0.6 }, { 0.06, b[4] * 0.85 }, { 1, b[4] * 0.9 } }), between(2.1, 2.5), seq({ { 0, 0.5 }, { 0.06, 0.05 }, { 0.65, 0.15 }, { 1, 1 } })):Emit(2) -- three dabs run together
			if n == #BURNT then Fx.mark(h, TEX.Crack, rgb(6, 5, 5), seq({ { 0, b[4] * 0.8 }, { 0.05, b[4] * 1.15 }, { 1, b[4] * 1.15 } }), 2.3, seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } })) end
			Fx.mark(h, TEX.Fire, FLAME.Mid, seq({ { 0, b[4] * 0.6 }, { 1, b[4] * 0.45 } }), between(0.9, 1.5), seq({ { 0, 0.25 }, { 0.4, 0.45 }, { 1, 1 } }), 0.7)
			if n % 2 == 0 then licks(h, 3, 2.4) end
		end)
	end
	if cast.Pulses == 2 then Fx.glow(cast, Fx.holder(cast, "Bitelight", floor + forward * reach * 0.7 + UP * 4), FLAME.Mid, 18, 1.6, 0.3, 0.5) end
	if cast.Pulses ~= 3 then return end
	Kit.after(cast.Trove, 0.085, function() -- where the jaws meet: most of it leaves forward and off the light side
		local spot = floor + forward * reach * 0.68 + side * 0.8
		local way = (forward * 0.5 - side).Unit
		for n, j in { { (UP * 0.9 + way).Unit, 15, 7.4, 56 }, { (UP * 1.2 - way * 0.6 + forward * 0.5).Unit, 7, 4.6, 34 } } do
			local up = Fx.holder(cast, "Bite", spot, j[1], Vector3.new(4, 1.4, 0.1))
			Fx.burst(up, j[2], { Texture = TEX.Fire, Color = fade(rgb(255, 224, 182), rgb(130, 34, 14)), LightEmission = 0.45, Size = seq({ { 0, j[3] * 0.5 }, { 0.3, j[3] }, { 1, j[3] * 0.2 } }), Squash = NumberSequence.new(0.7), Orientation = ALONG, Rotation = range(-35, 35), Transparency = seq({ { 0, 0.05 }, { 0.5, 0.2 }, { 1, 1 } }),
				Lifetime = range(0.2, 0.5), Speed = range(8, j[4]), Drag = 2.6, SpreadAngle = Vector2.new(30, 30) })
			if n == 1 then sparks(up, FLAME, 18, 66, 44) end
		end
		rocks(cast, spot, 8, 34, rgb(58, 50, 46), way)
		dust(cast, spot, way + UP * 0.35, 13, 9, 40)
	end)
end
function Maw.hit(cast: any, at: Vector3)
	struck(cast, at, FLAME)
	if not cast.Bag.Folder or not cast.Entity.Root or cast.Pulses < 2 then return end
	-- the bite tears burning rags off the body, down and away the way the head came
	local h = Fx.holder(cast, "Torn", at, (Fx.flatUnit(at - cast.Entity.Root.Position, -Vector3.zAxis) - UP * 0.15).Unit, Vector3.new(1.4, 2.6, 0.1))
	Fx.burst(h, 7, { Texture = TEX.Fire, Color = fade(rgb(255, 206, 150), rgb(110, 30, 14)), LightEmission = 0.45, Size = seq({ { 0, 1.6 }, { 0.4, 3 }, { 1, 0.6 } }), Squash = NumberSequence.new(0.8), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.1 }, { 0.6, 0.25 }, { 1, 1 } }),
		Lifetime = range(0.25, 0.55), Speed = range(8, 34), Drag = 3, SpreadAngle = Vector2.new(24, 24), Acceleration = UP * 8 })
end
Shows.DragonsMaw = Maw

------------------------------------------------------------------------------------------------------------------------
-- Thunderclap Palm: one clap. Arcs crowd into the hand, then a lopsided cone of storm, light and broken floor is thrown
-- through the short reach (8 studs, 65 degrees), tallest on its heavy side.
------------------------------------------------------------------------------------------------------------------------
local Palm = {}
-- A deep body is haze and torn rags. The rags wear the fire picture, the one dense ragged cloud here, in a colour that undoes its orange.
local STORM = { Haze = fade(rgb(58, 74, 110), rgb(14, 19, 32)), Torn = ColorSequence.new(rgb(24, 84, 255)) }
-- A torn mass thrown out of uneven spots: a deep body that hangs and comes apart, and a smaller hot heart inside it, gone
-- in under half the time (none without `colors`). Each spot: where, which way, size, speed, how many, how late.
local function heave(cast: any, spots: { any }, deep: any, colors: any, life: number)
	for _, s in spots do
		local function go()
			local size, speed, n = s[3], s[4], s[5]
			local h = Fx.holder(cast, "Heave", s[1], s[2].Unit, Vector3.new(size * 0.35, size * 0.35, 0.1))
			Fx.burst(h, math.ceil(n * 0.7), { Texture = TEX.Fire, Color = deep.Torn, LightEmission = 0, LightInfluence = 0.2, Orientation = ALONG, Rotation = range(-40, 40), RotSpeed = range(-70, 70), Squash = NumberSequence.new(0.6),
				Size = seq({ { 0, size * 0.35 }, { 0.2, size * 0.95 }, { 1, size * 1.2 } }), Transparency = seq({ { 0, 0.3 }, { 0.15, 0.2 }, { 0.5, 0.65 }, { 1, 1 } }), Lifetime = range(life * 0.3, life * 0.75), Speed = range(speed * 0.1, speed * 0.9), Drag = 3.6, SpreadAngle = Vector2.new(15, 15), ZOffset = -0.2 })
			Fx.burst(h, math.ceil(n * 0.8), { Texture = TEX.Smoke, Color = deep.Haze, LightEmission = 0.12, LightInfluence = 0.4, Orientation = ALONG, Rotation = range(-35, 35), RotSpeed = range(-60, 60), Squash = NumberSequence.new(0.7),
				Size = seq({ { 0, size * 0.45 }, { 0.2, size }, { 1, size * 1.4 } }), Transparency = seq({ { 0, 0.35 }, { 0.12, 0.08 }, { 0.45, 0.5 }, { 1, 1 } }), Lifetime = range(life * 0.4, life), Speed = range(speed * 0.12, speed), Drag = 3.6, SpreadAngle = Vector2.new(17, 17), ZOffset = -0.4 })
			Kit.after(cast.Trove, life + 0.1, function() h:Destroy() end)
			if not colors then return end
			local heart = Fx.burst(h, math.ceil(n * 0.6), { Texture = TEX.Smoke, Color = fade(colors.Edge, colors.Mid), Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(1.3),
				Size = seq({ { 0, size * 0.35 }, { 0.3, size * 0.6 }, { 1, size * 0.15 } }), Transparency = seq({ { 0, 0.35 }, { 0.4, 0.5 }, { 1, 1 } }), Lifetime = range(life * 0.18, life * 0.45), Speed = range(speed * 0.2, speed * 1.15), Drag = 3, SpreadAngle = Vector2.new(12, 12), ZOffset = 0.6 })
			local light = Fx.burst(h, math.ceil(n * 0.25), { Texture = TEX.Burst, Color = fade(colors.Edge, colors.Mid), Orientation = ALONG, Rotation = range(-38, 38), Squash = NumberSequence.new(0.8), Size = seq({ { 0, size * 0.6 }, { 0.3, size * 1.25 }, { 1, size * 1.5 } }), Transparency = seq({ { 0, 0.15 }, { 0.5, 0.45 }, { 1, 1 } }),
				Lifetime = range(life * 0.12, life * 0.32), Speed = range(speed * 0.2, speed * 0.9), Drag = 3, SpreadAngle = Vector2.new(24, 24), ZOffset = 0.9 })
			Kit.after(cast.Trove, life * 0.5, function() heart:Destroy(); light:Destroy() end)
		end
		if s[6] then Kit.after(cast.Trove, s[6], go) else go() end
	end
end
-- One torn dark patch on the floor.
local function scorch(host: Instance, at: Vector3, size: number, seconds: number)
	local spot = Instance.new("Attachment")
	spot.Parent = host
	spot.WorldPosition = at
	Fx.mark(spot, TEX.Fire, rgb(16, 22, 34), seq({ { 0, size * 0.6 }, { 0.05, size }, { 1, size * 1.05 } }), seconds, seq({ { 0, 0.1 }, { 0.65, 0.3 }, { 1, 1 } }))
end
local function stray(): Vector3 return Vector3.new(between(-1, 1), between(-1, 1), between(-1, 1)) end
-- A crooked line: halved again and again, each corner pushed off by its own amount, so long and short legs mix and keep no beat.
-- `seeds` holds what stays of each corner from one throw to the next, so the line crawls along the same way.
local function jag(a: Vector3, z: Vector3, seeds: { any }, times: number): { Vector3 }
	local path = { a, z }
	for _ = 1, times do
		local finer = { a }
		for i = 2, #path do
			local p, q, s = path[i - 1], path[i], seeds[#path + i]
			table.insert(finer, p:Lerp(q, s[1]) + (s[2] * 0.65 + stray() * 0.5) * (q - p).Magnitude * 0.21)
			table.insert(finer, q)
		end
		path = finer
	end
	return path
end
local function seeded(): { any }
	local seeds = {}
	for i = 1, 10 do seeds[i] = { between(0.24, 0.76), stray(), between(0.55, 1.4) } end
	return seeds
end
-- Lightning: one ragged trunk, needle-thin at both ends and thickest at `swell` of its length, with forks that thin to nothing. It is thrown
-- anew every two or three frames and loses whole legs as it dies. `ends` gives its ends for the seconds gone by, and its strength
-- if it is not simply to fade. Each fork: the corner it leaves, and how long it is. Only a trunk of three halvings carries a glow.
local function vein(cast: any, host: Instance, wide: number, seconds: number, times: number, swell: number, forks: { { number } }, ends: (number) -> (Vector3, Vector3, number?))
	local limbs: { any } = {}
	for n = 0, #forks do
		local limb = { Seeds = seeded(), Core = {}, Heat = {} } :: any
		for i = 1, 2 ^ (if n == 0 then times else times - 1) do
			limb.Core[i] = Fx.strip(host, "Vein", TEX.Band, ColorSequence.new(THUNDER.Core), { ZOffset = 0.3 })
			if n == 0 and times > 2 then limb.Heat[i] = Fx.strip(host, "VeinHeat", TEX.Smoke, ColorSequence.new(THUNDER.Mid), { LightEmission = 0.8 }) end
		end
		limbs[n + 1] = limb
	end
	local due = 0
	Fx.drive(cast, seconds, function(k)
		if not host.Parent then return end
		if k >= 1 then
			for _, limb in limbs do for _, set in { limb.Core, limb.Heat } do for _, s in set do s.Beam:Destroy() end end end
			return
		end
		if k * seconds < due then return end
		due = k * seconds + between(0.03, 0.055)
		local a, z, set = ends(k * seconds)
		local strong = set or (1 - k) ^ 0.6
		local trunk = {} :: { Vector3 }
		for n, limb in limbs do
			local seeds, path = limb.Seeds, nil :: any
			if n == 1 then
				path = jag(a, z, seeds, times)
				trunk = path
			else
				local f = forks[n - 1]
				local on = (trunk[f[1] + 1] - trunk[f[1] - 1]).Unit
				path = jag(trunk[f[1]], trunk[f[1]] + (on + seeds[1][2] * 0.75 + stray() * 0.2).Unit * f[2], seeds, times - 1)
			end
			local legs = #path - 1
			local function thick(i: number): number
				local x = (i - 1) / legs
				local shape = if n > 1 then 0.5 * (1 - x) elseif x < swell then x / swell else (1 - x) / (1 - swell)
				return math.max(0.03, wide * strong * shape ^ 0.7 * seeds[i][3])
			end
			for i = 1, legs do
				local p, q, w0, w1 = path[i], path[i + 1], thick(i), thick(i + 1)
				local out = if (q - p).Magnitude > 0.01 then (q - p).Unit else UP
				local o = if not set and math.random() < (k - 0.4) * 0.9 then 0 else math.min(1, strong * between(0.75, 1.15))
				Fx.span(limb.Core[i], p - out * w0 * 0.3, q + out * w1 * 0.3, w0, w1)
				limb.Core[i].Beam.Transparency = NumberSequence.new(1 - o)
				if limb.Heat[i] then
					Fx.span(limb.Heat[i], p - out * 0.8, q + out * 0.8, w0 * 4 + 0.7, w1 * 4 + 0.7)
					Fx.show(limb.Heat[i], o * 0.45, 0.5, 0.5)
				end
			end
		end
	end)
end
-- What lightning burns into a floor: a crooked scar that forks to one side, wide where it struck and run out to nothing, torn black
-- patches on it, and a thread of charge that gutters out leg by leg.
local function brand(cast: any, floor: Vector3, toward: Vector3, reach: number, seconds: number)
	local host = Fx.holder(cast, "Brand", floor)
	for n, b in { { 0, 1, 1, 2 }, { 41, 0.74, 0.7, 2 }, { -57, 0.5, 0.55, 1 } } do
		local out = Fx.turn(toward, b[1] + between(-9, 9))
		local path = jag(floor + out * 0.5, floor + out * reach * b[2], seeded(), b[4])
		local legs = #path - 1
		local thick = {}
		for i, p in path do
			path[i] = Vector3.new(p.X, floor.Y + 0.02 + n * 0.006, p.Z)
			thick[i] = b[3] * 1.5 * (1 - (i - 1) / legs) ^ 0.8 * between(0.7, 1.3) + 0.06
			if n == 1 and i < 4 or i == 2 then scorch(host, path[i] + UP * i * 0.003, reach * b[3] * (0.8 - i * 0.1), seconds * between(0.8, 1)) end
		end
		for i = 1, legs do
			local way = (path[i + 1] - path[i]).Unit
			local dark = Fx.strip(host, "BrandBurn", TEX.Band, ColorSequence.new(rgb(7, 8, 12)), { FaceCamera = false, LightEmission = 0, ZOffset = 0.1 })
			local hot = Fx.strip(host, "BrandCharge", TEX.Band, fade(THUNDER.Edge, THUNDER.Mid), { FaceCamera = false, ZOffset = 0.15 })
			for s, share in { dark, hot } :: any do
				Fx.bend(share, path[i] - way * thick[i] * 0.2, path[i + 1] + way * thick[i + 1] * 0.2, way, way, UP, 0)
				share.Beam.Width0, share.Beam.Width1 = thick[i] * (if s == 1 then 1 else 0.26), thick[i + 1] * (if s == 1 then 1 else 0.26)
			end
			local dies, seed = between(0.3, 0.8), between(0, 50)
			Fx.drive(cast, seconds * between(0.85, 1), function(k)
				dark.Beam.Transparency = NumberSequence.new(0.12 + 0.88 * math.clamp((k - 0.6) / 0.4, 0, 1))
				hot.Beam.Transparency = NumberSequence.new(1 - math.clamp((1 - k / dies) * (0.75 + math.noise(k * 40, seed) * 1.1), 0, 1))
			end)
		end
	end
end
-- The charge that stays in a broken floor: short arcs that jump out of the scar, fewer and weaker, and smoke that will not settle.
local function crackle(cast: any, floor: Vector3, toward: Vector3, reach: number, seconds: number)
	local host = Fx.holder(cast, "Crackle", floor)
	local at = 0.3
	while at < seconds do
		local left = 1.2 - at / seconds
		Kit.after(cast.Trove, at, function()
			local from = floor + Fx.turn(toward, between(-45, 45)) * reach * between(0.1, 0.75)
			local to = from + Fx.turn(toward, between(-130, 130)) * between(1.5, 4.5) * left + UP * between(0.4, 3) * left
			vein(cast, host, 0.34 * left + 0.08, 0.17, 2, 0.35, { { 3, 1.6 * left } }, function() return from, to end)
			sparks(Fx.holder(cast, "CrackleSpark", from, UP), THUNDER, 2, 14, 40)
		end)
		at += between(0.2, 0.42)
	end
	Fx.burst(Fx.holder(cast, "CrackleSmoke", floor + toward * reach * 0.4, (UP + toward * 0.4).Unit, Vector3.new(reach * 0.5, reach * 0.3, 0.2)), 6, { Texture = TEX.Smoke, Color = fade(rgb(58, 66, 82), rgb(30, 34, 42)), LightEmission = 0.05, LightInfluence = 0.6,
		Size = seq({ { 0, reach * 0.12 }, { 1, reach * 0.6 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.5 }, { 0.6, 0.7 }, { 1, 1 } }), Lifetime = range(1.2, 2.2), Speed = range(1, 5), Drag = 1.2, SpreadAngle = Vector2.new(30, 30), RotSpeed = range(-25, 25) })
end
-- Lightning goes through a struck body: storm and sparks leave by the far side, and arcs with corners of their own run over it.
local function riven(cast: any, at: Vector3)
	struck(cast, at, THUNDER)
	if not cast.Bag.Folder or not cast.Entity.Root then return end
	local through = Fx.flatUnit(at - (cast.Bag.From or cast.Entity.Root.Position), -Vector3.zAxis)
	local side = through:Cross(UP)
	heave(cast, { { at + through, through + UP * 0.45 + side * between(-0.5, 0.5), 2.8, 40, 6 } }, STORM, THUNDER, 0.55)
	local host = Fx.holder(cast, "BodyArcs", at)
	for n, wait in { 0.02, 0.2, 0.5, 0.85 } do -- they find the body again after the blow is over
		Kit.after(cast.Trove, wait, function()
			local high, low = at + side * between(-1.6, 1.6) + UP * between(1.4, 3.4), at + side * between(-1.4, 1.4) + through * between(-0.6, 0.6) - UP * between(1.4, 2.7)
			vein(cast, host, 0.34 - n * 0.05, 0.17, 2, 0.5, {}, function() return high, low end)
		end)
	end
end
function Palm.startup(cast: any)
	gather(cast, "ThunderclapPalm", THUNDER)
	lead(cast, 3, THUNDER.Mid, 16, 1.2, 0.35)
	Sfx.play(cast, "PalmSnap")
	-- the charge jumps in from the floor and the air on both sides of the body, each arc nearer and thicker than the last
	local root = cast.Entity.Root
	if not root then return end
	local look = root.CFrame.LookVector
	local side = look:Cross(UP)
	local palm = root.Position + look * 2.2 + side * 0.9 + UP * 0.6
	local h = Fx.holder(cast, "PalmArcs", palm, look)
	for n, a in { { 0, 4.8, -2.8, 0.5 }, { 0, 1.6, 5.2, 1.4 }, { 0.03, -4.4, 1.2, 1 }, { 0.055, 5.6, 1.8, 2 } } do
		Kit.after(cast.Trove, a[1], function()
			vein(cast, h, 0.2 + n * 0.07, 0.085, 2, 0.75, if n < 3 then { { 2, 1.8 } } else {}, function() return palm + side * a[2] + UP * a[3] + look * a[4], palm end)
		end)
	end
	Fx.burst(h, 5, { Texture = TEX.Smoke, Color = fade(THUNDER.Edge, THUNDER.Mid), LightEmission = 0.8, Size = seq({ { 0, 0.8 }, { 1, 3.4 } }), Transparency = seq({ { 0, 1 }, { 0.6, 0.35 }, { 1, 1 } }), Lifetime = range(0.12, 0.2), Speed = range(0, 2), SpreadAngle = Vector2.new(180, 180), RotSpeed = range(-400, 400), ZOffset = 0.5 })
end
function Palm.release(cast: any)
	open(cast, "ThunderclapPalm", 3.4)
end
-- The cone, spot by spot: degrees to the heavy side, how steeply up, size, speed, how many, how late.
local CLAP = { { 6, 14, 5.2, 40, 8 }, { 25, 27, 6.6, 60, 10 }, { 38, 46, 6.6, 74, 10, 0.015 }, { 17, 7, 4.6, 54, 7, 0.02 }, { -13, 42, 4, 46, 5, 0.01 }, { -26, 8, 2.8, 26, 3, 0.03 } }
function Palm.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 8
	local floor = Fx.floor(cast, at)
	local side = forward:Cross(UP) -- the striking hand's side: the blow breaks out that way, clear of the caster's own back
	local palm = Fx.holder(cast, "Clap", at + forward * 4.2 + side * 0.9 + UP * 0.5, forward)
	Sfx.play(cast, "PalmClap")
	local function way(yaw: number, pitch: number): Vector3
		return Fx.turn(forward, -yaw) * math.cos(math.rad(pitch)) + UP * math.sin(math.rad(pitch))
	end
	local spots = {}
	for n, c in CLAP do spots[n] = { palm.Position + way(c[1], c[2]) * between(0.4, 1.8), way(c[1], c[2]), c[3], c[4], c[5], c[6] } end
	heave(cast, spots, STORM, THUNDER, 0.95)
	-- the clap itself: torn splashes of light thrown open the same ways, whole on the first frame
	for n, c in { { 33, 34, 10.5 }, { 12, 10, 7 }, { -20, 40, 4 } } do
		Fx.burst(Fx.holder(cast, "ClapLight", palm.Position, way(c[1], c[2])), 1, { Texture = TEX.Burst, Orientation = ALONG, Rotation = range(-14, 14), Color = fade(THUNDER.Edge, THUNDER.Mid), Squash = NumberSequence.new(0.5), Size = seq({ { 0, c[3] * 0.6 }, { 0.3, c[3] }, { 1, c[3] * 1.2 } }),
			Lifetime = range(0.13 + n * 0.03), Speed = range(16), Transparency = seq({ { 0, 0.3 }, { 0.5, 0.55 }, { 1, 1 } }), ZOffset = 1 })
	end
	-- lightning torn out through it: one great one, a low one down the cone, a scrap on the thin side; then it finds the floor again
	for _, v in { { 0, 0.85, 0.24, 3, 0.3, { { 4, 5.5 }, { 6, 4 } }, 31, 40, 15 }, { 0, 0.5, 0.19, 2, 0.3, { { 3, 3 } }, 15, 3, reach - 3 }, { 0.02, 0.34, 0.15, 2, 0.3, {}, -25, 33, 6 }, { 0.17, 0.4, 0.16, 2, 0.5, { { 3, 3.5 } }, 52, 24, 9 } } :: { any } do
		Kit.after(cast.Trove, v[1], function()
			local from = palm.Position + stray() * 0.5
			local to = from + way(v[7], v[8]) * v[9]
			vein(cast, palm, v[2], v[3], v[4], v[5], v[6], function() return from, to end)
		end)
	end
	-- the floor under it: burnt in a forked scar, heaved up and thrown on down the cone
	local toward = Fx.turn(forward, -14)
	brand(cast, floor + forward * 1.8 + side * 0.5, toward, reach - 1.6, 3)
	for _, s in { { 21, 3.4, 1.1 }, { 27, 5.6, 1.9 }, { 24, 7.5, 0.9 }, { -24, 5.6, 0.8 } } do
		local out = Fx.turn(forward, -s[1] + between(-4, 4))
		slab(cast, floor + out * s[2], out, forward, s[3])
	end
	for n, r in { { 5, 4, 15 }, { 3, 3.2, 21 }, { 2, 5.6, 27 } } do rocks(cast, floor + Fx.turn(forward, n * 24 - 60) * r[2], r[1], r[3], rgb(64, 62, 64), Fx.turn(forward, -25)) end
	dust(cast, floor + forward * 2 + UP * 0.6, toward + UP * 0.25, 13, 5.5, 34)
	dust(cast, floor + forward * 2 + UP * 0.6, Fx.turn(forward, 24) + UP * 0.2, 6, 4, 26)
	crackle(cast, floor + forward * 2, Fx.turn(forward, -14), reach, 2.4) -- the charge stays in the broken floor well after the clap
end
Palm.hit = riven
Shows.ThunderclapPalm = Palm

------------------------------------------------------------------------------------------------------------------------
-- Ember Cataclysm: the floor under each foe splits and heats for the lead the server gives, dragging the embers in to it,
-- then blows open: a low blast to one side, and fire that climbs, twists and leans out of the crater.
------------------------------------------------------------------------------------------------------------------------
local Ember = {}
local EMBER_WARN = 0.6 -- the gap between the server's pillars, so one mark leads each
local EMBER_RADIUS = 5
local PILLAR: { any } = { { 17, 0.2, 2.6, 0.4, 3.4, 9, 30 }, { 12.5, 0.16, 3.6, 2.6, 2.8, 8, 22 }, { 7.5, 0.12, 4, 4.4, 2, 7, 15 } }
function Ember.startup(cast: any)
	gather(cast, "EmberCataclysm", FLAME)
	Sfx.play(cast, "EmberGather")
	local root = cast.Entity.Root
	if not root then return end
	-- fire climbs out of the lifted hand while the floor under the caster cracks with the heat of it
	kindle(cast, 7, 6.4, Fx.flatUnit(root.CFrame.RightVector, Vector3.xAxis) * 0.3 - root.CFrame.LookVector * 0.2, FIRES, FLAME)
	lead(cast, 2, FLAME.Mid, 15, 1.4, 0.3)
	local floor = Fx.floor(cast, root.Position + root.CFrame.LookVector * 1.6)
	local h = Fx.holder(cast, "Underfoot", floor)
	for n, angle in { 35, -80, 160 } do
		split(cast, h, floor + UP * n * 0.005, Fx.turn(Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis), angle + between(-15, 15)), 5.4 - n, 2, cast.Windup + 0.35, FLAME.Edge)
	end
end
local function heat(cast: any, at: Vector3, seconds: number, turn: number)
	local floor = Fx.floor(cast, at)
	local whole = seconds + 0.12
	-- the side it breaks on, heats on, leans to and throws its stones: across the caster's own view, so the lean is seen
	local toward = Fx.turn(if cast.Entity.Root then Fx.flatUnit(cast.Entity.Root.CFrame.RightVector, Vector3.xAxis) else Vector3.xAxis, between(-30, 30) + (if (turn + (cast.Bag.First or 0)) % 2 == 0 then 180 else 0))
	cast.Bag.Heavy[turn] = toward
	Sfx.play(cast, "EmberRumble")
	Kit.after(cast.Trove, seconds - 0.35, function() Fx.glow(cast, Fx.holder(cast, "Firelight", floor + UP * 4), FLAME.Mid, 19, 1.8, 0.35, 0.7) end)
	local h = Fx.holder(cast, "Ground", floor + toward * 0.6, nil, Vector3.new(EMBER_RADIUS * 1.1, 0.1, EMBER_RADIUS * 0.9))
	Fx.mark(h, TEX.Smoke, rgb(16, 11, 10), seq({ { 0, 5 }, { 1, 11 } }), whole, seq({ { 0, 1 }, { 0.3, 0.3 }, { 1, 0.1 } }))
	for n, g in { { 0, 0.4, 9 }, { 74, 2.7, 5 }, { -120, 2.2, 3.4 } } do -- heat showing through in ragged patches, not one disc of it
		Fx.mark(Fx.holder(cast, "Glowing", floor + Fx.turn(toward, g[1]) * g[2] + UP * n * 0.006), TEX.Fire, rgb(255, 120, 60), seq({ { 0, g[3] * 0.4 }, { 1, g[3] } }), whole + 0.4, seq({ { 0, 1 }, { 0.3, 0.35 }, { 0.8, 0 }, { 1, 1 } }), 0.7)
	end
	Fx.mark(h, TEX.Crack, FLAME.Edge, seq({ { 0, 3 }, { 0.5, 8 }, { 1, 10 } }), whole, seq({ { 0, 1 }, { 0.15, 0.25 }, { 0.9, 0 }, { 1, 0.4 } }), 1)
	-- the floor splits from that heart, one long molten seam and short ones, and stays split under the fire
	for n, s in { { 180, 1.05, 3.6 }, { 32, 0.66, 2.6 }, { -62, 0.72, 2.8 } } do
		local way = Fx.turn(toward, s[1] + between(-22, 22))
		Kit.after(cast.Trove, seconds * (n - 1) * 0.12, function() split(cast, h, floor + way * 0.4 + UP * n * 0.004, way, EMBER_RADIUS * s[2], s[3], whole + 1.6, if n % 2 == 0 then FLAME.Mid else FLAME.Edge) end)
	end
	-- fire works up through them, a little and then a lot, and drags embers and air in from every side
	local fires = {}
	for n = 1, 2 do fires[n] = flames(h, 2, FIRES[n][1], FIRES[n][2], 1.6, range(0.2, 0.4), range(1, 4), { ZOffset = FIRES[n][5], EmissionDirection = Enum.NormalId.Top }) end
	local far = Fx.holder(cast, "Drawn", floor + UP * 1.2, nil, Vector3.new(15, 9, 15))
	for _, l in { { TEX.Spark, fade(FLAME.Mid, FLAME.Core), 1, seq({ { 0, 2.4 }, { 1, 0.5 } }), 0.05, 80 }, { TEX.Smoke, ColorSequence.new(FLAME.Body), 0, seq({ { 0, 3.6 }, { 1, 1 } }), 0.5, 16 } } :: { any } do
		Fx.burst(far, 6, { Texture = l[1], Color = l[2], LightEmission = l[3], Size = l[4], Orientation = ALONG, Rotation = range(0), Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			Transparency = seq({ { 0, 1 }, { 0.35, l[5] }, { 1, 0.7 } }), Lifetime = range(0.26, 0.4), Speed = range(15, 23) }).Rate = Fx.count(l[6])
	end
	Fx.drive(cast, seconds, function(k)
		for n, e in fires do e.Rate, e.Size, e.Speed = Fx.count(26) * (0.5 + 1.5 * k), pointed((1.6 + 4 * k * k) * (if n == 1 then 1 else 0.6)), range(1 + 3 * k, 5 + 17 * k * k) end
		if k >= 1 then for _, host in { h, far } do for _, e in host:GetChildren() do if e:IsA("ParticleEmitter") then e.Enabled = false end end end end
	end)
	spent(cast, whole + 0.5, far)
end
function Ember.release(cast: any, _at: Vector3, data: any)
	open(cast, "EmberCataclysm", 7)
	cast.Bag.Heavy, cast.Bag.First = {}, math.random(0, 1)
	for n, p in (if type(data.points) == "table" then data.points else {}) do
		if type(p.x) ~= "number" or type(p.y) ~= "number" or type(p.z) ~= "number" or type(p.at) ~= "number" then continue end
		local ahead = math.clamp(p.at - workspace:GetServerTimeNow(), 0.05, 4)
		local warn = math.min(EMBER_WARN, ahead)
		Kit.after(cast.Trove, ahead - warn, function() heat(cast, Vector3.new(p.x, p.y, p.z), warn, n) end)
	end
end
function Ember.pulse(cast: any, at: Vector3)
	if not cast.Bag.Folder then return end
	local floor = Fx.floor(cast, at)
	local toward: Vector3 = cast.Bag.Heavy and cast.Bag.Heavy[cast.Pulses] or Vector3.xAxis
	Sfx.play(cast, "EmberErupt", 0.85 + cast.Pulses * 0.1)
	blast(cast, floor, toward, 7, 38)
	erupt(cast, floor + toward * 0.6, toward * 0.4, PILLAR)
	-- dust and grit along the floor, most of it one way
	for n, angle in { 0, -115 } do dust(cast, floor + UP * 0.6, Fx.turn(toward, angle + between(-20, 20)) + UP * 0.25, 10 - n * 3, 6.5, 24) end
	-- the crater: black, split, glowing at the bottom, and burning on
	local h = Fx.holder(cast, "Crater", floor + toward * 0.5 + UP * 0.02, nil, Vector3.new(3.4, 0.05, 3.4))
	Fx.mark(h, TEX.Fire, rgb(9, 6, 6), seq({ { 0, 6 }, { 0.04, 10 }, { 1, 10.6 } }), 3.2, seq({ { 0, 0.3 }, { 0.04, 0 }, { 0.75, 0.1 }, { 1, 1 } })):Emit(2)
	Fx.mark(Fx.holder(cast, "Molten", floor + toward * 0.9 + UP * 0.03), TEX.Fire, rgb(255, 104, 44), seq({ { 0, 9 }, { 0.3, 6.5 }, { 1, 3.4 } }), 2.7, seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }), 0.7)
	Fx.mark(Fx.holder(cast, "Molten", floor + Fx.turn(toward, 130) * 1.4 + UP * 0.035), TEX.Crack, FLAME.Edge, seq({ { 0, 8 }, { 0.05, 9.5 }, { 1, 9.5 } }), 2.9, seq({ { 0, 0 }, { 0.55, 0.15 }, { 1, 1 } }), 1)
	burn(cast, floor + toward * 1.1, 5, 4.6, 1.4, FIRES)
	burn(cast, floor + Fx.turn(toward, 140) * 2.4, 2.6, 2.2, 2, { FIRES[1] })
	rocks(cast, floor, 8, 34, rgb(58, 50, 46), toward)
end
function Ember.hit(cast: any, at: Vector3) struck(cast, at, FLAME) end
Shows.EmberCataclysm = Ember

------------------------------------------------------------------------------------------------------------------------
-- Blackflame Surge: one tall wave of black fire with a crimson edge to every tongue, highest and curling over on its heavy
-- side. It breaks on the foes and rolls on to 28 studs, with low fire of uneven lengths either side of it out to 65 degrees.
------------------------------------------------------------------------------------------------------------------------
local Surge = {}
local SURGE_TIME = 0.5
local PITCH, RIM, HEARTH = fade(rgb(32, 10, 17), rgb(13, 4, 9)), fade(rgb(255, 62, 82), rgb(168, 12, 34)), fade(rgb(255, 208, 190), rgb(236, 34, 56))
-- Black tongues; the same in crimson a little larger behind them, which is the lit edge; crimson slivers over them; and a hot heart low down. As FIRES, with the share of the height each reaches.
local BLACKS: { any } = { { PITCH, 0, 1, 46, 0, 1 }, { RIM, 0.65, 1.22, 38, -0.9, 1.12 }, { RIM, 0.6, 0.42, 20, 0.5, 0.9 }, { HEARTH, 0.85, 0.75, 34, 0.8, 0.36 } }
-- The roots of the wave: studs to its heavy side, ahead of its front, height, how wide a foot, lean, width of its tongues, whether it has a heart.
local WAVE: { any } = { { -7.4, 1.6, 3.2, 3.4, 0.2, 3.6, false }, { -4.4, 0.5, 5.6, 3.6, 0.3, 4.8, false }, { -1.3, -0.3, 9, 3.8, 0.4, 6.2, true }, { 1.8, -0.6, 12.6, 3.4, 0.5, 7.2, true }, { 4.6, 0.2, 9.6, 3, 0.85, 6.4, false }, { 7.4, 1.4, 5, 3.6, 0.7, 4.8, false }, { 0.6, 1.9, 4.4, 6, 0.2, 5, true } }
-- The low fire beside it: degrees to the heavy side, height, how wide at full reach, width of its tongues, how far it lags, when it goes out.
local ARMS: { any } = { { 30, 5.6, 10, 4.6, 0, 1 }, { 49, 3.4, 9, 3.4, 0.6, 0.94 }, { 62, 1.8, 5, 2.4, 1.6, 0.78 }, { -28, 3.4, 8, 3.6, 1.2, 0.74 }, { -51, 2.1, 7, 2.6, 3, 0.56 } }
-- What it burns black: share of the reach, to the heavy side, how wide, how high the fire it leaves stands and for how long.
local CHARRED = { { 0.17, 0.4, 7, 2.2, 1.1 }, { 0.33, 2.8, 10, 3.4, 1.9 }, { 0.46, -1.8, 11.5, 2.6, 1.5 }, { 0.65, 3, 10.5, 3.6, 1.7 }, { 0.85, -0.6, 8, 2.4, 1 } }
local function pyre(cast: any, foot: number, w: number, hot: boolean): any
	local p = { Part = Fx.holder(cast, "Pyre", Vector3.zero, nil, Vector3.new(foot, 0.8, 0.1)), Fires = {} :: { any } }
	for n, l in BLACKS do
		if n < 4 or hot then
			p.Fires[n] = flames(p.Part, 0, l[1], l[2], w * l[3], range(0.2, 0.32), range(1), { ZOffset = l[5], LockedToPart = true, SpreadAngle = Vector2.new(8, 8), Brightness = if n == 4 then 1.4 else 1 })
			p.Fires[n].Rate = Fx.count(l[4])
		end
	end
	return p
end
-- Stands it at a spot: which way it burns, the line its foot lies along, how high, and what bends it.
local function stand(p: any, at: Vector3, way: Vector3, across: Vector3, high: number, bent: Vector3)
	local right = (across - way * across:Dot(way)).Unit
	p.Part.CFrame = CFrame.fromMatrix(at, right, right:Cross(way))
	for n, e in p.Fires do e.Speed, e.Acceleration = range(high * BLACKS[n][6] * 1.2, high * BLACKS[n][6] * 3.7), bent * high end
end
local function front(share: number, reach: number): number return 3.5 + (reach - 4.5) * (1 - (1 - share) ^ 2.4) end -- how far the wave has run, and when it gets there
local function met(far: number, reach: number): number return SURGE_TIME * (1 - (1 - math.clamp((far - 3.5) / (reach - 4.5), 0, 0.99)) ^ (1 / 2.4)) end
function Surge.startup(cast: any)
	gather(cast, "BlackflameSurge", ABYSS)
	lead(cast, 7, ABYSS.Mid, 17, 1.1, 0.5)
	Sfx.play(cast, "SurgeGather")
	cast.Bag.Side = if math.random() < 0.5 then -1 else 1
	local root = cast.Entity.Root
	if not root then return end
	-- the wave drawn back first: black fire rears up on the heavy side, and out of the hand, leaning away from where it will go
	local forward = Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis)
	local side, floor = forward:Cross(UP) * cast.Bag.Side, Fx.floor(cast, root.Position)
	kindle(cast, 5, 5, side * 0.6 - forward * 0.4, BLACKS, ABYSS)
	for n, d in { { 3.4, 1.4, 9, 6.4 }, { 6, 2.6, 5.4, 5 }, { -3.6, 2, 3.6, 4 } } do
		local p = pyre(cast, 2.4, d[4], n < 3)
		for _, e in p.Fires do e:Emit(Fx.count(4)); e.Rate *= 1.5 end
		Fx.drive(cast, cast.Windup, function(k)
			stand(p, floor + side * d[1] * (1.3 - 0.3 * k) + forward * d[2], (UP - forward * 0.35 * k + side * 0.15).Unit, side, d[3] * (0.3 + 0.7 * k), side * 3 - forward * 4)
			if k >= 1 or cast.Bag.Released then for _, e in p.Fires do e.Enabled = false end end
		end)
		spent(cast, cast.Windup + 0.35, p.Part)
	end
end
function Surge.release(cast: any) open(cast, "BlackflameSurge", 3.4) end
function Surge.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local heavy = cast.Bag.Side or 1
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 28
	local floor = Fx.floor(cast, at)
	Sfx.play(cast, "SurgeWave")
	local out = Fx.turn(forward, -5 * heavy)
	local side = out:Cross(UP) * heavy
	local roots, out1 = {} :: { any }, {} :: { [number]: boolean }
	for n, w in WAVE do roots[n] = pyre(cast, w[4], w[6], w[7]) end
	for n, a in ARMS do roots[#WAVE + n] = pyre(cast, 1, a[4], false) end
	for _, p in roots do for _, e in p.Fires do e:Emit(Fx.count(4)) end end
	Fx.drive(cast, SURGE_TIME + 0.1, function(k)
		local t = k * (SURGE_TIME + 0.1)
		local share = math.min(1, t / SURGE_TIME)
		local r = front(share, reach)
		local grown = math.min(1, 0.5 + t / 0.14) * (1 - 0.5 * math.clamp((share - 0.35) / 0.65, 0, 1)) -- at its full height as it meets them, then it sinks as it runs out
		for n, w in WAVE do
			if out1[n] then continue end
			stand(roots[n], floor + out * (r + w[2]) + side * (w[1] * (0.6 + 0.4 * grown) + math.sin(t * 21 + n * 2) * 0.5), (UP + side * w[5] + out * 0.2).Unit, side, w[3] * grown, side * (3 + 4 * w[5]) + out * 5 - UP * 2)
			if share > 0.8 + n * 0.03 then out1[n] = true; loose(cast, roots[n].Part, 3, out * 16 + UP * 8) end
		end
		for n, a in ARMS do
			local i = #WAVE + n
			if out1[i] then continue end
			local way = Fx.turn(forward, -a[1] * heavy)
			roots[i].Part.Size = Vector3.new(a[3] * r / 27, 0.6, 0.1)
			stand(roots[i], floor + way * math.max(2, r + 0.6 - a[5]), (UP + way * 0.35 + side * 0.25).Unit, way:Cross(UP), a[2] * math.min(1, 0.4 + t * 5) * (1 - 0.4 * share), way * 5 + side * 3)
			if share >= a[6] then out1[i] = true; loose(cast, roots[i].Part, 2, way * 10 + UP * 6) end
		end
	end)
	Kit.after(cast.Trove, 0.05, function() -- the front tears the floor up as it goes over it
		rocks(cast, floor + out * 7, 7, 32, rgb(44, 38, 42), out)
		dust(cast, floor + out * 6 + UP * 0.4, out + side * 0.4 + UP * 0.35, 9, 6, 44, rgb(70, 60, 64))
	end)
	for n, b in CHARRED do
		Kit.after(cast.Trove, met(reach * b[1], reach) + 0.05, function()
			local spot = floor + out * reach * b[1] + side * b[2] + UP * n * 0.008
			Fx.mark(Fx.holder(cast, "Charred", spot, nil, Vector3.new(b[3] * 0.8, 0.05, b[3] * 0.8)), TEX.Fire, rgb(9, 5, 9), seq({ { 0, b[3] * 0.6 }, { 0.05, b[3] * 0.8 }, { 1, b[3] * 0.85 } }), between(2.3, 2.8), seq({ { 0, 0.4 }, { 0.05, 0 }, { 0.7, 0.05 }, { 1, 1 } })):Emit(2)
			burn(cast, spot, b[3] * 0.5, b[4], b[5], { BLACKS[1], BLACKS[2] }) -- black fire that will not go out
		end)
	end
end
function Surge.hit(cast: any, at: Vector3)
	struck(cast, at, ABYSS)
	local root = cast.Entity.Root
	cast.Bag.Broken = (cast.Bag.Broken or 0) + 1
	if not cast.Bag.Folder or not root or cast.Bag.Broken > 4 then return end
	local through = Fx.flatUnit(at - root.Position, -Vector3.zAxis)
	local side = through:Cross(UP) * (cast.Bag.Side or 1)
	Kit.after(cast.Trove, met((at - root.Position).Magnitude, 28), function() -- the wave breaks on the body: it bursts upward and goes on through
		local foot = Fx.floor(cast, at)
		local up = Fx.holder(cast, "Broken", foot + UP * 0.8, (UP + side * 0.5 + through * 0.25).Unit, Vector3.new(3, 2, 0.1))
		flames(up, 11, PITCH, 0, 7, range(0.24, 0.55), range(12, 66), { Drag = 3.2, SpreadAngle = Vector2.new(34, 34), Acceleration = side * 22 })
		flames(up, 11, RIM, 0.65, 7.6, range(0.22, 0.5), range(14, 74), { Drag = 3.2, SpreadAngle = Vector2.new(38, 38), Acceleration = side * 22, ZOffset = -0.9 })
		flames(up, 7, HEARTH, 0.95, 5.4, range(0.1, 0.26), range(6, 34), { ZOffset = 1.6, SpreadAngle = Vector2.new(56, 56), Brightness = 1.5 })
		sparks(up, ABYSS, 12, 64, 44)
		local far = Fx.holder(cast, "Torn", at + through, (through + UP * 0.3).Unit, Vector3.new(1.6, 3.2, 0.1))
		flames(far, 8, PITCH, 0, 4.4, range(0.25, 0.6), range(10, 42), { Drag = 2.6, SpreadAngle = Vector2.new(20, 20) })
		flames(far, 7, RIM, 0.6, 4.8, range(0.22, 0.5), range(12, 46), { Drag = 2.6, SpreadAngle = Vector2.new(22, 22), ZOffset = -0.6 })
		spent(cast, 0.9, up)
		spent(cast, 0.9, far)
	end)
end
Shows.BlackflameSurge = Surge

------------------------------------------------------------------------------------------------------------------------
-- Grave Tendrils: black tendrils claw up round the caster and dive; the floor bursts along their way, and under the foe
-- (radius 7) a whole brood of them, no two as thick or as tall, tears out of the earth, whips over and winds round the
-- body. They crawl and draw tighter for as long as the server holds it, then slide back down and leave an open grave.
------------------------------------------------------------------------------------------------------------------------
local Grave = {}
local EARTH, BLACK = rgb(44, 34, 32), fade(rgb(84, 50, 52), rgb(34, 22, 26)) -- the second stains the torn fire picture near black
local BLOOD = fade(rgb(255, 88, 104), rgb(140, 22, 36))
type Joint = { Host: Part, X: number, Half: number, Vein: ParticleEmitter? }
-- A tendril is not a solid: it is torn black flesh kept to a line that never stops moving, joint by joint, knotted and
-- thick at the floor and drawn out to nothing. Light shows in some of the joints.
local function tendril(cast: any, count: number, wide: number, long: number): { Joint }
	local out: { Joint } = {}
	for n = 1, count do
		local x = (n - 0.5) / count
		local w, reach = 0.3 + wide * (1 - x) ^ 0.8 * between(0.8, 1.22), long / count
		local h = Fx.holder(cast, "Tendril", cast.Entity.Root.Position - UP * 30, nil, Vector3.new(w * 0.35, w * 0.35, reach * 1.15))
		local across, along = w * 1.45, math.max(w * 2.1, reach * 2.3) -- long enough to run into the next joint, however thin it is
		local size, thin = math.sqrt(across * along), math.min(3, math.log(along / across, 2))
		Fx.burst(h, 6, { Texture = TEX.Fire, Color = fade(rgb(82, 44, 50), rgb(20, 12, 16)), LightEmission = 0, Size = seq({ { 0, size * 0.65 }, { 0.4, size }, { 1, size * 0.65 } }), Squash = NumberSequence.new(thin), Orientation = ALONG, Rotation = range(-9, 9), Transparency = seq({ { 0, 0.4 }, { 0.2, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
			Lifetime = range(0.2, 0.36), Speed = range(1, 5), SpreadAngle = Vector2.new(8, 8), LockedToPart = true }).Rate = Fx.count(if n < count * 0.7 then 34 else 26)
		out[n] = { Host = h, X = x, Half = 0.5 / count, Vein = nil }
		if n % 3 == 2 then
			local vein = Fx.burst(h, 1, { Texture = TEX.Fire, Color = BLOOD, Brightness = 1.6, LightEmission = 0.5, Size = seq({ { 0, w * 0.2 }, { 0.4, w * 0.75 }, { 1, w * 0.3 } }), Squash = NumberSequence.new(1.5), Orientation = ALONG, Rotation = range(-12, 12), Transparency = seq({ { 0, 1 }, { 0.3, 0.1 }, { 1, 1 } }),
				Lifetime = range(0.16, 0.34), Speed = range(2, 9), SpreadAngle = Vector2.new(6, 6), LockedToPart = true, ZOffset = 0.5 })
			vein.Rate = 9
			out[n].Vein = vein
		end
	end
	return out
end
-- Lays it along `place`, x from 0 at its hole to 1 at its tip. `grown` below 1 slides it down its own line, so it comes and goes by its hole, point first.
local function lay(l: { Joint }, grown: number, place: (number) -> Vector3)
	for _, j in l do
		local x = j.X - 1 + grown
		local a, b = place(x - j.Half), place(x + j.Half)
		j.Host.CFrame = CFrame.lookAt(a:Lerp(b, 0.5), b, Vector3.new(0.31, 0.05, 0.95))
	end
end
local function ease(x: number): number x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
type Way = { Hole: Vector3, In: Vector3, Tall: number, Lean: number, Seed: number }
-- Standing: it bends away, sways over toward the body and whips from side to side, more the farther up.
local function reared(w: Way, x: number, t: number): Vector3
	if x <= 0 then return w.Hole + UP * x * w.Tall * 1.5 end
	local side = w.In:Cross(UP)
	return w.Hole + UP * w.Tall * x * (1.55 - 0.6 * x * x) + w.In * w.Tall * (w.Lean * x ^ 2.4 - 0.16 * math.sin(math.pi * x) + 0.09 * x * math.cos(t * 7.3 - x * 8 + w.Seed * 2))
		+ side * w.Tall * (0.13 * x * math.sin(t * 9 - x * 6 + w.Seed) + 0.05 * math.sin(x * 11 + w.Seed))
end
-- Wound round a body standing on `floor`: along the ground to it, then up and round it, the point let free at the end.
local function wound(w: Way, floor: Vector3, turns: number, wide: number, x: number, t: number): Vector3
	if x <= 0 then return w.Hole + UP * x * w.Tall * 1.5 end
	local from = math.atan2(-w.In.Z, -w.In.X) + 0.5 + 0.45 * math.sin(t * 1.9 + w.Seed) -- it keeps crawling round
	local u = math.max(0, x - 0.26) / 0.74
	local a = from + turns * 2 * math.pi * u * (if w.Seed > 3 then 1 else -1)
	local loose = math.max(0, u - 0.7) / 0.3
	local r = wide * (1 + 0.16 * math.sin(t * 5 + u * 9 + w.Seed) + 0.55 * loose * math.sin(t * 4.1 + w.Seed))
	local on = floor + Vector3.new(math.cos(a) * r, 0.8 + u * (1.6 + turns * 2.6) + 0.3 * math.sin(t * 4 - u * 7 + w.Seed) + loose * w.Tall * 0.24 * (1 + 0.35 * math.sin(t * 5 + w.Seed)), math.sin(a) * r)
	if x >= 0.26 then return on end
	local s = x / 0.26
	return w.Hole:Lerp(on, s * s) + UP * 2.2 * math.sin(math.pi * math.min(1, s * 0.9)) * (1 - 0.4 * s)
end
-- Earth torn up out of the floor: long rags of soil and black smoke, red low down in it, and clods that fall back.
local function burst(cast: any, at: Vector3, way: Vector3, tall: number, n: number, bare: boolean?)
	local h = Fx.holder(cast, "GraveBurst", at + way.Unit * tall * 0.22, way.Unit, Vector3.new(0.8 + tall * 0.16, 0.8 + tall * 0.16, tall * 0.4))
	local size = 0.8 + tall * 0.42
	Fx.burst(h, n, { Texture = TEX.Fire, Color = BLACK, LightEmission = 0, Size = seq({ { 0, size * 0.4 }, { 0.25, size }, { 1, size * 1.2 } }), Squash = NumberSequence.new(0.8), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.05 }, { 0.35, 0.15 }, { 1, 1 } }), Lifetime = range(0.3, 0.75), Speed = range(tall * 0.6, tall * 4.2), Drag = 3.4,
		SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0, -14, 0) })
	Fx.burst(h, math.ceil(n * 0.8), { Texture = TEX.Smoke, Color = fade(rgb(48, 34, 34), rgb(16, 11, 13)), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, size * 0.5 }, { 0.3, size * 1.1 }, { 1, size * 1.7 } }), Transparency = seq({ { 0, 0.1 }, { 0.35, 0.3 }, { 1, 1 } }), Lifetime = range(0.45, 0.95), Speed = range(tall * 0.3, tall * 2.4), Drag = 3,
		SpreadAngle = Vector2.new(28, 28), RotSpeed = range(-60, 60), ZOffset = -0.4 })
	if not bare then
		Fx.burst(h, math.ceil(n * 0.7), { Texture = TEX.Fire, Color = BLOOD, Brightness = 1.5, LightEmission = 0.4, Size = seq({ { 0, size * 0.2 }, { 0.3, size * 0.6 }, { 1, size * 0.15 } }), Squash = NumberSequence.new(1.7), Orientation = ALONG, Rotation = range(-10, 10), Transparency = seq({ { 0, 0.05 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = range(0.16, 0.42), Speed = range(tall * 0.5, tall * 4.5), Drag = 3.4,
			SpreadAngle = Vector2.new(18, 18), ZOffset = 0.5 })
		Fx.burst(h, n, { Texture = TEX.Fire, Color = fade(rgb(98, 74, 70), rgb(40, 30, 30)), LightEmission = 0, Size = seq({ { 0, 0.6 + tall * 0.08 }, { 1, 0.4 } }), Transparency = seq({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } }), Lifetime = range(0.5, 1), Speed = range(tall * 1.2, 14 + tall * 3), Drag = 0.6,
			SpreadAngle = Vector2.new(34, 34), RotSpeed = range(-300, 300), Acceleration = Vector3.new(0, -82, 0), ZOffset = 0.6 })
	end
	Kit.after(cast.Trove, 1, function() h:Destroy() end)
end
function Grave.startup(cast: any)
	gather(cast, "GraveTendrils", ABYSS)
	Sfx.play(cast, "GraveStir")
	local root = cast.Entity.Root
	if not root then return end
	local forward, floor = Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis), Fx.floor(cast, root.Position)
	-- the ground opens round them: a great one and a lesser one on the other side
	for n, s in { { 74, 3.6, 8.8, 2.1, 6, 0.3 }, { -58, 3.8, 5.4, 1.3, 4, 0.42 } } do -- degrees, how far off, how tall, how thick, joints, how far it leans
		local out = Fx.turn(forward, s[1])
		local way: Way = { Hole = floor + out * s[2], In = (forward * 0.8 - out).Unit, Tall = s[3], Lean = s[6], Seed = n * 2.3 }
		local claw, long, late = tendril(cast, s[5], s[4], s[3] * 1.2), cast.Windup + 0.6, (n - 1) * 0.03
		Fx.drive(cast, long, function(k)
			local t = k * long
			local fled = if cast.Bag.Dive then os.clock() - cast.Bag.Dive else 0
			lay(claw, math.clamp(0.2 + 0.8 * ((t - late) / 0.2) ^ 0.6, 0, 1) * (1 - ease(fled / 0.09)), function(x) return reared(way, x, t) + forward * math.max(0, x) ^ 2 * s[3] * 0.7 * ease(fled / 0.06) end)
			if k >= 1 or fled > 0.09 then for _, j in claw do j.Host:Destroy() end; table.clear(claw) end
		end)
		burst(cast, way.Hole, UP + out * 0.3, 2 + s[3] * 0.4, 3 + s[5], n > 1)
	end
	split(cast, Fx.holder(cast, "GraveStir", floor), floor + forward, Fx.turn(forward, -14), 5, 2, 1.6, ABYSS.Edge)
end
function Grave.release(cast: any, at: Vector3, data: any)
	open(cast, "GraveTendrils", 4.4)
	cast.Bag.Dive = os.clock()
	local p = if type(data) == "table" and type(data.points) == "table" then data.points[1] else nil
	if not p or type(p.x) ~= "number" or type(p.y) ~= "number" or type(p.z) ~= "number" then return end
	local main = Vector3.new(p.x, p.y, p.z)
	cast.Bag.Main = main
	local from, to = Fx.floor(cast, at), Fx.floor(cast, main)
	local way = to - from
	if way.Magnitude < 7 then return end
	for n, x in { 0.3, 0.58 } do -- the floor heaves over them as they run: not evenly, and faster than a foe can move
		Kit.after(cast.Trove, (n - 1) * 0.016, function() burst(cast, from + way * x + way.Unit:Cross(UP) * between(-1.4, 1.4), UP + way.Unit * between(0.5, 1), ({ 3, 5 })[n], 6, true) end)
	end
end
-- The brood: degrees round from the side the greatest comes up on, how far off its hole is, how tall, how thick, joints, how late, how far it leans in,
-- turns round the body (none: it never takes hold, and stands thrashing behind), how long it stays as a share of the root. The ones that let go early leave the body in sight.
local BROOD = { { 0, 4.8, 16, 2.9, 10, 0, 0.42, 1.3, 1 }, { -118, 3.8, 9, 1.5, 6, 0.04, 0.3, 0.7, 0.55 }, { 62, 5.4, 12.5, 1.6, 6, 0.02, 0.4, 0, 1 }, { 158, 5, 6.5, 1.1, 4, 0.07, 0.2, 0.4, 0.3 } }
function Grave.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local radius = data.range or 7
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Grave", floor)
	local ahead = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local hand = if math.random() < 0.5 then 1 else -1
	local toward = Fx.turn(ahead, hand * between(68, 100)) -- the side the greatest comes up on: across the caster's view, so its bends read
	local side = toward:Cross(UP)
	local hole = floor + toward * BROOD[1][2]
	Sfx.play(cast, "GraveTear")
	Fx.glow(cast, Fx.holder(cast, "GraveLight", hole + UP * 2 - toward), ABYSS.Edge, 16, 1.6, 0.35, 1.8)
	-- the open grave: black earth run together, out to the true edge on one side, with light down in it that dies slowly
	for n, s in { { 0, 0.5, 1.6 }, { 75, 0.42, 1.4 }, { -100, 0.36, 1.5 }, { 170, 0.5, 1.1 } } do
		local size = radius * s[3]
		Fx.mark(Fx.holder(cast, "Soil", floor + Fx.turn(toward, s[1] + between(-15, 15)) * radius * s[2] + UP * n * 0.008), if n < 3 then TEX.Fire else TEX.Smoke, if n < 3 then rgb(34, 22, 22) else rgb(8, 5, 5), seq({ { 0, size * 0.4 }, { 0.05, size }, { 1, size * 1.05 } }), between(3.5, 3.9), seq({ { 0, 0.4 }, { 0.06, 0 }, { 0.8, 0.15 }, { 1, 1 } }))
	end
	for n, s in { { 14, 0.62, 3.4 }, { -52, 0.72, 2.6 }, { 141, 0.85, 1.9 } } do
		local way = Fx.turn(toward, s[1] + between(-14, 14))
		split(cast, h, floor + toward * radius * 0.2 + UP * (0.04 + n * 0.005), way, radius * s[2], s[3], between(3.2, 3.7), if n < 3 then ABYSS.Edge else nil)
	end
	Fx.mark(Fx.holder(cast, "GraveHeat", hole + UP * 0.05), TEX.Fire, rgb(255, 80, 100), seq({ { 0, 2 }, { 0.05, 6.5 }, { 1, 3.4 } }), 2.6, seq({ { 0, 0.1 }, { 0.3, 0.25 }, { 1, 1 } }), 0.4).Brightness = 1.4
	burst(cast, hole, UP + toward * 0.5, 13, 20)
	burst(cast, floor - toward * 2.4 + side * 2.2, UP - toward * 0.5 + side * 0.4, 7, 9)
	burst(cast, floor - side * 3.4, UP - side * 0.9, 5.4, 8, true)
	for _, a in { 18, -64 } do dust(cast, floor + UP * 0.4, Fx.turn(toward, a) + UP * 0.25, 9, 5, radius * 2.7, rgb(96, 78, 72)) end
	rocks(cast, hole, 5, 34, EARTH, toward)
	for n, s in { { 40, 2.2, 1.9 }, { -75, 2.4, 1.2 }, { 170, 1.8, 1.5 }, { 110, 3, 0.7 } } do -- clods heaved out round the hole, and left there
		local out = Fx.turn(toward, s[1] + between(-20, 20))
		local pose = CFrame.lookAt(hole + out * s[2], hole + out * 6) * CFrame.Angles(between(0.2, 0.9), between(-0.6, 0.6), between(-0.6, 0.6))
		Kit.after(cast.Trove, 0.1, function() -- under the smoke, and not before the claws are gone
			local clod = shard("Clod", EARTH:Lerp(rgb(24, 18, 18), math.random()), Vector3.new(s[3] * between(0.8, 1.3), s[3] * between(0.7, 1), s[3] * between(1, 1.5)), cast.Bag.Folder)
			Fx.drive(cast, 3.7, function(k) clod.CFrame = pose - UP * (1.6 * math.max(0, 1 - k * 40) + 1.6 * math.clamp(k * 9 - 8, 0, 1)) end)
		end)
	end
	-- they let go early if the body they hold is gone, and soon if they never caught one
	local hold = if cast.Bag.Hold then cast.Bag.Hold else 0.9
	local kept: () -> boolean = cast.Bag.Grip or function() return true end
	local brood: { any } = {}
	for n, s in BROOD do
		local out = Fx.turn(toward, s[1] * hand + between(-12, 12))
		brood[n] = { Way = { Hole = floor + out * s[2], In = -out, Tall = s[3] * between(0.93, 1.07), Lean = s[7], Seed = n * 1.7 }, L = tendril(cast, s[5], s[4], s[3] * 1.15), Late = s[6], Turns = s[8], Share = s[9] }
	end
	for _, j in brood[1].L do -- soil and black smoke come off the great one as it moves
		if j.X > 0.25 and j.X < 0.45 then Fx.burst(j.Host, 0, { Texture = TEX.Smoke, Color = fade(rgb(38, 24, 27), rgb(14, 9, 11)), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, 0.8 }, { 0.5, 2.6 }, { 1, 3.2 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.35 }, { 1, 1 } }),
			Lifetime = range(0.3, 0.7), Speed = range(0.3, 2), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -4, 0), RotSpeed = range(-50, 50) }).Rate = Fx.count(10) end
	end
	Fx.drive(cast, hold + 0.6, function(k)
		local t = k * (hold + 0.6)
		if not kept() then hold = math.min(hold, t) end
		-- they draw tight in three pulls, and never stop crawling round it
		local tight = 2.7 - 0.6 * ease((t - 0.72) / 0.1) - 0.3 * ease((t - 1.3) / 0.09) - 0.2 * ease((t - 1.8) / 0.09)
		for _, b in brood do
			local mine = t - b.Late
			local back = ease((t - hold * b.Share) / 0.45)
			lay(b.L, (1 - (1 - math.clamp(mine / 0.11, 0, 1)) ^ 3) * (1 - back), function(x)
				local over = if b.Turns == 0 then 0 else ease((mine - 0.2 - 0.14 * math.max(0, x)) / 0.17) -- the foot goes first and the point comes after, like a whip
				return reared(b.Way, x, t):Lerp(wound(b.Way, floor, b.Turns, tight, x, t), over)
			end)
		end
		if k >= 1 then for _, b in brood do for _, j in b.L do j.Host:Destroy() end end end
	end)
	for _, pulls in { 0.3, 0.74, 1.32, 1.82 } do -- the lash lands, then each pull wrings red and black out of whatever they hold
		if pulls > hold then continue end
		Kit.after(cast.Trove, pulls, function()
			if not kept() then return end
			for _, b in brood do for _, j in b.L do if j.Vein then j.Vein:Emit(3) end end end
			burst(cast, floor + UP * 1.6, UP * 0.8 + Fx.turn(toward, between(-70, 70)), if pulls < 0.5 then 5.6 else 4.2, 6)
		end)
	end
	Kit.after(cast.Trove, hold + 0.1, function() -- the holes fall in behind them
		burst(cast, hole, UP - toward * 0.3, 3.6, 6, true)
		dust(cast, hole + UP * 0.3, UP + side * 0.6, 6, 4, 9, EARTH)
	end)
end
-- Those the brood does not take get a lesser one each, up beside them and round; past two of them, only the blow.
function Grave.hit(cast: any, at: Vector3, data: any, state: any)
	struck(cast, at, ABYSS)
	if not cast.Bag.Folder then return end
	local hold = math.clamp(tonumber(data.root) or 2, 0.3, 3)
	-- The cue names no target, so the tendril finds whose body it is and lets go if they fall. A great body is struck on its skin, far from its
	-- root, so each is asked how deep inside its own reach the blow lies: a man at Skarn's feet is still himself.
	local victim: any, nearest, reach = nil, 1, 0
	for _, e in state.Entities do
		if e.Id == cast.Entity.Id or not e.Root then continue end
		local half = math.max(3, e.Model:GetExtentsSize().Magnitude / 2)
		local deep = (e.Root.Position - at).Magnitude / half
		if deep < nearest then victim, nearest, reach = e, deep, half end
	end
	local function held(): boolean return not victim or (victim.Root ~= nil and victim.Root.Parent ~= nil and not Kit.fallen(state, victim)) end
	if cast.Bag.Main and (cast.Bag.Main - at).Magnitude < math.max(2.5, reach * 0.5) then cast.Bag.Hold, cast.Bag.Grip = hold, held; return end
	cast.Bag.Others = (cast.Bag.Others or 0) + 1
	if cast.Bag.Others > 2 then return end
	local floor, out = Fx.floor(cast, at), Fx.turn(Vector3.xAxis, between(0, 360))
	local way: Way = { Hole = floor + out * 3, In = -out, Tall = 8.5, Lean = 0.3, Seed = between(1, 5) }
	local l = tendril(cast, 6, 1.5, 9.5)
	burst(cast, way.Hole, UP + out * 0.3, 5, 6)
	Fx.drive(cast, hold + 0.5, function(k)
		local t = k * (hold + 0.5)
		if not held() then hold = math.min(hold, t) end
		lay(l, (1 - (1 - math.clamp((t - 0.05) / 0.13, 0, 1)) ^ 2) * (1 - ease((t - hold) / 0.42)), function(x)
			return reared(way, x, t):Lerp(wound(way, floor, 1.1, 2.3 - 0.7 * ease((t - 0.5) / 0.15), x, t), ease((t - 0.26 - 0.14 * math.max(0, x)) / 0.18))
		end)
		if k >= 1 then for _, j in l do j.Host:Destroy() end end
	end)
end
Shows.GraveTendrils = Grave

------------------------------------------------------------------------------------------------------------------------
-- Fissure Slam: the lifted fire is slammed down and the floor tears open from it along the cast's own line (40 studs, 5 to
-- each side) in one crooked burning split. Where it meets the first foe, or half way, it blows wide open to one side.
------------------------------------------------------------------------------------------------------------------------
local Fissure = {}
local FISSURE_TIME = 0.15 -- the tear runs the line in this
-- All along the line as shares of its length, and across it in studs to the heavy side. The tear's corners, with its width:
local TEAR: { any } = { { 0.05, 0, 2 }, { 0.13, 2.4, 3 }, { 0.23, -1.9, 3.4 }, { 0.35, 2.9, 4.6 }, { 0.46, -0.8, 6.4 }, { 0.6, 2.6, 5 }, { 0.72, -2, 3.8 }, { 0.87, 1.5, 2.8 }, { 1, -0.6, 1.4 } }
-- slabs, with their size; and splits that run off to the true 5 studs, with their angle and width:
local HEAVED = { { 0.09, 2, 1.3 }, { 0.12, -1.8, 0.8 }, { 0.2, 2.9, 1.7 }, { 0.3, -2.6, 0.9 }, { 0.38, 3.9, 2.2 }, { 0.45, 3.2, 4.2 }, { 0.5, 4.4, 2.6 }, { 0.53, -2.6, 1.3 }, { 0.66, 3.4, 1.8 }, { 0.82, 2.6, 1.4 } }
local OFFSHOOTS = { { 0.13, 58, 3 }, { 0.35, 44, 4 }, { 0.46, -58, 4 }, { 0.72, -40, 3 } }
-- where it goes on burning: share, how wide, how high, how long
local BURNING = { { 0.1, 2.6, 2, 1.1 }, { 0.24, 3.4, 2.6, 1.7 }, { 0.37, 3, 2, 1.3 }, { 0.63, 3.6, 2.6, 1.5 }, { 0.85, 2.4, 1.8, 0.9 } }
local GULLY: { any } = { { 15, 0.2, 3.4, 0.2, 2.6, 9, 30 }, { 10.5, 0.16, 4.2, 2.4, -2.2, 8, 22 }, { 7, 0.12, 4.6, 4.3, 1.8, 7, 16 } }
function Fissure.startup(cast: any)
	gather(cast, "FissureSlam", FLAME)
	brace(cast, FLAME)
	Sfx.play(cast, "FissureLift")
	lead(cast, 3, FLAME.Mid, 15, 1.4, 0.3)
	-- fire hauled up over the caster's head out of the lifted hand, for the hand to bring down
	local root = cast.Entity.Root
	if root then kindle(cast, 9.5, 7.5, Fx.flatUnit(root.CFrame.RightVector, Vector3.xAxis) * 0.25 - root.CFrame.LookVector * 0.3, FIRES, FLAME) end
end
function Fissure.release(cast: any, at: Vector3, data: any)
	open(cast, "FissureSlam", 3.6)
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = if typeof(data.destination) == "Vector3" then math.min(40, (data.destination - at).Magnitude) else 40
	local side = forward:Cross(UP)
	Sfx.play(cast, "FissureSplit")
	Fx.glow(cast, Fx.holder(cast, "Firelight", at + forward * reach * 0.45), FLAME.Mid, 22, 1.8, 0.35, 0.9)
	local heavy = if math.random() < 0.5 then -1 else 1 -- the side the floor is thrown up on
	local function on(share: number, off: number): Vector3 return Fx.floor(cast, at + forward * reach * share + side * heavy * off) end
	local function reached(share: number, fn: () -> ()) Kit.after(cast.Trove, share * FISSURE_TIME, fn) end
	-- the slam: fire and grit blown out low from under the hand
	local slam = on(0.075, 0.5)
	blast(cast, slam, (side * heavy + forward).Unit, 5.6, 34)
	dust(cast, slam + UP * 0.4, side * heavy + UP * 0.5 + forward * 0.4, 9, 6, 26)
	Fx.mark(Fx.holder(cast, "Scorch", slam), TEX.Fire, rgb(9, 6, 6), seq({ { 0, 5 }, { 0.04, 7.5 }, { 1, 8 } }), 3, seq({ { 0, 0.3 }, { 0.04, 0.05 }, { 0.75, 0.15 }, { 1, 1 } })):Emit(1)
	-- the tear: one black gash from corner to corner, molten along the bottom, with a torn bright thread in it that cools last
	local seam = Fx.holder(cast, "Seam", Fx.floor(cast, at), forward)
	local corners = {}
	for i, c in TEAR do corners[i] = on(c[1], c[2]) end
	for i = 1, #TEAR - 1 do
		local a, z = TEAR[i], TEAR[i + 1]
		reached(a[1], function()
			local from, to = corners[i], corners[i + 1]
			local way, long = Fx.flatUnit(to - from, forward), (to - from).Magnitude
			for n, l in { { TEX.Fire, rgb(6, 4, 4), 3, 0, 1.5, 0.3, 4 }, { TEX.Smoke, rgb(222, 74, 26), 2.5, 0.75, 0.8, 0.24, 1.6 }, { TEX.Bolt[math.random(3)], rgb(255, 196, 120), 2.8, 1, 0.75, 0.04, 2.2 } } :: { any } do
				local s = Fx.strip(seam, "Seam", l[1], ColorSequence.new(l[2]), { FaceCamera = false, LightEmission = l[4], ZOffset = n * 0.05 })
				local most = if n == 3 then long * 0.42 else 99 -- wider than this the torn picture is a letter Z
				Fx.drive(cast, l[3], function(k)
					local run = math.min(1, 0.2 + k * l[3] / (FISSURE_TIME * (z[1] - a[1])))
					Fx.bend(s, from - way * long * l[6] + UP * n * 0.02, from:Lerp(to, run) + way * long * l[6] + UP * n * 0.02, way, way, UP, 0)
					s.Beam.Width0, s.Beam.Width1 = math.min(most, a[3] * l[5]), math.min(most, z[3] * l[5])
					Fx.show(s, (if n == 2 then 0.8 else 1) * (1 - k ^ l[7]))
				end)
			end
		end)
	end
	-- fire runs along it, in one piece, out of the whole length of it
	local runner = Fx.holder(cast, "Runner", corners[1], nil, Vector3.new(1.4, 0.2, 1.4))
	local fires = {}
	for n, l in FIRES do
		fires[n] = flames(runner, 2, l[1], l[2], 4.2 * l[3], range(0.3, 0.62), range(4, 20), { ZOffset = l[5], EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20), Drag = 2, Acceleration = side * heavy * 12 })
		fires[n].Rate = Fx.count(l[4] * 6)
	end
	Fx.drive(cast, FISSURE_TIME, function(k)
		for i = 1, #TEAR - 1 do
			if k >= TEAR[i][1] then runner.Position = corners[i]:Lerp(corners[i + 1], math.min(1, (k - TEAR[i][1]) / (TEAR[i + 1][1] - TEAR[i][1]))) end
		end
		if k >= 1 then for _, e in fires do e.Enabled = false end end
	end)
	spent(cast, 1, runner)
	for _, o in OFFSHOOTS do
		reached(o[1], function() split(cast, seam, on(o[1], 0) + UP * 0.05, Fx.turn(forward, -o[2] * heavy), 5 / math.sin(math.rad(math.abs(o[2]))), o[3], between(2.2, 2.8), FLAME.Edge) end)
	end
	for _, s in HEAVED do
		reached(s[1], function() slab(cast, on(s[1], s[2]), side * heavy * math.sign(s[2]), forward, s[3] * between(0.9, 1.15)) end)
	end
	for _, b in BURNING do
		reached(b[1] + 0.8, function() burn(cast, on(b[1], 0.6), b[2], b[3], b[4], { FIRES[1], FIRES[3] }) end)
	end
	-- and the one place it blows wide open, leaning the way the slabs are thrown
	reached(0.45, function()
		local far = if cast.Bag.Met then math.clamp((cast.Bag.Met - at):Dot(forward) / reach, 0.1, 0.95) else 0.45
		local foot = on(far, 1)
		local toward = (side * heavy + forward * 0.35).Unit
		blast(cast, foot, toward, 7.6, 42)
		erupt(cast, foot, toward * 0.62, GULLY)
		rocks(cast, foot, 11, 38, rgb(58, 50, 46), side * heavy)
		dust(cast, foot + UP * 0.5, toward + UP * 0.6, 12, 9, 36)
		Fx.mark(Fx.holder(cast, "Scorch", foot + UP * 0.02, nil, Vector3.new(3, 0.05, 3)), TEX.Fire, rgb(9, 6, 6), seq({ { 0, 7 }, { 0.04, 10.5 }, { 1, 11 } }), 2.9, seq({ { 0, 0.3 }, { 0.04, 0 }, { 0.75, 0.1 }, { 1, 1 } })):Emit(2)
		Fx.mark(Fx.holder(cast, "Molten", foot + UP * 0.03), TEX.Fire, rgb(255, 104, 44), seq({ { 0, 9 }, { 0.3, 6 }, { 1, 3 } }), 2.5, seq({ { 0, 0 }, { 0.5, 0.25 }, { 1, 1 } }), 0.7)
		burn(cast, foot, 5, 4, 1.4, FIRES)
	end)
end
function Fissure.hit(cast: any, at: Vector3)
	cast.Bag.Met = cast.Bag.Met or at
	struck(cast, at, FLAME)
end
Shows.FissureSlam = Fissure

------------------------------------------------------------------------------------------------------------------------
-- Abbot's Dirge: the ghost of the great bell is a churning mass of soot with red light inside it, heavy and hanging low on
-- the left. Five times it swells, sags and throws itself down on whoever it has caught; soot rolls out over the floor to
-- the true 14 studs and the floor burns black. Between the blows a cord of smoke holds on to them and draws their breath up.
------------------------------------------------------------------------------------------------------------------------
local Dirge = {}
-- The bell, lobe by lobe: aside (right is more), up and ahead of its heart, how far it strays, how big. The last is how much of the way down it goes with a blow.
local LOBES = { { -3, -0.2, 0.4, 1.4, 6.2, 0.4 }, { 0.5, 2, -0.4, 1, 4.8, 0.08 }, { 3.1, 0.9, 0.8, 1.2, 3.4, 0.14 }, { -0.8, -2, 0, 1, 4.6, 0.62 }, { -5.4, -2.6, -0.4, 1.3, 2.9, 0.26 } }
local LIT = { 0.8, 0, 0.42, 0.62, 0.34 } -- how big the light in each is: one great wound, the rest slivers
local TOLLS, TOLL_GAP = 5, 0.75 -- the server's count and gap, so the swell comes before the blow
-- The torn fire picture stained near black, and the same with only its red left.
local TORN, LIVE = fade(rgb(92, 44, 56), rgb(40, 22, 30)), fade(rgb(255, 96, 120), rgb(150, 24, 40))
local SOOT = fade(rgb(30, 15, 21), rgb(12, 7, 10))
local function bell(cast: any, at: Vector3)
	local root = cast.Entity.Root
	local forward = if root then Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis) else -Vector3.zAxis
	local side = forward:Cross(UP)
	cast.Bag.Heart = Fx.floor(cast, at) + UP * 10.8 + forward * 4
	if cast.Bag.Lobes then return end
	local lobes: { any } = {}
	for n, l in LOBES do
		local size = l[5]
		local h = Fx.holder(cast, "BellSmoke", cast.Bag.Heart, -UP, Vector3.new(size * (0.5 + 0.12 * n), size * 0.3, size * 0.35)) -- wide and flat, so no lobe is a ball
		local soot = Fx.burst(h, 3, { Texture = TEX.Smoke, Color = SOOT, LightEmission = 0, Size = seq({ { 0, size * 0.4 }, { 0.4, size * 1.05 }, { 1, size * 1.35 } }), Transparency = seq({ { 0, 1 }, { 0.12, 0.1 }, { 0.6, 0.3 }, { 1, 1 } }),
			Lifetime = range(0.6, 1.2), Speed = range(0.5, 3), SpreadAngle = Vector2.new(180, 180), RotSpeed = range(-70, 70), ZOffset = -0.3 })
		soot.Rate = Fx.count(14)
		local torn = Fx.burst(h, 2, { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, size * 0.3 }, { 0.4, size * 0.8 }, { 1, size } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.05 }, { 0.6, 0.3 }, { 1, 1 } }),
			Lifetime = range(0.45, 0.9), Speed = range(1, 5), SpreadAngle = Vector2.new(120, 120), RotSpeed = range(-110, 110) })
		torn.Rate = Fx.count(11)
		local list = { soot, torn }
		if n ~= 2 then -- the light shows through low down, and rags of soot hang out of the mouth
			local live = Fx.burst(h, 1, { Texture = TEX.Fire, Color = LIVE, Brightness = 1.4, LightEmission = 0.4, Size = seq({ { 0, size * LIT[n] * 0.4 }, { 0.4, size * LIT[n] }, { 1, size * LIT[n] * 0.5 } }), Squash = NumberSequence.new(1.2), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 1 }, { 0.2, 0.1 }, { 0.6, 0.35 }, { 1, 1 } }),
				Lifetime = range(0.25, 0.55), Speed = range(4, 15), Drag = 1.5, SpreadAngle = Vector2.new(42, 42), ZOffset = 0.7 })
			live.Rate = Fx.count(if n == 1 then 10 else 6)
			local rag = Fx.burst(h, 0, { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, size * 0.25 }, { 0.4, size * 0.62 }, { 1, size * 0.15 } }), Squash = NumberSequence.new(1.4), Orientation = ALONG, Rotation = range(-25, 25), Transparency = seq({ { 0, 1 }, { 0.2, 0.15 }, { 1, 1 } }),
				Lifetime = range(0.3, 0.7), Speed = range(8, 22), Drag = 1.5, SpreadAngle = Vector2.new(20, 20) })
			rag.Rate = Fx.count(9)
			table.insert(list, live); table.insert(list, rag)
		end
		lobes[n] = { Host = h, Emitters = list }
	end
	cast.Bag.Lobes = lobes
	-- two cords, each three lengths of smoke with red breath running up inside: thick at the bell, thin at the one it holds
	local cords: { any } = {}
	for c = 1, 2 do
		local cord = {}
		for i, w in { 1.7, 2.3, 3.3 } do
			local h = Fx.holder(cast, "BellCord", cast.Bag.Heart, UP, Vector3.new(w * 0.35, w * 0.35, 3.4))
			local smoke = Fx.burst(h, 0, { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, w * 0.5 }, { 0.4, w * 1.5 }, { 1, w } }), Squash = NumberSequence.new(1.1), Orientation = ALONG, Rotation = range(-14, 14), Transparency = seq({ { 0, 0.6 }, { 0.25, 0.1 }, { 0.7, 0.25 }, { 1, 1 } }), Lifetime = range(0.22, 0.42), Speed = range(4, 14), SpreadAngle = Vector2.new(9, 9) })
			local breath = Fx.burst(h, 0, { Texture = TEX.Fire, Color = LIVE, Brightness = 1.7, LightEmission = 0.5, Size = seq({ { 0, w * 0.2 }, { 0.4, w * 0.75 }, { 1, w * 0.2 } }), Squash = NumberSequence.new(2), Orientation = ALONG, Rotation = range(-6, 6), Transparency = seq({ { 0, 1 }, { 0.25, 0.1 }, { 1, 1 } }), Lifetime = range(0.18, 0.36), Speed = range(12, 30), SpreadAngle = Vector2.new(5, 5), ZOffset = 0.6 })
			cord[i] = { Host = h, Smoke = smoke, Breath = breath }
		end
		cords[c] = cord
	end
	local life = cast.Windup + 5 -- to the last toll, however long the wind-up was
	Fx.drive(cast, life, function(k)
		local t = k * life
		local since: number = os.clock() - (cast.Bag.Toll or os.clock() - 0.5)
		local fill = math.clamp((since - 0.32) / 0.36, 0, 1)
		local wide = 0.92 + 0.42 * fill * fill - 0.3 * math.exp(-since * 9)
		local sag = math.clamp((since - 0.58) / 0.16, 0, 1)
		local drop = math.exp(-since * 4) * math.min(1, since / 0.04) + 0.22 * sag * sag -- it leans down just before, throws itself on them with the blow and is hauled back up
		local reach: Vector3 = (cast.Bag.Land or cast.Bag.Heart - UP * 8) - cast.Bag.Heart
		for n, l in LOBES do
			local stray = Vector3.new(math.sin(t * 2.6 + n * 2.1), 0.6 * math.sin(t * 3.4 + n), math.cos(t * 2.1 + n * 1.3)) * l[4]
			lobes[n].Host.CFrame = CFrame.lookAt(Vector3.zero, -UP, forward) + cast.Bag.Heart + (side * l[1] + UP * l[2] + forward * l[3]) * wide * math.min(1, 0.45 + t * 1.6) + stray + reach * drop * l[6]
		end
		local mouth: Vector3 = lobes[4].Host.Position - UP
		for c, cord in cords do
			local to: Vector3? = if cast.Bag.Held and cast.Pulses < TOLLS then cast.Bag.Held[c] else nil
			for i, s in cord do
				s.Smoke.Rate, s.Breath.Rate = if to then Fx.count(20) else 0, if to then Fx.count(9 + 14 * fill) else 0
				if to then
					local function on(x: number): Vector3 return to:Lerp(mouth, x) + (side * math.sin(t * 4.2 + x * 4 + c * 2.6) + forward * math.cos(t * 3.1 + x * 5 + c)) * 1.5 * math.sin(math.pi * x) - UP * math.sin(math.pi * x) * 0.9 end
					s.Host.CFrame = CFrame.lookAt(on((i - 0.5) / 3), on((i - 0.4) / 3), forward)
				end
			end
		end
	end)
end
-- The breath before a blow: every lobe fills at once and the light in it climbs.
local function swell(cast: any)
	for n, lobe in cast.Bag.Lobes or {} do
		for i, e in lobe.Emitters do e:Emit(Fx.count(if i == 3 then 4 elseif n < 4 then 3 else 2)) end
	end
	local lamp = Fx.holder(cast, "BellLight", cast.Bag.Heart - UP * 3)
	Fx.glow(cast, lamp, ABYSS.Edge, 20, 1.3, 0.35, 0.35)
	Kit.after(cast.Trove, 0.75, function() lamp:Destroy() end)
end
function Dirge.startup(cast: any)
	gather(cast, "AbbotDirge", ABYSS)
	Sfx.play(cast, "DirgeHush")
	local root = cast.Entity.Root
	if not root then return end
	bell(cast, root.Position)
	swell(cast)
	-- soot dragged up off the floor and out of the caster into it
	for n, angle in { 70, -35, 160 } do
		local out = Fx.turn(Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis), angle)
		Fx.burst(Fx.holder(cast, "BellDraw", Fx.floor(cast, root.Position) + out * (1.5 + n) + UP * n, (UP - out * 0.2).Unit, Vector3.new(1.5, 1.5, 3)), 7 - n, { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, 0.8 }, { 0.5, 2.8 }, { 1, 1.4 } }), Squash = NumberSequence.new(0.8), Orientation = ALONG, Rotation = range(0),
			Transparency = seq({ { 0, 0.5 }, { 0.3, 0.15 }, { 1, 1 } }), Lifetime = range(0.25, 0.45), Speed = range(12, 30), SpreadAngle = Vector2.new(12, 12) })
	end
end
function Dirge.release(cast: any, at: Vector3)
	local folder = open(cast, "AbbotDirge", 5.6)
	bell(cast, at)
	local floor = Fx.floor(cast, at)
	for n = 1, 2 do -- the dark under it: patches run together, thrown to one side, never a disc
		local size = between(9, 14)
		Fx.mark(Fx.holder(cast, "BellShade", floor + Fx.turn(Vector3.xAxis, n * 150 + between(-30, 30)) * between(1, 5) + UP * n * 0.01), TEX.Smoke, rgb(6, 4, 5), seq({ { 0, 5 }, { 0.1, size }, { 1, size * 1.1 } }), 4.4, seq({ { 0, 1 }, { 0.1, 0.3 }, { 0.8, 0.45 }, { 1, 1 } }))
	end
	return folder
end
function Dirge.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder or not cast.Bag.Heart then return end
	local reach = data.range or 14
	local floor = Fx.floor(cast, at)
	cast.Bag.Toll = os.clock()
	Sfx.play(cast, "DirgeToll", 1 - cast.Pulses * 0.06)
	-- it strikes toward those it caught (their hits come just before this cue), or each time at another side of an empty floor
	local caught: { Vector3 } = cast.Bag.Caught or {}
	cast.Bag.Caught = nil
	local toward, far = Fx.turn(Vector3.xAxis, cast.Pulses * 137 + between(-30, 30)), reach * 0.5
	if #caught > 0 then
		local prey = caught[(cast.Pulses - 1) % #caught + 1] - at -- another of them each toll
		toward, far = Fx.flatUnit(prey, toward), math.clamp(Vector3.new(prey.X, 0, prey.Z).Magnitude, 3, reach - 1)
	end
	local function host(name: string, where: Vector3, way: Vector3, life: number, size: Vector3?): Part
		local p = Fx.holder(cast, name, where, way, size)
		Kit.after(cast.Trove, life, function() p:Destroy() end) -- so five tolls never pile up
		return p
	end
	-- the limb: out of the bell's heavy side, over, and down hard onto them, thick at the shoulder and torn at the end
	local mouth = cast.Bag.Heart - UP * 2.2
	local land = floor + toward * far
	cast.Bag.Land = land + UP * 2
	cast.Bag.Held = if #caught > 0 then { caught[1], caught[2] } else { land + UP * 2 }
	local elbow = mouth:Lerp(land, 0.55) + UP * between(2.2, 3.4) + toward:Cross(UP) * between(-2.5, 2.5)
	for n, s in { { 0.1, 6.6, 7 }, { 0.36, 6, 8 }, { 0.62, 4.8, 7 }, { 0.9, 4.2, 8 } } do -- share of the way, how thick, how much
		local x = s[1]
		local where = mouth:Lerp(elbow, x):Lerp(elbow:Lerp(land, x), x)
		local way = (elbow:Lerp(land, x) - mouth:Lerp(elbow, x)).Unit
		local h = host("BellLimb", where, way, 0.74, Vector3.new(s[2] * 0.3, s[2] * 0.3, 3))
		Fx.burst(h, s[3], { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, s[2] * 0.5 }, { 0.25, s[2] }, { 1, s[2] * 1.1 } }), Squash = NumberSequence.new(0.5), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.1 }, { 0.4, 0.15 }, { 1, 1 } }),
			Lifetime = range(0.22, 0.5), Speed = range(12, 44), Drag = 5, SpreadAngle = Vector2.new(10, 10) })
		Fx.burst(h, s[3], { Texture = TEX.Smoke, Color = SOOT, LightEmission = 0, Size = seq({ { 0, s[2] * 0.6 }, { 0.3, s[2] * 1.2 }, { 1, s[2] * 1.6 } }), Transparency = seq({ { 0, 0.15 }, { 0.35, 0.2 }, { 1, 1 } }),
			Lifetime = range(0.35, 0.75), Speed = range(6, 32), Drag = 5, SpreadAngle = Vector2.new(16, 16), RotSpeed = range(-90, 90), ZOffset = -0.4 })
		Fx.burst(h, 3 + n, { Texture = TEX.Fire, Color = LIVE, Brightness = 1.9, LightEmission = 0.5, Size = seq({ { 0, s[2] * 0.2 }, { 0.3, s[2] * between(0.35, 0.8) }, { 1, 0.3 } }), Squash = NumberSequence.new(1.7), Orientation = ALONG, Rotation = range(-15, 15), Transparency = seq({ { 0, 0.05 }, { 0.5, 0.2 }, { 1, 1 } }),
			Lifetime = range(0.16, 0.34), Speed = range(20, 56), Drag = 5, SpreadAngle = Vector2.new(7, 7), ZOffset = 0.8 })
	end
	-- where it lands: soot and embers thrown up and on, and a burn that glows and goes out
	local splash = host("BellFall", land + UP * 0.6, (toward + UP * 0.9).Unit, 1, Vector3.new(2.6, 1, 1))
	Fx.burst(splash, 9, { Texture = TEX.Smoke, Color = SOOT, LightEmission = 0, Size = seq({ { 0, 1.6 }, { 0.4, 4.2 }, { 1, 6 } }), Transparency = seq({ { 0, 0.1 }, { 0.4, 0.35 }, { 1, 1 } }), Lifetime = range(0.4, 1), Speed = range(6, 36), Drag = 4, SpreadAngle = Vector2.new(56, 36), RotSpeed = range(-80, 80) })
	rocks(cast, land, 3, 25, rgb(52, 42, 44), toward)
	Fx.burst(splash, 12, { Texture = TEX.Fire, Color = LIVE, Brightness = 2, LightEmission = 0.5, Size = seq({ { 0, 1.6 }, { 0.3, 4.6 }, { 1, 0.8 } }), Squash = NumberSequence.new(1.3), Orientation = ALONG, Rotation = range(-12, 12), Transparency = seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = range(0.16, 0.42), Speed = range(8, 44), Drag = 4, SpreadAngle = Vector2.new(58, 44), ZOffset = 0.6 })
	Fx.burst(splash, 10, { Texture = TEX.Spark, Color = fade(ABYSS.Edge, ABYSS.Mid), Size = seq({ { 0, 1.1 }, { 1, 0.15 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.3, 0.75), Speed = range(12, 44), Drag = 1.5, SpreadAngle = Vector2.new(50, 40), Acceleration = Vector3.new(0, -44, 0) })
	-- the floor stays burnt and split to the end, blow on blow
	local burn = host("BellBurn", land + Fx.turn(toward, between(-90, 90)) * between(0.4, 1.8) + UP * cast.Pulses * 0.008, UP, 5.4 - (cast.Pulses - 1) * TOLL_GAP)
	Fx.mark(burn, TEX.Fire, rgb(26, 14, 18), seq({ { 0, 3 }, { 0.03, 9 }, { 1, 9.6 } }), 5.3 - (cast.Pulses - 1) * TOLL_GAP, seq({ { 0, 0.2 }, { 0.05, 0 }, { 0.75, 0.15 }, { 1, 1 } }))
	split(cast, burn, land + UP * (0.03 + cast.Pulses * 0.008), Fx.turn(toward, between(-150, 150)), between(4, 6.5), between(1.8, 2.8), 5.3 - (cast.Pulses - 1) * TOLL_GAP, ABYSS.Edge)
	Fx.mark(host("BellHeat", land + UP * 0.07, UP, 1.15), TEX.Fire, rgb(255, 80, 100), seq({ { 0, 2 }, { 0.1, 6 }, { 1, 3.6 } }), 1.1, seq({ { 0, 0.1 }, { 0.3, 0.3 }, { 1, 1 } }), 0.5).Brightness = 1.7
	-- the toll itself, rolling out low to the true edge, thick where it struck and nearly nothing behind
	for _, s in { { 12, 15, 1, 5.8 }, { -40, 11, 0.96, 4.8 }, { 74, 9, 0.88, 5.2 }, { -114, 6, 0.86, 3.6 }, { 152, 5, 0.9, 3 } } do -- degrees, how much, share of the reach, how big
		local out = Fx.turn(toward, s[1] + between(-10, 10))
		local h = host("Toll", floor + out * 3 + UP * 0.8, out, 0.95, Vector3.new(3, 0.4, 4))
		local quick = (reach - 3.4 - s[4] * 0.5) * s[3] * 2.9 -- what drag 4 lets it cover before it dies
		Fx.burst(h, s[2], { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, 1 }, { 0.5, s[4] * 0.8 }, { 1, s[4] } }), Transparency = seq({ { 0, 0.4 }, { 0.2, 0.1 }, { 0.6, 0.4 }, { 1, 1 } }),
			Squash = NumberSequence.new(0.9), Orientation = ALONG, Rotation = range(-10, 10), Lifetime = range(0.45, 0.95), Speed = range(quick * 0.25, quick), Drag = 4, SpreadAngle = Vector2.new(24, 3) })
		if s[2] > 6 then Fx.burst(h, math.ceil(s[2] * 0.35), { Texture = TEX.Fire, Color = LIVE, Brightness = 1.2, LightEmission = 0.3, Squash = NumberSequence.new(1.9), Orientation = ALONG, Rotation = range(-8, 8), Size = seq({ { 0, 0.8 }, { 0.4, s[4] * 0.6 }, { 1, s[4] * 0.2 } }), Transparency = seq({ { 0, 0.5 }, { 0.3, 0.2 }, { 1, 1 } }),
			Lifetime = range(0.3, 0.6), Speed = range(quick * 0.5, quick), Drag = 4, SpreadAngle = Vector2.new(20, 2), ZOffset = 0.2 }) end
	end
	if cast.Pulses < TOLLS then Kit.after(cast.Trove, TOLL_GAP - 0.35, function() swell(cast) end) else
		-- after the last there is nothing left to hold it up
		Kit.after(cast.Trove, 0.15, function()
			for _, lobe in cast.Bag.Lobes do for _, e in lobe.Emitters do e.Enabled = false; e.Acceleration = Vector3.new(0, -26, 0) end end
			Fx.burst(host("BellWreck", land + UP * 1.6, UP, 2.4, Vector3.new(7, 5, 2)), 12, { Texture = TEX.Smoke, Color = SOOT, LightEmission = 0, Size = seq({ { 0, 2 }, { 0.4, 5 }, { 1, 7.5 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.2 }, { 0.5, 0.5 }, { 1, 1 } }), Lifetime = range(0.9, 2.2), Speed = range(1, 6), Drag = 2, SpreadAngle = Vector2.new(75, 75), RotSpeed = range(-40, 40) })
		end)
	end
end
-- The blow goes on through a struck body, down and away from the bell, and drags the breath back up out of it.
function Dirge.hit(cast: any, at: Vector3)
	local heart: Vector3? = cast.Bag.Heart
	if not cast.Bag.Folder or not heart then return end
	cast.Bag.Caught = cast.Bag.Caught or {}
	table.insert(cast.Bag.Caught, at)
	local flat = Fx.flatUnit(at - heart, -Vector3.zAxis)
	local h = Fx.holder(cast, "Tolled", at, (Fx.turn(flat, between(-25, 25)) - UP * 0.1).Unit, Vector3.new(1.4, 2.6, 0.8))
	Fx.burst(h, 9, { Texture = TEX.Fire, Color = fade(rgb(255, 130, 140), rgb(190, 30, 50)), Brightness = 2.2, LightEmission = 0.6, Size = seq({ { 0, 2.2 }, { 0.35, 5.6 }, { 1, 1.4 } }), Squash = NumberSequence.new(1.2), Orientation = ALONG, Rotation = range(-15, 15), Transparency = seq({ { 0, 0 }, { 0.5, 0.2 }, { 1, 1 } }), Lifetime = range(0.14, 0.34), Speed = range(6, 34), Drag = 3, SpreadAngle = Vector2.new(50, 40), ZOffset = 1.4 })
	Fx.burst(h, 7, { Texture = TEX.Fire, Color = TORN, LightEmission = 0, Size = seq({ { 0, 1.6 }, { 0.4, 4.2 }, { 1, 5 } }), Squash = NumberSequence.new(0.6), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.1 }, { 0.4, 0.3 }, { 1, 1 } }), Lifetime = range(0.28, 0.6), Speed = range(12, 40), Drag = 4, SpreadAngle = Vector2.new(24, 20) })
	Fx.burst(h, 8, { Texture = TEX.Spark, Color = fade(ABYSS.Edge, ABYSS.Mid), Size = seq({ { 0, 1 }, { 1, 0.15 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.16, 0.45), Speed = range(14, 50), Drag = 3, SpreadAngle = Vector2.new(48, 40) })
	Kit.after(cast.Trove, 0.12, function()
		Fx.burst(h, 6, { Texture = TEX.Smoke, Color = fade(rgb(216, 200, 202), rgb(74, 62, 68)), LightEmission = 0.4, Size = seq({ { 0, 0.5 }, { 0.4, 1.6 }, { 1, 0.4 } }), Squash = NumberSequence.new(1), Orientation = ALONG, Rotation = range(0), Transparency = seq({ { 0, 1 }, { 0.2, 0.05 }, { 1, 0.7 } }),
			Lifetime = range(0.4, 0.62), Speed = range(1, 7), SpreadAngle = Vector2.new(90, 90), Acceleration = (heart - at) * 5 })
	end)
	Kit.after(cast.Trove, 0.74, function() h:Destroy() end)
end
Shows.AbbotDirge = Dirge

------------------------------------------------------------------------------------------------------------------------
-- Gale Step: the air torn open between where you were and where you are, blown apart at once; the floor scoured under it,
-- and a shade of you, made of wind, left standing for 2 seconds.
------------------------------------------------------------------------------------------------------------------------
local Gale = {}
local PHANTOM = 2 -- SpellEffects sets PhantomUntil this far ahead
local GALE = { Haze = fade(rgb(74, 104, 96), rgb(20, 30, 30)), Torn = ColorSequence.new(rgb(26, 140, 230)) }
local GRIT = { Haze = fade(rgb(122, 114, 104), rgb(46, 42, 40)), Torn = ColorSequence.new(rgb(66, 104, 140)) }
-- The tear, spot by spot: share of the way, how far to the heavy side, up, size, speed, how many, how late, and which way it is flung (aside, up).
-- One great lump is ripped off it early; the rest runs on lower and thinner to where the runner stops.
local TEAR_AIR = { { 0.03, 0.9, -0.9, 3.2, 66, 6, 0, 0.2, 0.03 }, { 0.13, 2.4, 0.9, 6.6, 44, 12, 0.005, 0.8, 0.5 }, { 0.3, 0.7, 0.1, 3.6, 92, 7, 0.02, 0.05, 0.05 }, { 0.52, 1.7, 0.8, 4.2, 66, 6, 0.035, 0.36, 0.2 }, { 0.8, 0.4, -0.6, 2.2, 56, 4, 0.05, 0.1, 0.04 } }
-- Torn streaks of wind through it: where each starts and ends (share of the way), aside, up, width, how far it bows out, how late.
local WAKE = { { 0, 0.92, 0.5, -0.4, 2.6, 2.2, 0 }, { 0.06, 0.5, 1.6, 1.7, 3.6, 4.5, 0.01 }, { 0.24, 1.12, -0.6, 0.6, 1.5, -1.6, 0.03 } }
-- One long shallow gouge in the floor under a line at body height: legs of uneven length and width that lie a little off true, opened in turn
-- over `run` seconds. `till` gives the share of the way it stops at, once something has stopped it.
local GOUGE = { { 0, 0, 0.35 }, { 0.1, 0.35, 1 }, { 0.31, -0.3, 0.6 }, { 0.45, 0.45, 1.35 }, { 0.74, -0.25, 0.75 }, { 1, 0, 0.1 } }
local function gouge(cast: any, from: Vector3, to: Vector3, wide: number, run: number, seconds: number, till: (() -> number)?)
	local host, side = Fx.holder(cast, "Gouge", from), (to - from).Unit:Cross(UP)
	for n = 1, #GOUGE - 1 do
		local a, z = GOUGE[n], GOUGE[n + 1]
		Kit.after(cast.Trove, run * z[1], function() -- a leg opens once it has been passed over, so none runs on past what stopped it
			if till and a[1] >= till() then return end
			local p, q = Fx.floor(cast, from:Lerp(to, a[1]) + side * a[2] * wide * 0.4), Fx.floor(cast, from:Lerp(to, if till then math.min(z[1], till()) else z[1]) + side * z[2] * wide * 0.4)
			local way = (q - p).Unit
			local over = way * wide * 0.7
			local leg = (q - p).Magnitude
			local dabs = math.max(2, math.ceil(leg / wide * 0.5)) -- torn patches crowded along the leg, no two of a size
			for i = 1, dabs do
				local x = (i - 0.5 + between(-0.3, 0.3)) / dabs
				scorch(host, p + way * leg * x + side * between(-0.25, 0.25) * wide + UP * (n * 0.004 + i * 0.002), wide * (a[3] + (z[3] - a[3]) * x + 0.35) * between(2, 3.2), seconds * between(0.8, 1))
			end
			local score = Fx.strip(host, "GougeScore", TEX.Streak, ColorSequence.new(rgb(6, 5, 5)), { FaceCamera = false, LightEmission = 0, ZOffset = 0.1 })
			Fx.bend(score, p - over * 0.6 + UP * (0.03 + n * 0.004), q + over * 0.6 + UP * (0.03 + n * 0.004), way, way, UP, 0)
			score.Beam.Width0, score.Beam.Width1 = a[3] * wide, z[3] * wide
			Fx.drive(cast, seconds * between(0.8, 1), function(k)
				local o = 1 - math.clamp((k - 0.55) / 0.45, 0, 1)
				Fx.show(score, 0.9 * o, 0.9, 0.9)
			end)
		end)
	end
end
function Gale.startup(cast: any)
	gather(cast, "GaleStep", JADE)
	Sfx.play(cast, "GaleDraw")
	-- the air and the grit round about are sucked in hard to the legs, from uneven sides, and pressed there
	local root = cast.Entity.Root
	if not root then return end
	local floor, look = Fx.floor(cast, root.Position), root.CFrame.LookVector
	for n, s in { { 152, 5, 0.4, 7 }, { -112, 6.6, 1.1, 8 }, { 64, 4.6, 0.3, 5 }, { -38, 5.6, 3, 4 }, { 98, 6, 4, 4 } } do
		local out = Fx.turn(look, s[1])
		local h = Fx.holder(cast, "GaleDrawn", floor + out * s[2] + UP * s[3], (UP * (0.12 - s[3] * 0.05) - out).Unit, Vector3.new(1.6, 0.6, 0.1))
		local deep = if n < 4 then GRIT else GALE
		local pull = Fx.burst(h, s[4], { Texture = TEX.Smoke, Color = deep.Haze, LightEmission = 0.12, LightInfluence = 0.5, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(1.1), Size = seq({ { 0, 2.2 }, { 0.5, 3 }, { 1, 0.7 } }),
			Transparency = seq({ { 0, 0.3 }, { 0.5, 0.15 }, { 1, 0.7 } }), Lifetime = range(0.08, 0.12), Speed = range(s[2] * 5, s[2] * 9), SpreadAngle = Vector2.new(13, 8) })
		local lit = Fx.burst(h, 2, { Texture = TEX.Spark, Color = fade(JADE.Edge, JADE.Mid), Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 1.4 + n * 0.5 }, { 1, 2.6 } }), Transparency = seq({ { 0, 0.3 }, { 0.7, 0.2 }, { 1, 1 } }),
			Lifetime = range(0.05, 0.1), Speed = range(s[2] * 7, s[2] * 11), SpreadAngle = Vector2.new(16, 12), ZOffset = 0.5 })
		pull.Rate, lit.Rate = Fx.count(s[4] * 12), Fx.count(26)
		Kit.after(cast.Trove, cast.Windup * 0.7, function() pull.Enabled = false; lit.Enabled = false end)
	end
	Fx.burst(Fx.holder(cast, "GalePressed", root.Position - UP * 0.8, look, Vector3.new(2.6, 3, 2)), 9, { Texture = TEX.Smoke, Color = fade(rgb(64, 128, 108), rgb(18, 30, 28)), LightEmission = 0.15, LightInfluence = 0.4, Size = seq({ { 0, 4.6 }, { 1, 1.6 } }),
		Transparency = seq({ { 0, 0.75 }, { 0.5, 0.35 }, { 1, 0.8 } }), Lifetime = range(0.08, 0.14), Speed = range(0, 2), SpreadAngle = Vector2.new(180, 180), RotSpeed = range(300, 700) })
end
local function leaves(host: Instance, n: number, speed: number)
	Fx.burst(host, n, { Texture = TEX.Leaf, Color = fade(rgb(150, 176, 140), rgb(84, 104, 84)), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, 0.5 }, { 1, 0.35 } }), Transparency = seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
		Lifetime = range(0.7, 1.4), Speed = range(speed * 0.4, speed), Drag = 2.4, SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-360, 360), Acceleration = Vector3.new(0, -7, 0) })
end
-- What stays where the runner stood: their shape in dark moving mist, limb by limb, which leans, comes apart from the legs up and is
-- blown off its lee side inside a second. For the rest of the decoy's two seconds only a low eddy of dust turns there.
local function shade(cast: any, at: Vector3, lee: Vector3, hold: number)
	local e = cast.Entity
	if not e.Root then return end
	local limbs = {}
	for _, limb in e.Model:GetChildren() do
		if limb:IsA("BasePart") and limb.Name ~= "HumanoidRootPart" and limb.Transparency < 0.9 then table.insert(limbs, limb) end
	end
	for _, limb in limbs do
		local place = e.Root.CFrame:ToObjectSpace(limb.CFrame)
		local thick = math.min(limb.Size.X, limb.Size.Y, limb.Size.Z)
		local from = CFrame.lookAt(at + e.Root.CFrame.Rotation * place.Position, at + e.Root.CFrame.Rotation * place.Position + (lee + UP * 0.8).Unit)
		local h = Fx.holder(cast, "Shade", from.Position, from.LookVector, limb.Size * 0.8)
		local mist = Fx.burst(h, 4, { Texture = TEX.Smoke, Color = fade(rgb(62, 122, 104), rgb(16, 26, 25)), LightEmission = 0.12, LightInfluence = 0.4, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(1), Size = seq({ { 0, thick * 1.2 }, { 0.4, thick * 1.5 }, { 1, thick * 2.6 } }),
			Transparency = seq({ { 0, 0.6 }, { 0.2, 0.2 }, { 0.6, 0.55 }, { 1, 1 } }), Lifetime = range(0.2, 0.5), Speed = range(0.5, 5), SpreadAngle = Vector2.new(18, 18) })
		mist.Rate = Fx.count(200) / #limbs
		local go, far = 0.12 + (place.Position.Y + 3) * 0.05, between(2.2, 6)
		Fx.drive(cast, 0.8, function(k)
			local gone = math.max(0, k * 0.8 - go) ^ 1.6
			h.CFrame = from + (lee * far + UP * far * 0.35) * gone * 2
			if gone > 0.16 then mist.Enabled = false end
		end)
	end
	local eddy = Fx.burst(Fx.holder(cast, "ShadeEddy", Fx.floor(cast, at) + UP * 0.5, (lee + UP * 0.5).Unit, Vector3.new(3, 0.6, 3)), 0, { Texture = TEX.Smoke, Color = fade(rgb(96, 100, 92), rgb(50, 54, 50)), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 0.8 }, { 1, 2.6 } }),
		Transparency = seq({ { 0, 1 }, { 0.3, 0.62 }, { 1, 1 } }), Lifetime = range(0.4, 0.8), Speed = range(1, 4), SpreadAngle = Vector2.new(50, 20), RotSpeed = range(60, 160) })
	eddy.Rate = Fx.count(14)
	Kit.after(cast.Trove, hold - 0.6, function() eddy.Enabled = false end)
end
function Gale.release(cast: any, at: Vector3, data: any)
	open(cast, "GaleStep", 2.8)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local side = forward:Cross(UP)
	Sfx.play(cast, "GaleRush")
	local heavy = if math.random() < 0.5 then -1 else 1 -- the side the wind tears off on
	local lee = side * heavy
	local floor, stop = Fx.floor(cast, at), Fx.floor(cast, to)
	shade(cast, at, lee, PHANTOM)
	-- the tear: one ragged mass down the path, thick and high early on its heavy side, thin where the runner stops
	local spots = {}
	for n, t in TEAR_AIR do spots[n] = { at + way * t[1] + lee * t[2] + UP * t[3], forward + lee * t[8] + UP * t[9], t[4], t[5], t[6], t[7] } end
	heave(cast, spots, GALE, JADE, 0.5)
	local host = Fx.holder(cast, "Wake", at, forward)
	for _, w in WAKE do
		local a, z = at + way * w[1] + lee * w[3] * 0.4 + UP * w[4] * 0.5, at + way * w[2] + lee * w[3] + UP * w[4]
		local s = stroke(host, "WakeStreak", fade(JADE.Core, JADE.Edge), GALE.Haze.Keypoints[1].Value, { Segments = 10, ZOffset = 0.4 })
		Fx.drive(cast, 0.26, function(k)
			local t = math.max(0, k * 0.26 - w[7])
			local head, tail = math.min(1, t / 0.045 + 0.08), math.clamp((t - 0.05) / 0.19, 0, 0.95) ^ 1.4
			local bow = lee * w[6] * (0.4 + k)
			for _, one in s do Fx.bend(one, a:Lerp(z, tail) + bow * tail, a:Lerp(z, head), (forward + bow * 0.16).Unit, (forward - bow * 0.1).Unit, UP, (z - a).Magnitude * (head - tail) * 0.36) end
			press(s, w[5] * 0.4, w[5] * (1 - 0.6 * k), (1 - k) ^ 0.5, 1, 1)
			if k >= 1 then for _, one in s do one.Beam:Destroy() end end
		end)
	end
	-- the launch: the floor behind the feet kicked out low and backward, nearly all of it to the heavy side
	heave(cast, { { floor + UP * 0.5 - forward * 0.8 + lee * 0.6, lee - forward * 0.9 + UP * 0.34, 4.4, 50, 11 }, { floor + UP * 0.4, forward * -0.4 - lee * 0.9 + UP * 0.6, 2.6, 30, 4, 0.01 } }, GRIT, nil, 0.7)
	dust(cast, floor + UP * 0.4, lee - forward * 0.5 + UP * 0.2, 8, 4.2, 34)
	rocks(cast, floor, 6, 20, rgb(74, 72, 68), lee - forward)
	-- the streak it leaves, and grit still lifting off it
	if way.Magnitude > 2 then
		gouge(cast, at + forward * 0.5, to - forward * 1.5, 1.8, 0.07, 2.4)
		for n, f in { { 0.2, 6, 4.4 }, { 0.5, 4, 3.2 }, { 0.78, 3, 2.4 } } do
			Kit.after(cast.Trove, n * 0.02, function() dust(cast, floor:Lerp(stop, f[1]) + UP * 0.3, lee * 0.8 + forward + UP * 0.5, f[2], f[3], 20) end)
		end
	end
	-- it catches the runner up and slams on past them: a torn front leaning to one side, and the floor skidded up under it
	Kit.after(cast.Trove, 0.06, function()
		heave(cast, { { stop + UP * 1.6 + lee * 1.2 + forward, forward * 0.8 + lee * 0.9 + UP * 0.7, 5.4, 52, 9 }, { stop + UP * 0.8 + forward, forward - lee * 0.35 + UP * 0.2, 3.6, 40, 5, 0.01 } }, GALE, JADE, 0.55)
		dust(cast, stop + UP * 0.3, forward + lee * 0.4 + UP * 0.3, 9, 4.6, 34)
		rocks(cast, stop, 3, 17, rgb(74, 72, 68), forward + lee)
		leaves(Fx.holder(cast, "GaleEnd", to, forward), 12, 22)
	end)
	leaves(Fx.holder(cast, "Torn", at + way * 0.4 + lee, forward), 18, 20)
end
Shows.GaleStep = Gale

------------------------------------------------------------------------------------------------------------------------
-- Wind-Cutting Slash: one tall leaning blade of pressed air and torn-up dust that flies at the server's speed (90 studs a
-- second), ploughs the floor open under its foot and bursts on whoever it bites.
------------------------------------------------------------------------------------------------------------------------
local Wind = {}
-- The blade from its foot up: height, how far the lean carries it aside, how far it hooks back, size of the tear there, how thickly it is fed.
local EDGE = { { 0.4, 0, 0.9, 2.2, 60 }, { 2, 1.7, 0.3, 3.6, 95 }, { 4.2, 3.2, 0, 4.6, 115 }, { 6.6, 4.2, 0.3, 4.2, 100 }, { 9, 4.4, 1.1, 3.2, 75 }, { 11.2, 3.7, 2.2, 2.3, 50 }, { 12.9, 2.2, 3.4, 1.4, 30 } }
function Wind.startup(cast: any)
	gather(cast, "WindSlash", JADE)
	Sfx.play(cast, "CutDraw")
	-- the air and the grit under it dragged in onto the hand from the heavy side, thicker as it nears the cut
	local root = cast.Entity.Root
	if not root then return end
	local look = root.CFrame.LookVector
	local side = look:Cross(UP)
	local hand = root.Position + look * 1.8 + side * 1.2 + UP * 0.6
	for n, a in { { 6, 3.4, -1.5, 9 }, { 5, -2.6, -2, 7 }, { -4.5, 1.6, -0.6, 5 } } do
		local from = hand + side * a[1] + UP * a[2] + look * a[3]
		local far = (hand - from).Magnitude
		local h = Fx.holder(cast, "Drawn", from, (hand - from).Unit, Vector3.new(1.4, 1.4, 0.1))
		local pull = Fx.burst(h, 3, { Texture = TEX.Smoke, Color = if n == 2 then fade(STONE, rgb(40, 46, 42)) else fade(rgb(74, 104, 96), rgb(150, 210, 188)), LightEmission = 0.25, LightInfluence = 0.4, Orientation = ALONG, Rotation = range(-16, 16), Squash = NumberSequence.new(1.3),
			Size = seq({ { 0, 1.2 }, { 0.5, 3 }, { 1, 0.7 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.3 }, { 0.8, 0.2 }, { 1, 1 } }), Lifetime = range(0.16, 0.22), Speed = range(far * 4.6, far * 5.6), SpreadAngle = Vector2.new(7, 7) })
		pull.Rate = Fx.count(a[4] * 6)
		Kit.after(cast.Trove, cast.Windup * 0.6, function() pull.Enabled = false end)
	end
end
function Wind.release(cast: any, at: Vector3, data: any)
	open(cast, "WindSlash", 2.8)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at + Vector3.new(0, 0, -30)
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local travel = math.max(0.05, tonumber(data.travel) or 0.33)
	local side = forward:Cross(UP) * (if math.random() < 0.5 then -1 else 1)
	Sfx.play(cast, "CutFly")
	cast.Bag.Bite, cast.Bag.Way, cast.Bag.From, cast.Bag.Lean = nil, way, at, (side * 0.6 + UP).Unit
	local floor = Fx.floor(cast, at)
	local fed: { ParticleEmitter }, edge: { any } = {}, {}
	for n, e in EDGE do
		local z, y = EDGE[n + 1] or e, EDGE[n - 1] or e
		local along = (side * (z[2] - y[2]) + UP * (z[1] - y[1]) - forward * (z[3] - y[3])).Unit
		local inward = Vector3.zero - side * along.Y + UP * along:Dot(side) -- square to the edge, into the hollow of the blade
		local h = Fx.holder(cast, "Edge", at, along, Vector3.new(0.5, 0.5, 2.2))
		local back = Fx.holder(cast, "EdgeBack", at, (inward * 0.8 + along * 0.7).Unit, Vector3.new(1, 1, 1.6))
		edge[n] = { h, back, e, inward }
		local wide = e[4]
		-- the body is flung off the inside of the edge in rags; the light is a run of thin torn slivers right on the front
		local body = Fx.burst(back, 4, { Texture = TEX.Smoke, Color = fade(rgb(84, 112, 102), rgb(20, 30, 29)), LightEmission = 0.12, LightInfluence = 0.4, LockedToPart = true, Orientation = ALONG, Rotation = range(-28, 28), Squash = NumberSequence.new(0.8),
			Size = seq({ { 0, wide * 0.6 }, { 0.3, wide }, { 1, wide * 1.2 } }), Transparency = seq({ { 0, 0.35 }, { 0.2, 0.1 }, { 0.6, 0.45 }, { 1, 1 } }), Lifetime = range(0.12, 0.3), Speed = range(2, 24), Acceleration = forward * -50, SpreadAngle = Vector2.new(24, 24) })
		local torn = Fx.burst(back, 3, { Texture = TEX.Fire, Color = GALE.Torn, LightEmission = 0, LightInfluence = 0.2, LockedToPart = true, Orientation = ALONG, Rotation = range(-40, 40), Squash = NumberSequence.new(0.8), Size = seq({ { 0, wide * 0.5 }, { 0.3, wide * 0.9 }, { 1, wide } }),
			Transparency = seq({ { 0, 0.35 }, { 0.2, 0.25 }, { 0.6, 0.6 }, { 1, 1 } }), Lifetime = range(0.1, 0.24), Speed = range(2, 26), Acceleration = forward * -50, SpreadAngle = Vector2.new(26, 26) })
		local light = Fx.burst(h, 2, { Texture = SPINDLE, Color = fade(JADE.Core, JADE.Edge), LockedToPart = true, Orientation = ALONG, Rotation = range(-9, 9), Size = seq({ { 0, wide * 0.9 }, { 0.3, wide * 1.7 }, { 1, wide * 0.8 } }), Transparency = Fx.HOT,
			Lifetime = range(0.05, 0.12), Speed = range(6, 34), SpreadAngle = Vector2.new(8, 8), ZOffset = 0.6 })
		body.Rate, torn.Rate, light.Rate = Fx.count(e[5] * 0.8), Fx.count(e[5] * 0.6), Fx.count(e[5])
		for _, one in { body, torn, light } do table.insert(fed, one) end
	end
	-- dust ploughed out of the floor at its foot, nearly all of it to one side, and rags of the blade left hanging behind
	local plough = Fx.holder(cast, "Plough", floor, (side + UP * 0.75 + forward * 0.5).Unit)
	for n, p in { { 120, 5.4, 26 }, { 50, 3.4, 44 } } do
		local e = Fx.burst(plough, 4, { Texture = TEX.Smoke, Color = ColorSequence.new(if n == 1 then rgb(140, 132, 120) else rgb(66, 74, 68)), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 1.2 }, { 0.4, p[2] * 0.8 }, { 1, p[2] } }), Transparency = seq({ { 0, 0.2 }, { 0.4, 0.45 }, { 1, 1 } }),
			Lifetime = range(0.4, 1.1), Speed = range(4, p[3]), Drag = 3, SpreadAngle = Vector2.new(26, 20), RotSpeed = range(-60, 60) })
		e.Rate = Fx.count(p[1])
		table.insert(fed, e)
	end
	Fx.drive(cast, travel, function(k)
		local gone = math.min(k, cast.Bag.Bite or 1)
		local big = 0.55 + 0.55 * math.min(1, k * travel / 0.14)
		local foot = floor + way * gone
		plough.Position = foot
		for _, p in edge do
			local on = foot + (UP * p[3][1] + side * p[3][2] - forward * p[3][3]) * big
			p[1].Position, p[2].Position = on, on + p[4] * p[3][4] * 0.28 * big
		end
		if k >= 1 or cast.Bag.Bite and k >= cast.Bag.Bite then for _, e in fed do e.Enabled = false end end
	end)
	gouge(cast, at + forward * 2, at + way, 1.7, travel, 2.4, function() return cast.Bag.Bite or 1 end)
	for n, f in { { 0.16, 0.9 }, { 0.3, 1.7 }, { 0.44, 0.6 }, { 0.8, 1.2 } } do -- floor turned over beside it
		Kit.after(cast.Trove, travel * f[1], function()
			if cast.Bag.Bite and f[1] > cast.Bag.Bite then return end
			local spot = Fx.floor(cast, at + way * f[1])
			slab(cast, spot + side * between(0.7, 1.4), side, forward, f[2])
			rocks(cast, spot, 1 + n % 2 * 2, 18, rgb(74, 72, 68), side + forward * 0.5)
			leaves(Fx.holder(cast, "Leaves", spot, (forward + side * 0.5 + UP * 0.5).Unit), 1 + n % 2 * 2, 18)
		end)
	end
end
function Wind.hit(cast: any, at: Vector3)
	local way: Vector3? = cast.Bag.Way
	if way and way.Magnitude > 0.1 then cast.Bag.Bite = math.clamp((at - cast.Bag.From):Dot(way.Unit) / way.Magnitude, 0, 1) end
	struck(cast, at, JADE)
	Sfx.play(cast, "CutBite")
	if not cast.Bag.Folder or not way then return end
	-- the blade breaks on the body: a leaning torn burst taller than two people, the most of it on out of the far side
	local forward, lean = Fx.flatUnit(way, Vector3.zAxis), cast.Bag.Lean or UP
	local floor = Fx.floor(cast, at)
	heave(cast, { { at, lean + forward * 0.5, 5.6, 66, 10 }, { at + lean * 2, lean * 1.2 + forward * 0.2, 5, 88, 8, 0.02 }, { at - UP, forward - lean * 0.2 + UP * 0.35, 4, 50, 6 }, { floor + UP * 0.6, forward * 0.7 + (lean - UP) + UP * 0.6, 4.2, 34, 6, 0.03 } }, GALE, JADE, 0.8)
	local gash = Fx.holder(cast, "Gash", at - lean * 2.5, lean) -- the cut across them, laid open upward
	Fx.burst(gash, 5, { Texture = SPINDLE, Color = fade(JADE.Core, JADE.Edge), Orientation = ALONG, Rotation = range(-6, 6), Size = seq({ { 0, 6 }, { 0.3, 13 }, { 1, 9 } }), Transparency = Fx.HOT, Lifetime = range(0.1, 0.24), Speed = range(14, 44), Drag = 3, SpreadAngle = Vector2.new(6, 6), ZOffset = 2 })
	split(cast, gash, floor - forward * 1.5, Fx.turn(forward, between(-25, 25)), 5, 2, 1.7)
	dust(cast, floor + UP * 0.3, forward + (lean - UP) + UP * 0.5, 9, 5.5, 26)
	rocks(cast, floor, 6, 26, rgb(74, 72, 68), forward + (lean - UP))
	leaves(gash, 4, 18)
end
Shows.WindSlash = Wind

------------------------------------------------------------------------------------------------------------------------
-- Jade Aegis: the ground is drawn in toward the caster, then raw jade tears up out of it, one great crag on the left and
-- lesser ones round to the right, in a wave of dark green mist that breaks over the caster's head. It slams, stands a
-- moment, comes apart and falls: rubble lies where it stood. A few of the broken pieces lift out of the rubble again and
-- hang at the body's sides until the ward is spent or runs out. The ward outlives the cast (30 seconds, other spells in between), so it has its own trove.
------------------------------------------------------------------------------------------------------------------------
local Aegis = {}
local wards: { [Model]: any } = {}
-- The wall, crag by crag: which way it stands (degrees to the left of where the caster looks), how tall, how far off, how far it leans in, how far aside, how late, of how many lumps.
local SHELL = { { 66, 11.5, 4.4, 21, -9, 0, 6 }, { 18, 5.6, 5, 9, -24, 0.02, 3 }, { 116, 6.4, 4.2, 17, 10, 0.03, 4 }, { -58, 3.8, 4.3, 12, 20, 0.02, 3 }, { -112, 2, 4.2, 10, 24, 0.045, 1 } }
local SHUT = 0.11 -- seconds after the release that the wall slams in
-- The torn fire picture with its orange taken back out, for mist with ragged edges; Brightness makes up what that costs.
local MIST, MIST_DEEP = rgb(36, 153, 255), rgb(20, 84, 128)
type Piece = { Part: BasePart, Offset: CFrame, High: number }
-- Raw jade: rough lumps grown into one another, each smaller and more crooked than the one under it, so the outline is broken everywhere and no two are alike.
local function crag(parent: Instance, tall: number, lumps: number): { Piece }
	local pieces, tone = {}, rgb(26, 66, 53):Lerp(rgb(52, 104, 84), math.random())
	for i = 1, lumps do
		local x = (i - 1) / lumps
		local big = (1 - 0.62 * x) * between(0.85, 1.2)
		local part = shard("Jade", tone:Lerp(if i % 2 == 0 then rgb(104, 158, 124) else rgb(16, 40, 36), between(0.1, 0.4)), Vector3.new(tall * 0.44 * big, tall * (0.3 + 0.36 / lumps) * between(0.9, 1.25), tall * 0.3 * big), parent)
		part.Reflectance = 0.06
		pieces[i] = { Part = part, High = x, Offset = CFrame.new(tall * between(-0.11, 0.11) * (if i == 1 then 0 else 1), tall * (x * 0.86 + 0.16), tall * (0.12 * x * x + between(-0.05, 0.05))) * CFrame.Angles(between(-0.25, 0.25), between(-0.8, 0.8), between(-0.45, 0.45) * (if i == 1 then 0.3 else 1)) }
	end
	return pieces
end
-- Mist torn along a way: a dark body of it and brighter rags inside, both drawn out in the direction it runs.
local function surf(cast: any, at: Vector3, way: Vector3, size: number, n: number, speed: number, pull: Vector3, box: Vector3?)
	local h = Fx.holder(cast, "AegisMist", at, way.Unit, box or Vector3.new(size * 0.3, size * 0.3, size * 0.6))
	Fx.burst(h, n, { Texture = TEX.Smoke, Color = fade(rgb(46, 112, 92), rgb(12, 36, 33)), LightEmission = 0.05, Size = seq({ { 0, size * 0.6 }, { 0.3, size * 1.25 }, { 1, size * 1.8 } }), Squash = NumberSequence.new(0.5), Orientation = ALONG, Rotation = range(-25, 25), Transparency = seq({ { 0, 0.1 }, { 0.35, 0.1 }, { 0.6, 0.45 }, { 1, 1 } }),
		Lifetime = range(0.4, 0.9), Speed = range(speed * 0.2, speed * 0.8), Drag = 3, SpreadAngle = Vector2.new(20, 20), Acceleration = pull, ZOffset = -0.3 })
	Fx.burst(h, math.ceil(n * 0.8), { Texture = TEX.Fire, Color = fade(MIST_DEEP, rgb(10, 38, 58)), Brightness = 2.8, LightEmission = 0.1, Size = seq({ { 0, size * 0.4 }, { 0.3, size }, { 1, size * 1.2 } }), Squash = NumberSequence.new(1.1), Orientation = ALONG, Rotation = range(-16, 16), Transparency = seq({ { 0, 0.1 }, { 0.35, 0.15 }, { 0.6, 0.5 }, { 1, 1 } }),
		Lifetime = range(0.3, 0.7), Speed = range(speed * 0.4, speed), Drag = 3, SpreadAngle = Vector2.new(16, 16), Acceleration = pull })
	return h
end
function Aegis.startup(cast: any)
	gather(cast, "JadeAegis", JADE)
	Sfx.play(cast, "AegisCall")
	local root = cast.Entity.Root
	if not root then return end
	lead(cast, 0, JADE.Edge, 15, 1.5, 0.8)
	local floor, forward = Fx.floor(cast, root.Position), Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis)
	-- everything loose is dragged in over the ground to where the wall will stand, most of it from the left
	for _, s in { { 78, 10, 3.6, 70 }, { 20, 9, 2.6, 44 }, { 138, 8.4, 2.8, 50 }, { -50, 8.6, 2.6, 44 }, { -118, 7, 2, 26 } } do -- degrees, from how far, how big, how much
		local out = Fx.turn(forward, s[1])
		local h = Fx.holder(cast, "AegisDraw", floor + out * s[2] + UP * 0.9, (UP * 0.14 - out).Unit, Vector3.new(3.4, 0.8, 1.5))
		local draw = Fx.burst(h, 4, { Texture = TEX.Fire, Color = fade(MIST_DEEP, MIST), Brightness = 3, LightEmission = 0.15, Size = seq({ { 0, s[3] * 0.4 }, { 0.6, s[3] }, { 1, s[3] * 0.4 } }), Squash = NumberSequence.new(1.6), Orientation = ALONG, Rotation = range(-8, 8), Transparency = seq({ { 0, 0.8 }, { 0.3, 0.1 }, { 0.8, 0.15 }, { 1, 1 } }),
			Lifetime = range(0.16, 0.26), Speed = range(16, 32), SpreadAngle = Vector2.new(12, 4) })
		local grit = Fx.burst(h, 4, { Texture = TEX.Smoke, Color = fade(rgb(112, 112, 102), rgb(50, 62, 56)), LightEmission = 0, LightInfluence = 0.5, Size = seq({ { 0, s[3] * 0.4 }, { 1, s[3] * 1.2 } }), Squash = NumberSequence.new(0.8), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 0.7 }, { 0.3, 0.3 }, { 1, 1 } }),
			Lifetime = range(0.2, 0.36), Speed = range(12, 26), SpreadAngle = Vector2.new(16, 5), ZOffset = -0.2 })
		draw.Rate, grit.Rate = Fx.count(s[4]), Fx.count(s[4] * 0.6)
		Kit.after(cast.Trove, cast.Windup, function() draw.Enabled = false; grit.Enabled = false end)
	end
	local h, tips = Fx.holder(cast, "AegisStir", floor), {}
	for n, s in SHELL do -- and the floor heaves where each crag will come
		local out = Fx.turn(forward, s[1])
		if n < 4 then split(cast, h, floor + out * 1.2 + UP * n * 0.004, out, s[3] * 1.4, 1.4 + s[2] * 0.12, cast.Windup + 2.2, JADE.Edge) end
		if n == 5 then continue end
		local tip = crag(cast.Bag.Folder, s[2] * 0.42, 1)[1].Part
		local pose = CFrame.lookAt(floor + out * s[3], floor + out * 9) * CFrame.Angles(-0.35, between(-0.6, 0.6), between(-0.4, 0.4))
		table.insert(tips, tip)
		Fx.drive(cast, cast.Windup, function(k) tip.CFrame = pose * CFrame.new(math.sin(k * 40 + n) * 0.07, s[2] * (0.24 * k - 0.24), 0) end)
	end
	cast.Bag.Tips = tips
end
-- Where each piece of the standing ward hangs (radians round from where the body faces; left is less than nothing), its length, height and lumps.
local STONES = { { -1.25, 2.5, 0.5, 3 }, { 1.45, 1.4, -0.7, 2 }, { -0.4, 0.8, 1.2, 1 }, { 2.3, 0.6, 0.3, 1 } }
local GREAT = 2 -- the first of them, which carry light
type Stone = { Part: BasePart, Pieces: { Piece }, Place: number, Far: number, Lift: number, Pose: CFrame, Late: number, Pace: number }
local function stone(parent: Instance, n: number): Stone
	local long = STONES[n][2] * between(0.9, 1.1)
	local pieces = crag(parent, long, STONES[n][4])
	if n <= GREAT then -- light held in the stone, that swells and thins, and mist coming off it as it drifts
		Fx.burst(pieces[1].Part, 0, { Texture = TEX.Fire, Color = fade(MIST, MIST_DEEP), Brightness = 3, LightEmission = 0.3, EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, long * 0.3 }, { 0.4, long * 0.8 }, { 1, long * 0.5 } }), Squash = NumberSequence.new(0.9), Orientation = ALONG, Rotation = range(-20, 20), Transparency = seq({ { 0, 1 }, { 0.3, 0.3 }, { 1, 1 } }),
			Lifetime = range(0.5, 1.1), Speed = range(0.6, 2.6), SpreadAngle = Vector2.new(30, 30), ZOffset = 0.3 }).Rate = Fx.count(9 - n * 2)
	end
	return { Part = pieces[1].Part, Pieces = pieces, Place = STONES[n][1] + between(-0.12, 0.12), Far = between(2.6, 3.1), Lift = STONES[n][3] + between(-0.2, 0.2), Late = 0.6 + (n - 1) * 0.09, Pace = between(0.8, 1.6),
		Pose = CFrame.Angles(math.rad(between(-8, 20)), math.rad(between(-50, 50)), math.rad(between(-30, 30))) }
end
local function shatter(ward: any, stones: { Stone }, centre: Vector3)
	Sfx.play(ward, "AegisBreak")
	for n, s in stones do
		local out = Fx.flatUnit(s.Part.Position - centre, Vector3.xAxis)
		if n <= GREAT then
			Fx.burst(Fx.holder(ward, "AegisBreak", s.Part.Position, out, Vector3.one * 1.5), 7, { Texture = TEX.Fire, Color = fade(MIST, MIST_DEEP), Brightness = 4, LightEmission = 0.3, Size = seq({ { 0, 1 }, { 0.4, 3 }, { 1, 3.6 } }), Transparency = seq({ { 0, 0.1 }, { 0.4, 0.4 }, { 1, 1 } }),
				Lifetime = range(0.25, 0.6), Speed = range(4, 20), Drag = 4, SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-120, 120) })
		end
		Fx.burst(s.Part, if n <= GREAT then 9 else 2, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), Size = seq({ { 0, 1.1 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.25, 0.5), Speed = range(12, 30), Drag = 2,
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -20, 0) })
		for _, piece in s.Pieces do
			local p = piece.Part
			local away = out * between(3, 9) + Vector3.new(between(-2, 2), between(-3, -0.5), between(-2, 2))
			Kit.tween(ward.Trove, p, between(0.4, 0.65), { CFrame = (p.CFrame + away) * CFrame.Angles(math.random() * 4, math.random() * 4, math.random() * 4), Transparency = 1 })
		end
	end
end
-- The ward on one body, from JadeAegisUntil. `opening` brings the stones up out of the floor; without it they are already
-- there (the ward was raised out of sight, by a talisman, or before this client arrived).
function Aegis.ward(entity: any, own: boolean, opening: boolean, state: any)
	local model: Model, root: BasePart? = entity.Model, entity.Root
	if not root then return end
	if wards[model] then Kit.clean(wards[model].Trove) end
	local ward: any = { Trove = Kit.trove(), Entity = entity, Own = own, Bag = {} }
	wards[model] = ward
	ward.Bag.Folder = Kit.folder(ward.Trove, "JadeAegisWard")
	Kit.add(ward.Trove, function() if wards[model] == ward then wards[model] = nil end end)
	-- thin mist between the body and the greatest piece, left hanging behind as they walk; low, so it hides nothing
	local host = Fx.holder(ward, "JadeVeil", root.Position, nil, Vector3.new(3, 1.6, 3))
	local veil = Fx.burst(host, 0, { Texture = TEX.Smoke, Color = fade(JADE.Mid, rgb(24, 62, 54)), LightEmission = 0.15, EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, 0.8 }, { 0.5, 2.2 }, { 1, 3 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.2 }, { 1, 1 } }),
		Lifetime = range(0.9, 1.7), Speed = range(0.3, 2.4), SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-40, 40) })
	veil.Rate = Fx.count(11)
	local stones: { Stone } = {}
	for n = 1, #STONES do stones[n] = stone(ward.Bag.Folder, n) end
	local function facing(body: BasePart): number local look = body.CFrame.LookVector; return math.atan2(look.Z, look.X) end
	local age, ending, ends, turned = if opening then 0 else 3, false, 0, facing(root)
	Kit.add(ward.Trove, RunService.Heartbeat:Connect(function(dt: number)
		if ending then return end
		age += dt
		local body: BasePart? = entity.Root
		if not body or not body.Parent or not model.Parent or Kit.fallen(state, entity) then Kit.clean(ward.Trove); return end
		local now, till = workspace:GetServerTimeNow(), tonumber(model:GetAttribute("JadeAegisUntil")) or 0
		if till > now then ends = till elseif age > 0.5 then
			ending = true
			veil.Enabled = false
			-- cut short means it was spent on a blow; otherwise it ran its time and only fades
			if now < ends - 0.3 then shatter(ward, stones, body.Position) else
				for _, s in stones do for _, piece in s.Pieces do Kit.tween(ward.Trove, piece.Part, 0.6, { Transparency = 1 }) end end
			end
			Kit.after(ward.Trove, 0.8, function() Kit.clean(ward.Trove) end)
			return
		end
		-- it swings after the body with weight, late and all together, and never circles it: the back stays open
		local behind = (facing(body) - turned + math.pi) % (2 * math.pi) - math.pi
		turned += behind * math.min(1, dt * 4)
		local round = turned + math.sin(age * 0.9) * 0.3
		host.CFrame = CFrame.new(body.Position:Lerp(stones[1].Part.Position, 0.5) - UP * 1.3)
		for _, s in stones do
			-- up out of the rubble one after another, tumbling, and in; then each swings about its own place at its own pace
			local open = (1 - math.clamp((age - s.Late) / 0.42, 0, 1)) ^ 3
			local a = round + s.Place + math.sin(age * s.Pace + s.Far * 9) * 0.4 + open * 0.9
			local r = s.Far + open * 2 + math.sin(age * 0.9 * s.Pace + s.Lift * 7) * 0.2
			local lift = s.Lift + math.sin(age * 1.6 * s.Pace + s.Place) * 0.42 - open * 5.5
			local pose = CFrame.new(body.Position + Vector3.new(math.cos(a) * r, lift, math.sin(a) * r)) * CFrame.Angles(0, -a - math.pi / 2, 0) * s.Pose * CFrame.Angles(open * 2, math.sin(age * 0.7 * s.Pace) * 0.8 + open * 3, math.sin(age * s.Pace + s.Lift) * 0.25)
			for _, piece in s.Pieces do piece.Part.CFrame = pose * piece.Offset end
		end
	end))
end
-- Wards already standing with no stones drawn; the showcase asks twice a second.
function Aegis.standing(state: any, own: any, reach: number)
	local now = workspace:GetServerTimeNow()
	for _, e in state.Entities do
		local till = if e.Model and e.Model.Parent and e.Root and not wards[e.Model] and not Kit.fallen(state, e) then tonumber(e.Model:GetAttribute("JadeAegisUntil")) or 0 else 0
		if till > now + 0.5 and (not own or not own.Root or (own.Root.Position - e.Root.Position).Magnitude < reach) then Aegis.ward(e, own ~= nil and own.Id == e.Id, false, state) end
	end
end
function Aegis.release(cast: any, at: Vector3)
	local folder = open(cast, "JadeAegis", 3.4)
	Sfx.play(cast, "AegisBloom")
	for _, tip in cast.Bag.Tips or {} do tip:Destroy() end
	local floor, root = Fx.floor(cast, at), cast.Entity.Root
	local forward = if root then Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis) else -Vector3.zAxis
	for n, s in SHELL do
		local out, tall = Fx.turn(forward, s[1] + between(-5, 5)), s[2] * between(0.94, 1.06)
		local roll, falls, lumps = math.rad(s[5] + between(-4, 4)), 0.42 + (n % 3) * 0.09, {}
		for i, piece in crag(folder, tall, s[7]) do -- each lump lets go on its own, the top ones first, and is thrown a little out
			lumps[i] = { P = piece, Falls = falls + (1 - piece.High) * 0.34 + between(0, 0.08), Push = Fx.turn(out, between(-70, 70)) * between(1, 6) * piece.High + UP * between(0, 5), Spin = Vector3.new(between(-4, 4), between(-3, 3), between(-4, 4)) }
		end
		Fx.drive(cast, 3.2, function(k)
			local t = k * 3.2
			local up = 1 - (1 - math.clamp((t - s[6]) / 0.08, 0, 1)) ^ 2
			local shut = math.clamp((t - SHUT) / 0.05, 0, 1) ^ 2
			local shudder = math.sin(t * 70) * 2.5 * shut * math.exp(-(t - SHUT) * 14)
			local gone = math.clamp((t - 2.6) / 0.6, 0, 1) ^ 2
			local foot = floor + out * (s[3] + 1 - 1.2 * shut)
			local pose = CFrame.lookAt(foot, foot + out) * CFrame.Angles(math.rad(-16 + (s[4] + 16) * shut + shudder), 0, roll) * CFrame.new(0, tall * (up * 0.98 - 1.08), 0)
			for i, l in lumps do
				local part: BasePart = l.P.Part
				if i == 1 then -- the root of it stays, broken off short
					part.CFrame = pose * l.P.Offset - UP * tall * (0.16 * math.clamp((t - l.Falls) / 0.12, 0, 1) + 0.4 * gone)
				elseif t < l.Falls then part.CFrame = pose * l.P.Offset else
					if not l.From then
						l.From = part.CFrame
						l.Rest = floor.Y + part.Size.Z * 0.32
						l.Down = (l.Push.Y + math.sqrt(l.Push.Y ^ 2 + 240 * math.max(0, l.From.Y - l.Rest))) / 120
					end
					local fell = math.min(t - l.Falls, l.Down)
					local v: Vector3, w: Vector3 = l.Push, l.Spin
					part.CFrame = (l.From + v * fell - UP * (60 * fell * fell + part.Size.Z * gone)) * CFrame.Angles(w.X * fell, w.Y * fell, w.Z * fell)
					if fell == l.Down and not l.Lies then
						l.Lies = true
						if part.Size.X > 1.6 then dust(cast, Vector3.new(part.Position.X, floor.Y + 0.4, part.Position.Z), out + UP * 0.3, 4, 3.4, 9, rgb(96, 108, 98)) end
					end
				end
			end
		end)
		local foot = floor + out * s[3]
		if n < 5 then dust(cast, foot + UP * 0.6, UP + out * 0.8, 3 + s[7], 2 + tall * 0.3, 10 + tall * 1.6, rgb(108, 106, 96)) end -- the floor it broke goes up with it
		-- what it leaves: black torn earth, and light in it that dies
		local mark = Fx.holder(cast, "AegisEarth", foot + UP * n * 0.006)
		Fx.mark(mark, TEX.Smoke, rgb(9, 13, 12), seq({ { 0, 1.5 }, { 0.06, 3 + tall * 0.6 }, { 1, 3.4 + tall * 0.6 } }), between(2.6, 3.2), seq({ { 0, 0.3 }, { 0.6, 0.25 }, { 1, 1 } }))
		if n < 4 then Fx.mark(mark, TEX.Fire, MIST_DEEP, seq({ { 0, 1 }, { 0.08, 2 + tall * 0.5 }, { 1, 1 + tall * 0.3 } }), between(1.2, 1.9), seq({ { 0, 0.1 }, { 0.4, 0.35 }, { 1, 1 } }), 0.35).Brightness = 2.6 end
	end
	-- the body of it: one wave of mist, up from the left with the great crag and over the caster's head, breaking to the right
	local left, right = Fx.turn(forward, 74), Fx.turn(forward, -96)
	for _, s in { { 5.4, 1.4, 5, 12, 0.6 }, { 5.2, 4.8, 5.6, 12, 0.5 }, { 3.8, 8.4, 5.4, 10, 0.1 }, { 0.8, 10.8, 4.2, 8, -0.9 }, { -2.4, 10, 3, 6, -1.6 } } do -- how far left, how high, how big, how much, how much of it still goes up
		surf(cast, floor + left * s[1] + UP * s[2] + forward * between(-1, 1), UP * math.max(0.15, 1 + s[5] * 0.4) + right * (0.75 - s[5]), s[3], s[4], 26, right * 14 - UP * (if s[5] < 0 then 26 else 6))
	end
	surf(cast, floor + right * 4 + UP * 1.6, UP + right * 0.3, 3, 7, 14, left * 8)
	Fx.burst(Fx.holder(cast, "AegisChips", floor + left * 4.4 + UP * 0.6, (UP + left * 0.5).Unit, Vector3.new(4, 4, 0.5)), 22, { Texture = TEX.Fire, Color = fade(MIST_DEEP, rgb(14, 46, 66)), Brightness = 2.4, LightEmission = 0, Size = seq({ { 0, 1.3 }, { 1, 0.5 } }), Transparency = seq({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }),
		Lifetime = range(0.5, 1), Speed = range(14, 46), Drag = 0.6, SpreadAngle = Vector2.new(34, 34), RotSpeed = range(-300, 300), Acceleration = Vector3.new(0, -82, 0), ZOffset = 0.5 })
	Kit.after(cast.Trove, SHUT + 0.03, function() -- it slams: light jumps in the seams and the floor throws everything loose outward, most of it one way
		for _, g in { { 60, 4.4, 9 }, { -50, 2, 5 } } do
			local seam = Fx.turn(forward, g[1])
			Fx.burst(Fx.holder(cast, "AegisSeam", floor + seam * 2.8 + UP * g[2], (UP - seam * 0.7).Unit, Vector3.new(1.2, 1.2, g[2])), g[3], { Texture = TEX.Fire, Color = fade(rgb(40, 170, 255), MIST_DEEP), Brightness = 3.4, LightEmission = 0.45, Size = seq({ { 0, 1.4 }, { 0.3, g[2] * 0.9 }, { 1, 1 } }), Squash = NumberSequence.new(1.2), Orientation = ALONG, Rotation = range(-12, 12),
				Transparency = seq({ { 0, 0 }, { 0.5, 0.25 }, { 1, 1 } }), Lifetime = range(0.14, 0.3), Speed = range(8, 30), Drag = 3, SpreadAngle = Vector2.new(24, 24), ZOffset = 0.8 })
		end
		for _, g in { { 56, 12, 38, 5.4 }, { 112, 8, 28, 4.6 }, { -40, 7, 28, 4 }, { -110, 4, 17, 3 } } do -- degrees, how much, how fast, how big
			local out = Fx.turn(forward, g[1] + between(-10, 10))
			local h = Fx.holder(cast, "AegisSkirt", floor + out * 3.8 + UP * 0.8, (out + UP * 0.14).Unit)
			Fx.burst(h, g[2], { Texture = TEX.Fire, Color = fade(MIST_DEEP, rgb(10, 38, 58)), Brightness = 2.8, LightEmission = 0.1, Size = seq({ { 0, 1 }, { 0.4, g[4] * 0.9 }, { 1, g[4] * 1.1 } }), Squash = NumberSequence.new(0.9), Orientation = ALONG, Rotation = range(-15, 15), Transparency = seq({ { 0, 0.1 }, { 0.5, 0.35 }, { 1, 1 } }),
				Lifetime = range(0.3, 0.75), Speed = range(g[3] * 0.25, g[3]), Drag = 4, SpreadAngle = Vector2.new(26, 7) })
			if g[2] > 7 then Fx.burst(h, g[2], { Texture = TEX.Spark, Color = fade(JADE.Edge, JADE.Mid), Size = seq({ { 0, 0.8 }, { 1, 0.1 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.25, 0.7), Speed = range(12, 46), Drag = 1.5,
				SpreadAngle = Vector2.new(40, 38), Acceleration = Vector3.new(0, -46, 0) }) end
		end
		dust(cast, floor + UP * 0.5, Fx.turn(forward, 60) + UP * 0.5, 8, 5.4, 24, rgb(96, 104, 96))
		rocks(cast, floor + left * 3, 5, 27, rgb(60, 112, 92), left)
	end)
	Aegis.ward(cast.Entity, cast.Own, true, cast.State)
end
Shows.JadeAegis = Aegis

------------------------------------------------------------------------------------------------------------------------
-- Heavenly Lightning Spear: a sliver of the sky is called down into the raised hand and thrown. It flies the server's line
-- (80 studs at 160 a second), tears the air open the whole way, pins everyone on it and buries itself at the end.
------------------------------------------------------------------------------------------------------------------------
local Spear = {}
-- The lightning left hanging along its way: share, aside to its heavy side, up, thickness. It strays little: a wide zigzag seen from behind is a letter N.
local WAY = { { 0, 0, 0, 8 }, { 0.1, 0.9, 1, 10 }, { 0.22, -0.7, 0.6, 9 }, { 0.46, 0.8, 0.8, 4 } }
-- The storm torn off it, spot by spot: share of the way, aside, up, size, speed, how many, then which way it is flung (aside, up).
local RENT = { { 0.01, 0.4, 0, 4, 90, 9, 0.12, 0.1 }, { 0.045, 0.9, 0.8, 5, 70, 9, 0.45, 0.5 }, { 0.09, -0.5, 0.2, 3.6, 80, 6, -0.25, 0.2 }, { 0.14, 1.2, 1.2, 5.4, 60, 8, 0.6, 0.9 }, { 0.32, 0.5, 0.6, 5, 60, 5, 0.4, 0.6 } }
-- Where it throws off a fork: share of the way, aside, up, thickness.
local FORKS = { { 0.05, 5, 4.5, 3.2 }, { 0.17, -3.5, 5, 2.6 } }
-- One spear of light: a dark ragged sheath, the glow, the sliver itself, and splinters raked back off one side of it.
local function lance(host: Instance): (Vector3, Vector3, Vector3, number, number) -> ()
	local sheath = Fx.strip(host, "SpearSheath", TEX.Smoke, ColorSequence.new(THUNDER.Body), { LightEmission = 0, ZOffset = -0.3 })
	local glow = Fx.strip(host, "SpearGlow", TEX.Smoke, ColorSequence.new(THUNDER.Mid), { LightEmission = 0.8 })
	local sliver = Fx.strip(host, "Spear", SPINDLE, fade(THUNDER.Core, THUNDER.Edge), { ZOffset = 0.2 })
	local torn = Fx.strip(host, "SpearTorn", TEX.Streak, fade(THUNDER.Core, THUNDER.Mid), { Segments = 8, ZOffset = 0.1 })
	local barbs = {}
	for n, b in { { 0.22, 0.42, 1 }, { 0.46, 0.26, 0.8 }, { 0.34, 0.16, -0.7 } } do barbs[n] = { b[1], b[2], b[3], Fx.strip(host, "SpearBarb", TEX.Spark, ColorSequence.new(THUNDER.Edge), { ZOffset = 0.1 }) } end
	return function(tip: Vector3, tail: Vector3, aside: Vector3, big: number, seen: number)
		local back = tail - tip
		local way = -back.Unit
		Fx.span(sheath, tip - back * 0.1, tail + back * 0.25, big * 3, big * 2); Fx.show(sheath, 0.65 * seen)
		Fx.span(glow, tip - back * 0.12, tail, big * 2.6, big * 1.4); Fx.show(glow, 0.7 * seen, 0.3, 0.6)
		Fx.span(sliver, tip, tip + back * 0.8, big * 7, big * 7); Fx.show(sliver, seen)
		Fx.bend(torn, tip + back * 0.12, tail + aside * big * 1.6, -way, (aside * 0.5 - way).Unit, way:Cross(aside).Unit, back.Magnitude * 0.3)
		torn.Beam.Width0, torn.Beam.Width1 = big * 0.4, big * 2.2
		Fx.show(torn, 0.9 * seen, 0.3, 1)
		for _, b in barbs :: any do
			local from = tip + back * b[1]
			Fx.span(b[4], from, from + (back.Unit * 0.8 + aside * b[3] * 0.6).Unit * back.Magnitude * b[2], big * 1.3, big * 0.6)
			Fx.show(b[4], 0.9 * seen, nil, 1)
		end
	end
end
function Spear.startup(cast: any)
	gather(cast, "HeavenlyLightningSpear", THUNDER)
	lead(cast, 5, THUNDER.Mid, 18, 1.3, 0.7)
	local root = cast.Entity.Root
	if root then split(cast, Fx.holder(cast, "Brace", root.Position), Fx.floor(cast, root.Position) + UP * 0.02, Fx.turn(root.CFrame.LookVector, between(25, 60)), 6, 2.4, cast.Windup + 0.9, THUNDER.Edge) end
	voice(cast, "HeavenlyLightningSpear", "Startup")
	if not root then return end
	local h = Fx.holder(cast, "SpearRaised", root.Position)
	local pose = lance(h)
	local function held(): (Vector3, Vector3) -- over the casting shoulder, point forward and up: beside the head, not across it
		local look = root.CFrame.LookVector
		local side = look:Cross(UP)
		return root.Position + side * 2.1 + UP * 2.4, (look + UP * 0.42 + side * 0.12).Unit
	end
	local seed = between(0, 6)
	local most = cast.Windup + 4 -- held until it is thrown, or until gather gives the cast up
	Fx.drive(cast, most, function(x)
		if not root.Parent or cast.Bag.Released then h:ClearAllChildren(); return end
		local k = math.min(1, x * most / cast.Windup)
		local at, way = held()
		local grown = k ^ 1.4
		local shake = Vector3.new(math.sin(x * most * 55 + seed), math.sin(x * most * 67), math.cos(x * most * 61)) * 0.09 * k -- it strains against the hand
		pose(at + way * 6.5 * grown + shake, at - way * 4.5 * grown + shake, UP:Cross(way).Unit * -1, 0.25 + 0.75 * grown, math.min(1, k * 4))
	end)
	-- the sky lets go of it: one long crooked bolt into the hand
	Kit.after(cast.Trove, cast.Windup * 0.5, function()
		if cast.Bag.Released then return end
		local at, way = held()
		local aside = way:Cross(UP).Unit
		local called = Fx.holder(cast, "SpearCalled", at)
		bolt(cast, called, crook(at + UP * 34 + aside * 13 + way * 12, at + way * 2, 4, 2.4), 2.2, 3.4, 0.32, THUNDER, true)
		sparks(Fx.holder(cast, "SpearCaught", at + way * 2, UP), THUNDER, 12, 34, 80)
	end)
end
function Spear.release(cast: any, at: Vector3, data: any)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at + Vector3.new(0, 0, -80)
	local travel = math.max(0.05, tonumber(data.travel) or 0.5)
	open(cast, "HeavenlyLightningSpear", travel + 3)
	voice(cast, "HeavenlyLightningSpear", "Release")
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local long = way.Magnitude
	local heavy = if math.random() < 0.5 then -1 else 1
	local side = forward:Cross(UP) * heavy
	cast.Bag.From, cast.Bag.Side, cast.Bag.Pinned = at, side, 0
	local h = Fx.holder(cast, "SpearFlight", at + forward * 2, forward)
	-- the throw kicks back: storm and the floor behind the caster blown out
	local feet = Fx.floor(cast, at)
	heave(cast, { { at + forward + side * 1.4, side - forward * 0.8 + UP * 0.6, 3.6, 34, 8 } }, STORM, nil, 0.6)
	dust(cast, feet + UP * 0.4 - forward, side * 0.5 - forward + UP * 0.3, 9, 5.5, 26)
	rocks(cast, feet, 3, 20, rgb(64, 62, 64), side - forward)
	-- the spear, dipping to bury itself over the last tenth of its way
	local pose = lance(h)
	local floorEnd = Fx.floor(cast, to)
	local lands = (floorEnd - to).Magnitude < 12
	Fx.drive(cast, travel + 0.1, function(k)
		local x = math.min(1, k * (travel + 0.1) / travel)
		local tip = at + way * x + (if lands then (floorEnd - to) * math.clamp((x - 0.88) / 0.12, 0, 1) ^ 2 else Vector3.zero)
		local tail = math.min(16, 1 + long * x) -- grows out of the hand: any of it behind the thrower sweeps past the camera
		pose(tip + forward * 2, tip - way.Unit * tail, side, math.clamp(tail / 4, 0.4, 2), 1 - math.clamp((k * (travel + 0.1) - travel) / 0.1, 0, 1))
	end)
	-- what it tears open as it passes: storm flung off the line, up and to one side, round one heavy run of lightning
	local spots = {}
	for n, r in RENT do spots[n] = { at + way * r[1] + side * r[2] + UP * r[3], forward + side * r[7] + UP * r[8], r[4], r[5], r[6], travel * r[1] } end
	heave(cast, spots, STORM, THUNDER, 0.75)
	local function on(c: { number }): Vector3 return at + way * c[1] + side * c[2] + UP * c[3] end
	for n = 1, #WAY - 1 do
		Kit.after(cast.Trove, travel * WAY[n][1], function() bolt(cast, h, { on(WAY[n]), on(WAY[n + 1]) }, WAY[n][4], WAY[n + 1][4], 0.28 + n % 2 * 0.1, THUNDER) end)
	end
	for _, f in FORKS do
		Kit.after(cast.Trove, travel * f[1], function()
			local from = at + way * f[1] + UP * 0.6
			local tip = from + side * f[2] + UP * f[3] + forward * 5
			bolt(cast, h, crook(from, if f[3] < 0 then Fx.floor(cast, tip) else tip, 2, 0.9), f[4], f[4] * 0.5, 0.24, THUNDER)
		end)
	end
	gouge(cast, at + forward * 2.5, at + way * 0.5, 1.9, travel * 0.5, 2.6)
	for _, f in { { 0.07, 1.3, 1 }, { 0.2, 1.8, 1.9 }, { 0.36, -1.4, 1.3 } } do -- floor turned over beside the scar
		Kit.after(cast.Trove, travel * f[1], function()
			local spot, out = Fx.floor(cast, at + way * f[1]), side * math.sign(f[2])
			slab(cast, spot + side * f[2], out, forward, f[3])
			dust(cast, spot + UP * 0.3, out + forward * 0.6 + UP * 0.6, 4, 3.5 + f[3], 22)
			rocks(cast, spot, 1, 22, rgb(64, 62, 64), out)
		end)
	end
	Kit.after(cast.Trove, travel, function()
		if not lands then return end
		local spot = Fx.holder(cast, "SpearEnd", floorEnd, UP)
		heave(cast, { { floorEnd, UP - forward * 0.3 + side * 0.4, 6.5, 80, 10 } }, STORM, THUNDER, 1)
		bolt(cast, spot, crook(floorEnd, floorEnd + UP * 16 + side * 7, 4, 1.6), 5, 3, 0.4, THUNDER)
		brand(cast, floorEnd, side, 7, 2.6)
		split(cast, spot, floorEnd + UP * 0.03, Fx.turn(forward, -20 * heavy), 9, 3, 2.4, THUNDER.Edge)
		slab(cast, floorEnd + side * 2.6 + forward, side, forward, 2.4)
		rocks(cast, floorEnd, 6, 32, rgb(64, 62, 64), (forward + side).Unit)
		dust(cast, floorEnd + UP * 0.4, side + forward * 0.5 + UP * 0.6, 12, 7, 30)
	end)
end
-- The hit: a tall leaning burst, and the sky driven down through the body into the floor to hold it there. The first one met
-- takes the whole of it, those behind a lesser one.
function Spear.hit(cast: any, at: Vector3)
	riven(cast, at)
	if not cast.Bag.Folder or not cast.Bag.From then return end
	cast.Bag.Pinned += 1
	local first, k = cast.Bag.Pinned == 1, 0.62 ^ math.min(2, cast.Bag.Pinned - 1)
	local forward, side = Fx.flatUnit(at - cast.Bag.From, -Vector3.zAxis), cast.Bag.Side
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Pinned", at, UP)
	heave(cast, { { at, UP + forward * 0.3 + side * 0.25, 5.8 * k, 80 * k, 10 }, { floor + UP * 0.5, forward + side * 0.5 + UP * 0.35, 4 * k, 34 * k, 6 } }, STORM, THUNDER, 0.8)
	if first then heave(cast, { { at + UP * 2, UP * 1.2 + side * 0.9, 5, 66, 9, 0.02 } }, STORM, THUNDER, 0.8) end
	if first then brand(cast, floor + forward, (forward + side * 0.6).Unit, 5.5, 2.6) end
	rocks(cast, floor, math.ceil(6 * k), 32, rgb(64, 62, 64), forward + side * 0.6)
	dust(cast, floor + UP * 0.4, forward + side * 0.7 + UP * 0.6, math.ceil(9 * k), 6 * k, 32)
	if not first then return end
	bolt(cast, h, crook(at + UP * 21 - forward * 5 + side * 8, floor + forward * 1.6, 2, 1.5), 7, 9, 0.42, THUNDER, true)
	split(cast, h, floor + UP * 0.03, Fx.turn(forward, between(-25, 25)), 7, 2.6, 2.6, THUNDER.Edge)
	Fx.glow(cast, Fx.holder(cast, "PinLight", at + UP * 3), THUNDER.Mid, 20, 1.6, nil, 0.7)
	slab(cast, floor + forward * 2.4 + side * 1.6, side, forward, 2)
	linger(cast, floor + forward, forward, 5, 1.9)
end
Shows.HeavenlyLightningSpear = Spear

------------------------------------------------------------------------------------------------------------------------
-- Thunderfall: the caster leaves as lightning along the server's line (180 studs a second) and comes down on whoever is met,
-- or at the end of it: the sky lands with them, and the floor breaks out to the true 9 studs, most of it one way.
------------------------------------------------------------------------------------------------------------------------
local Fall = {}
local FLIGHT = { { 0, 0, -1.4 }, { 0.12, 1.6, 0.6 }, { 0.3, -1.4, 2.6 }, { 0.41, 0.8, 1.2 }, { 0.68, -1.7, 2.9 }, { 1, 0, 0 } } -- the crooked way there: share, aside, up
function Fall.startup(cast: any)
	gather(cast, "Thunderfall", THUNDER)
	lead(cast, 2, THUNDER.Mid, 16, 1.2, 0.7)
	brace(cast, THUNDER)
	voice(cast, "Thunderfall", "Startup")
	local root = cast.Entity.Root
	if not root then return end
	-- the charge climbs the body out of the floor, each arc higher than the last
	local h = Fx.holder(cast, "Climb", root.Position)
	for n, c in { { 0.12, 2.2, -1.2 }, { 0.5, -2.6, 0.8 }, { 0.82, 1.7, 2.8 } } do
		Kit.after(cast.Trove, cast.Windup * c[1], function()
			if not root.Parent then return end
			local side = root.CFrame.LookVector:Cross(UP)
			bolt(cast, h, crook(Fx.floor(cast, root.Position + side * c[2] * 1.4), root.Position + side * c[2] * 0.4 + UP * c[3], 2, 0.7), 1.4 + n * 0.6, 2.4 + n * 0.6, 0.28, THUNDER)
		end)
	end
	-- air and dust dragged up round them, off to one side
	Fx.burst(Fx.holder(cast, "Updraught", Fx.floor(cast, root.Position) + root.CFrame.LookVector * 1.6 - root.CFrame.LookVector:Cross(UP) * 2.4, UP, Vector3.new(3, 3, 0.1)), 6, { Texture = TEX.Smoke, Color = fade(STONE, THUNDER.Body), LightEmission = 0.05, LightInfluence = 0.7, Size = seq({ { 0, 1.2 }, { 1, 4 } }),
		Transparency = seq({ { 0, 1 }, { 0.3, 0.5 }, { 1, 1 } }), Lifetime = range(0.5, 0.9), Speed = range(4, 13), Drag = 1, SpreadAngle = Vector2.new(12, 12), RotSpeed = range(-80, 80) })
end
function Fall.release(cast: any, at: Vector3, data: any)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at
	local travel = math.max(0.02, tonumber(data.travel) or 0.3)
	open(cast, "Thunderfall", travel + 3.6)
	voice(cast, "Thunderfall", "Release")
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local heavy = if math.random() < 0.5 then -1 else 1
	local side = forward:Cross(UP) * heavy
	cast.Bag.From, cast.Bag.Landed = at, false
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "TakeOff", at, (UP + forward * 0.5).Unit)
	-- where they stood: the floor stamped in, everything loose blown out behind
	Fx.burst(h, 1, { Texture = TEX.Burst, Color = fade(THUNDER.Core, THUNDER.Mid), Size = seq({ { 0, 4 }, { 0.4, 6.5 }, { 1, 7.5 } }), Lifetime = range(0.2), Speed = range(0), Transparency = seq({ { 0, 0.15 }, { 0.5, 0.45 }, { 1, 1 } }), Rotation = range(-60, 60), ZOffset = 0.5 })
	Fx.mark(Fx.holder(cast, "TakeOffCrack", floor), TEX.Crack, rgb(7, 8, 11), seq({ { 0, 3 }, { 0.05, 6.5 }, { 1, 6.5 } }), 2.2, seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }))
	dust(cast, floor + UP * 0.4, side * 0.7 - forward + UP * 0.4, 9, 5, 24)
	rocks(cast, floor, 3, 20, rgb(64, 62, 64), side - forward)
	-- the way there, leg by leg at the server's pace; it stops where they land
	if way.Magnitude > 1 then
		for n = 1, #FLIGHT - 1 do
			local a, z = FLIGHT[n], FLIGHT[n + 1]
			Kit.after(cast.Trove, travel * a[1], function()
				if cast.Bag.Landed then return end
				bolt(cast, h, { at + way * a[1] + side * a[2] + UP * a[3], at + way * z[1] + side * z[2] + UP * z[3] }, 3 + n % 2 * 2.4, 4.6 - n % 2 * 1.4, 0.26 + n % 3 * 0.07, THUNDER, n % 2 == 1)
				local spot = Fx.floor(cast, at + way * (a[1] + z[1]) / 2)
				if n % 2 == 1 then split(cast, h, spot, Fx.turn(forward, between(-16, 16)), math.min(11, way.Magnitude * (z[1] - a[1]) * 0.7), 1.4 + n % 3 * 0.6, 1.6, THUNDER.Mid) end
				dust(cast, spot + UP * 0.3, forward + side * 0.5 + UP * 0.4, 3, 4, 18)
			end)
		end
	end
end
function Fall.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	cast.Bag.Landed = true
	local reach = data.range or 9
	local floor = Fx.floor(cast, at)
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local heavy = if math.random() < 0.5 then -1 else 1
	local side = forward:Cross(UP) * heavy
	local toward = (forward + side * 0.8).Unit -- it breaks on past the foe and to one side
	local h = Fx.holder(cast, "Fallen", floor, (UP + toward * 0.5).Unit)
	Fx.glow(cast, Fx.holder(cast, "FallLight", floor + UP * 5), THUNDER.Mid, 26, 1.8, nil, 0.9)
	-- the bolt they came down in: huge, crooked, slanting in from over the shoulder, with what it tears off it on one side only
	local path = crook(floor + UP * 50 - forward * 10 - side * 17, floor + UP * 0.2, 4, 3.4)
	bolt(cast, h, path, 8, 13, 0.55, THUNDER, true)
	bolt(cast, h, crook(path[3], path[3] + side * 15 - UP * 11 + forward * 3, 2, 1.6), 5, 2.4, 0.4, THUNDER)
	bolt(cast, h, { path[4], path[4] + side * 7 - UP * 3 }, 2.6, 1.4, 0.3, THUNDER)
	Fx.burst(h, 1, { Texture = TEX.Burst, Color = fade(THUNDER.Core, THUNDER.Edge), Size = seq({ { 0, 7 }, { 0.4, 13 }, { 1, 15 } }), Lifetime = range(0.26), Speed = range(0), Transparency = seq({ { 0, 0.1 }, { 0.5, 0.4 }, { 1, 1 } }), Rotation = range(-heavy * 25, 0), ZOffset = 1.5 })
	Fx.burst(h, 2, { Texture = TEX.Burst, Color = ColorSequence.new(THUNDER.Body), LightEmission = 0, Size = seq({ { 0, 8 }, { 0.4, 15 }, { 1, 17 } }), Lifetime = range(0.36), Speed = range(0), Transparency = seq({ { 0, 0.3 }, { 0.5, 0.55 }, { 1, 1 } }), ZOffset = -1 })
	-- the floor: driven in under them, split unevenly out to the true edge, slabs stood up on the side it broke to
	Fx.mark(Fx.holder(cast, "Crater", floor + toward * 1.2), TEX.Crack, rgb(6, 7, 10), seq({ { 0, 6 }, { 0.04, 15 }, { 1, 15 } }), 3.3, seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }))
	for n, m in { { 10, 0.4, 11 }, { -70, 0.35, 6 }, { 150, 0.3, 4.5 } } do
		Fx.mark(Fx.holder(cast, "Scorch", floor + Fx.turn(toward, m[1]) * reach * m[2] + UP * n * 0.007), TEX.Smoke, rgb(8, 9, 13), seq({ { 0, m[3] * 0.6 }, { 0.06, m[3] }, { 1, m[3] * 1.05 } }), between(2.6, 3.2), seq({ { 0, 0.2 }, { 0.7, 0.45 }, { 1, 1 } }))
	end
	for n, c in { { 6, 1.02, 4.4 }, { 46, 0.64, 2.4 }, { -37, 0.78, 2.8 }, { 118, 0.4, 1.4 }, { -128, 0.94, 1.7 } } do
		local out = Fx.turn(toward, c[1] + between(-8, 8))
		split(cast, h, floor + out * 0.8 + UP * n * 0.006, out, reach * c[2] - 0.8, c[3], between(2.7, 3.3), if n == 4 then nil else THUNDER.Edge)
	end
	brink(cast, floor, THUNDER, 4.4, 0.6, function(t) return 2 + (reach - 2) * (1 - (1 - math.min(1, t / 0.15)) ^ 2), 1 - math.clamp((t - 0.24) / 0.34, 0, 1) end)
	for _, b in { { 9, 0.44, 4 }, { 36, 0.66, 1.9 }, { -21, 0.7, 2.6 }, { 22, 0.88, 1.1 }, { 74, 0.42, 1.2 }, { -142, 0.5, 1 } } do
		local out = Fx.turn(toward, b[1])
		slab(cast, floor + out * reach * b[2], out, forward, b[3])
	end
	rocks(cast, floor, 10, 36, rgb(60, 60, 64), toward)
	dust(cast, floor + UP * 0.5, toward + UP * 0.35, 15, 9, 44)
	dust(cast, floor + UP * 0.5, Fx.turn(toward, 96) + UP * 0.3, 6, 6, 28)
	dust(cast, floor + UP * 0.5, Fx.turn(toward, -110) + UP * 0.3, 4, 5, 22)
	-- a dark burst of storm that goes up after the light and hangs
	Fx.burst(Fx.holder(cast, "Storm", floor + toward, (UP + toward * 0.45).Unit, Vector3.new(4, 3, 0.2)), 10, { Texture = TEX.Smoke, Color = fade(rgb(46, 58, 84), THUNDER.Body), LightEmission = 0.05, LightInfluence = 0.4, Size = seq({ { 0, 2.5 }, { 0.4, 6 }, { 1, 10 } }),
		Transparency = seq({ { 0, 0.6 }, { 0.15, 0.4 }, { 0.6, 0.65 }, { 1, 1 } }), Lifetime = range(0.9, 2), Speed = range(5, 34), Drag = 2.6, SpreadAngle = Vector2.new(24, 24), RotSpeed = range(-40, 40), ZOffset = -0.8 })
	sparks(h, THUNDER, 24, 74, 48)
	linger(cast, floor, toward, reach, 2.4)
end
Fall.hit = pierced
Shows.Thunderfall = Fall

------------------------------------------------------------------------------------------------------------------------
-- Sutra of Mending: a loose strand of raw jade swings between the hands while the caster counts it. The string breaks: the beads
-- skip out over the floor, no two as far, out to where the chant still mends, and roll after the caster as they walk. At each pulse
-- mist runs out low from the caster's feet, each bead jumps and flares as it is reached, and it climbs into whoever was mended. The
-- beads alone show how far it mends: there is no edge drawn, because an edge that far out can only look like a ring.
------------------------------------------------------------------------------------------------------------------------
local Sutra = {}
local MEND, CHANT = 12, 2.25 -- SpellSchema SutraOfMending.Radius; seconds from the release to the last pulse
local RUN = 0.42 -- seconds a pulse takes to reach MEND
type Bead = { Part: BasePart, Size: number, Mist: ParticleEmitter, Flare: ParticleEmitter, Lit: number, Turn: CFrame, From: Vector3?, Out: Vector3, Late: number, Fall: number, Y: number, Jump: number }
local function strand(cast: any): { Bead }
	local beads: { Bead } = {}
	for n = 1, Fx.count(22) do
		local size = (if n == 1 then 1 elseif n % 7 == 0 then 0.7 else between(0.4, 0.62))
		local tone = if n % 7 == 0 then rgb(64, 48, 30) else rgb(24, 66, 52):Lerp(rgb(84, 140, 110), math.random() ^ 2) -- a few of old bronze
		local part = shard("Bead", tone, Vector3.new(size, size * between(0.75, 1), size * between(0.8, 1.15)), cast.Bag.Folder)
		if cast.Entity.Root then part.CFrame = cast.Entity.Root.CFrame end -- a chant seen only from its release breaks from here
		beads[n] = { Part = part, Size = size, Turn = CFrame.Angles(between(0, 6), between(0, 6), between(0, 6)), Out = Vector3.zero, Late = 0, Fall = 0, Y = 0, Jump = -9, Lit = -9,
			Flare = Fx.burst(part, 0, { Texture = TEX.Fire, Color = fade(MIST, MIST_DEEP), Brightness = 3, LightEmission = 0.35, EmissionDirection = Enum.NormalId.Top, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(1.1), SpreadAngle = Vector2.new(28, 28),
				Size = seq({ { 0, 0.6 + size }, { 0.35, 1.6 + 1.8 * size }, { 1, 0.6 } }), Transparency = seq({ { 0, 0.15 }, { 0.5, 0.35 }, { 1, 1 } }), Lifetime = range(0.25, 0.6), Speed = range(4, 13), Drag = 2 }),
			Mist = Fx.burst(part, 0, { Texture = TEX.Smoke, Color = fade(JADE.Mid, JADE.Body), LightEmission = 0.3, LightInfluence = 0.4, EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, 0.5 }, { 0.4, 1.6 + size }, { 1, 2.6 + size } }),
				Transparency = seq({ { 0, 1 }, { 0.2, 0.45 }, { 0.6, 0.7 }, { 1, 1 } }), Lifetime = range(0.5, 1.2), Speed = range(0.6, 3), SpreadAngle = Vector2.new(70, 70), Drag = 1.5, RotSpeed = range(-50, 50) }) }
	end
	return beads
end
-- One loop for the beads, from the first click to the last light: on the string, then loose on the floor.
local function carry(cast: any, beads: { Bead })
	local hands, age, broke = Kit.hands(cast.Entity.Model), 0, nil :: number?
	local last, turn, rolled = Vector3.zero, 0, 0
	Kit.add(cast.Trove, RunService.Heartbeat:Connect(function(dt: number)
		age += dt
		local root = cast.Entity.Root
		if not root or not root.Parent then return end
		if not cast.Bag.Released then
			local a = if hands[1] then hands[1].Position else root.Position
			local b = if hands[2] then hands[2].Position else a
			local look = root.CFrame.LookVector
			for n, bead in beads do -- it hangs heavier toward one hand, and slips a bead at a time
				local x = ((n - 1) / #beads + math.floor(age * 5) / #beads * 0.5) % 1
				local sway = math.sin(age * 3.1 + x * 4)
				bead.Part.CFrame = CFrame.new(a:Lerp(b, x) + look * (0.35 + 0.12 * sway) - Vector3.yAxis * 2.6 * x ^ 0.7 * (1 - x) + root.CFrame.RightVector * 0.1 * sway) * bead.Turn
			end
			return
		end
		if not broke then broke, last = age, root.Position end
		local t = age - broke :: number
		cast.Bag.Loose = t
		local move = root.Position - last
		last = root.Position
		rolled += Vector3.new(move.X, 0, move.Z).Magnitude
		turn = turn % #beads + 1
		local gone = math.clamp((t - CHANT - 0.45) / 0.6, 0, 1)
		for n, bead in beads do
			local k = math.clamp((t - bead.Late) / bead.Fall, 0, 1)
			local on = k * (0.72 + 0.28 * math.clamp((t - bead.Late - bead.Fall) / 0.5, 0, 1) ^ 0.5) -- it skips on after it lands
			local at = Vector3.new(root.Position.X, 0, root.Position.Z) + bead.Out * on
			if n == turn then bead.Y = Fx.floor(cast, Vector3.new(at.X, root.Position.Y, at.Z)).Y end -- one ray a frame: each bead has the floor under itself
			local from = bead.From or bead.Part.Position
			bead.From = from
			local low = bead.Y + bead.Size * 0.4
			local jump = math.clamp((t - bead.Jump) / 0.38, 0, 1)
			local skip = math.max(0, t - bead.Late - bead.Fall)
			local up = 3.4 * (1 - k) * 4 * k * 0.5 + (if k >= 1 then 0.9 * math.abs(math.sin(skip * 11)) * math.exp(-skip * 7) else 0) + (0.8 + bead.Size * 2) * 4 * jump * (1 - jump)
			local flat = if k < 1 then Vector3.new(from.X, 0, from.Z):Lerp(at, k) else at
			local spin = (bead.Out.Magnitude * on + rolled) / math.max(bead.Size, 0.2) + jump * 5
			bead.Part.CFrame = (CFrame.new(flat.X, (if k < 1 then from.Y + (low - from.Y) * k * k else low) + up - gone * bead.Size, flat.Z) * CFrame.lookAt(Vector3.zero, Fx.flatUnit(bead.Out, Vector3.zAxis)) * CFrame.Angles(-spin * 0.5, 0, 0)) * bead.Turn
			bead.Part.Transparency = gone
			bead.Mist.Rate = if k >= 1 and t < CHANT + 0.3 then Fx.count(4) else 0
			if t >= bead.Jump and bead.Lit ~= bead.Jump and k >= 1 then
				bead.Lit = bead.Jump
				bead.Flare:Emit(Fx.count(if bead.Size > 0.65 then 5 else 3)); bead.Mist:Emit(Fx.count(2))
			end
		end
	end))
end
function Sutra.startup(cast: any)
	gather(cast, "SutraOfMending", JADE)
	Sfx.score(cast, "Sutra", "Startup")
	cast.Bag.Beads = strand(cast)
	carry(cast, cast.Bag.Beads)
end
-- Low mist run out over the floor in tongues of unlike length, the longest toward `toward`; it never closes round the caster.
local function washOut(cast: any, floor: Vector3, toward: Vector3, share: number)
	for n, s in { { 0, 1 }, { 58, 0.62 }, { -71, 0.85 }, { 128, 0.45 }, { -149, 0.7 } } do -- degrees, how far
		local out = Fx.turn(toward, s[1] + between(-12, 12))
		local h = Fx.holder(cast, "MendMist", floor + out * 1.4 + UP * 0.5, (out + UP * 0.05).Unit, Vector3.new(2.6, 0.5, 0.4))
		Fx.burst(h, math.ceil(11 * s[2] * share), { Texture = TEX.Smoke, Color = fade(JADE.Mid:Lerp(JADE.Edge, 0.25), JADE.Body), LightEmission = 0.3, LightInfluence = 0.4, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.7),
			Size = seq({ { 0, 1.2 }, { 0.4, 3.6 * s[2] + 1 }, { 1, 5 * s[2] + 1.4 } }), Transparency = seq({ { 0, 0.5 }, { 0.3, 0.45 }, { 1, 1 } }), Lifetime = range(0.45, 0.95), Speed = range(9 * s[2], 38 * s[2]), Drag = 2.6, SpreadAngle = Vector2.new(20, 3) })
		if n < 4 then Fx.burst(h, math.ceil(6 * share), { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), Size = seq({ { 0, 0.9 }, { 1, 0.1 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.25, 0.6), Speed = range(10, 34) , Drag = 2,
			SpreadAngle = Vector2.new(26, 10), Acceleration = Vector3.new(0, -14, 0) }) end
	end
end
function Sutra.release(cast: any, at: Vector3)
	open(cast, "SutraOfMending", CHANT + 1.7)
	Sfx.score(cast, "Sutra", "Release")
	if not cast.Bag.Beads then cast.Bag.Beads = strand(cast); carry(cast, cast.Bag.Beads) end -- seen only from its release on
	local beads: { Bead } = cast.Bag.Beads
	local root, floor, heavy = cast.Entity.Root, Fx.floor(cast, at), between(0, 6.28)
	local forward = if root then Fx.flatUnit(root.CFrame.LookVector, -Vector3.zAxis) else -Vector3.zAxis
	for n, bead in beads do
		local a = (n * 0.618034 % 1) * 2 * math.pi
		a += 0.6 * math.sin(a + heavy) -- they crowd to one side
		bead.Out = Vector3.new(math.cos(a), 0, math.sin(a)) * MEND * (if n % 3 == 0 then between(0.28, 0.62) else between(0.76, 0.97)) -- most of them lie near the reach: that is what shows it
		bead.Late, bead.Fall, bead.Y = between(0, 0.1), between(0.3, 0.52), floor.Y
	end
	lead(cast, 0, JADE.Edge, 13, 0.9, 1.6)
	washOut(cast, floor, Fx.turn(forward, between(-50, 50)), 1)
	dust(cast, floor + UP * 0.3, forward + UP * 0.5, 4, 3, 9)
end
-- The mending goes into a body: two strands of mist, one thick and one thin, climb it from the floor and are gone at the chest.
local function mended(cast: any, entity: any)
	local root = entity and entity.Root
	if not root or not root.Parent then return end
	local start, way = between(0, 360), if math.random() < 0.5 then -1 else 1
	for n, great in { 1, 0.55 } do
		local h = Fx.holder(cast, "MendClimb", root.Position - UP * 2.6, UP)
		local mist = Fx.burst(h, 0, { Texture = TEX.Smoke, Color = fade(JADE.Edge:Lerp(JADE.Mid, 0.4), JADE.Body), LightEmission = 0.4, LightInfluence = 0.3, Orientation = ALONG, Rotation = range(-20, 20), Squash = NumberSequence.new(0.8),
			Size = seq({ { 0, 0.9 * great }, { 0.4, 1.7 * great }, { 1, 2.1 * great } }), Transparency = seq({ { 0, 0.35 }, { 0.5, 0.6 }, { 1, 1 } }), Lifetime = range(0.25, 0.6), Speed = range(1, 5), SpreadAngle = Vector2.new(24, 24) })
		local hot = Fx.burst(h, 0, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Gold), Orientation = ALONG, Rotation = range(0), Size = seq({ { 0, 0.7 * great }, { 1, 0.08 } }), Transparency = Fx.HOT, Lifetime = range(0.2, 0.5), Speed = range(2, 9), SpreadAngle = Vector2.new(30, 30) })
		Fx.drive(cast, 0.6, function(k)
			local x = math.clamp((k * 0.6 - (n - 1) * 0.1) / 0.5, 0, 1)
			local out = Fx.turn(Vector3.zAxis, start + n * 150 + way * 230 * x * (if n == 1 then 1 else -0.8))
			local p = root.Position + out * (1.9 - 1.5 * x * x) + UP * (-2.6 + 3.6 * x)
			h.CFrame = CFrame.lookAt(p, p + Fx.turn(out, way * 90) + UP)
			local on = root.Parent and x > 0 and x < 1
			mist.Rate, hot.Rate = if on then Fx.count(math.ceil(60 * great)) else 0, if on then Fx.count(math.ceil(44 * great)) else 0
		end)
	end
end
function Sutra.pulse(cast: any, at: Vector3, data: any, state: any)
	if not cast.Bag.Folder or not cast.Bag.Beads then return end
	Sfx.play(cast, "MendPulse", 0.85 + cast.Pulses * 0.05)
	local floor, now = Fx.floor(cast, at), cast.Bag.Loose or 0
	washOut(cast, floor, Fx.turn(Vector3.zAxis, cast.Pulses * 137 + between(-20, 20)), 0.8)
	for _, bead in cast.Bag.Beads :: { Bead } do bead.Jump = now + RUN * bead.Out.Magnitude / MEND end
	if type(data) == "table" and type(data.healed) == "table" and state then
		for _, id in data.healed do mended(cast, state:Get(id)) end
	end
end
Shows.SutraOfMending = Sutra

local SpellShows = { Looks = Shows, Parts = { rocks = rocks, slab = slab, split = split, wrap = wrap }, wards = Aegis.standing } -- Parts: BossImpacts builds with the same pieces
-- The wards outlive their casts, so the showcase clears them when it goes.
function SpellShows.clear()
	for _, ward in table.clone(wards) :: any do Kit.clean(ward.Trove) end
end

return table.freeze(SpellShows)
