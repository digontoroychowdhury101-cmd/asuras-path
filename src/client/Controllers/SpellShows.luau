--!strict
-- The looks of the everyday spells, one table each, played by SkillShowcase. The server owns every hit; these only draw it,
-- at the true reach. Each spell is built the same way: a soft dark body, a bright core that is gone in a fifth of a second,
-- sparks, and a mark on the floor that outlives them.
-- One switch: these draw only while Workspace has the attribute AsuraNewSpellLooks = true; without it SpellVfx does.
local RunService = game:GetService("RunService")
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Sfx = require(script.Parent.SkillAudio)
local Shows: { [string]: any } = {}

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP = Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel
local ACROSS = Enum.ParticleOrientation.VelocityPerpendicular

-- Dark body, mid, bright edge, core: one family for each discipline (VFX_STANDARD section 2).
local THUNDER = { Body = rgb(19, 32, 58), Mid = rgb(92, 158, 224), Edge = rgb(159, 208, 255), Core = rgb(240, 248, 255) }
local FLAME = { Body = rgb(37, 30, 30), Mid = rgb(214, 74, 36), Edge = rgb(255, 150, 72), Core = rgb(255, 226, 176) }
local ABYSS = { Body = rgb(26, 11, 14), Mid = rgb(158, 48, 62), Edge = rgb(255, 59, 78), Core = rgb(255, 214, 218) }
local JADE = { Body = rgb(26, 40, 40), Mid = rgb(74, 142, 122), Edge = rgb(95, 224, 185), Core = rgb(232, 255, 246), Gold = rgb(226, 184, 104) }
local STONE = rgb(98, 92, 86)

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
	for _, hand in Kit.hands(cast.Entity.Model) do
		local a = Kit.attach(cast.Trove, hand, Vector3.zero, "SpellGather")
		local motes = Fx.burst(a, 6, { Texture = TEX.Spark, Color = fade(colors.Mid, colors.Core), Size = seq({ { 0, 0.1 }, { 1, 0.5 } }), Orientation = ALONG,
			Lifetime = range(0.14, 0.24), Speed = range(-9, -6), SpreadAngle = Vector2.new(180, 180), Transparency = seq({ { 0, 1 }, { 0.5, 0.2 }, { 1, 0.6 } }) })
		motes.Rate = Fx.count(40)
		local heat = Fx.burst(a, 1, { Texture = TEX.Glow, Color = ColorSequence.new(colors.Mid), Size = seq({ { 0, 0.8 }, { 1, 1.8 } }), Speed = range(0),
			Lifetime = range(0.25), Transparency = seq({ { 0, 1 }, { 0.4, 0.55 }, { 1, 1 } }), LockedToPart = true })
		heat.Rate = 9
		cast.Bag[hand.Name] = { motes, heat }
		Kit.after(cast.Trove, cast.Windup, function() motes.Enabled = false; heat.Enabled = false end)
	end
end

-- The cast's light: it starts with the cast, so it is up when the blow lands though it may never rise faster than MinRamp.
local function lead(cast: any, ahead: number, color: Color3, reach: number, peak: number, fall: number)
	local root = cast.Entity.Root
	if root then Fx.glow(cast, Fx.holder(cast, "Castlight", root.Position + root.CFrame.LookVector * ahead), color, reach, peak, 0.35, fall) end
end

-- A split piece of stone: a wedge, so nothing thrown up is a cube.
local function shard(name: string, tone: Color3, size: Vector3, parent: Instance): BasePart
	local p = Instance.new("WedgePart")
	p.Name, p.Color, p.Size, p.Material = name, tone, size, Enum.Material.Slate
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

-- What a struck body shows, in place of the old flat ring.
local function struck(cast: any, at: Vector3, colors: any)
	if not cast.Bag.Folder then return end
	local h = Fx.holder(cast, "Struck", at)
	Fx.burst(h, 1, { Texture = TEX.Star, Color = ColorSequence.new(colors.Core), Size = seq({ { 0, 3.4 }, { 1, 4.2 } }), Lifetime = range(0.12), Speed = range(0), Transparency = Fx.HOT, ZOffset = 1.5 })
	Fx.burst(h, 9, { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, 0.9 }, { 1, 0.2 } }), Orientation = ALONG, Lifetime = range(0.18, 0.34),
		Speed = range(16, 34), Drag = 3, SpreadAngle = Vector2.new(180, 180), Transparency = Fx.HOT })
end

-- Small fires left burning on the floor round a holder.
local function licks(host: Instance, n: number, size: number)
	for _, wait in { range(0.3, 0.6), range(0.7, 1.1) } do
		Fx.burst(host, n, { Texture = TEX.Fire, Color = fade(rgb(255, 190, 130), rgb(150, 40, 28)), LightEmission = 0.7, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(70, 70),
			Size = seq({ { 0, size * 0.4 }, { 0.3, size }, { 1, size * 0.2 } }), Squash = NumberSequence.new(0.5), Rotation = range(-20, 20), Transparency = seq({ { 0, 0.6 }, { 0.3, 0.2 }, { 1, 1 } }),
			Lifetime = wait, Speed = range(1, 6), Drag = 3, Acceleration = UP * 5 })
	end
end

-- Stone thrown up, and slabs of floor that stand and sink back.
local function rocks(cast: any, floor: Vector3, count: number, speed: number, tone: Color3)
	for _ = 1, Fx.count(count) do
		local a = math.random() * 2 * math.pi
		local size = 0.3 + math.random() * 0.5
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

------------------------------------------------------------------------------------------------------------------------
-- Dragon's Maw: three breaths of fire out of the hand, filling the real cone (20 studs, 65 degrees).
------------------------------------------------------------------------------------------------------------------------
local Maw = {}
local MAW_HALF = 32.5
function Maw.startup(cast: any)
	gather(cast, "DragonsMaw", FLAME)
	lead(cast, 8, FLAME.Edge, 22, 2.2, 0.9)
	Sfx.play(cast, "MawIntake")
end
function Maw.release(cast: any)
	open(cast, "DragonsMaw", 3)
end
function Maw.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 20
	local floor = Fx.floor(cast, at)
	local mouth = Fx.holder(cast, "Breath", at + forward * 1.6 + UP * 0.5, forward)
	Sfx.play(cast, "MawBreath", 0.85 + cast.Pulses * 0.08)
	local fan = Fx.fan(cast, "Breath", at + forward * 1.6 + UP * 0.5, forward, { -21, 0, 21 })
	-- soot first, so the fire draws over it and it is what is left hanging
	Fx.spray(fan, 3, { Texture = TEX.Smoke, Color = ColorSequence.new(FLAME.Body), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, 1.4 }, { 0.4, 5 }, { 1, 8 } }),
		Transparency = seq({ { 0, 1 }, { 0.25, 0.5 }, { 0.6, 0.7 }, { 1, 1 } }), Lifetime = range(0.5, 0.8), Speed = range(18, 50), Drag = 2.6, SpreadAngle = Vector2.new(10, 10),
		Acceleration = UP * 6, RotSpeed = range(-60, 60), ZOffset = -0.5 })
	Fx.spray(fan, 6, { Texture = TEX.Fire, Color = fade(rgb(255, 214, 170), rgb(176, 52, 22)), LightEmission = 0.6, Size = seq({ { 0, 1 }, { 0.4, 3.6 }, { 1, 4.2 } }), Squash = NumberSequence.new(0.7), Orientation = ALONG,
		Transparency = seq({ { 0, 0.1 }, { 0.45, 0.25 }, { 1, 1 } }), Rotation = range(-25, 25), Lifetime = range(0.24, 0.4), Speed = range(34, 66), Drag = 2, SpreadAngle = Vector2.new(11, 7) })
	-- the hot front of the breath, drawn out along its flight
	Fx.spray(fan, 7, { Texture = TEX.Fire, Color = ColorSequence.new(rgb(255, 236, 205)), LightEmission = 1, Brightness = 1.6, Size = seq({ { 0, 1 }, { 0.5, 3 }, { 1, 1.5 } }), Squash = NumberSequence.new(2), Orientation = ALONG,
		Rotation = range(0), Transparency = seq({ { 0, 0.1 }, { 0.5, 0.3 }, { 1, 1 } }), Lifetime = range(0.16, 0.26), Speed = range(60, 92), Drag = 1.2, SpreadAngle = Vector2.new(10, 5) })
	Fx.spray(fan, 6, { Texture = TEX.Spark, Color = fade(FLAME.Edge, FLAME.Mid), Size = seq({ { 0, 0.8 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.5, 0.95), Speed = range(14, 48), Drag = 2, SpreadAngle = Vector2.new(14, 20), Acceleration = Vector3.new(0, -14, 0) })
	Fx.burst(mouth, 1, { Texture = TEX.Glow, Color = ColorSequence.new(FLAME.Core), Size = seq({ { 0, 3.4 }, { 1, 1.4 } }), Lifetime = range(0.16), Speed = range(0), Transparency = Fx.HOT, ZOffset = 1 })
	-- the throat: three torn streaks of flame driven down the cone, which give each breath its direction
	for n = -1, 1 do
		local out = Fx.turn(forward, n * 17)
		local s = Fx.strip(mouth, "Throat", TEX.Streak, fade(FLAME.Core, FLAME.Mid), nil)
		Fx.drive(cast, 0.34, function(k)
			local head = 1 - (1 - math.min(1, k * 1.7)) ^ 2
			Fx.span(s, mouth.Position + out * reach * 0.75 * math.max(0, k - 0.3), mouth.Position + out * reach * 0.92 * head - UP * 0.8 * head, 1, 7)
			Fx.show(s, 1 - k * k, 0.9, 0.7)
		end)
	end
	-- the jaws: two curls of fire that run the cone's edges and close on its far end
	for _, side in { -1, 1 } do
		local edge, turned = Fx.turn(forward, side * MAW_HALF), Fx.turn(forward, -side * 40)
		local jaw = Fx.strip(mouth, "Jaw", TEX.Streak, fade(FLAME.Edge, FLAME.Mid), { Segments = 14, FaceCamera = false })
		local under = Fx.strip(mouth, "JawBody", TEX.Band, ColorSequence.new(FLAME.Body), { Segments = 14, FaceCamera = false, LightEmission = 0, ZOffset = -0.2 })
		Fx.drive(cast, 0.42, function(k)
			local out = 1 - (1 - math.min(1, k * 2.2)) ^ 2
			local from, to = floor + forward * 2 + UP * 0.5, floor + edge * reach * (0.35 + 0.6 * out) + UP * (0.4 + 1.6 * out)
			local tilt = (UP * 0.55 + edge:Cross(UP) * side * -0.6).Unit
			for _, s in { jaw, under } do Fx.bend(s, from, to, edge, turned, tilt, reach * 0.3 * out) end
			jaw.Beam.Width0, jaw.Beam.Width1 = 2, 4 * (1 - k * 0.6)
			under.Beam.Width0, under.Beam.Width1 = 1.2, 5
			Fx.show(jaw, 0.95 * (1 - k * k), 0.9, 0.9)
			Fx.show(under, 0.55 * (1 - k), 0.9, 0.9)
		end)
		for n = 1, 3 do
			local lick = Fx.holder(cast, "JawFire", floor + edge * reach * n * 0.27 + UP * 0.3 * n)
			Kit.after(cast.Trove, n * 0.03, function() licks(lick, 4, 2.4) end)
		end
	end
	if cast.Pulses > 1 then return end
	-- one scorched fan for the whole spell, laid as the first breath reaches it
	for n = 1, 7 do
		local angle, far = ({ 0, -13, 13, -23, 23, -9, 9 })[n], ({ 6, 10, 10, 14.5, 14.5, 16.5, 16.5 })[n]
		Kit.after(cast.Trove, far / 60, function()
			local h = Fx.holder(cast, "Scorch", floor + Fx.turn(forward, angle) * far)
			Fx.mark(h, TEX.Smoke, rgb(12, 10, 10), seq({ { 0, 5 }, { 0.1, 7.5 }, { 1, 8 } }), 2.6, seq({ { 0, 1 }, { 0.08, 0.3 }, { 0.6, 0.45 }, { 1, 1 } }))
			Fx.mark(h, TEX.Glow, FLAME.Mid, seq({ { 0, 5 }, { 1, 8 } }), 1.5, seq({ { 0, 1 }, { 0.12, 0.45 }, { 1, 1 } }), 1)
			licks(h, 5, 1.6)
		end)
	end
end
function Maw.hit(cast: any, at: Vector3) struck(cast, at, FLAME) end
Shows.DragonsMaw = Maw

------------------------------------------------------------------------------------------------------------------------
-- Thunderclap Palm: one clap. A star at the palm, bolts through the short cone (8 studs, 65 degrees), a ring of air.
------------------------------------------------------------------------------------------------------------------------
local Palm = {}
function Palm.startup(cast: any)
	gather(cast, "ThunderclapPalm", THUNDER)
	lead(cast, 3, THUNDER.Mid, 16, 1.2, 0.35)
	Sfx.play(cast, "PalmSnap")
end
function Palm.release(cast: any)
	open(cast, "ThunderclapPalm", 2)
end
function Palm.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 8
	local floor = Fx.floor(cast, at)
	local palm = Fx.holder(cast, "Clap", at + forward * 3.3 + UP * 0.5, forward)
	Sfx.play(cast, "PalmClap")
	local fan = Fx.fan(cast, "Air", palm.Position, forward, { -20, 0, 20 })
	Fx.spray(fan, 3, { Texture = TEX.Smoke, Color = ColorSequence.new(THUNDER.Body), LightEmission = 0, Size = seq({ { 0, 1.5 }, { 0.3, 4.5 }, { 1, 6 } }), Transparency = seq({ { 0, 0.8 }, { 0.3, 0.72 }, { 1, 1 } }),
		Lifetime = range(0.4, 0.7), Speed = range(8, 34), Drag = 4, SpreadAngle = Vector2.new(14, 14), RotSpeed = range(-90, 90), ZOffset = -0.6 })
	-- the clap: a torn burst with a star in it, whole on its first frame and gone in a sixth of a second
	Fx.burst(palm, 1, { Texture = TEX.Burst, Color = ColorSequence.new(THUNDER.Edge), Size = seq({ { 0, 4 }, { 0.4, 5.5 }, { 1, 6 } }), Lifetime = range(0.17), Speed = range(0), Transparency = seq({ { 0, 0.25 }, { 0.5, 0.45 }, { 1, 1 } }), Rotation = range(-12, 12), ZOffset = 1.2 })
	Fx.burst(palm, 1, { Texture = TEX.Star, Color = ColorSequence.new(THUNDER.Core), Size = seq({ { 0, 5.5 }, { 0.3, 4 }, { 1, 1.5 } }), Lifetime = range(0.22), Speed = range(0), Transparency = Fx.HOT, Rotation = range(18, 28), ZOffset = 1.5 })
	Fx.burst(palm, 1, { Texture = TEX.Glow, Color = fade(THUNDER.Edge, THUNDER.Mid), Size = seq({ { 0, 4 }, { 1, 2.5 } }), Lifetime = range(0.26), Speed = range(0), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }), ZOffset = 1 })
	-- a dark tear of air behind the light, so the blow has a body and is not only a flash
	Fx.burst(palm, 2, { Texture = TEX.Burst, Color = ColorSequence.new(THUNDER.Body), LightEmission = 0, Size = seq({ { 0, 4 }, { 0.4, 6 }, { 1, 6.5 } }), Lifetime = range(0.26), Speed = range(0), Transparency = seq({ { 0, 0.35 }, { 0.5, 0.55 }, { 1, 1 } }), ZOffset = -0.8 })
	-- the wall of air it pushes: three rings, each further out and wider, one after the other
	for n = 1, 3 do
		Kit.after(cast.Trove, (n - 1) * 0.045, function()
			Fx.burst(Fx.holder(cast, "AirWall", palm.Position + forward * (n - 1) * 2.4, forward), 1, { Texture = TEX.Pressure, Color = ColorSequence.new(THUNDER.Edge), Size = seq({ { 0, 3 + n }, { 0.4, 7 + n * 3 }, { 1, 8 + n * 4 } }), Lifetime = range(0.36), Speed = range(16), Drag = 2, SpreadAngle = Vector2.zero,
				Orientation = ACROSS, Transparency = seq({ { 0, 0 }, { 0.4, 0.25 }, { 1, 1 } }) })
		end)
	end
	Fx.spray(fan, 6, { Texture = TEX.Spark, Color = fade(THUNDER.Core, THUNDER.Mid), Size = seq({ { 0, 1.8 }, { 1, 0.4 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.16, 0.36),
		Speed = range(16, 34), Drag = 3, SpreadAngle = Vector2.new(16, 20) })
	-- each bolt is cut once: full for two frames, then it dies back toward the foe
	for n, angle in { -32, 0, 32 } do
		local out = Fx.turn(forward, -angle)
		local lift = ({ 1.5, 0.3, -0.7 })[n]
		local halo = Fx.strip(palm, "Halo", TEX.Band, ColorSequence.new(THUNDER.Mid))
		local bolt = Fx.strip(palm, "Bolt", (TEX.Bolt :: any)[n % 3 + 1], ColorSequence.new(THUNDER.Core))
		local from, to = palm.Position, at + out * reach * ({ 0.85, 1.05, 0.95 })[n] + UP * lift
		Fx.drive(cast, 0.24, function(k)
			local live = math.clamp(1.25 - k * 1.25, 0, 1)
			local start = from:Lerp(to, math.max(0, k - 0.25) * 0.7)
			Fx.span(bolt, start, to, 5, 3.4)
			Fx.span(halo, start, to, 2.4, 1)
			Fx.show(bolt, live, nil, 0.7)
			Fx.show(halo, live * live * 0.3, 0.5, 1)
		end)
	end
	-- what is left on the floor: dust kicked down the cone, and arcs that crawl out through it
	local feet = Fx.holder(cast, "FloorArcs", floor)
	-- the floor gives under it: a break that stays, slabs heaved up down both sides of the cone, chips
	local broken = Fx.holder(cast, "FloorCrack", floor + forward * 5)
	Fx.mark(broken, TEX.Pressure, THUNDER.Edge, seq({ { 0, 3 }, { 0.5, 11 }, { 1, 14 } }), 0.32, seq({ { 0, 0.1 }, { 0.5, 0.4 }, { 1, 1 } }), 1)
	Fx.mark(broken, TEX.Crack, rgb(7, 8, 11), seq({ { 0, 7 }, { 0.05, 13 }, { 1, 13 } }), 1.9, seq({ { 0, 0 }, { 0.7, 0.15 }, { 1, 1 } }))
	Fx.mark(broken, TEX.CrackGlow, THUNDER.Edge, seq({ { 0, 6 }, { 0.12, 11 }, { 1, 11 } }), 1, seq({ { 0, 0 }, { 0.3, 0.2 }, { 1, 1 } }), 1)
	for n = 1, 6 do
		local out = Fx.turn(forward, (if n % 2 == 0 then 1 else -1) * (18 + n * 3))
		slab(cast, floor + out * (2.6 + n * 1.05), out, forward, 0.7 + n * 0.09)
	end
	rocks(cast, floor + forward * 4, 9, 27, rgb(64, 62, 64))
	Fx.spray(Fx.fan(cast, "Dust", floor + forward * 2 + UP * 0.6, forward, { -26, -9, 9, 26 }), 6, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 1.2 }, { 1, 5.5 } }),
		Transparency = seq({ { 0, 0.3 }, { 0.4, 0.55 }, { 1, 1 } }), Lifetime = range(0.5, 1), Speed = range(14, 44), Drag = 4, SpreadAngle = Vector2.new(9, 5), RotSpeed = range(-40, 40) })
	for n, angle in { -20, 6, 25 } do
		local out = Fx.turn(forward, -angle)
		local arc = Fx.strip(feet, "FloorArc", (TEX.Bolt :: any)[n], ColorSequence.new(THUNDER.Edge), { FaceCamera = false })
		Fx.drive(cast, 0.5, function(k)
			local head = floor + out * (3 + (reach - 2) * math.min(1, k * 1.8))
			Fx.bend(arc, head - out * (3.2 - 1.6 * k), head, out, out, UP, 0)
			arc.Beam.Width0, arc.Beam.Width1 = 5, 5
			Fx.show(arc, math.clamp(1.3 - k * 1.3, 0, 0.9), 0.9, 0.6)
		end)
	end
end
function Palm.hit(cast: any, at: Vector3)
	struck(cast, at, THUNDER)
	if not cast.Bag.Folder or not cast.Entity.Root then return end
	-- it goes through them: air and sparks leave by the far side, and small arcs run over the body
	local through = Fx.flatUnit(at - cast.Entity.Root.Position, -Vector3.zAxis)
	local back = Fx.holder(cast, "Through", at + through * 1.2, through)
	Fx.burst(back, 9, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(120, 130, 146)), LightEmission = 0.1, LightInfluence = 0.6, Size = seq({ { 0, 1 }, { 1, 4 } }), Transparency = seq({ { 0, 0.25 }, { 0.4, 0.55 }, { 1, 1 } }),
		Lifetime = range(0.25, 0.5), Speed = range(18, 46), Drag = 4, SpreadAngle = Vector2.new(13, 13) })
	Fx.burst(back, 8, { Texture = TEX.Spark, Color = fade(THUNDER.Core, THUNDER.Mid), Size = seq({ { 0, 1.8 }, { 1, 0.3 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.16, 0.32), Speed = range(30, 60), Drag = 3, SpreadAngle = Vector2.new(20, 20) })
	local side = through:Cross(UP)
	for n = 1, 3 do
		local arc = Fx.strip(back, "BodyArc", (TEX.Bolt :: any)[n], ColorSequence.new(THUNDER.Edge), { ZOffset = 1 })
		local a, b = at + side * (n - 2) * 1.1 + UP * 1.8, at - side * (n - 2) * 1.3 - UP * 2.2
		Fx.drive(cast, 0.2 + n * 0.09, function(k) Fx.span(arc, a:Lerp(b, k * 0.4), b:Lerp(a, k * 0.2), 2.6, 1.8); Fx.show(arc, 0.9 * (1 - k * k), 0.4, 0.6) end)
	end
end
Shows.ThunderclapPalm = Palm

------------------------------------------------------------------------------------------------------------------------
-- Ember Cataclysm: the floor under each foe cracks and heats for the lead the server gives, then a pillar of fire goes up.
------------------------------------------------------------------------------------------------------------------------
local Ember = {}
local EMBER_WARN = 0.6 -- the gap between the server's pillars, so one mark leads each
local EMBER_RADIUS = 5
function Ember.startup(cast: any)
	gather(cast, "EmberCataclysm", FLAME)
	Sfx.play(cast, "EmberGather")
end
local function heat(cast: any, at: Vector3, seconds: number)
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Ground", floor, nil, Vector3.new(EMBER_RADIUS * 1.5, 0.1, EMBER_RADIUS * 1.5))
	local whole = seconds + 0.12
	Sfx.play(cast, "EmberRumble")
	Kit.after(cast.Trove, seconds - 0.35, function() Fx.glow(cast, Fx.holder(cast, "Firelight", floor + UP * 4), FLAME.Edge, 24, 2.4, 0.35, 0.6) end)
	Fx.mark(h, TEX.Smoke, rgb(16, 11, 10), seq({ { 0, 5 }, { 1, 12 } }), whole, seq({ { 0, 1 }, { 0.3, 0.35 }, { 1, 0.2 } }))
	Fx.mark(h, TEX.Crack, FLAME.Mid, seq({ { 0, 3 }, { 0.5, 9 }, { 1, 11.5 } }), whole, seq({ { 0, 1 }, { 0.2, 0.45 }, { 0.9, 0 }, { 1, 0.4 } }), 1)
	Fx.mark(h, TEX.Glow, FLAME.Mid, seq({ { 0, 4 }, { 1, 14 } }), whole, seq({ { 0, 1 }, { 1, 0.35 } }), 1)
	-- the true edge of the hit, a thin closing line of heat
	Fx.mark(h, TEX.Ring, FLAME.Edge, seq({ { 0, 15 }, { 0.25, EMBER_RADIUS * 2.6 }, { 1, EMBER_RADIUS * 2.6 } }), whole, seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.9, 0.25 }, { 1, 1 } }), 1)
	local motes = Fx.burst(h, 0, { Texture = TEX.Spark, Color = fade(FLAME.Edge, FLAME.Mid), Size = seq({ { 0, 0.5 }, { 1, 0.1 } }), Orientation = ALONG, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12),
		Lifetime = range(0.3, 0.6), Speed = range(4, 12), Transparency = Fx.HOT })
	motes.Rate = Fx.count(34)
	Kit.after(cast.Trove, seconds, function() motes.Enabled = false end)
end
function Ember.release(cast: any, _at: Vector3, data: any)
	local last = 0
	open(cast, "EmberCataclysm", 7)
	for _, p in (if type(data.points) == "table" then data.points else {}) do
		if type(p.x) ~= "number" or type(p.y) ~= "number" or type(p.z) ~= "number" or type(p.at) ~= "number" then continue end
		local lead = math.clamp(p.at - workspace:GetServerTimeNow(), 0.05, 4)
		last = math.max(last, lead)
		local warn = math.min(EMBER_WARN, lead)
		Kit.after(cast.Trove, lead - warn, function() heat(cast, Vector3.new(p.x, p.y, p.z), warn) end)
	end
end
function Ember.pulse(cast: any, at: Vector3)
	if not cast.Bag.Folder then return end
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Eruption", floor, nil, Vector3.new(3, 0.2, 3))
	local top = Enum.NormalId.Top
	Sfx.play(cast, "EmberErupt", 0.85 + cast.Pulses * 0.1)
	Fx.burst(h, 12, { Texture = TEX.Smoke, Color = ColorSequence.new(FLAME.Body), LightEmission = 0, LightInfluence = 0.3, EmissionDirection = top, Size = seq({ { 0, 3 }, { 0.4, 6.5 }, { 1, 10 } }),
		Transparency = seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.6, 0.6 }, { 1, 1 } }), Lifetime = range(1, 1.7), Speed = range(8, 34), Drag = 2.2, SpreadAngle = Vector2.new(16, 16), RotSpeed = range(-50, 50), ZOffset = -1 })
	Fx.burst(h, 26, { Texture = TEX.Fire, Color = fade(rgb(255, 220, 180), rgb(150, 46, 16)), LightEmission = 0.4, EmissionDirection = top, Size = seq({ { 0, 3 }, { 0.3, 5 }, { 1, 1.6 } }),
		Transparency = seq({ { 0, 0.05 }, { 0.5, 0.25 }, { 1, 1 } }), Lifetime = range(0.3, 0.6), Speed = range(8, 44), Drag = 2.2, SpreadAngle = Vector2.new(7, 7), Squash = NumberSequence.new(0.6), Rotation = range(-20, 20) })
	-- skirt: fire and dust thrown out along the floor to the edge of the hit
	Fx.burst(h, 12, { Texture = TEX.Fire, Color = fade(rgb(255, 190, 140), rgb(150, 44, 30)), LightEmission = 0.6, EmissionDirection = top, Size = seq({ { 0, 1.5 }, { 0.5, 3.4 }, { 1, 2 } }), Transparency = seq({ { 0, 0.15 }, { 1, 1 } }),
		Lifetime = range(0.25, 0.45), Speed = range(14, 26), Drag = 3.5, SpreadAngle = Vector2.new(86, 86), Acceleration = Vector3.new(0, -26, 0) })
	Fx.burst(h, 10, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = top, Size = seq({ { 0, 1.5 }, { 1, 5.5 } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }),
		Lifetime = range(0.7, 1.2), Speed = range(12, 24), Drag = 4, SpreadAngle = Vector2.new(84, 84), Acceleration = Vector3.new(0, -8, 0) })
	Fx.burst(h, 18, { Texture = TEX.Spark, Color = fade(FLAME.Core, FLAME.Mid), EmissionDirection = top, Size = seq({ { 0, 0.8 }, { 1, 0.15 } }), Orientation = ALONG, Transparency = Fx.HOT, Lifetime = range(0.5, 1.1),
		Speed = range(26, 60), Drag = 1.6, SpreadAngle = Vector2.new(30, 30), Acceleration = Vector3.new(0, -34, 0) })
	Fx.mark(h, TEX.Pressure, FLAME.Edge, seq({ { 0, 3 }, { 0.5, 15 }, { 1, 18 } }), 0.4, seq({ { 0, 0.2 }, { 1, 1 } }), 1)
	Fx.mark(h, TEX.Smoke, rgb(10, 8, 8), seq({ { 0, 9 }, { 1, 13 } }), 2.4, seq({ { 0, 0.3 }, { 0.6, 0.45 }, { 1, 1 } }))
	Fx.mark(h, TEX.Crack, FLAME.Mid, seq({ { 0, 11.5 }, { 1, 11.5 } }), 1.8, seq({ { 0, 0 }, { 0.3, 0.2 }, { 1, 1 } }), 1)
	-- the pillar itself: a dark sheath, a red body and a pale spine, each narrower and shorter-lived than the last
	for n, layer in { { TEX.Band, FLAME.Body, 6, 0.55, 0.6, 0 }, { TEX.Streak, FLAME.Mid, 10, 0.6, 0.95, 1 }, { TEX.Streak, FLAME.Edge, 7, 0.45, 0.95, 1 } } do
		local s = Fx.strip(h, "Pillar", layer[1] :: any, ColorSequence.new(layer[2] :: any), { LightEmission = layer[6], ZOffset = n * 0.2 })
		local wide, life, strong = layer[3] :: number * 0.5, layer[4] :: number, layer[5] :: number * 0.65
		Fx.drive(cast, life, function(k)
			local rise = 1 - (1 - math.min(1, k * life / 0.2)) ^ 2
			Fx.span(s, floor + UP * 9 * math.max(0, k - 0.45), floor + UP * 13 * rise, wide * (1 - k * 0.55), wide * 0.55 * (1 - k * 0.8))
			Fx.show(s, strong * (1 - k * k), 0.25, 1)
		end)
	end
	licks(Fx.holder(cast, "Embers", floor, nil, Vector3.new(7, 0.1, 7)), 7, 2)
	rocks(cast, floor, 7, 25, rgb(58, 50, 46))
end
function Ember.hit(cast: any, at: Vector3) struck(cast, at, FLAME) end
Shows.EmberCataclysm = Ember

------------------------------------------------------------------------------------------------------------------------
-- Blackflame Surge: a low wave of black fire over 130 degrees, out to 28 studs. The light is only at its lip.
------------------------------------------------------------------------------------------------------------------------
local Surge = {}
local SURGE_TIME = 0.4
function Surge.startup(cast: any)
	gather(cast, "BlackflameSurge", ABYSS)
	Sfx.play(cast, "SurgeGather")
end
function Surge.release(cast: any) open(cast, "BlackflameSurge", 2.6) end
function Surge.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = data.range or 28
	local floor = Fx.floor(cast, at)
	Sfx.play(cast, "SurgeWave")
	local fan = Fx.fan(cast, "Wave", floor + forward * 1.5 + UP * 1.1, forward, { -54, -32, -11, 11, 32, 54 })
	-- every flame leaves at nearly one speed, so they keep a front instead of a cloud
	Fx.spray(fan, 5, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(14, 8, 12)), LightEmission = 0, Size = seq({ { 0, 1.5 }, { 0.5, 4.2 }, { 1, 5.5 } }), Transparency = seq({ { 0, 0.4 }, { 0.5, 0.15 }, { 1, 1 } }),
		Lifetime = range(0.3, 0.44), Speed = range(70, 84), Drag = 1.9, SpreadAngle = Vector2.new(11, 3), RotSpeed = range(-120, 120), ZOffset = -0.4 })
	Fx.spray(fan, 6, { Texture = TEX.Fire, Color = ColorSequence.new(rgb(46, 16, 30)), LightEmission = 0, Size = seq({ { 0, 1.4 }, { 0.5, 3.6 }, { 1, 3 } }), Squash = NumberSequence.new(0.5), Rotation = range(-15, 15),
		Transparency = seq({ { 0, 0.1 }, { 0.6, 0.1 }, { 1, 1 } }), Lifetime = range(0.3, 0.42), Speed = range(74, 88), Drag = 1.8, SpreadAngle = Vector2.new(11, 4), Acceleration = UP * 6 })
	Fx.spray(fan, 3, { Texture = TEX.Fire, Color = fade(rgb(255, 120, 140), rgb(150, 20, 50)), LightEmission = 0.9, Size = seq({ { 0, 0.8 }, { 0.5, 2 }, { 1, 0.8 } }), Squash = NumberSequence.new(0.6), Rotation = range(-15, 15),
		Transparency = seq({ { 0, 0.3 }, { 0.6, 0.35 }, { 1, 1 } }), Lifetime = range(0.26, 0.37), Speed = range(82, 94), Drag = 1.7, SpreadAngle = Vector2.new(11, 3), Acceleration = UP * 5 })
	Fx.spray(fan, 4, { Texture = TEX.Spark, Color = fade(ABYSS.Edge, ABYSS.Mid), Size = seq({ { 0, 1 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.4, 0.8), Speed = range(40, 80), Drag = 2,
		SpreadAngle = Vector2.new(12, 14), Acceleration = Vector3.new(0, -10, 0) })
	-- the lip of the wave: three arcs that run out along the floor to the true reach
	local plate = Fx.holder(cast, "Lip", floor)
	for n = -1, 1 do
		local dark = Fx.strip(plate, "LipBody", TEX.Band, ColorSequence.new(ABYSS.Body), { FaceCamera = false, LightEmission = 0, Segments = 14 })
		local lip = Fx.strip(plate, "Lip", TEX.Streak, fade(ABYSS.Edge, ABYSS.Mid), { FaceCamera = false, Segments = 14, ZOffset = 0.1 })
		local a, b = Fx.turn(forward, n * 43.3 - 21.8), Fx.turn(forward, n * 43.3 + 21.8)
		Fx.drive(cast, SURGE_TIME + 0.25, function(k)
			local r = 3 + (reach - 3) * (1 - (1 - math.min(1, k * (SURGE_TIME + 0.25) / SURGE_TIME)) ^ 1.6)
			local pull = r * 4 / 3 * math.tan(math.rad(43.6) / 4)
			for _, s in { dark, lip } do Fx.bend(s, floor + a * r, floor + b * r, a:Cross(UP) * -1, b:Cross(UP) * -1, UP, pull) end
			dark.Beam.Width0, dark.Beam.Width1 = 5, 5
			lip.Beam.Width0, lip.Beam.Width1 = 2.6, 2.6
			Fx.show(dark, 0.7 * (1 - k * k)); Fx.show(lip, 0.9 * (1 - k * k))
		end)
	end
	-- the wave's body: a hedge of black flames, each with a red heart, that stands up as it runs and bends back with its speed
	for n = 1, 18 do
		local out = Fx.turn(forward, -62 + (n - 1) * 124 / 17 + (math.random() - 0.5) * 6)
		local tall, seed = 2 + math.random() ^ 1.5 * 5, math.random() * 6
		local black = Fx.strip(plate, "Flame", TEX.Band, ColorSequence.new(rgb(10, 5, 9)), { Segments = 8, LightEmission = 0, ZOffset = 0.2 })
		local red = Fx.strip(plate, "FlameHeart", TEX.Streak, fade(ABYSS.Edge, rgb(120, 20, 60)), { Segments = 8, ZOffset = 0.3 })
		Fx.drive(cast, SURGE_TIME + 0.3, function(k)
			local t = k * (SURGE_TIME + 0.3)
			local run = 1 - (1 - math.min(1, t / SURGE_TIME)) ^ 1.6
			local r = 3 + (reach - 3.5) * run
			local high = tall * math.min(1, 0.35 + t / 0.16) * (1 - math.clamp((t - SURGE_TIME + 0.1) / 0.4, 0, 1) ^ 2) * (1 + 0.18 * math.sin(t * 26 + seed))
			local foot = floor + out * r
			local tip = foot + UP * high - out * high * 0.55 + out:Cross(UP) * math.sin(t * 15 + seed) * 0.5
			for _, s in { black, red } do Fx.bend(s, foot, tip, (UP + out * 0.6).Unit, (UP - out).Unit, out:Cross(UP), high * 0.35) end
			local wide = 1.2 + r * 0.11
			black.Beam.Width0, black.Beam.Width1, red.Beam.Width0, red.Beam.Width1 = wide * 1.7, 0.2, wide * 1.1, 0.1
			Fx.show(black, 0.95 * (1 - k * k * k), nil, 0.7); Fx.show(red, 0.7 * (1 - k * k), 0.8, 0.2)
		end)
	end
	-- black fires it leaves standing
	for n = 1, 8 do
		local out = Fx.turn(forward, -56 + (n - 1) * 16)
		local far = reach * (if n % 2 == 0 then 0.72 else 0.42)
		Kit.after(cast.Trove, SURGE_TIME * far / reach, function()
			local h = Fx.holder(cast, "Remnant", floor + out * far)
			Fx.mark(h, TEX.Smoke, rgb(8, 5, 7), seq({ { 0, 4 }, { 1, 7 } }), 1.8, seq({ { 0, 1 }, { 0.1, 0.2 }, { 0.6, 0.4 }, { 1, 1 } }))
			Fx.burst(h, 4, { Texture = TEX.Fire, Color = ColorSequence.new(rgb(52, 16, 32)), LightEmission = 0, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(30, 30), Squash = NumberSequence.new(0.8), Rotation = range(-15, 15),
				Size = seq({ { 0, 1.6 }, { 0.3, 3.4 }, { 1, 0.8 } }), Transparency = seq({ { 0, 0.4 }, { 0.3, 0.1 }, { 1, 1 } }), Lifetime = range(0.5, 1.2), Speed = range(0.5, 2), Drag = 2, Acceleration = UP * 4 })
			Fx.burst(h, 4, { Texture = TEX.Spark, Color = ColorSequence.new(ABYSS.Edge), Size = seq({ { 0, 0.6 }, { 1, 0.1 } }), Orientation = ALONG, Rotation = range(0), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25), Transparency = Fx.HOT,
				Lifetime = range(0.5, 1), Speed = range(4, 11), Drag = 1 })
		end)
	end
end
function Surge.hit(cast: any, at: Vector3) struck(cast, at, ABYSS) end
Shows.BlackflameSurge = Surge

------------------------------------------------------------------------------------------------------------------------
-- Grave Tendrils: black roots tear out of the floor (radius 7) and coil round whoever they hold for the whole hold.
------------------------------------------------------------------------------------------------------------------------
local Grave = {}
function Grave.startup(cast: any)
	gather(cast, "GraveTendrils", ABYSS)
	Sfx.play(cast, "GraveStir")
end
function Grave.release(cast: any) open(cast, "GraveTendrils", 3.4) end
-- One root: a black body with a thin red vein, bent from the floor to a tip that sways. It grows, holds, then falls back.
local function root(cast: any, host: Instance, from: Vector3, tip: Vector3, lean: Vector3, curl: Vector3, wide: number, hold: number)
	local body = Fx.strip(host, "Root", TEX.Band, ColorSequence.new(rgb(12, 7, 9)), { Segments = 16, LightEmission = 0 })
	local grain = Fx.strip(host, "Grain", TEX.Streak, ColorSequence.new(rgb(70, 44, 46)), { Segments = 16, LightEmission = 0, LightInfluence = 0.5, ZOffset = 0.05 })
	local vein = Fx.strip(host, "Vein", TEX.Bolt[math.random(3)], fade(ABYSS.Edge, ABYSS.Mid), { Segments = 16, ZOffset = 0.1 })
	local seed, whole = math.random() * 6, hold + 0.65
	Fx.drive(cast, whole, function(k)
		local t = k * whole
		local grow = (1 - (1 - math.min(1, t / 0.24)) ^ 3) * (1 - math.clamp((t - hold - 0.2) / 0.45, 0, 1) ^ 2)
		local sway = Vector3.new(math.sin(t * 5 + seed), 0, math.cos(t * 4.3 + seed)) * 0.65
		local head = from + (tip - from) * grow + sway * grow
		local pull = (tip - from).Magnitude * 0.55 * grow
		for _, s in { body, grain, vein } do Fx.bend(s, from - UP * 0.2, head, lean, curl, lean:Cross(curl).Unit, pull) end
		body.Beam.Width0, body.Beam.Width1 = wide * 1.5, 0.12
		grain.Beam.Width0, grain.Beam.Width1 = wide * 1.2, 0.08
		vein.Beam.Width0, vein.Beam.Width1 = wide * 2, 0.3
		local seen = math.min(1, grow * 3)
		Fx.show(body, seen); Fx.show(grain, 0.8 * seen)
		Fx.show(vein, seen * (0.4 + 0.2 * math.sin(t * 7 + seed) + 0.4 * math.max(0, 1 - t / 0.5)), 0.2, 0.2)
	end)
end
function Grave.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local radius = data.range or 7
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Grave", floor)
	Sfx.play(cast, "GraveTear")
	Fx.mark(h, TEX.Smoke, rgb(6, 4, 5), seq({ { 0, 5 }, { 0.08, radius * 2.6 }, { 1, radius * 2.7 } }), 3, seq({ { 0, 0.6 }, { 0.1, 0.1 }, { 0.75, 0.3 }, { 1, 1 } }))
	Fx.mark(h, TEX.Crack, rgb(5, 3, 4), seq({ { 0, 5 }, { 0.06, radius * 2.2 }, { 1, radius * 2.2 } }), 3, seq({ { 0, 0 }, { 0.8, 0.1 }, { 1, 1 } }))
	Fx.mark(h, TEX.Crack, ABYSS.Edge, seq({ { 0, 5 }, { 0.15, radius * 2.2 }, { 1, radius * 2.2 } }), 2.4, seq({ { 0, 0.1 }, { 0.4, 0.45 }, { 1, 1 } }), 1)
	Fx.mark(h, TEX.Ring, ABYSS.Mid, seq({ { 0, 6 }, { 0.12, radius * 2.6 }, { 1, radius * 2.6 } }), 2, seq({ { 0, 0.3 }, { 0.6, 0.55 }, { 1, 1 } }), 1)
	Fx.burst(h, 14, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(20, 13, 15)), LightEmission = 0, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60), Size = seq({ { 0, 2 }, { 1, 6 } }), Transparency = seq({ { 0, 0.5 }, { 0.3, 0.45 }, { 1, 1 } }),
		Lifetime = range(0.8, 1.6), Speed = range(4, 14), Drag = 3, RotSpeed = range(-30, 30) })
	Fx.burst(h, 12, { Texture = TEX.Spark, Color = fade(ABYSS.Edge, ABYSS.Mid), Size = seq({ { 0, 0.7 }, { 1, 0.1 } }), Orientation = ALONG, Rotation = range(0), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(35, 35), Transparency = Fx.HOT,
		Lifetime = range(0.5, 1.1), Speed = range(8, 24), Drag = 2 })
	rocks(cast, floor, 6, 26, rgb(40, 34, 34))
	for n = 1, 7 do
		local out = Fx.turn(Vector3.xAxis, n * 51 + math.random(-10, 10))
		local far = radius * (if n % 3 == 0 then 0.5 else 0.88)
		local high = if n % 3 == 0 then 5.5 else 2.8 + math.random() * 1.5
		root(cast, h, floor + out * far, floor + out * far * 0.35 + UP * high, (UP + out * 0.45).Unit, (UP * -0.5 - out).Unit, if n % 3 == 0 then 1.5 else 1.1, 1.7 + math.random() * 0.3)
	end
end
-- The coil: three loops drawn tight round the body, held as long as the server holds it.
function Grave.hit(cast: any, at: Vector3, data: any, state: any)
	struck(cast, at, ABYSS)
	if not cast.Bag.Folder then return end
	local hold = math.clamp(tonumber(data.root) or 2, 0.3, 3)
	local h = Fx.holder(cast, "Coil", at)
	local victim: any = nil -- the cue names no target, so the coil finds who stands there and lets go if they fall
	for _, e in state.Entities do
		if e.Id ~= cast.Entity.Id and e.Root and (e.Root.Position - at).Magnitude < 3 then victim = e; break end
	end
	local function held(): boolean return not victim or (victim.Root.Parent ~= nil and not (victim.Humanoid and victim.Humanoid.Health <= 0)) end
	for n = 1, 6 do
		local a = n * 60
		local from, to = Fx.turn(Vector3.xAxis, a), Fx.turn(Vector3.xAxis, a + 118)
		local y = -2 + n * 0.55
		local body = Fx.strip(h, "Coil", TEX.Band, ColorSequence.new(rgb(12, 7, 9)), { Segments = 12, LightEmission = 0 })
		local vein = Fx.strip(h, "CoilVein", TEX.Streak, ColorSequence.new(ABYSS.Mid), { Segments = 12, ZOffset = 0.1 })
		Fx.drive(cast, hold + 0.35, function(k)
			local t = k * (hold + 0.35)
			local r = 1.5 + 2.2 * (1 - math.min(1, t / 0.2)) ^ 2
			for _, s in { body, vein } do
				Fx.bend(s, at + from * r + UP * y, at + to * r + UP * (y + 0.7), from:Cross(UP) * -1, to:Cross(UP) * -1, UP, r * 0.75)
			end
			body.Beam.Width0, body.Beam.Width1, vein.Beam.Width0, vein.Beam.Width1 = 1, 0.7, 0.6, 0.4
			local seen = math.min(1, t / 0.12) * (if held() then 1 - math.clamp((t - hold) / 0.35, 0, 1) else 0)
			Fx.show(body, seen, 0.6, 0.6); Fx.show(vein, seen * 0.6, 0.2, 0.2)
		end)
	end
end
Shows.GraveTendrils = Grave

------------------------------------------------------------------------------------------------------------------------
-- Fissure Slam: the floor splits forward along the cast's own line (40 studs, 5 to each side), slabs heaving up as it runs.
------------------------------------------------------------------------------------------------------------------------
local Fissure = {}
local FISSURE_STEP = 4
function Fissure.startup(cast: any)
	gather(cast, "FissureSlam", FLAME)
	Sfx.play(cast, "FissureLift")
end
function Fissure.release(cast: any, at: Vector3, data: any)
	open(cast, "FissureSlam", 3.4)
	local forward = Fx.flatUnit(data.direction, -Vector3.zAxis)
	local reach = if typeof(data.destination) == "Vector3" then math.min(40, (data.destination - at).Magnitude) else 40
	local side = forward:Cross(UP)
	Sfx.play(cast, "FissureSplit")
	Fx.glow(cast, Fx.holder(cast, "Firelight", at + forward * 10), FLAME.Edge, 24, 1.8, 0.35, 0.7)
	-- the tear itself: one molten seam down the whole line, so the cracks read as a single split
	local seam = Fx.holder(cast, "Seam", Fx.floor(cast, at), forward)
	for n, layer in { { TEX.Band, rgb(8, 6, 6), 3.4, 0 }, { TEX.Streak, FLAME.Edge, 2.2, 1 } } do
		local s = Fx.strip(seam, "Seam", layer[1] :: any, ColorSequence.new(layer[2] :: any), { FaceCamera = false, LightEmission = layer[4], ZOffset = n * 0.05 })
		Fx.drive(cast, if n == 1 then 2.6 else 1.9, function(k)
			local lift = seam.Position + UP * 0.15
			Fx.bend(s, lift + forward * 2, lift + forward * (2 + (reach - 2) * math.min(1, k * 14)), forward, forward, UP, 0.5)
			s.Beam.Width0, s.Beam.Width1 = layer[3] :: number, (layer[3] :: number) * 0.7
			Fx.show(s, 0.95 * (1 - k ^ 3), 0.4, 0.3)
		end)
	end
	for n = 1, math.max(1, math.floor(reach / FISSURE_STEP)) do
		Kit.after(cast.Trove, (n - 1) * 0.015, function()
			local floor = Fx.floor(cast, at + forward * n * FISSURE_STEP)
			local h = Fx.holder(cast, "Split", floor, forward)
			local top = Enum.NormalId.Top
			Fx.mark(h, TEX.Crack, rgb(6, 5, 5), seq({ { 0, 7 }, { 0.05, 11 }, { 1, 11 } }), 2.6, seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }))
			Fx.mark(h, TEX.CrackGlow, FLAME.Edge, seq({ { 0, 8 }, { 1, 10 } }), 2, seq({ { 0, 0 }, { 0.4, 0.2 }, { 1, 1 } }), 1)
			Fx.mark(h, TEX.Glow, FLAME.Mid, seq({ { 0, 8 }, { 1, 6 } }), 1.7, seq({ { 0, 0.4 }, { 1, 1 } }), 1)
			Fx.burst(h, 7, { Texture = TEX.Fire, Color = fade(rgb(255, 214, 170), rgb(170, 50, 34)), LightEmission = 0.75, EmissionDirection = top, SpreadAngle = Vector2.new(14, 14), Size = seq({ { 0, 1.6 }, { 0.4, 3.6 }, { 1, 1.4 } }), Squash = NumberSequence.new(0.5),
				Rotation = range(-20, 20), Transparency = seq({ { 0, 0.05 }, { 0.5, 0.25 }, { 1, 1 } }), Lifetime = range(0.25, 0.55), Speed = range(5, 20), Drag = 3 })
			Fx.burst(h, 4, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = top, SpreadAngle = Vector2.new(65, 65), Size = seq({ { 0, 1.6 }, { 1, 5.5 } }), Transparency = seq({ { 0, 0.4 }, { 0.4, 0.6 }, { 1, 1 } }),
				Lifetime = range(0.7, 1.3), Speed = range(8, 20), Drag = 3.5 })
			Fx.burst(h, 4, { Texture = TEX.Spark, Color = fade(FLAME.Core, FLAME.Mid), EmissionDirection = top, SpreadAngle = Vector2.new(40, 40), Size = seq({ { 0, 0.9 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
				Lifetime = range(0.4, 0.9), Speed = range(18, 40), Drag = 1.5, Acceleration = Vector3.new(0, -34, 0) })
			for _, way in { -1, 1 } do
				slab(cast, floor + side * way * (1.8 + math.random() * 1.4) + forward * math.random() * 2, side * way, forward, 0.8 + math.random() ^ 2 * 2)
			end
			if n % 2 == 0 then licks(h, 3, 1.7) end
			if n % 3 == 1 then rocks(cast, floor, 2, 28, rgb(58, 50, 46)) end
		end)
	end
end
function Fissure.hit(cast: any, at: Vector3) struck(cast, at, FLAME) end
Shows.FissureSlam = Fissure

------------------------------------------------------------------------------------------------------------------------
-- Abbot's Dirge: a ghost of the great bell hangs over the caster and tolls five times. Each toll rolls dark mist out to
-- the true 14 studs and draws breath back in out of everyone inside.
------------------------------------------------------------------------------------------------------------------------
local Dirge = {}
function Dirge.startup(cast: any)
	gather(cast, "AbbotDirge", ABYSS)
	Sfx.play(cast, "DirgeHush")
end
function Dirge.release(cast: any, at: Vector3)
	local folder = open(cast, "AbbotDirge", 4.6)
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "Bell", floor)
	cast.Bag.Bell = h
	cast.Bag.Toll = os.clock() - 9 -- when it last tolled
	-- ribs from the crown down to the flared lip, and the lip itself
	local ribs: { any } = {}
	for n = 1, 9 do
		table.insert(ribs, { n * 40, Fx.strip(h, "Rib", TEX.Band, ColorSequence.new(rgb(20, 12, 14)), { Segments = 12, LightEmission = 0 }), Fx.strip(h, "RibLight", TEX.Streak, fade(ABYSS.Edge, ABYSS.Mid), { Segments = 12, ZOffset = 0.1 }) })
	end
	local lips: { any } = {}
	for n = 1, 6 do table.insert(lips, { n * 60, Fx.strip(h, "BellLip", TEX.Band, fade(ABYSS.Mid, ABYSS.Mid), { Segments = 10, LightEmission = 0.5 }) }) end
	Fx.drive(cast, 4.2, function(k)
		local t = k * 4.2
		local since: number = os.clock() - cast.Bag.Toll
		local swing = CFrame.new(floor + UP * 11) * CFrame.Angles(math.rad(7) * math.exp(-since * 2.4) * math.sin(since * 9), 0, 0)
		local seen = math.min(1, t / 0.2) * (1 - math.clamp((t - 3.4) / 0.8, 0, 1)) * (0.3 + 0.7 * math.exp(-since * 3.2))
		for _, rib in ribs do
			local out = Fx.turn(Vector3.xAxis, rib[1])
			local crown, lip = swing * (out * 0.35), swing * (out * 2.7 + UP * -4.4)
			local w0, w1 = swing:VectorToWorldSpace((out + UP * 0.1).Unit), swing:VectorToWorldSpace((out * 0.8 - UP * 0.6).Unit)
			for i = 2, 3 do Fx.bend(rib[i], crown, lip, w0, w1, out:Cross(UP), 1.9) end
			rib[2].Beam.Width0, rib[2].Beam.Width1, rib[3].Beam.Width0, rib[3].Beam.Width1 = 0.45, 2, 0.2, 0.7
			Fx.show(rib[2], 0.9 * seen, 0.8, 0.9); Fx.show(rib[3], 0.6 * seen, 0.3, 0.9)
		end
		for _, lip in lips do
			local a, b = Fx.turn(Vector3.xAxis, lip[1]), Fx.turn(Vector3.xAxis, lip[1] + 60)
			Fx.bend(lip[2], swing * (a * 2.7 + UP * -4.4), swing * (b * 2.7 + UP * -4.4), a:Cross(UP) * -1, b:Cross(UP) * -1, UP, 2.7 * 0.36)
			lip[2].Beam.FaceCamera = true
			lip[2].Beam.Width0, lip[2].Beam.Width1 = 0.5, 0.5
			Fx.show(lip[2], 0.45 * seen)
		end
	end)
	Fx.mark(h, TEX.Smoke, rgb(6, 4, 5), seq({ { 0, 8 }, { 0.1, 26 }, { 1, 28 } }), 4.4, seq({ { 0, 1 }, { 0.1, 0.45 }, { 0.8, 0.55 }, { 1, 1 } }))
	return folder
end
function Dirge.pulse(cast: any, at: Vector3, data: any)
	if not cast.Bag.Folder then return end
	local reach = data.range or 14
	local floor = Fx.floor(cast, at)
	cast.Bag.Toll = os.clock()
	Sfx.play(cast, "DirgeToll", 1 - cast.Pulses * 0.06)
	local round = { 0, 45, 90, 135, 180, 225, 270, 315 }
	Fx.spray(Fx.fan(cast, "Toll", floor + UP * 0.8, Vector3.xAxis, round), 5, { Texture = TEX.Smoke, Color = ColorSequence.new(rgb(16, 9, 12)), LightEmission = 0, Size = seq({ { 0, 1.5 }, { 0.6, 5 }, { 1, 7 } }),
		Transparency = seq({ { 0, 0.8 }, { 0.3, 0.3 }, { 1, 1 } }), Lifetime = range(0.55, 0.8), Speed = range(27, 34), Drag = 2.6, SpreadAngle = Vector2.new(20, 2), RotSpeed = range(-60, 60) })
	local h = Fx.holder(cast, "TollRing", floor)
	Fx.mark(h, TEX.Pressure, ABYSS.Edge, seq({ { 0, 4 }, { 0.55, reach * 2.3 }, { 1, reach * 2.7 } }), 0.65, seq({ { 0, 0.3 }, { 0.5, 0.4 }, { 1, 1 } }), 1)
	-- breath drawn in: pale wisps from the rim to the bell
	for _, angle in round do
		local out = Fx.turn(Vector3.xAxis, angle + cast.Pulses * 17)
		Fx.burst(Fx.holder(cast, "Breath", floor + out * (reach - 3) + UP * 1.6, -out), 4, { Texture = TEX.Spark, Color = fade(ABYSS.Core, ABYSS.Edge), LightEmission = 0.7, Size = seq({ { 0, 0.4 }, { 0.4, 2 }, { 1, 0.6 } }), Orientation = ALONG, Rotation = range(0),
			Transparency = seq({ { 0, 1 }, { 0.3, 0.45 }, { 1, 1 } }), Lifetime = range(0.5, 0.7), Speed = range(16, 22), SpreadAngle = Vector2.new(10, 10), Acceleration = UP * 6 })
	end
end
function Dirge.hit(cast: any, at: Vector3) struck(cast, at, ABYSS) end
Shows.AbbotDirge = Dirge

------------------------------------------------------------------------------------------------------------------------
-- Gale Step: the air torn open between where you were and where you are, and a shade of you left standing for 2 seconds.
------------------------------------------------------------------------------------------------------------------------
local Gale = {}
local PHANTOM = 2 -- SpellEffects sets PhantomUntil this far ahead
function Gale.startup(cast: any)
	gather(cast, "GaleStep", JADE)
	Sfx.play(cast, "GaleDraw")
end
local function leaves(host: Instance, n: number, speed: number)
	Fx.burst(host, n, { Texture = TEX.Leaf, Color = fade(rgb(150, 176, 140), rgb(84, 104, 84)), LightEmission = 0, LightInfluence = 0.8, Size = seq({ { 0, 0.5 }, { 1, 0.35 } }), Transparency = seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
		Lifetime = range(0.7, 1.4), Speed = range(speed * 0.4, speed), Drag = 2.4, SpreadAngle = Vector2.new(50, 50), RotSpeed = range(-360, 360), Acceleration = Vector3.new(0, -7, 0) })
end
-- The runner's shape left behind: the decoy at the start for its two seconds, and shorter ones along the way.
local function shade(cast: any, at: Vector3, hold: number, alpha: number, fall: number)
	local e = cast.Entity
	if not e.Root then return end
	local model = Instance.new("Model")
	model.Name = "GalePhantom"
	model.Parent = cast.Bag.Folder
	for _, limb in e.Model:GetDescendants() do
		if not limb:IsA("BasePart") or limb.Name == "HumanoidRootPart" or limb.Transparency > 0.9 then continue end
		local worn = limb.Parent
		if worn ~= e.Model and not (worn and worn:IsA("Accessory")) then continue end -- the body, its hair and hats; not the weapon
		local ghost = limb:Clone() -- a copy keeps the real shape; everything on it goes, so its own skin does not show
		for _, child in ghost:GetChildren() do if not child:IsA("SpecialMesh") then child:Destroy() end end
		ghost.Name, ghost.Color, ghost.CFrame = "Phantom", rgb(120, 196, 172), CFrame.new(at) * e.Root.CFrame.Rotation * e.Root.CFrame:ToObjectSpace(limb.CFrame)
		ghost.Anchored, ghost.CanCollide, ghost.CanTouch, ghost.CanQuery, ghost.CastShadow = true, false, false, false, false
		ghost.Material, ghost.Transparency = Enum.Material.ForceField, alpha
		ghost.Parent = model
		if hold > 1 and (limb.Name:find("Torso") or limb.Name == "Head") then
			Fx.burst(ghost, 0, { Texture = TEX.Smoke, Color = ColorSequence.new(JADE.Mid), LightEmission = 0.3, Size = seq({ { 0, 1 }, { 1, 2.6 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.72 }, { 1, 1 } }), EmissionDirection = Enum.NormalId.Top,
				Lifetime = range(0.5, 0.9), Speed = range(1, 3), SpreadAngle = Vector2.new(30, 30) }).Rate = Fx.count(12)
		end
		Kit.after(cast.Trove, hold - fall, function() Kit.tween(cast.Trove, ghost, fall, { Transparency = 1, CFrame = ghost.CFrame + Vector3.new(math.random() - 0.5, math.random() * 1.2, math.random() - 0.5) * 2 }) end)
	end
	Kit.after(cast.Trove, hold, function() model:Destroy() end)
end
function Gale.release(cast: any, at: Vector3, data: any)
	open(cast, "GaleStep", 2.8)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local side = forward:Cross(UP)
	Sfx.play(cast, "GaleRush")
	shade(cast, at, PHANTOM, 0.35, 0.6)
	for n = 1, 2 do shade(cast, at + way * n / 3, 0.45 + n * 0.12, 0.25, 0.3) end
	local start = Fx.holder(cast, "GaleStart", at, forward)
	local finish = Fx.holder(cast, "GaleEnd", to, forward)
	-- the wake: ribbons that wind once about the path and are pulled after the runner
	for n = 1, 7 do
		local a, b = Fx.turn(UP, 0), side
		local angle, late = n * 2 * math.pi / 7, n * 0.012
		local o0 = (b * math.cos(angle) + a * math.sin(angle)) * (0.8 + (n % 3) * 0.5)
		local o1 = (b * math.cos(angle + 2.4) + a * math.sin(angle + 2.4)) * (0.8 + (n % 2) * 0.6)
		local pale = n % 2 == 1
		local s = Fx.strip(start, "Wake", TEX.Streak, fade(if pale then JADE.Core else JADE.Edge, JADE.Mid), { Segments = 16, LightEmission = 0.8 })
		Fx.drive(cast, 0.75, function(k)
			local tail = math.clamp((k - 0.15 - late) / 0.85, 0, 1) ^ 1.4
			local from, head = at + way * tail + o0 * (1 + k), to + o1 * (1 + k * 0.6)
			local pull = (head - from).Magnitude * 0.4
			Fx.bend(s, from, head, (forward + o1 * 0.5).Unit, (forward - o0 * 0.45).Unit, if math.abs(o0.Unit:Dot(UP)) > 0.7 then side else UP, pull)
			s.Beam.Width0, s.Beam.Width1 = 0.3, (if pale then 2.4 else 4.2) * (1 - k * 0.6)
			Fx.show(s, 0.9 * (1 - k) ^ 0.7, 0.1, 0.4)
		end)
	end
	-- the wind itself: a body of pale air dragged down the path, and the floor swept under it
	for n = 1, 6 do
		Kit.after(cast.Trove, n * 0.012, function()
			Fx.burst(Fx.holder(cast, "GaleBody", at + way * (n - 0.5) / 6, forward), 5, { Texture = TEX.Smoke, Color = fade(rgb(176, 206, 192), rgb(92, 122, 112)), LightEmission = 0.2, LightInfluence = 0.5, Size = seq({ { 0, 1.8 }, { 0.4, 4 }, { 1, 5.5 } }),
				Transparency = seq({ { 0, 0.3 }, { 0.3, 0.45 }, { 1, 1 } }), Lifetime = range(0.35, 0.7), Speed = range(6, 24), Drag = 2.5, SpreadAngle = Vector2.new(24, 24), RotSpeed = range(-160, 160), ZOffset = -0.8 })
			Fx.burst(Fx.holder(cast, "GaleSweep", Fx.floor(cast, at + way * (n - 0.5) / 6) + UP * 0.4, forward), 4, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, Size = seq({ { 0, 1 }, { 1, 3.8 } }),
				Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), Lifetime = range(0.4, 0.8), Speed = range(4, 16), Drag = 3, SpreadAngle = Vector2.new(80, 10) })
		end)
	end
	-- it winds up round the runner where they stop
	for n = 1, 4 do
		local s = Fx.strip(finish, "Coil", TEX.Streak, fade(JADE.Mid, if n % 2 == 1 then JADE.Core else JADE.Edge), { Segments = 14, FaceCamera = false, LightEmission = 0.8 })
		Fx.drive(cast, 0.6, function(k)
			local a = n * math.pi / 2 + k * 7
			local y = -2.6 + n * 0.5 + k * 2.6
			wrap(s, to, 2.2 + k * 1.4, a - 1.7, a, y - 0.5, y)
			s.Beam.Width0, s.Beam.Width1 = 0.3, 2.6
			Fx.show(s, 0.9 * (1 - k * k), 0, 0.5)
		end)
	end
	-- rings of torn air left hanging along it
	for n = 1, 2 do
		Kit.after(cast.Trove, n * 0.04, function()
			local h = Fx.holder(cast, "Torn", at + way * (n * 0.45 - 0.1), forward)
			Fx.burst(h, 1, { Texture = TEX.Swirl, Color = fade(JADE.Core, JADE.Edge), LightEmission = 0.8, Size = seq({ { 0, 1.8 }, { 0.4, 3.5 }, { 1, 4.5 } }), Lifetime = range(0.4), Speed = range(2), SpreadAngle = Vector2.zero, Orientation = ACROSS, RotSpeed = range(380),
				Transparency = seq({ { 0, 0.82 }, { 0.4, 0.88 }, { 1, 1 } }) })
			leaves(h, 9, 18)
		end)
	end
	for _, h in { start, finish } do
		local low = Fx.holder(cast, "GaleDust", Fx.floor(cast, h.Position) + UP * 0.3, forward)
		Fx.burst(low, 9, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(82, 82), Size = seq({ { 0, 1 }, { 1, 4 } }),
			Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), Lifetime = range(0.4, 0.8), Speed = range(8, 18), Drag = 4 })
	end
	Fx.burst(finish, 10, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), Size = seq({ { 0, 1.4 }, { 1, 0.3 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.18, 0.36), Speed = range(18, 40), Drag = 3, SpreadAngle = Vector2.new(35, 35) })
	leaves(finish, 12, 22)
	Fx.mark(Fx.holder(cast, "GaleLanding", Fx.floor(cast, to)), TEX.Pressure, JADE.Edge, seq({ { 0, 2 }, { 0.5, 8 }, { 1, 10 } }), 0.4, seq({ { 0, 0.1 }, { 1, 1 } }), 1)
end
Shows.GaleStep = Gale

------------------------------------------------------------------------------------------------------------------------
-- Wind-Cutting Slash: a crescent of cut air that flies at the server's speed (90 studs a second) and stops where it bites.
------------------------------------------------------------------------------------------------------------------------
local Wind = {}
function Wind.startup(cast: any)
	gather(cast, "WindSlash", JADE)
	Sfx.play(cast, "CutDraw")
end
function Wind.release(cast: any, at: Vector3, data: any)
	open(cast, "WindSlash", 1.9)
	local to = if typeof(data.destination) == "Vector3" then data.destination else at + Vector3.new(0, 0, -30)
	local way = to - at
	local forward = Fx.flatUnit(way, -Vector3.zAxis)
	local travel = math.max(0.05, tonumber(data.travel) or 0.33)
	local tilt = (forward:Cross(UP) + UP * 0.42).Unit -- the cut leans, as a swung blade does
	local bow = (forward * 0.55 + tilt:Cross(forward) * 0.85).Unit -- leant up out of its path, so the crescent shows from behind
	local h = Fx.holder(cast, "Cut", at, forward)
	Sfx.play(cast, "CutFly")
	cast.Bag.Bite = nil
	-- blade, then its afterimages, each a little later and thinner; a dark edge under the first
	-- each is two halves that taper from the middle to a point, which is what makes it a crescent and not a bar
	for n, layer in { { TEX.Band, JADE.Body, 2.8, 0.7, 0 }, { TEX.Band, JADE.Edge, 2, 0.6, 0 }, { TEX.Streak, JADE.Core, 3, 1, 0 }, { TEX.Streak, JADE.Edge, 2, 0.5, 0.035 }, { TEX.Streak, JADE.Mid, 1.6, 0.35, 0.07 } } do
		local wide, strong, late = layer[3] :: number, layer[4] :: number, layer[5] :: number
		for _, way_ in { -1, 1 } do
			local s = Fx.strip(h, "Blade", layer[1] :: any, ColorSequence.new(layer[2] :: any), { Segments = 14, LightEmission = if n == 1 then 0 else 1, ZOffset = n * 0.05 })
			local arm = tilt * way_
			Fx.drive(cast, travel + 0.22, function(k)
				local t = math.max(0, k * (travel + 0.22) - late)
				local bite: number? = cast.Bag.Bite
				local gone = math.min(1, t / travel, bite or 1)
				local grown = math.min(1, 0.7 + t / 0.12)
				local c = at + way * gone - UP * 0.3
				Fx.bend(s, c + bow * 0.7, c + arm * 3.6 * grown - bow * 1.7, arm, (arm * 0.45 - bow).Unit, arm:Cross(bow).Unit, 1.7 * grown)
				s.Beam.Width0, s.Beam.Width1 = wide, 0.05
				Fx.show(s, strong * (1 - math.clamp((t - travel * (bite or 1)) / 0.16, 0, 1)))
			end)
		end
	end
	-- wake: torn rings of air behind it and a line of grit lifted off the floor
	for n = 1, 6 do
		local share = (n - 0.5) / 6
		Kit.after(cast.Trove, travel * share, function()
			if cast.Bag.Bite and share > cast.Bag.Bite then return end
			local point = at + way * share
			local air = Fx.holder(cast, "Wake", point, forward)
			Fx.burst(air, 1, { Texture = TEX.Swirl, Color = fade(JADE.Core, JADE.Mid), LightEmission = 0.7, Size = seq({ { 0, 1 }, { 0.5, 2.4 }, { 1, 3 } }), Lifetime = range(0.3), Speed = range(1), SpreadAngle = Vector2.zero, Orientation = ACROSS, RotSpeed = range(300),
				Transparency = seq({ { 0, 0.55 }, { 1, 1 } }) })
			Fx.burst(air, 4, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), Size = seq({ { 0, 1.2 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.14, 0.26), Speed = range(20, 44), SpreadAngle = Vector2.new(18, 18) })
			local low = Fx.holder(cast, "Grit", Fx.floor(cast, point) + UP * 0.2, forward)
			Fx.burst(low, 4, { Texture = TEX.Smoke, Color = ColorSequence.new(STONE), LightEmission = 0.05, LightInfluence = 0.8, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(50, 50), Size = seq({ { 0, 0.6 }, { 1, 2.6 } }),
				Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), Lifetime = range(0.4, 0.8), Speed = range(4, 10), Drag = 3 })
			if n % 2 == 0 then leaves(low, 2, 14) end
		end)
	end
	cast.Bag.Way, cast.Bag.From = way, at
end
function Wind.hit(cast: any, at: Vector3)
	local way: Vector3? = cast.Bag.Way
	if way and way.Magnitude > 0.1 then cast.Bag.Bite = math.clamp((at - cast.Bag.From):Dot(way.Unit) / way.Magnitude, 0, 1) end
	struck(cast, at, JADE)
	if cast.Bag.Folder and way then
		local cut = Fx.strip(Fx.holder(cast, "Bite", at), "Bite", TEX.Streak, ColorSequence.new(JADE.Core), { ZOffset = 2 })
		local lean = (Fx.flatUnit(way, Vector3.zAxis):Cross(UP) + UP * 0.42).Unit * 3.2
		Fx.drive(cast, 0.18, function(k) Fx.span(cut, at - lean, at + lean, 1.6 * (1 - k), 1.6 * (1 - k)); Fx.show(cut, 1 - k * k, 0, 0) end)
	end
	Sfx.play(cast, "CutBite")
end
Shows.WindSlash = Wind

------------------------------------------------------------------------------------------------------------------------
-- Jade Aegis: five carved jade tablets close round the body on a veil of light and turn there, faint, until the ward is
-- spent or runs out. The ward outlives the cast (30 seconds, other spells in between), so it has a trove of its own.
------------------------------------------------------------------------------------------------------------------------
local Aegis = {}
local PLATES = 5
local wards: { [Model]: any } = {}
function Aegis.startup(cast: any)
	gather(cast, "JadeAegis", JADE)
	Sfx.play(cast, "AegisCall")
end
type Tablet = { Body: BasePart, Pieces: { { Part: BasePart, Offset: CFrame, Size: Vector3 } } }
-- Solid stone, not see-through: parts that overlap while half clear sort wrongly, and jade is not glass.
-- One tablet: a long six-sided piece of green jade, carved in steps.
local GREEN, PALE, DEEP = rgb(72, 136, 104), rgb(122, 178, 142), rgb(30, 66, 54)
local function tablet(parent: Instance): Tablet
	local pieces = {}
	local function piece(class: string, tone: Color3, size: Vector3, offset: CFrame): BasePart
		local p = Instance.new(class) :: any
		p.Name, p.Color, p.Size, p.Material, p.Transparency = "JadeTablet", tone, size, if tone == GREEN then Enum.Material.Marble else Enum.Material.SmoothPlastic, 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = parent
		table.insert(pieces, { Part = p, Offset = offset, Size = size })
		return p
	end
	local body = piece("Part", GREEN, Vector3.new(1.16, 1.7, 0.24), CFrame.identity)
	body.Reflectance = 0.1
	for _, x in { -1, 1 } do for _, y in { -1, 1 } do -- its two points, each of two wedges back to back
		piece("WedgePart", GREEN, Vector3.new(0.24, 0.62, 0.58), CFrame.fromMatrix(Vector3.new(x * 0.29, y * 1.16, 0), Vector3.new(0, 0, x * y), Vector3.new(0, y, 0), Vector3.new(-x, 0, 0)))
	end end
	-- carved steps: a paler lozenge with the seal on it, a deep green one cut into that, and a ridge across each shoulder
	local lozenge = piece("Part", PALE, Vector3.new(0.74, 0.74, 0.33), CFrame.Angles(0, 0, math.pi / 4))
	lozenge.Reflectance = 0.06
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local seal = Instance.new("Decal")
		seal.Texture, seal.Color3, seal.Face, seal.Transparency, seal.Parent = TEX.Seal, JADE.Gold, face, 1, lozenge
	end
	piece("Part", GREEN, Vector3.new(0.36, 0.36, 0.4), CFrame.Angles(0, 0, math.pi / 4))
	for _, y in { -0.8, 0.8 } do piece("Part", DEEP, Vector3.new(1.18, 0.07, 0.29), CFrame.new(0, y, 0)) end
	-- light held in the stone: it swells and thins, and never sits as a flat disc
	Fx.burst(body, 0, { Texture = TEX.Glow, Color = ColorSequence.new(JADE.Mid), Size = seq({ { 0, 2.6 }, { 0.5, 3.8 }, { 1, 2.6 } }), Transparency = seq({ { 0, 1 }, { 0.5, 0.6 }, { 1, 1 } }), Lifetime = range(1.4), Speed = range(0), LockedToPart = true, ZOffset = 0.4 }).Rate = 1.4
	return { Body = body, Pieces = pieces }
end
local function shatter(ward: any, tablets: { Tablet }, centre: Vector3)
	Sfx.play(ward, "AegisBreak")
	for _, t in tablets do
		local out = Fx.flatUnit(t.Body.Position - centre, Vector3.xAxis)
		Fx.burst(t.Body, 8, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), Size = seq({ { 0, 1.1 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.25, 0.5), Speed = range(12, 30), Drag = 2,
			SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -20, 0) })
		for _, piece in t.Pieces do
			local p = piece.Part
			local away = out * (3 + math.random() * 4) + Vector3.new(math.random() - 0.5, math.random() * 0.6 - 0.9, math.random() - 0.5) * 3
			Kit.tween(ward.Trove, p, 0.55, { CFrame = (p.CFrame + away) * CFrame.Angles(math.random() * 4, math.random() * 4, math.random() * 4), Transparency = 1 })
			for _, face in p:GetChildren() do if face:IsA("Decal") then face:Destroy() end end
		end
	end
end
-- The ward on one body, from JadeAegisUntil. `opening` closes the tablets in; without it they are already there (the ward
-- was raised out of sight, by a talisman, or before this client arrived).
function Aegis.ward(entity: any, own: boolean, opening: boolean)
	local model: Model, root: BasePart? = entity.Model, entity.Root
	if not root then return end
	if wards[model] then Kit.clean(wards[model].Trove) end
	local ward: any = { Trove = Kit.trove(), Entity = entity, Own = own, Bag = {} }
	wards[model] = ward
	ward.Bag.Folder = Kit.folder(ward.Trove, "JadeAegisWard")
	Kit.add(ward.Trove, function() if wards[model] == ward then wards[model] = nil end end)
	local host = Fx.holder(ward, "JadeVeil", root.Position)
	local tablets: { Tablet }, veils: { Fx.Strip } = {}, {}
	for n = 1, PLATES do
		tablets[n] = tablet(ward.Bag.Folder)
		veils[n] = Fx.strip(host, "Veil", TEX.Band, ColorSequence.new(JADE.Mid), { Segments = 10, FaceCamera = false, LightEmission = 0.5 })
	end
	local age, ending, ends, still = if opening then 0 else 3, false, 0, false
	Kit.add(ward.Trove, RunService.Heartbeat:Connect(function(dt: number)
		if ending then return end
		age += dt
		local body: BasePart? = entity.Root
		if not body or not body.Parent or not model.Parent or (entity.Humanoid and entity.Humanoid.Health <= 0) then Kit.clean(ward.Trove); return end
		local now, till = workspace:GetServerTimeNow(), tonumber(model:GetAttribute("JadeAegisUntil")) or 0
		if till > now then ends = till elseif age > 0.5 then
			ending = true
			for _, v in veils do Fx.show(v, 0) end
			-- cut short means it was spent on a blow; otherwise it ran its time and only fades
			if now < ends - 0.3 then shatter(ward, tablets, body.Position) else
				for _, t in tablets do for _, piece in t.Pieces do Kit.tween(ward.Trove, piece.Part, 0.6, { Transparency = 1 }) end end
			end
			Kit.after(ward.Trove, 0.8, function() Kit.clean(ward.Trove) end)
			return
		end
		local close = 1 - (1 - math.min(1, age / 0.45)) ^ 3
		local calm = math.clamp((age - 0.9) / 0.8, 0, 1) -- full size as it closes, then small and low so it hides nothing
		calm = calm * calm * (3 - 2 * calm)
		local r = 2.9 + 3.2 * (1 - close)
		local clear = 1 - math.min(1, age / 0.2)
		local size = 1 - 0.36 * calm
		local settled = calm == 1 and still -- closed, small and fully shown: only the places change from here
		still = calm == 1
		for n, t in tablets do
			local a = age * (0.7 + 2.6 * (1 - close)) + n * 2 * math.pi / PLATES
			local lift = 0.2 - 0.5 * calm + math.sin(age * 1.3 + n * 1.7) * 0.25
			local pose = CFrame.new(body.Position + Vector3.new(math.cos(a) * r, lift, math.sin(a) * r)) * CFrame.Angles(0, -a - math.pi / 2, 0) * CFrame.Angles(math.rad(-8), 0, 0)
			for _, piece in t.Pieces do
				piece.Part.CFrame = pose * (piece.Offset.Rotation + piece.Offset.Position * size)
				if settled then continue end
				piece.Part.Transparency, piece.Part.Size = clear, piece.Size * size
				for _, seal in piece.Part:GetChildren() do if seal:IsA("Decal") then seal.Transparency = 0.1 + 0.9 * clear end end
			end
			local v = veils[n]
			wrap(v, body.Position, r, a, a + 2 * math.pi / PLATES, lift, lift)
			if settled then continue end
			v.Beam.Width0, v.Beam.Width1 = 2.6 * size, 2.6 * size
			Fx.show(v, close * (0.5 - 0.36 * calm))
		end
	end))
end
-- Wards already standing with no tablets drawn; the showcase asks twice a second.
function Aegis.standing(state: any, own: any, reach: number)
	local now = workspace:GetServerTimeNow()
	for _, e in state.Entities do
		local till = if e.Model and e.Model.Parent and e.Root and not wards[e.Model] and not (e.Humanoid and e.Humanoid.Health <= 0) then tonumber(e.Model:GetAttribute("JadeAegisUntil")) or 0 else 0
		if till > now + 0.5 and (not own or not own.Root or (own.Root.Position - e.Root.Position).Magnitude < reach) then Aegis.ward(e, own ~= nil and own.Id == e.Id, false) end
	end
end
function Aegis.release(cast: any, at: Vector3)
	open(cast, "JadeAegis", 2.2)
	Sfx.play(cast, "AegisBloom")
	local floor = Fx.floor(cast, at)
	local h = Fx.holder(cast, "AegisFloor", floor)
	Fx.mark(h, TEX.Seal, JADE.Edge, seq({ { 0, 4 }, { 0.2, 9.5 }, { 1, 10 } }), 1.6, seq({ { 0, 0.6 }, { 0.2, 0.15 }, { 0.5, 0.35 }, { 1, 1 } }), 1)
	Fx.mark(h, TEX.Glow, JADE.Mid, seq({ { 0, 5 }, { 1, 11 } }), 1.2, seq({ { 0, 1 }, { 0.3, 0.55 }, { 1, 1 } }), 1)
	Fx.burst(Fx.holder(cast, "AegisMotes", floor, nil, Vector3.new(6, 0.1, 6)), 16, { Texture = TEX.Spark, Color = fade(JADE.Core, JADE.Edge), EmissionDirection = Enum.NormalId.Top, Size = seq({ { 0, 1 }, { 1, 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT, Lifetime = range(0.5, 1), Speed = range(5, 14), Drag = 1.5, SpreadAngle = Vector2.new(6, 6) })
	Fx.glow(cast, h, JADE.Edge, 12, 1.2, 0.35, 0.7)
	Aegis.ward(cast.Entity, cast.Own, true)
end
Shows.JadeAegis = Aegis

local SpellShows = { Looks = Shows, Parts = { rocks = rocks, slab = slab, wrap = wrap }, wards = Aegis.standing } -- Parts: BossImpacts builds with the same pieces
-- The wards outlive their casts, so the showcase clears them when it goes.
function SpellShows.clear()
	for _, ward in table.clone(wards) :: any do Kit.clean(ward.Trove) end
end

return table.freeze(SpellShows)
