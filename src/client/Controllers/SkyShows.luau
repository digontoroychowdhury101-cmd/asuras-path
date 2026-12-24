--!strict
-- New looks for the two great spells. SkillShowcase plays them in place of SupernovaShow and BlazingSunShow while Workspace has
-- the attribute AsuraNewSkyLooks = true; without it nothing here runs. Length, shots, grades, sounds, levitation and pulses are
-- the old shows' own. What is drawn is not: no ball, ring, bar or disc, one shape that rules the frame, everything else less.
-- Void, camera and grading are the caster's; everyone nearby sees the rest.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
local Kit = require(script.Parent.SkillKit)
local Fx = require(script.Parent.SpellFx)
local Cinema = require(script.Parent.SkillCinema)
local Screen = require(script.Parent.ImpactFrame)
local Stage = require(script.Parent.VoidStage)
local Forms = require(script.Parent.CelestialForms)
local Manga = require(script.Parent.MangaFx)
local NovaShots = require(script.Parent.SupernovaShots)
local SunShots = require(script.Parent.SunShots)
local Parts = require(script.Parent.SpellShows).Parts
local Sfx = require(script.Parent.SkillAudio)

local rgb, range, seq, TEX = Color3.fromRGB, NumberRange.new, Fx.seq, Fx.TEX
local UP = Vector3.yAxis
local ALONG = Enum.ParticleOrientation.VelocityParallel
local TOP = Enum.NormalId.Top

local STAR = { Body = rgb(6, 34, 42), Mid = rgb(40, 150, 168), Edge = rgb(142, 232, 242), Core = rgb(234, 255, 255) }
local FIRE = { Body = rgb(64, 20, 9), Mid = rgb(214, 84, 32), Edge = rgb(255, 168, 82), Core = rgb(255, 232, 192) }
local INK, SOOT = rgb(5, 11, 15), rgb(17, 12, 10)

local function between(a: number, b: number): number return a + (b - a) * math.random() end
local function fade(a: Color3, b: Color3): ColorSequence return ColorSequence.new(a, b) end
local function ease(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end
-- The value at x along a line of { x, value } points, eased between each two.
local function along(points: { { number } }, x: number): number
	for n = 2, #points do
		local a, b = points[n - 1], points[n]
		if x <= b[1] then return a[2] + (b[2] - a[2]) * ease((x - a[1]) / (b[1] - a[1])) end
	end
	return points[#points][2]
end
-- `toward` turned about `normal`; more degrees go the way the strokes run.
local function turned(toward: Vector3, normal: Vector3, degrees: number): Vector3
	return CFrame.fromAxisAngle(normal, -math.rad(degrees)):VectorToWorldSpace(toward)
end

-- The fallback the old shows have: a cast whose release never comes is cleaned up.
local function begin(cast: any, name: string)
	cast.Bag.Folder = Kit.folder(cast.Trove, name)
	cast.Bag.Toward = Fx.turn(Vector3.xAxis, between(0, 360)) -- the heavy side
	cast.Bag.StartupTimeout = Kit.add(cast.Trove, task.delay(cast.Windup + 4, function()
		if not cast.Trove.Dead and not cast.Bag.Released then
			if cast.Own then Cinema.release(cast.Cinema, 0.3) end
			Kit.clean(cast.Trove)
		end
	end))
end
local function released(cast: any, name: string)
	cast.Bag.Released = true
	if cast.Bag.StartupTimeout then
		Kit.dispose(cast.Bag.StartupTimeout)
		cast.Bag.StartupTimeout = nil
	end
	cast.Bag.Folder = cast.Bag.Folder or Kit.folder(cast.Trove, name)
	cast.Bag.Toward = cast.Bag.Toward or Fx.turn(Vector3.xAxis, between(0, 360))
end
-- The floor under a point; the caster's void lays its own a little above the real one.
local function ground(cast: any, at: Vector3): Vector3
	local floor = Fx.floor(cast, at)
	local void = cast.Bag.Void
	return if void then Vector3.new(floor.X, math.max(floor.Y, void.Center.Y - 2.65), floor.Z) else floor
end

------------------------------------------------------------------------------------------------------------------------
-- Pieces both spells are built from
------------------------------------------------------------------------------------------------------------------------
-- A holder for one blow, gone once its particles are: these casts run for ten seconds, and spent emitters would pile up.
local function brief(cast: any, seconds: number, name: string, at: Vector3, forward: Vector3?, size: Vector3?): Part
	local h = Fx.holder(cast, name, at, forward, size)
	Kit.after(cast.Trove, seconds, function() h:Destroy() end)
	return h
end
-- One stroke of light with a soft body under it, so it has weight and not only an edge.
type Stroke = { Under: Fx.Strip, Over: Fx.Strip }
local function stroke(host: Instance, colors: any, light: string?, props: { [string]: any }?): Stroke
	local under = Fx.strip(host, "Body", TEX.Band, fade(colors.Mid, colors.Body), { Segments = 14, LightEmission = 0.35, ZOffset = -0.15 })
	local over = Fx.strip(host, "Light", light or TEX.Streak, fade(colors.Core, colors.Edge), { Segments = 14 })
	if props then for _, s in { under, over } do for k, v in props do (s.Beam :: any)[k] = v end end end
	return { Under = under, Over = over }
end
local function lay(s: Stroke, from: Vector3, to: Vector3, out0: Vector3, out1: Vector3, normal: Vector3, pull: number, w0: number, w1: number, seen: number, head: number, tail: number)
	for _, strip in { s.Under, s.Over } do Fx.bend(strip, from, to, out0, out1, normal, pull) end
	s.Over.Beam.Width0, s.Over.Beam.Width1 = w0, w1
	s.Under.Beam.Width0, s.Under.Beam.Width1 = w0 * 1.2, w1 * 1.2
	Fx.show(s.Over, seen, head, tail)
	Fx.show(s.Under, seen * 0.55, head, tail)
end

-- A strip in two halves meets in the middle with the same colour: the first half runs the other way.
local function flip(s: Fx.Strip)
	local c = s.Beam.Color.Keypoints
	s.Beam.Color = fade(c[#c].Value, c[1].Value)
end
local rags = Fx.rags

-- A broken piece of stone (the Ox's boulder pressed to size), so nothing solid here is a clean solid.
local STONE_MESH, STONE_MAP, STONE_SPAN = "rbxassetid://83246825076375", "rbxassetid://101819035926952", 9.9
local function stone(cast: any, size: number, tone: Color3): BasePart
	local p, mesh = Instance.new("Part"), Instance.new("SpecialMesh")
	local dims = Vector3.new(between(0.75, 1.1), between(0.7, 1.05), between(0.75, 1.15)) * size
	mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, STONE_MESH, STONE_MAP
	mesh.VertexColor, mesh.Scale, mesh.Parent = Vector3.new(tone.R, tone.G, tone.B) * 2.4, dims / STONE_SPAN, p
	p.Name, p.Color, p.Size, p.Material = "Stone", tone, dims, Enum.Material.Slate
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Parent = cast.Bag.Folder
	return p
end
-- Throws a stone from where it is; it falls, turns and thins out.
local function fling(cast: any, p: BasePart, v: Vector3, seconds: number)
	local from, spin = p.CFrame, Vector3.new(between(-5, 5), between(-5, 5), between(-5, 5))
	Fx.drive(cast, seconds, function(k)
		local t = k * seconds
		p.CFrame = CFrame.new(from.Position + v * t - UP * 22 * t * t) * from.Rotation * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
		p.Transparency = ease((k - 0.55) / 0.45)
		if k >= 1 then p:Destroy() end
	end)
end

-- Fire and black smoke that go on leaving a holder until the emitter is switched off.
local function burn(host: Instance, rate: number, size: number, props: { [string]: any }?): ParticleEmitter
	local look: { [string]: any } = { Texture = TEX.Fire, Color = fade(rgb(255, 210, 162), rgb(150, 44, 16)), LightEmission = 0.5, Size = seq({ { 0, size * 0.45 }, { 0.3, size }, { 1, size * 0.3 } }),
		Squash = NumberSequence.new(0.5), Rotation = range(-30, 30), RotSpeed = range(-50, 50), Transparency = seq({ { 0, 0.6 }, { 0.15, 0.1 }, { 0.55, 0.3 }, { 1, 1 } }),
		Lifetime = range(0.35, 0.8), Speed = range(3, 11), Drag = 1.5, SpreadAngle = Vector2.new(24, 24), Acceleration = UP * 9, EmissionDirection = TOP }
	if props then for k, v in props do look[k] = v end end
	local e = Fx.burst(host, 0, look)
	e.Rate = Fx.count(rate)
	return e
end
local function smoke(host: Instance, rate: number, size: number, tone: Color3, props: { [string]: any }?): ParticleEmitter
	local look: { [string]: any } = { Texture = TEX.Smoke, Color = ColorSequence.new(tone), LightEmission = 0, LightInfluence = 0.3, Size = seq({ { 0, size * 0.4 }, { 0.5, size * 0.85 }, { 1, size * 1.25 } }),
		Transparency = seq({ { 0, 1 }, { 0.2, 0.3 }, { 0.6, 0.55 }, { 1, 1 } }), Lifetime = range(0.9, 1.8), Speed = range(4, 13), Drag = 1.4, RotSpeed = range(-45, 45),
		SpreadAngle = Vector2.new(26, 26), EmissionDirection = TOP, ZOffset = -1 }
	if props then for k, v in props do look[k] = v end end
	local e = Fx.burst(host, 0, look)
	e.Rate = Fx.count(rate)
	return e
end
local function sparks(host: Instance, n: number, speed: number, size: number, colors: any, props: { [string]: any }?): ParticleEmitter
	local look: { [string]: any } = { Texture = TEX.Spark, Color = fade(colors.Core, colors.Mid), Size = seq({ { 0, size }, { 1, size * 0.2 } }), Orientation = ALONG, Rotation = range(0), Transparency = Fx.HOT,
		Lifetime = range(0.4, 1.1), Speed = range(speed * 0.3, speed), Drag = 1.8, SpreadAngle = Vector2.new(38, 38), Acceleration = Vector3.new(0, -26, 0) }
	if props then for k, v in props do look[k] = v end end
	return Fx.burst(host, n, look)
end

-- The torn edge of a blow: strokes of a dry brush that touch the true radius and hook in from it. One is twice any other,
-- they crowd to the heavy side and leave gaps on the far one. `at` gives the radius and the strength at each moment.
-- Each: where it sits and how far it sweeps (degrees), its width, how far each end hooks in, how late it comes.
local RIM = { { 4, 88, 1.15, 0.02, 0.34, 0 }, { 68, 26, 0.42, 0.24, 0, 0.03 }, { -58, 34, 0.5, 0.3, 0.02, 0.02 }, { 121, 24, 0.26, 0, 0.3, 0.06 }, { -132, 30, 0.3, 0.26, 0, 0.05 } }
local function rim(cast: any, centre: Vector3, toward: Vector3, normal: Vector3, colors: any, wide: number, seconds: number, at: (number) -> (number, number))
	local host = Fx.holder(cast, "Rim", centre)
	local strokes = {}
	for n, r in RIM do table.insert(strokes, { S = stroke(host, colors, nil, { FaceCamera = false, Segments = 8 }), A = r[1] + between(-9, 9), R = r, Up = normal * n * 0.006, Gone = between(0.55, 1) }) end
	Fx.drive(cast, seconds, function(k)
		for _, one in strokes do
			local r = one.R
			local radius, seen = at(math.max(0, k * seconds - r[6]))
			seen *= math.clamp((one.Gone - k) / 0.2, 0, 1)
			local w = math.min(wide, radius * 0.6) * r[3]
			local out0, out1 = turned(toward, normal, one.A - r[2] / 2), turned(toward, normal, one.A + r[2] / 2)
			local r0, r1 = math.max(0.2, radius * (1 - r[4]) - w * 0.2), math.max(0.2, radius * (1 - r[5]) - w * 0.45)
			lay(one.S, centre + one.Up + out0 * r0, centre + one.Up + out1 * r1, out0:Cross(normal), out1:Cross(normal), -normal, (r0 + r1) / 2 * 4 / 3 * math.tan(math.rad(r[2]) / 4), w * 0.4, w, seen, 0.9, 0.9)
			one.S.Over.Beam.Transparency = rags(seen, one.A, 0)
		end
		if k >= 1 then host:Destroy() end
	end)
end

-- The floor gives way out to `radius`: scorch in patches, one great break off to the heavy side, slabs stood up, stones thrown.
local SPLITS = { { 5, 1, 1 }, { 49, 0.55, 0.55 }, { -40, 0.72, 0.7 }, { 124, 0.42, 0.4 }, { -131, 0.62, 0.5 } } -- degrees, share of the radius, thickness
local SLABS = { { 15, 0.74, 2.5 }, { -20, 0.52, 1.5 }, { 41, 0.93, 1.2 }, { -66, 0.84, 0.9 }, { 158, 0.6, 0.7 } } -- degrees, share of the radius, size
local function shatter(cast: any, floor: Vector3, toward: Vector3, radius: number, colors: any, tone: Color3, seconds: number, force: number)
	local h = brief(cast, seconds, "Broken", floor)
	for n, m in { { 10, 0.3, 1.45 }, { 100, 0.5, 0.9 }, { -78, 0.46, 1.1 } } do
		local size = radius * m[3]
		Fx.mark(brief(cast, seconds, "Scorch", floor + turned(toward, UP, m[1] + between(-15, 15)) * radius * m[2] + UP * n * 0.008), TEX.Smoke, INK, seq({ { 0, size * 0.5 }, { 0.06, size }, { 1, size * 1.05 } }), seconds, seq({ { 0, 0.5 }, { 0.1, 0.25 }, { 0.7, 0.4 }, { 1, 1 } }))
	end
	local heart = floor + toward * radius * 0.12
	Fx.mark(brief(cast, seconds, "Break", heart + toward * radius * 0.12 + UP * 0.05), TEX.Crack, rgb(6, 6, 8), seq({ { 0, radius * 0.6 }, { 0.04, radius * 1.4 }, { 1, radius * 1.4 } }), seconds, seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }))
	for n, s in SPLITS do
		if n > 1 + 4 * force then break end
		local way = turned(toward, UP, s[1] + between(-10, 10))
		Parts.split(cast, h, heart + way * 0.6 + UP * (0.03 + n * 0.006), way, radius * s[2] * 0.9, radius * 0.3 * s[3], seconds * between(0.8, 1), colors.Edge)
	end
	for n, s in SLABS do
		if n > 1 + 4 * force then break end
		local out = turned(toward, UP, s[1] + between(-7, 7))
		Parts.slab(cast, floor + out * radius * s[2], out, toward, s[3] * (0.6 + 0.4 * force) * radius / 13)
	end
	Parts.rocks(cast, floor + toward * radius * 0.3, math.ceil(9 * force), 34, tone, toward)
	for _, a in { 62, 21, -9, -36, -118 } do Fx.burst(brief(cast, 1.8, "Dust", floor + UP * 0.9, turned(toward, UP, a)), math.ceil(5 * force), { Texture = TEX.Smoke, Color = fade(tone:Lerp(colors.Mid, 0.3), tone), LightEmission = 0.05, LightInfluence = 0.6,
		Size = seq({ { 0, 2 }, { 0.4, 6 }, { 1, 10 } }), Transparency = seq({ { 0, 0.35 }, { 0.3, 0.45 }, { 1, 1 } }), Lifetime = range(0.7, 1.7), Speed = range(radius, radius * 3.2), Drag = 3, SpreadAngle = Vector2.new(15, 9), RotSpeed = range(-40, 40) }) end
end

-- What a struck body shows: the blow goes on through it, off to one side, and the body is wrapped in it for a moment.
local function struck(cast: any, at: Vector3, colors: any)
	if not cast.Bag.Folder then return end
	local root = cast.Entity.Root
	local through = Fx.turn(if root then Fx.flatUnit(at - root.Position, -Vector3.zAxis) else -Vector3.zAxis, between(-40, 40))
	local h = brief(cast, 1.2, "Struck", at, (through + UP * between(0.1, 0.6)).Unit)
	Fx.burst(h, 1, { Texture = TEX.Burst, Squash = NumberSequence.new(between(-0.7, 0.7)), Color = fade(colors.Edge, colors.Mid), Size = seq({ { 0, 3 }, { 0.4, 5.6 }, { 1, 6 } }), Lifetime = range(0.22), Speed = range(0), Transparency = seq({ { 0, 0.2 }, { 0.5, 0.45 }, { 1, 1 } }), ZOffset = 1.5 })
	Fx.burst(h, 6, { Texture = TEX.Smoke, Color = ColorSequence.new(colors.Body), LightEmission = 0, Size = seq({ { 0, 1.5 }, { 1, 6 } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }), Lifetime = range(0.4, 0.9), Speed = range(8, 34), Drag = 4, SpreadAngle = Vector2.new(24, 24) })
	sparks(h, 14, 58, 1.5, colors)
end

------------------------------------------------------------------------------------------------------------------------
-- Celestial Supernova. The caster rises into the void and drags a dying star together over their head: a black broken crust
-- with fire in its seams, torn light and rubble hauled round it. It buckles three times, bursts, and its light comes down.
------------------------------------------------------------------------------------------------------------------------
local Nova = { FinalPulse = 3 }
local RISE, ABOVE, HALF, REACH = 20, 13, 12, 12 -- how high the caster rises, the star over them, its half-width; the spell's true radius
-- The star's size at each share of the windup, and how far it has risen off the caster.
local SIZE = { { 0, 0.26 }, { 0.3, 0.34 }, { 0.52, 1 }, { 0.8, 1.04 }, { 0.84, 0.78 }, { 0.868, 0.94 }, { 0.905, 0.6 }, { 0.935, 0.74 }, { 1, 0.26 } }
local LIFT = { { 0.3, 0 }, { 0.52, 1 } }
-- The light dragged round it. Each: radius at its tail and head (in half-widths), sweep, width at the head, tilt about two
-- axes, turn (radians a second), where it starts, and whether it is fire. The first rules the frame.
local ARMS = { { 1.95, 1.12, 168, 0.74, 16, -17, 0.75, 20, 0 }, { 1.32, 1.06, 118, 0.36, 43, 24, 1.2, 160, 1 }, { 2.25, 1.6, 78, 0.25, -26, 34, 0.55, 245, 0 }, { 1.2, 0.98, 92, 0.18, 68, -32, 1.6, 85, 0 }, { 1.95, 2.35, 46, 0.14, 5, -50, 0.9, 305, 1 } }
-- The crust: offsets (toward the heavy side, up, across) and size, in half-widths.
local CRUST = { { -0.14, 0.04, 0, 1.45 }, { 0.7, -0.28, 0.25, 1 }, { 0.36, 0.66, -0.3, 0.76 }, { -0.66, 0.5, 0.4, 0.58 }, { -0.6, -0.6, -0.25, 0.68 }, { 0.18, -0.86, 0.5, 0.4 }, { 1.3, 0.3, -0.2, 0.36 } }
-- Loops of fire off the surface: where each leaves and lands (degrees round it, degrees up), width, height, seconds, phase.
local LOOPS = { { 12, 30, 62, -8, 0.52, 1.5, 1.7, 0 }, { -30, -14, -66, 28, 0.3, 0.9, 1.25, 0.45 }, { 96, 38, 128, 4, 0.2, 0.75, 1, 0.7 } }

local function center(cast: any): Vector3?
	local root = cast.Entity.Root
	return if root and root.Parent then root.Position else nil
end

-- Lays the arms round `centre`, `size` studs to a half-width.
local function swirl(star: any, centre: Vector3, size: number, spun: number, seen: number)
	for n, a in ARMS do
		local tilt = star.Basis * CFrame.Angles(math.rad(a[5]), 0, math.rad(a[6]))
		local start = math.rad(a[8]) + spun * a[7]
		local normal, r0, r1, sweep = tilt.UpVector, a[1] * size, a[2] * size, math.rad(a[3]) / 2
		local function out(t: number): (Vector3, Vector3)
			return tilt:VectorToWorldSpace(Vector3.new(math.cos(t), 0, math.sin(t))), tilt:VectorToWorldSpace(Vector3.new(-math.sin(t), 0, math.cos(t)))
		end
		local wide = a[4] * size
		local rm = (r0 + r1) / 2
		local pull = rm * 4 / 3 * math.tan(sweep / 4)
		local o0, t0 = out(start)
		local om, tm = out(start + sweep)
		local o1, t1 = out(start + sweep * 2)
		local mid = centre + om * rm
		-- two lengths, so the great one can go half way round: thin tail, thick shoulder, a head that tears off
		lay(star.Arms[n][1], centre + o0 * r0, mid, t0, tm, normal, pull, wide * 0.12, wide * 0.72, seen, 1, 0)
		lay(star.Arms[n][2], mid, centre + o1 * r1, tm, t1, normal, pull, wide * 0.72, wide, seen, 0, 1)
		for half, s in star.Arms[n] do s.Over.Beam.Transparency = rags(seen, n * 3.1, spun * 0.8, half) end
		if star.Heads[n] then star.Heads[n].H.CFrame = CFrame.new(centre + o1 * r1) end
	end
end

function Nova.startup(cast: any)
	local w = cast.Windup
	begin(cast, "CelestialSupernova")
	local folder = cast.Bag.Folder
	local floor = center(cast) or Vector3.zero
	local function at(): Vector3 return center(cast) or floor end
	Sfx.score(cast, "Nova", "Startup")
	if cast.Own then
		cast.Bag.Void = Stage.void(cast.Trove, floor, 95, 2.8, 200, rgb(8, 34, 38), { cast.Entity.Model, folder })
		Stage.tint(cast.Trove, cast.Bag.Void, rgb(14, 64, 70), 1.5) -- straight to teal from a night scene breaks the flash cap
		cast.Bag.Grade = Screen.grade(cast.Trove)
		cast.Bag.Bloom = Stage.bloom(cast.Trove, 1.3, 32, 0.82, 0.6)
		Screen.settle(cast.Trove, cast.Bag.Grade, Stage.Grades.TealVoid, 0.3)
		NovaShots.startup(cast, function() return center(cast) end, floor, 12) -- from nearer than the old star: this one is broken, and fills the picture only from here
	end
	Kit.after(cast.Trove, w * 0.03, function() Forms.levitate(cast, RISE, w * 0.45) end)

	local toward: Vector3 = cast.Bag.Toward
	local across = toward:Cross(UP)
	local host = Fx.holder(cast, "Star", floor)
	local star: any = { Host = host, Basis = CFrame.fromMatrix(Vector3.zero, toward, UP), Arms = {}, Heads = {}, Crust = {}, Stones = {}, Loops = {}, Live = {} }
	cast.Bag.Star = star
	for n, a in ARMS do
		local colors = if a[9] == 1 then FIRE else STAR
		local flat = { FaceCamera = false } -- they lie in their own orbits: one that turns to the camera folds into a slab
		star.Arms[n] = { stroke(host, colors, nil, flat), stroke(host, colors, nil, flat) }
		flip(star.Arms[n][1].Under); flip(star.Arms[n][1].Over)
		if n > 3 then continue end
		-- the mass of it is torn cloud and fire that each head leaves behind; the strips are only its edge
		local h, all = Fx.holder(cast, "Head", floor, nil, Vector3.one * 1.5), Vector2.new(180, 180)
		local e = if a[9] == 1 then burn(h, 30, 3, { SpreadAngle = all, Speed = range(0, 3), Lifetime = range(0.4, 0.8), Acceleration = Vector3.zero })
			else smoke(h, if n == 1 then 34 else 18, 3.4, STAR.Mid, { LightEmission = 0.5, SpreadAngle = all, Speed = range(0, 3), Lifetime = range(0.5, 1), Transparency = seq({ { 0, 1 }, { 0.15, 0.45 }, { 0.6, 0.7 }, { 1, 1 } }) })
		star.Heads[n] = { H = h, E = e }
	end
	for n in LOOPS do star.Loops[n] = stroke(host, FIRE, TEX.Fire) end
	-- rubble in three clumps on three tilts, most of it small
	for _, c in { { 6, 24, -20, 1.62, 40, 30 }, { 4, -34, 30, 2.2, 205, 17 }, { 3, 60, -12, 1.4, 290, 24 } } do
		for _ = 1, c[1] do
			table.insert(star.Stones, { P = stone(cast, 0.7 + 3.4 * math.random() ^ 2.6, rgb(40, 46, 52)), Tilt = CFrame.Angles(math.rad(c[2] + between(-6, 6)), 0, math.rad(c[3] + between(-6, 6))),
				R = c[4] * between(0.86, 1.2), A = math.rad(c[5] + between(-1, 1) * c[6] * 1.6), Turn = between(0.5, 0.62), Spin = Vector3.new(between(-1, 1), between(-1, 1), between(-1, 1)) })
		end
	end
	-- the storm round the caster, before there is a star
	local breath = Fx.holder(cast, "Breath", floor, nil, Vector3.new(9, 5, 9))
	local mist = smoke(breath, 15, 8, STAR.Mid, { LightEmission = 0.35, SpreadAngle = Vector2.new(180, 180), Speed = range(1, 6), Transparency = seq({ { 0, 1 }, { 0.3, 0.66 }, { 1, 1 } }) })
	local drawn = sparks(breath, 0, 24, 1.1, STAR, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, SpreadAngle = Vector2.zero, Acceleration = Vector3.zero, Drag = 0,
		Lifetime = range(0.5, 0.7), Speed = range(20, 44), Transparency = seq({ { 0, 1 }, { 0.4, 0.1 }, { 1, 0.7 } }) })
	breath.Size = Vector3.new(26, 16, 26)
	drawn.Rate = Fx.count(26)
	-- 0.26: the first light tears loose and whips out round them
	Kit.after(cast.Trove, w * 0.26, function()
		local plane = (UP + across * 0.35 + toward * 0.2).Unit
		rim(cast, at(), plane:Cross(across).Unit, plane, STAR, 4.5, w * 0.17, function(t)
			return 2.5 + 11.5 * ease(t / (w * 0.07)), 0.95 * math.min(1, t / 0.1) * (1 - ease((t - w * 0.08) / (w * 0.08)))
		end)
		sparks(brief(cast, 1.2, "Shed", at(), (toward + UP * 0.4).Unit), 26, 46, 1.4, FIRE)
	end)
	-- 0.34: the wind that the camera rides through
	Kit.after(cast.Trove, w * 0.34, function()
		sparks(brief(cast, 0.8, "Gale", at() - across * 34, across, Vector3.new(44, 26, 1)), 40, 130, 4, STAR, { Lifetime = range(0.35, 0.6), Speed = range(70, 140), SpreadAngle = Vector2.new(6, 6), Drag = 0.4, Acceleration = Vector3.zero, Transparency = seq({ { 0, 1 }, { 0.2, 0.35 }, { 1, 1 } }) })
	end)
	-- 0.40: the crust slams together, with fire already in it
	Kit.after(cast.Trove, w * 0.4, function()
		for n, c in CRUST do star.Crust[n] = { P = stone(cast, c[4] * HALF, rgb(24, 29, 35)), Turn = between(-0.25, 0.25), Pose = CFrame.Angles(between(0, 6), between(0, 6), between(0, 6)) } end
		local heavy = Fx.holder(cast, "Heavy", floor, nil, Vector3.one * HALF)
		local far = Fx.holder(cast, "Far", floor, nil, Vector3.one * HALF * 0.9)
		local core = Fx.holder(cast, "Core", floor, nil, Vector3.one * HALF * 0.9)
		local shell = Fx.holder(cast, "Shell", floor, nil, Vector3.one * HALF * 5) -- its last light is drawn in from out here
		star.Heavy, star.Far, star.Core, star.Shell = heavy, far, core, shell
		for _, head in star.Heads do head.E.Size = seq({ { 0, 3 }, { 0.4, 8 }, { 1, 5 } }) end
		local all = Vector2.new(180, 180)
		star.Live = {
			burn(heavy, 34, 10, { SpreadAngle = all, Speed = range(3, 12), Lifetime = range(0.5, 1.15), Acceleration = across * 13 + UP * 7, LightEmission = 0.6 }),
			burn(far, 9, 6, { SpreadAngle = all, Lifetime = range(0.4, 0.8), Acceleration = across * 10 }),
			burn(core, 14, 13, { SpreadAngle = all, Speed = range(0, 2), Lifetime = range(0.4, 0.7), Acceleration = Vector3.zero, LightEmission = 0.9, Color = fade(FIRE.Core, FIRE.Edge) }),
			smoke(heavy, 16, 16, INK, { SpreadAngle = Vector2.new(40, 40), Speed = range(6, 16), Acceleration = -toward * 9 + UP * 3, Lifetime = range(1.2, 2.2), ZOffset = -4 }),
			-- cold light standing behind it, so the black mass has an edge
			smoke(heavy, 5, 34, STAR.Mid, { LightEmission = 1, LightInfluence = 0, SpreadAngle = all, Speed = range(0, 3), Lifetime = range(1, 1.7), ZOffset = -18, Transparency = seq({ { 0, 1 }, { 0.35, 0.72 }, { 1, 1 } }) }),
		}
		star.Pull = sparks(shell, 0, 60, 2.6, FIRE, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, SpreadAngle = Vector2.zero, Acceleration = Vector3.zero, Drag = 0,
			Lifetime = range(0.45, 0.65), Speed = range(34, 60), Transparency = seq({ { 0, 1 }, { 0.4, 0.1 }, { 1, 0.6 } }) })
		star.Light = Kit.light(host, FIRE.Edge, 60, 0)
		Kit.tween(cast.Trove, star.Light, math.max(Comfort.MinRamp, w * 0.12), { Brightness = Comfort.flash(2.4) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		-- the caster's hold on it: a line of light from each hand, one much the stronger
		star.Lines = {}
		for n, hand in Kit.hands(cast.Entity.Model) do star.Lines[n] = { Hand = hand, S = stroke(host, STAR) } end
	end)
	Kit.after(cast.Trove, w * 0.8, function() -- it starts to go
		for n, e in star.Live do e.Rate = Fx.count(({ 60, 20, 26, 26, 6 })[n]) end
		star.Pull.Rate = Fx.count(60)
		if cast.Own then Cinema.shake(cast.Cinema, 0.25, 0.8, 2) end
	end)
	Kit.after(cast.Trove, w * 0.86, function()
		sparks(brief(cast, 1.2, "Shed", at() + UP * ABOVE, (toward + UP * 0.3).Unit), 40, 60, 2.6, FIRE)
		if cast.Own then Cinema.shake(cast.Cinema, 0.35, 0.6, 2) end
	end)
	Kit.after(cast.Trove, w * 0.95, function() for _, e in star.Live do e.Rate = 0 end end) -- a held breath

	local clock, spun = 0, 0
	Fx.drive(cast, w + 4, function(p)
		if cast.Bag.Released then return end
		local now = p * (w + 4)
		local dt, k = now - clock, math.min(1, now / w)
		clock = now
		local grown = along(SIZE, k)
		spun += dt * (1.9 - 0.9 * ease((k - 0.3) / 0.2)) / math.max(0.35, grown) ^ 0.8 -- the tighter it is drawn, the faster it turns
		local lurch = if k > 0.8 then math.sin(now * 23) * 1.5 * (k - 0.8) / 0.2 else 0
		local c = at() + UP * ABOVE * along(LIFT, k) * (1 - 0.12 * ease((k - 0.8) / 0.2)) + toward * lurch
		star.At, star.Spun = c, spun
		host.CFrame, breath.CFrame = CFrame.new(c), CFrame.new(at())
		mist.Enabled = k < 0.4
		drawn.Enabled = k < 0.45
		swirl(star, c, grown * HALF, spun, math.min(1, now / 0.5) * (0.25 + 0.75 * ease((k - 0.3) / 0.2)))
		local hung = 1 + 0.55 * (1 - ease((k - 0.3) / 0.2)) -- the rubble hangs wide of the caster, then is dragged in
		for _, s in star.Stones do
			local a = s.A + spun * s.Turn * ease(k / 0.4)
			local d = s.Tilt:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
			s.P.CFrame = CFrame.new(c + star.Basis:VectorToWorldSpace(d) * s.R * HALF * hung * (0.35 + 0.65 * math.min(1, grown / math.max(0.26, along(SIZE, math.min(k, 0.8)))))) * CFrame.Angles(s.Spin.X * now, s.Spin.Y * now, s.Spin.Z * now)
			s.P.Transparency = 1 - ease(now / 0.6)
		end
		if not star.Heavy then return end
		local come, tight = ease((k - 0.4) / 0.1), 0.62 + 0.38 * grown
		for n, piece in star.Crust do
			local o = CRUST[n]
			local offset = star.Basis:VectorToWorldSpace(Vector3.new(o[1], o[2], o[3])) * HALF * (1 + 2.6 * (1 - come)) * grown ^ 0.7
			piece.P.CFrame = CFrame.new(c + CFrame.Angles(0, spun * 0.12, 0):VectorToWorldSpace(offset) * tight) * piece.Pose * CFrame.Angles(now * piece.Turn, now * piece.Turn * 0.7, 0)
			piece.P.Transparency = 1 - come
		end
		star.Heavy.CFrame, star.Far.CFrame, star.Core.CFrame = CFrame.new(c + toward * HALF * 0.6 * grown), CFrame.new(c - toward * HALF * 0.7 * grown), CFrame.new(c)
		star.Shell.CFrame = star.Core.CFrame
		for n, l in LOOPS do
			local life = (now / l[7] + l[8]) % 1
			local up = math.sin(math.pi * life)
			local function off(yaw: number, lift: number): Vector3 return (turned(toward, UP, yaw + spun * 14) + UP * math.tan(math.rad(lift))).Unit end
			local a, b = off(l[1], l[2]), off(l[3], l[4])
			lay(star.Loops[n], c + a * HALF * 0.75 * grown, c + b * HALF * 0.75 * grown, (a + across * 0.3).Unit, (across * 0.3 - b).Unit, a:Cross(b).Unit, HALF * grown * l[6] * (0.4 + up), l[5] * HALF * grown, l[5] * HALF * 0.6 * grown, come * up, 0.5, 0.9)
		end
		for n, l in star.Lines do
			if not l.Hand:IsDescendantOf(Workspace) then continue end
			local sway = Vector3.new(math.sin(now * 2.3 + n), 0, math.cos(now * 1.9 + n * 2)) * 2.4
			lay(l.S, l.Hand.Position, c - UP * HALF * 0.7 * grown + sway * 1.6, (UP + sway * 0.16).Unit, (UP - sway * 0.2).Unit, across, 4, if n == 1 then 0.5 else 0.25, if n == 1 then 5 else 2.2, come * 0.8, 0.2, 0.9)
		end
	end)
end

-- The falling light. Ropes of it wound round a dark heart: distance off the axis, where each starts, turn (radians a second),
-- width at the floor, the waist and the sky, and how fast its light runs down. The first is the column; the rest hang on it.
local ROPES = { { 2.8, 0, 0.75, 13, 8.5, 17, 1.3 }, { 7, 140, -0.5, 6.5, 9, 5, 2 }, { 9.3, 235, 1.35, 3.6, 5, 3, 3 }, { 5.2, 310, 2.1, 2.2, 3.4, 1.6, 3.8 } }
local SKY, WAIST = 118, 40
local function pour(cast: any, floor: Vector3, toward: Vector3): any
	local host = Fx.holder(cast, "Column", floor)
	local lean = turned(toward, UP, 100) * 14 -- it comes down slantwise, off the star's heavy side
	local ropes = {}
	for n, r in ROPES do
		local props = { Segments = 12, TextureSpeed = -r[7] }
		ropes[n] = { stroke(host, STAR, nil, props), stroke(host, STAR, nil, props) }
		flip(ropes[n][1].Under); flip(ropes[n][1].Over)
		if n == 2 then continue end -- one drawn thread among them; the others are chunks of torn light falling, never ruled lines
		for _, s in ropes[n] do
			for m, beam in { s.Under.Beam, s.Over.Beam } do
				beam.Texture, beam.TextureMode, beam.TextureLength = TEX.Smoke, Enum.TextureMode.Wrap, 17 + n * 5 - m * 4
				beam.TextureSpeed = -r[7] * 1.6
			end
		end
	end
	local heart = {}
	for n = 1, 2 do heart[n] = Fx.strip(host, "Heart", TEX.Band, ColorSequence.new(INK), { Segments = 12, LightEmission = 0, ZOffset = -3 }) end
	local down = { EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(3, 3), Drag = 0, Acceleration = Vector3.zero, Orientation = ALONG, Rotation = range(0), RotSpeed = range(0) }
	local function falling(props: { [string]: any }): { [string]: any }
		local all: { [string]: any } = table.clone(down)
		for k, v in props do all[k] = v end
		return all
	end
	local high = Fx.holder(cast, "High", floor + UP * 74 + toward * 1.5 + lean * 0.3, nil, Vector3.new(11, 1, 11))
	local dark = Fx.holder(cast, "Dark", floor + UP * 70 - toward * 3.5 + lean * 0.3, nil, Vector3.new(6, 1, 6))
	local foot = Fx.holder(cast, "Foot", floor + UP * 0.8 + toward * 2, nil, Vector3.new(9, 0.4, 9))
	local waist = Fx.holder(cast, "Waist", floor + UP * 24, nil, Vector3.new(5, 34, 5))
	local col: any = { Ground = floor, SurgeAt = -9, FadeAt = math.huge, T = 0 }
	col.Live = {
		-- the torrent, three speeds of it
		smoke(high, 16, 12, STAR.Edge, falling({ LightEmission = 0.4, LightInfluence = 0, Squash = NumberSequence.new(1.1), Speed = range(105, 135), Lifetime = range(0.5, 0.64), Transparency = seq({ { 0, 1 }, { 0.2, 0.68 }, { 0.8, 0.55 }, { 1, 1 } }), ZOffset = -2 })),
		smoke(dark, 13, 8, INK, falling({ Squash = NumberSequence.new(0.8), Speed = range(62, 88), Lifetime = range(0.75, 1), Transparency = seq({ { 0, 1 }, { 0.2, 0.3 }, { 0.8, 0.3 }, { 1, 1 } }), ZOffset = -1 })),
		sparks(high, 0, 190, 4.5, STAR, falling({ Speed = range(135, 190), Lifetime = range(0.36, 0.5), Transparency = seq({ { 0, 1 }, { 0.2, 0.1 }, { 1, 0.3 } }) })),
		-- splinters thrown off it, and what it kicks up where it lands
		sparks(waist, 0, 62, 2.4, STAR, { SpreadAngle = Vector2.new(75, 180), EmissionDirection = Enum.NormalId.Right, Lifetime = range(0.3, 0.8), Acceleration = Vector3.new(0, -44, 0) }),
		smoke(foot, 14, 9, rgb(70, 116, 122), { LightEmission = 0.15, Speed = range(9, 30), SpreadAngle = Vector2.new(74, 74), Lifetime = range(0.6, 1.3), Drag = 2.5 }),
		sparks(foot, 0, 40, 1.6, STAR, { EmissionDirection = TOP, SpreadAngle = Vector2.new(50, 50) }),
		-- cloud torn off its sides, so it has no clean edge
		smoke(waist, 13, 8, STAR.Mid, { LightEmission = 0.55, SpreadAngle = Vector2.new(75, 180), EmissionDirection = Enum.NormalId.Right, Speed = range(8, 30), Lifetime = range(0.45, 1), Acceleration = Vector3.new(0, -46, 0) }),
	}
	col.Live[3].Rate, col.Live[4].Rate, col.Live[6].Rate = Fx.count(46), Fx.count(26), Fx.count(22)
	local light = Kit.light(foot, STAR.Edge, 46, 0)
	Kit.tween(cast.Trove, light, 0.6, { Brightness = Comfort.flash(3) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	col.Light = light
	local function point(r: { number }, y: number, t: number, draw: number): Vector3
		local a = math.rad(r[2]) + t * r[3] + y * 0.034
		local off = r[1] * (1 + 0.3 * math.sin(y * 0.08 + t * 2.1 + r[2])) * draw
		return floor + Vector3.new(math.cos(a) * off, y, math.sin(a) * off) + lean * (y / SKY) ^ 1.4
	end
	local top, clump = high.Position, 0
	Fx.drive(cast, 8, function(p)
		local t = p * 8
		col.T = t
		if t >= clump and col.FadeAt == math.huge then -- it falls in clumps, from here and there: an even pour is a set of straight lines
			clump = t + between(0.03, 0.12)
			high.CFrame = CFrame.new(top + Vector3.new(between(-6, 6), 0, between(-6, 6)))
			col.Live[1]:Emit(Fx.count(math.random(1, 3)))
		end
		local gone = math.clamp((t - col.FadeAt) / 0.95, 0, 1)
		local surge = along({ { 0, 0 }, { 0.36, 1 }, { 0.5, 0.8 }, { 1.1, 0 } }, t - col.SurgeAt)
		local fall = math.min(1, t / 0.2) ^ 2
		local seen = (0.2 + 0.65 * ease(t / 0.7)) * (1 - gone ^ 1.4)
		-- at the end it is drawn into one cord, and the cord goes back up
		local draw = (1 - 0.85 * ease(gone / 0.45)) * (1 + 0.2 * surge)
		local low, waistAt = math.max(SKY * (1 - fall), SKY * 0.5 * ease((gone - 0.35) / 0.65)), SKY - (SKY - WAIST) * fall
		waistAt = math.max(waistAt, low + 6)
		local function run(r: { number }, width: { number }, use: (number, Vector3, Vector3, Vector3, Vector3, number, number, number) -> ())
			-- The halves run past each other and both thin out there: their moving pictures never match, so a butt joint is a square cut.
			local over = math.min(9, (waistAt - low) * 0.4)
			local y = { { SKY, waistAt - over }, { waistAt + over, low } }
			for n = 1, 2 do
				local a, b = y[n][1], y[n][2]
				local function way(at: number): Vector3 return (point(r, at - 2, t, draw) - point(r, at + 2, t, draw)).Unit end
				use(n, point(r, a, t, draw), point(r, b, t, draw), way(a), way(b), (a - b) * 0.36, width[n], width[n + 1])
			end
		end
		for n, r in ROPES do
			local breath = (1 + 0.14 * math.sin(t * 3.1 + r[2])) * (1 + (if n == 1 then 0.22 else 0.3) * surge) * (1 + 0.6 * gone)
			run(r, { r[6] * breath, r[5] * breath, r[4] * breath }, function(half, a, b, wa, wb, pull, w0, w1)
				local part = seen * (if n == 2 then 0.5 else 0.66) * (1 - 0.3 * surge) -- it swells; it must not also whiten
				lay(ropes[n][half], a, b, wa, wb, toward, pull, w0, w1, part, 1, if half == 2 then 0.35 else 1)
				ropes[n][half].Over.Beam.Transparency = rags(part, n * 5.3 + half * 7, t * 1.6, if half == 1 then nil else 1)
			end)
		end
		run({ 1.3, 90, 1, 0 }, { 5, 3.4, 5.4 }, function(half, a, b, wa, wb, pull, w0, w1)
			Fx.bend(heart[half], a, b, wa, wb, toward, pull)
			heart[half].Beam.Width0, heart[half].Beam.Width1 = w0, w1
			Fx.show(heart[half], 0.8 * math.min(1, seen * 1.3), 1, if half == 2 then 0.5 else 1)
		end)
		if p >= 1 then host:Destroy() end
	end)
	return col
end

-- Beats as in the old show: 0.00 the star bursts, 0.22 its light lands, 0.59 the shot beside the column.
function Nova.release(cast: any, at: Vector3)
	released(cast, "CelestialSupernova")
	Sfx.score(cast, "Nova", "Release")
	local toward: Vector3 = cast.Bag.Toward
	local floor = ground(cast, at)
	local c = center(cast) or at + UP * RISE
	local star = cast.Bag.Star
	cast.Bag.Star = nil
	local from = star and star.At or c + UP * ABOVE
	local hub = brief(cast, 1.9, "Burst", from, (toward + UP * 0.35).Unit)
	if cast.Bag.Bloom then Kit.tween(cast.Trove, cast.Bag.Bloom, 0.6, { Intensity = Comfort.flash(0.45) }) end -- keep the column cyan, not blown white
	if star then
		for _, list in { star.Crust, star.Stones } do
			for _, s in list do
				local way = (s.P.Position - from + toward * 4 + UP * 2).Unit
				fling(cast, s.P, way * between(26, 70) + UP * between(4, 18), between(0.9, 1.6))
			end
		end
		for _, l in star.Loops do l.Over.Beam:Destroy(); l.Under.Beam:Destroy() end
		for _, l in star.Lines or {} do l.S.Over.Beam:Destroy(); l.S.Under.Beam:Destroy() end
		for _, e in star.Live do e.Rate = 0 end
		if star.Pull then star.Pull.Rate = 0 end
		if star.Light then Kit.tween(cast.Trove, star.Light, 0.6, { Brightness = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) end
		-- the light it was dragging is thrown wide
		Fx.drive(cast, 0.75, function(k)
			swirl(star, from, HALF * (0.26 + 2 * (1 - (1 - k) ^ 2.6)), star.Spun + k * 1.5, 0.9 * (1 - k ^ 1.7))
			if k >= 1 then
				star.Host:Destroy()
				for _, head in star.Heads do head.E.Rate = 0 end
			end
		end)
	end
	-- black matter first, so the light has something to tear through; most of it goes one way
	for n, h in { hub, brief(cast, 1.9, "Backblast", from, (UP * 0.2 - toward).Unit) } do
		local wide = Vector2.new(62, 62)
		Fx.burst(h, 16 - n * 5, { Texture = TEX.Smoke, Color = ColorSequence.new(INK), LightEmission = 0, Size = seq({ { 0, 7 }, { 0.4, 18 }, { 1, 27 } }), Transparency = seq({ { 0, 0.5 }, { 0.2, 0.2 }, { 0.6, 0.5 }, { 1, 1 } }), Lifetime = range(0.8, 1.7), Speed = range(12, 74), Drag = 2.6, SpreadAngle = wide, RotSpeed = range(-50, 50), ZOffset = -4 })
		Fx.burst(h, 22 - n * 7, { Texture = TEX.Fire, Color = fade(rgb(255, 222, 180), rgb(160, 50, 20)), LightEmission = 0.55, Size = seq({ { 0, 6 }, { 0.35, 13 }, { 1, 5 } }), Squash = NumberSequence.new(0.7), Orientation = ALONG, Rotation = range(-25, 25), Transparency = seq({ { 0, 0.3 }, { 0.3, 0.15 }, { 1, 1 } }), Lifetime = range(0.45, 1.1), Speed = range(18, 82), Drag = 2.4, SpreadAngle = wide })
		sparks(h, 34 - n * 12, 130, 4.5, FIRE, { SpreadAngle = wide, Lifetime = range(0.5, 1.5) })
	end
	Fx.burst(hub, 1, { Texture = TEX.Burst, Squash = NumberSequence.new(0.8), Rotation = range(48, 66), Color = fade(STAR.Core, STAR.Edge), Size = seq({ { 0, 12 }, { 0.5, 40 }, { 1, 46 } }), Lifetime = range(0.5), Speed = range(0), Transparency = seq({ { 0, 0.55 }, { 0.3, 0.4 }, { 1, 1 } }), ZOffset = 6 })
	Fx.glow(cast, hub, STAR.Edge, 60, 3, 0.35, 0.8)
	-- the hit is now: the blow reaches the floor before the light does, out to the true edge
	rim(cast, floor + UP * 0.06, toward, UP, STAR, 5.5, 1.1, function(t) return 2 + (REACH - 2) * (1 - (1 - math.min(1, t / 0.18)) ^ 2), math.min(1, t / 0.08) * (1 - ease((t - 0.4) / 0.65)) end)
	Kit.after(cast.Trove, 0.22, function()
		cast.Bag.Column = pour(cast, floor, toward)
		shatter(cast, floor, toward, REACH, STAR, rgb(64, 74, 78), 5.5, 1)
	end)
	Kit.after(cast.Trove, 4.4, function() Nova.whiteout(cast) end) -- if the final pulse never arrives
	if cast.Own then
		Cinema.shake(cast.Cinema, 0.8, 1.2, 2)
		NovaShots.release(cast, at, c, 18)
		Kit.after(cast.Trove, 0.47, function() Cinema.shake(cast.Cinema, 0.6, 1.4, 2) end)
	end
end

-- The second pulse: the column swells and the floor goes again, on another side.
function Nova.pulse(cast: any, _at: Vector3)
	local column = cast.Bag.Column
	if not column or cast.Pulses <= 1 or cast.Bag.Done then return end
	local last = cast.Pulses >= Nova.FinalPulse
	local side = turned(cast.Bag.Toward, UP, if last then -110 else 145)
	column.SurgeAt = column.T
	rim(cast, column.Ground + UP * 0.1, side, UP, STAR, if last then 6.5 else 5, 0.95, function(t) return 3 + (REACH - 3) * (1 - (1 - math.min(1, t / 0.16)) ^ 2), math.min(1, t / 0.08) * (1 - ease((t - 0.3) / 0.6)) end)
	shatter(cast, column.Ground + UP * 0.05, side, REACH, STAR, rgb(64, 74, 78), if last then 2.6 else 2, if last then 0.8 else 0.5)
	local h = brief(cast, 1.2, "Surge", column.Ground + UP, (UP + side * 0.5).Unit, Vector3.new(5, 5, 0.2))
	sparks(h, 34, 96, 3.4, STAR)
	Fx.burst(h, 9, { Texture = TEX.Smoke, Color = fade(STAR.Edge, STAR.Mid), LightEmission = 0.7, Size = seq({ { 0, 4 }, { 1, 12 } }), Transparency = seq({ { 0, 0.7 }, { 0.3, 0.6 }, { 1, 1 } }), Lifetime = range(0.4, 0.9), Speed = range(14, 60), Drag = 3, SpreadAngle = Vector2.new(30, 30) })
	if last then return end -- the last beat has its own sound
	Sfx.play(cast, "NovaRing", 0.7)
	if cast.Own then Cinema.shake(cast.Cinema, 0.4, 1.4, 2) end
end

-- Final beat: the light is drawn into one cord and goes back up, and the void pales to ash until the world is there again.
-- The old show fills the frame with white here, which breaks the flash cap.
function Nova.whiteout(cast: any) -- the name the showcase calls
	if cast.Bag.Done then return end
	cast.Bag.Done = true
	Sfx.play(cast, "NovaWhite")
	if cast.Own then
		if cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(44, 66, 70), 1.35) end
		Screen.settle(cast.Trove, cast.Bag.Grade or Screen.grade(cast.Trove), Stage.Grades.Neutral, 1.6)
		Kit.after(cast.Trove, 0.8, function() Manga.fill(cast.Trove, rgb(44, 66, 70), 0.4, 0.45, 0.9) end) -- the stage is a box: this veil hides its corners as the walls go
		Kit.after(cast.Trove, 1.2, function()
			Stage.remove(cast.Bag.Void)
			Cinema.release(cast.Cinema, 0.6)
		end)
	end
	Kit.after(cast.Trove, 0.35, function()
		local column = cast.Bag.Column
		if column then
			column.FadeAt = column.T
			for _, e in column.Live do e.Rate = 0 end
			Kit.tween(cast.Trove, column.Light, 0.8, { Brightness = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			-- what is left: light that has not gone out climbs off the broken floor
			local left = Fx.holder(cast, "Left", column.Ground + cast.Bag.Toward * 2.5, nil, Vector3.new(15, 0.2, 12))
			sparks(left, 30, 14, 1.5, STAR, { EmissionDirection = TOP, SpreadAngle = Vector2.new(14, 14), Acceleration = UP * 5, Drag = 0.4, Lifetime = range(0.7, 1.4) })
		end
		if cast.Bag.Align then Forms.levitate(cast, 0, 0.9) end
	end)
	Kit.after(cast.Trove, 2.6, function() Kit.clean(cast.Trove) end)
end
function Nova.hit(cast: any, at: Vector3) struck(cast, at, STAR) end

------------------------------------------------------------------------------------------------------------------------
-- Blazing Sun Awakening. A coal takes in the caster's chest, is clenched black, and goes off: one great arm of fire out of
-- one side, fire running over the floor to the true 16 studs, then four pulses, no two alike, and at last the fists burn.
------------------------------------------------------------------------------------------------------------------------
local Sun = { FinalPulse = 4 }
local EYES, FISTS, FINISH = 3.55, 5.45, 8.6 -- seconds after release
local BLAZE = 16 -- the spell's true radius
local CHAR = rgb(54, 44, 40)

-- Limbs can stream out while the model stays: a beat hung on one that has left the world is skipped.
local function here(part: BasePart?): BasePart?
	return if part and part:IsDescendantOf(Workspace) then part else nil
end

-- Fire that runs out over the floor: a burning head that leaves flames standing behind it, over a torn bright bed.
local function tongue(cast: any, floor: Vector3, way: Vector3, long: number, wide: number, seconds: number, bend: number)
	local h = Fx.holder(cast, "Tongue", floor, nil, Vector3.new(wide * 0.55, 0.2, wide * 0.55))
	local flames = burn(h, 34 + wide * 7, wide * 0.95, { Lifetime = range(0.3, 0.95), Speed = range(2, 6 + wide), Acceleration = UP * 8 + way * 5 })
	local bed = stroke(h, FIRE, TEX.Fire, { FaceCamera = false, Segments = 8 })
	local side = way:Cross(UP) * bend
	local whole = seconds + 0.85
	Fx.drive(cast, whole, function(k)
		local t = k * whole
		local run = 1 - (1 - math.min(1, t / seconds)) ^ 2
		local head = floor + way * long * math.max(run, 0.05) + side * run * run
		h.CFrame = CFrame.new(head + UP * 0.5)
		flames.Enabled = t < seconds
		lay(bed, floor + way, head, way, (way + side / long * 2).Unit, UP, long * 0.3 * run, wide * 0.5, wide * 1.15, 0.9 * (1 - ease((t - seconds * 0.6) / (whole - seconds * 0.6))), 0.7, 0.5)
		if k >= 1 then h:Destroy() end -- the last flame it left is out by now
	end)
end
local function tongues(cast: any, floor: Vector3, toward: Vector3, turn: number, list: { { number } })
	for n, a in list do -- degrees, share of the radius, width, how far it bends off
		tongue(cast, floor + UP * (0.02 + n * 0.012), turned(toward, UP, (a[1] + between(-6, 6)) * turn), BLAZE * a[2] - 0.8, a[3], between(0.26, 0.4) + a[2] * 0.1, a[4] * turn)
	end
end

-- The great arm: rooted beside the caster, up over the floor, and down to claw at the true edge. Black heat for a body, fire
-- on that, light torn along one side, and real flame shed off all its length. `pose` gives its way out, reach, height, strength.
local function limb(cast: any, floor: Vector3, seconds: number, pose: (number) -> (Vector3, number, number, number), bulk: number?)
	local much = bulk or 1
	local host = Fx.holder(cast, "Arm", floor)
	local parts, shed = {}, {}
	for n = 1, 2 do
		parts[n] = {
			Fx.strip(host, "ArmSmoke", TEX.Band, fade(FIRE.Body, SOOT), { Segments = 20, LightEmission = 0.1, ZOffset = -0.8 }),
			Fx.strip(host, "ArmFire", TEX.Fire, fade(rgb(255, 214, 168), rgb(232, 110, 50)), { Segments = 20, LightEmission = 0.6 }),
			Fx.strip(host, "ArmLight", TEX.Streak, fade(FIRE.Core, FIRE.Edge), { Segments = 20, ZOffset = 0.3 }),
		}
		if n == 1 then for _, s in parts[n] do flip(s) end end
	end
	for n, s in { { 1, 0.2, 4.2 }, { 1, 0.5, 6.2 }, { 1, 0.82, 8.2 }, { 2, 0.16, 9 }, { 2, 0.42, 6.6 }, { 2, 0.7, 4.6 }, { 2, 0.97, 6 } } do
		local h = Fx.holder(cast, "Shed", floor, nil, Vector3.one * s[3] * much * 0.45)
		shed[n] = { H = h, Half = s[1], T = s[2], E = burn(h, 24 * much, s[3] * much, { SpreadAngle = Vector2.new(180, 180), Speed = range(1, 6), Acceleration = UP * 12, Lifetime = range(0.3, 0.7) }) }
	end
	Fx.drive(cast, seconds, function(k)
		local t = k * seconds
		local out, reach, high, seen = pose(t)
		local across = out:Cross(UP)
		local whip = across * (math.sin(t * 6.1) * 1.2 + math.sin(t * 10.7) * 0.5)
		local spots = { floor + out * 1.2, floor + out * reach * 0.34 + UP * high + whip * 0.6 - across * 1.5, floor + out * reach + UP * 0.7 + whip }
		local ways = { (UP + out * 0.2 - across * 0.2).Unit, (out + across * 0.3 + UP * 0.22).Unit, (out * -0.45 - UP).Unit } -- up steeply, long over the top, and back in at the claw
		local widths = { 4.2 * much, (9.5 * high / 11 + 1) * much, 2.6 * much }
		for n = 1, 2 do
			local a, b, wa, wb = spots[n], spots[n + 1], ways[n], ways[n + 1]
			local pull = (b - a).Magnitude * 0.42
			for i, s in parts[n] do
				local over = if i == 3 then 0.02 else 0.4 -- the halves run into each other: on a bend, ends that only touch leave a gap. Not the light: it would shine twice there
				Fx.bend(s, if n == 2 then a - wa * over else a, if n == 1 then b + wb * over else b, wa, wb, across, pull)
				local wide = ({ 0.95, 0.6, 0.28 })[i] -- the flame shed along it is its bulk; a strip wider than its bend folds into spikes
				s.Beam.Width0, s.Beam.Width1 = widths[n] * wide, widths[n + 1] * wide
				Fx.show(s, seen * ({ 0.6, 0.95, 0.75 })[i], if n == 1 then 0.6 else 0, if n == 2 then 0.9 else 0)
			end
			parts[n][2].Beam.Transparency = rags(seen, 8.3, t * 1.3, n) -- torn along its length: an even edge on a bend is a hoop
			parts[n][3].Beam.Transparency = rags(seen * 0.95, 4.7, t * 1.9, n)
			for _, one in shed do
				if one.Half ~= n then continue end
				local x, y = one.T, 1 - one.T
				one.H.CFrame = CFrame.new(a * y ^ 3 + (a + wa * pull) * 3 * y * y * x + (b - wb * pull) * 3 * y * x * x + b * x ^ 3)
				one.E.Enabled = seen > 0.5
			end
		end
		if k >= 1 then host:Destroy() end
	end)
end

-- Fire thrown straight up out of the floor, leaning, with black smoke round it and light in the smoke.
local function geyser(cast: any, floor: Vector3, lean: Vector3, tall: number)
	local h = brief(cast, 1.7, "Geyser", floor, (UP + lean * 0.3).Unit, Vector3.new(tall * 0.22, tall * 0.22, 0.2))
	Fx.burst(h, math.ceil(tall * 0.6), { Texture = TEX.Smoke, Color = ColorSequence.new(SOOT), LightEmission = 0, Size = seq({ { 0, tall * 0.25 }, { 0.4, tall * 0.55 }, { 1, tall * 0.85 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.3 }, { 0.6, 0.55 }, { 1, 1 } }), Lifetime = range(0.8, 1.6), Speed = range(tall, tall * 4), Drag = 2.4, SpreadAngle = Vector2.new(16, 16), RotSpeed = range(-50, 50), ZOffset = -1 })
	burn(h, 0, tall * 0.45, { EmissionDirection = Enum.NormalId.Front, Speed = range(tall * 0.8, tall * 6), Drag = 2.4, SpreadAngle = Vector2.new(8, 8), Lifetime = range(0.35, 0.8), Acceleration = Vector3.zero }):Emit(Fx.count(math.ceil(tall * 1.7)))
	sparks(h, math.ceil(tall), tall * 6, 1, FIRE)
end

function Sun.startup(cast: any)
	local w = cast.Windup
	begin(cast, "BlazingSunAwakening")
	local folder = cast.Bag.Folder
	local r = here(cast.Entity.Root)
	Sfx.score(cast, "Sun", "Startup")
	if cast.Own then
		cast.Bag.Grade = Screen.grade(cast.Trove)
		cast.Bag.Hud = Kit.add(cast.Trove, Stage.hud())
		cast.Bag.Bloom = Stage.bloom(cast.Trove, 1, 26, 0.88, 0.4)
		Screen.settle(cast.Trove, cast.Bag.Grade, Stage.Grades.Duotone, 0.04)
		SunShots.startup(cast, true)
		Kit.after(cast.Trove, w * 0.39, function()
			local base = here(cast.Entity.Root)
			if not base or cast.Bag.Released then return end
			cast.Bag.Void = Stage.void(cast.Trove, base.Position, 40, 2.8, 60, rgb(4, 2, 2), { cast.Entity.Model, folder })
			cast.Bag.Key = Stage.key(cast.Trove, base, rgb(255, 120, 50), 2.5)
		end)
	end
	local sign = if math.random() < 0.5 then -1 else 1 -- which arm burns: -1 the left, 1 the right
	cast.Bag.Sign = sign
	if not r then return end
	local hands = Kit.hands(cast.Entity.Model)
	local strong, weak = hands[if sign < 0 then 1 else 2], hands[if sign < 0 then 2 else 1]
	local stoke = Kit.trove() -- all of the windup; it ends as the blast begins
	cast.Bag.Stoke = stoke
	Kit.add(cast.Trove, function() Kit.clean(stoke) end)
	local function hold(name: string, size: Vector3?): Part return Kit.add(stoke, Fx.holder(cast, name, r.Position, nil, size)) end
	local function to(x: number, y: number, z: number): Vector3 return r.CFrame:PointToWorldSpace(Vector3.new(x * sign, y, z)) end

	-- heat before there is any fire: embers lifting past the face, thin smoke off the shoulders
	local air = hold("Heat", Vector3.new(6, 3, 6))
	local motes = sparks(air, 0, 5, 0.22, FIRE, { EmissionDirection = TOP, Lifetime = range(0.8, 1.7), Speed = range(1, 5), Drag = 0.3, Acceleration = UP * 2 + Vector3.new(1.5, 0, 0) * sign, SpreadAngle = Vector2.new(30, 30) })
	motes.Rate = Fx.count(24)
	local fume = smoke(air, 5, 3.4, SOOT, { Speed = range(0.5, 2.5), Transparency = seq({ { 0, 1 }, { 0.4, 0.72 }, { 1, 1 } }) })
	-- 0.33: one beat of the heart, hard enough that the floor feels it
	Kit.after(stoke, w * 0.33, function()
		local floor, away = ground(cast, r.Position), (to(1, 0, 0.6) - r.Position).Unit
		rim(cast, floor, Fx.flatUnit(away, Vector3.xAxis), UP, { Body = SOOT, Mid = CHAR, Edge = FIRE.Mid, Core = FIRE.Edge }, 2.6, 0.7, function(t) return 1.5 + 6.5 * (1 - (1 - math.min(1, t / 0.4)) ^ 2), 0.7 * math.min(1, t / 0.08) * (1 - ease((t - 0.2) / 0.45)) end)
		Parts.rocks(cast, floor + away * 3, 5, 20, CHAR, away)
		for _, a in { 40, -12, -150 } do Fx.burst(brief(cast, 1.1, "Beat", floor + UP * 0.6, turned(Fx.flatUnit(away, Vector3.xAxis), UP, a)), 4, { Texture = TEX.Smoke, Color = ColorSequence.new(CHAR), LightEmission = 0.05, LightInfluence = 0.7, Size = seq({ { 0, 1 }, { 1, 5 } }), Transparency = seq({ { 0, 0.5 }, { 1, 1 } }), Lifetime = range(0.5, 1), Speed = range(6, 20), Drag = 3, SpreadAngle = Vector2.new(16, 8) }) end
		Fx.burst(hold("Pulse"), 3, { Texture = TEX.Fire, Color = fade(FIRE.Edge, FIRE.Mid), LightEmission = 0.6, Size = seq({ { 0, 0.5 }, { 0.4, 1.9 }, { 1, 0.6 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.3 }, { 1, 1 } }), Lifetime = range(0.5, 0.8), Speed = range(0.5, 2), SpreadAngle = Vector2.new(60, 60) })
		if cast.Own then Cinema.shake(cast.Cinema, 0.2, 1, 2) end
	end)
	-- 0.42: the coal takes, and the fire in it crawls down one arm
	local coal, veins, cords, pulling = nil :: any, {}, {}, nil :: any
	Kit.after(stoke, w * 0.42, function()
		coal = hold("Coal", Vector3.new(0.6, 0.6, 0.3))
		coal:SetAttribute("Born", w * 0.42)
		cast.Bag.Coal = { burn(coal, 22, 1, { Lifetime = range(0.25, 0.6), Speed = range(0.5, 3), Acceleration = UP * 6 + (to(1, 0, 0) - r.Position) * 5 }),
			Fx.burst(coal, 0, { Texture = TEX.Glow, Color = fade(FIRE.Edge, FIRE.Mid), Size = NumberSequence.new(1.6), Transparency = seq({ { 0, 1 }, { 0.5, 0.45 }, { 1, 1 } }), Lifetime = range(0.4), Speed = range(0), LockedToPart = true, ZOffset = 0.4 }) }
		cast.Bag.Coal[2].Rate = 7
		sparks(coal, 0, 10, 0.3, FIRE, { SpreadAngle = Vector2.new(70, 70), Lifetime = range(0.3, 0.7) }).Rate = Fx.count(16)
		local light = Kit.light(coal, FIRE.Edge, 14, 0)
		Kit.tween(stoke, light, 0.9, { Brightness = Comfort.flash(2.2) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		for n, hand in { strong, strong, weak } :: { any } do veins[n] = { Hand = hand, S = stroke(coal, FIRE, TEX.Fire) } end
	end)
	-- 0.8: clenched. The fire is dragged in and held shut; for a moment there is almost no light at all
	Kit.after(stoke, w * 0.8, function()
		local floor = ground(cast, r.Position)
		rim(cast, floor, Fx.flatUnit(to(1, 0, 0.6) - r.Position, Vector3.xAxis), UP, { Body = SOOT, Mid = CHAR, Edge = FIRE.Mid, Core = FIRE.Edge }, 3, w * 0.08, function(t) return 9.5 - 7.5 * ease(t / (w * 0.07)), 0.75 * math.min(1, t / 0.1) end)
		pulling = hold("Clench", Vector3.one * 13)
		sparks(pulling, 0, 26, 0.9, FIRE, { Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, SpreadAngle = Vector2.zero, Acceleration = Vector3.zero, Drag = 0,
			Lifetime = range(0.25, 0.34), Speed = range(16, 26), Transparency = seq({ { 0, 1 }, { 0.4, 0.1 }, { 1, 0.5 } }) }).Rate = Fx.count(60)
		for n, c in { { 1.5, 2.5, -1.2, 1.6, 2.2 }, { 4.2, 1.7, 1.1, -0.3, 1.1 }, { 2.9, 1.1, -2, -1.5, 0.6 } } do cords[n] = { C = c, S = stroke(pulling, { Body = SOOT, Mid = SOOT, Edge = FIRE.Mid, Core = FIRE.Edge }, TEX.Fire, { FaceCamera = false, Segments = 12 }) } end
		if cast.Bag.Coal then for _, e in cast.Bag.Coal do e.Rate = 0 end end
		motes.Rate, fume.Rate = 0, Fx.count(12)
		if cast.Own then Cinema.shake(cast.Cinema, 0.25, 1, 2) end
	end)
	-- 0.88: it will not stay shut
	Kit.after(stoke, w * 0.88, function()
		local floor, away = ground(cast, r.Position), Fx.flatUnit(to(1, 0, 0.9) - r.Position, Vector3.xAxis)
		local feet = hold("Feet", Vector3.new(4, 0.3, 4))
		feet.CFrame = CFrame.new(floor + away * 1.8)
		cast.Bag.Feet = feet
		burn(feet, 46, 3.8, { Speed = range(5, 20), Lifetime = range(0.35, 0.75), Acceleration = UP * 10 + away * 6 })
		smoke(feet, 12, 6, SOOT, { Acceleration = away * 5 })
		sparks(feet, 0, 34, 0.9, FIRE, { EmissionDirection = TOP }).Rate = Fx.count(40)
		for n, s in { { 12, 6.5, 1.6 }, { -70, 3.6, 0.9 }, { 118, 4.6, 1.1 } } do Parts.split(cast, feet, floor + UP * n * 0.006, turned(away, UP, s[1]), s[2], s[3] * 1.5, 1.4, FIRE.Edge) end
		local ramp = math.max(Comfort.MinRamp or 0.35, w * 0.11)
		local light = Kit.light(feet, FIRE.Edge, 30, 0)
		TweenService:Create(light, TweenInfo.new(ramp, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Brightness = Comfort.flash(2) }):Play()
	end)
	local clock = 0
	Fx.drive(cast, w + 4, function(p)
		if stoke.Dead or not here(r) then return end
		local now = p * (w + 4)
		clock = now
		local k = math.min(1, now / w)
		air.CFrame = CFrame.new(r.Position - UP * 0.5)
		if coal then
			local chest = to(0.15, 0.35, -0.75)
			coal.CFrame = CFrame.new(chest)
			local size = along({ { 0.42, 0.5 }, { 0.62, 1.5 }, { 0.8, 2.6 } }, k)
			cast.Bag.Coal[1].Size = seq({ { 0, size * 0.4 }, { 0.35, size }, { 1, size * 0.25 } })
			local shut = 1 - ease((k - 0.8) / 0.05) * (1 - ease((k - 0.88) / 0.06))
			for n, v in veins do
				if not here(v.Hand) then continue end
				local grown = ease((k - 0.44 - n * 0.05) / 0.26)
				local tip = chest:Lerp(v.Hand.Position, math.max(0.05, grown))
				local out = to(1, 0, -0.6) - r.Position
				local wide = ({ 1.9, 1, 0.7 })[n] * (0.8 + 0.2 * math.sin(now * 9 + n * 2))
				lay(v.S, chest, tip + UP * (n - 1) * 0.25, (out * (if n == 3 then -1 else 1) + UP * 0.8).Unit, ((tip - chest).Unit - UP * 0.5).Unit, UP, (tip - chest).Magnitude * 0.4, wide * 0.5, wide * (0.4 + grown), grown * shut, 0.6, 0.7)
			end
		end
		if pulling then
			pulling.CFrame = CFrame.new(r.Position)
			local since = now - w * 0.8
			local tight = 1.5 + 3.6 * (1 - ease(since / 0.32)) + math.sin(now * 31) * 0.08 + 5 * ease((k - 0.88) / 0.07) ^ 2
			for n, c in cords do
				local a0 = c.C[1] + since * (2.4 + n)
				for _, s in { c.S.Under, c.S.Over } do
					Parts.wrap(s, r.Position, tight * (1 + n * 0.07), a0, a0 + c.C[2] * 0.8, c.C[3], c.C[4])
					s.Beam.Width0, s.Beam.Width1 = c.C[5] * 0.5, c.C[5]
				end
				local seen = math.min(1, since / 0.15) * (1 - ease((k - 0.89) / 0.05))
				Fx.show(c.S.Over, seen * 0.8, 0.9, 0.9)
				Fx.show(c.S.Under, seen * 0.85, 0.9, 0.9)
			end
		end
	end)
end

function Sun.release(cast: any, at: Vector3)
	released(cast, "BlazingSunAwakening")
	if cast.Bag.Stoke then Kit.clean(cast.Bag.Stoke) end
	Sfx.score(cast, "Sun", "Release")
	local r, model = here(cast.Entity.Root), cast.Entity.Model
	local look = Fx.flatUnit(if r then r.CFrame.LookVector else nil, -Vector3.zAxis)
	local sign: number = cast.Bag.Sign or 1
	local toward = (look:Cross(UP) * sign - look * 0.55).Unit -- the side the arm goes up on, and a little behind: never before the eyes
	cast.Bag.Toward, cast.Bag.Sign = toward, sign
	local floor = ground(cast, at)
	cast.Bag.Floor = floor
	local hub = brief(cast, 2.1, "Blast", at, (toward + UP * 0.3).Unit)
	Fx.burst(hub, 16, { Texture = TEX.Smoke, Color = ColorSequence.new(SOOT), LightEmission = 0, Size = seq({ { 0, 3 }, { 0.4, 10 }, { 1, 16 } }), Transparency = seq({ { 0, 0.6 }, { 0.2, 0.25 }, { 0.6, 0.55 }, { 1, 1 } }), Lifetime = range(0.9, 2), Speed = range(8, 48), Drag = 2.6, SpreadAngle = Vector2.new(70, 50), RotSpeed = range(-50, 50), ZOffset = -2 })
	Fx.burst(hub, 2, { Texture = TEX.Fire, Color = fade(FIRE.Core, FIRE.Edge), LightEmission = 0.8, Size = seq({ { 0, 1 }, { 0.3, 2.9 }, { 1, 0.6 } }), Orientation = ALONG, Rotation = range(-25, 25), Transparency = seq({ { 0, 1 }, { 0.3, 0.2 }, { 1, 1 } }), Lifetime = range(0.35, 0.6), Speed = range(18, 48), Drag = 2.4, SpreadAngle = Vector2.new(20, 16), ZOffset = 0.5 })
	Fx.burst(hub, 22, { Texture = TEX.Fire, Color = fade(rgb(222, 88, 34), rgb(92, 20, 10)), LightEmission = 0.3, Size = seq({ { 0, 2 }, { 0.5, 7.5 }, { 1, 3 } }), Squash = NumberSequence.new(0.6), Orientation = ALONG, Rotation = range(-25, 25), Transparency = seq({ { 0, 0.85 }, { 0.35, 0.15 }, { 1, 1 } }), Lifetime = range(0.5, 1.2), Speed = range(12, 56), Drag = 2.4, SpreadAngle = Vector2.new(48, 40) })
	sparks(hub, 40, 90, 1.4, FIRE, { SpreadAngle = Vector2.new(75, 60), Lifetime = range(0.5, 1.6) })
	Fx.glow(cast, Fx.holder(cast, "Firelight", at + toward * 5 + UP * 4), FIRE.Edge, 46, 1.8, 0.6, 2.4)
	rim(cast, floor + UP * 0.06, toward, UP, FIRE, 6.5, 1.5, function(t) return 2 + (BLAZE - 2) * (1 - (1 - math.min(1, t / 0.2)) ^ 2), math.min(1, t / 0.08) * (1 - ease((t - 0.5) / 0.95)) end)
	shatter(cast, floor, toward, BLAZE, FIRE, CHAR, 4.6, 1)
	tongues(cast, floor, toward, sign, { { 6, 1, 6.5, 3 }, { -36, 0.78, 3.6, -2.5 }, { 55, 0.94, 4.4, 3 }, { 108, 0.6, 2.8, -3 }, { -92, 1, 3.2, 2 }, { 168, 0.74, 3.4, -2 }, { -156, 0.5, 2.2, 1 } })
	limb(cast, floor, 2.9, function(t)
		return turned(toward, UP, sign * (math.sin(t * 1.7) * 9 - 6)), BLAZE * (0.25 + 0.75 * ease(t / 0.34)), 14.5 * ease(t / 0.26) * (1 + 0.1 * math.sin(t * 3.3)), 1 - ease((t - 2.1) / 0.75)
	end)
	-- the pyre behind them: this is what burns while the heat pulses come
	local pyre = Fx.holder(cast, "Pyre", floor + toward * 4 - look * 2.5 + UP * 0.3, nil, Vector3.new(8, 0.4, 6))
	local fire = burn(pyre, 44, 6.6, { Speed = range(6, 25), Lifetime = range(0.45, 1), Acceleration = UP * 12 + toward * 6 })
	local black = smoke(pyre, 12, 11, SOOT, { Speed = range(8, 22), Lifetime = range(1.1, 2.1), Acceleration = toward * 6 + UP * 4 })
	local inside = Fx.holder(cast, "Inside", floor + toward * 7 - look * 3 + UP * 10, nil, Vector3.new(6, 5, 6)) -- fire turning over inside the smoke
	local within = burn(inside, 9, 7, { ZOffset = -2.5, Color = fade(FIRE.Edge, FIRE.Mid), Transparency = seq({ { 0, 1 }, { 0.4, 0.35 }, { 1, 1 } }), SpreadAngle = Vector2.new(180, 180) })
	for _, g in { { 0.4, 34 }, { 0.85, -30 }, { 1.45, 42 }, { 2, -38 } } do -- gusts of it blown forward, past the watcher on either hand
		Kit.after(cast.Trove, g[1], function()
			Fx.burst(brief(cast, 0.8, "Gust", floor + UP * 2 - look * 3, turned(look, UP, g[2]), Vector3.new(4, 3, 0.2)), 9, { Texture = TEX.Fire, Color = fade(rgb(255, 205, 150), rgb(150, 44, 16)), LightEmission = 0.5, Orientation = ALONG, Squash = NumberSequence.new(0.9), Rotation = range(-20, 20), Size = seq({ { 0, 1.6 }, { 0.4, 4.2 }, { 1, 1.6 } }),
				Transparency = seq({ { 0, 1 }, { 0.2, 0.25 }, { 0.6, 0.4 }, { 1, 1 } }), Lifetime = range(0.4, 0.7), Speed = range(20, 40), Drag = 1.2, SpreadAngle = Vector2.new(12, 14), Acceleration = UP * 6 })
		end)
	end
	Kit.after(cast.Trove, 2.4, function() fire.Rate, black.Rate, within.Rate = Fx.count(16), Fx.count(20), Fx.count(4) end) -- it smothers itself: dark again before the eyes
	Kit.after(cast.Trove, 3.2, function() fire.Rate, black.Rate = Fx.count(9), Fx.count(6); inside:Destroy() end)
	local embers = {} -- low fires left standing, no two alike, that go out one by one
	for n, s in { { 14, 0.62, 2.6 }, { -48, 0.86, 1.8 }, { 78, 0.4, 1.3 }, { 150, 0.7, 2.1 }, { -112, 0.55, 1 } } do
		local h = Fx.holder(cast, "Embers", floor + turned(toward, UP, s[1] * sign + between(-8, 8)) * BLAZE * s[2] + UP * 0.2, nil, Vector3.new(s[3], 0.2, s[3] * 0.7))
		embers[n] = burn(h, 9, s[3], { Speed = range(1, 5) })
		Kit.after(cast.Trove, FINISH - n * 0.7, function() embers[n].Rate = 0 end)
	end
	if cast.Own then
		Cinema.shake(cast.Cinema, 0.9, 0.5, 2)
		SunShots.release(cast, EYES, FISTS, FINISH, true)
	end

	-- the eyes: two unequal fires that stream back off the face the same way
	local head = Kit.head(model)
	local eyes, fists = {}, {}
	Kit.after(cast.Trove, EYES, function()
		if not here(head) then return end
		for n, side in { sign, -sign } do
			local size = if n == 1 then 0.62 else 0.34
			local h = Fx.holder(cast, "Eye", (head :: BasePart).Position)
			local wind = UP * 9 + look:Cross(UP) * sign * 13 - look * 5
			eyes[n] = { H = h, Side = side, Size = size, Wind = wind, S = stroke(h, FIRE, TEX.Fire), Live = {
				burn(h, 60, size * 0.7, { Speed = range(0, 1.2), SpreadAngle = Vector2.new(180, 180), Acceleration = wind, Lifetime = range(0.12, 0.42), LightEmission = 0.7, ZOffset = 0.15 }),
				sparks(h, 0, 3, 0.1, FIRE, { SpreadAngle = Vector2.new(60, 60), Acceleration = wind * 1.5, Lifetime = range(0.3, 0.8) }) } }
			eyes[n].Live[2].Rate = Fx.count(12)
			local core = Fx.burst(h, 0, { Texture = TEX.Glow, Color = fade(FIRE.Core, FIRE.Edge), Size = NumberSequence.new(size * 0.42), Squash = NumberSequence.new(-0.55), Rotation = range(24 * sign), Transparency = seq({ { 0, 1 }, { 0.5, 0.15 }, { 1, 1 } }), Lifetime = range(0.3), Speed = range(0), LockedToPart = true, ZOffset = 0.2 })
			core.Rate = 10
			table.insert(eyes[n].Live, core)
			Kit.tween(cast.Trove, Kit.light(h, FIRE.Edge, 5, 0), 0.4, { Brightness = Comfort.flash(if n == 1 then 2.2 else 1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		if cast.Own then
			if cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(58, 30, 11), 0.9) end
			if cast.Bag.Key then Kit.tween(cast.Trove, cast.Bag.Key, 0.4, { Brightness = 0.2 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) end -- the eyes are what lights the face
			Screen.settle(cast.Trove, cast.Bag.Grade or Screen.grade(cast.Trove), Stage.Grades.Ember, 0.9) -- 0.4 in the old show, which breaks the flash cap
		end
	end)
	-- the fists: one burns to the shoulder, the other only smoulders
	Kit.after(cast.Trove, FISTS, function()
		for _, eye in eyes do
			eye.Size *= 0.5
			eye.Live[1].Size = seq({ { 0, eye.Size * 0.4 }, { 0.3, eye.Size }, { 1, eye.Size * 0.3 } })
		end
		local hands = Kit.hands(model)
		for n, hand in { hands[if sign < 0 then 1 else 2], hands[if sign < 0 then 2 else 1] } :: { any } do
			if not here(hand) then continue end
			local h = Fx.holder(cast, "Fist", hand.Position, nil, Vector3.one * (if n == 1 then 1 else 0.5))
			local fist: any = { H = h, Hand = hand, Strokes = {}, Live = { burn(h, if n == 1 then 48 else 16, if n == 1 then 2.5 else 0.9, { SpreadAngle = Vector2.new(60, 60), Speed = range(1, if n == 1 then 9 else 4), Lifetime = range(0.25, 0.6), LightEmission = 0.6 }), sparks(h, 0, if n == 1 then 16 else 7, 0.4, FIRE, { EmissionDirection = TOP }) } }
			fist.Live[2].Rate = Fx.count(if n == 1 then 22 else 7)
			if n == 1 then
				table.insert(fist.Live, smoke(h, 7, 4, SOOT, { Lifetime = range(0.7, 1.3) }))
				for i = 1, 3 do fist.Strokes[i] = stroke(h, FIRE, TEX.Fire) end
				Kit.tween(cast.Trove, Kit.light(h, FIRE.Edge, 16, 0), 0.4, { Brightness = Comfort.flash(2.4) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			end
			fists[n] = fist
		end
		if cast.Own and cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(8, 4, 3), 0.4) end
	end)
	Fx.drive(cast, FINISH + 1.6, function(p)
		local t = p * (FINISH + 1.6)
		if t < EYES then return end
		local out = 1 - ease((t - FINISH) / 0.7)
		local face = here(head)
		for n, eye in eyes do
			if not face then eye.H:Destroy(); eyes[n] = nil; continue end
			local s = face.Size
			local spot = face.CFrame:PointToWorldSpace(Vector3.new(eye.Side * s.X * 0.22, s.Y * 0.08, -s.Z * 0.5 - 0.12))
			eye.H.CFrame = CFrame.new(spot)
			local flick = 1 + 0.18 * math.sin(t * 17 + n * 2) + 0.1 * math.sin(t * 29)
			local dir = eye.Wind.Unit
			lay(eye.S, spot, spot + dir * eye.Size * 3.4 * flick + UP * eye.Size * 0.8, (dir - UP * 0.5).Unit, (dir + UP * 0.8).Unit, look, eye.Size * 1.1, eye.Size * 0.8, eye.Size * 0.25, 0.85 * out, 0.4, 0.9)
		end
		for _, fist in fists do
			local hand = here(fist.Hand)
			if not hand then for _, e in fist.Live do e.Rate = 0 end; continue end
			fist.H.CFrame = CFrame.new(hand.Position)
			for i, s in fist.Strokes do
				local tall = ({ 5.2, 3.1, 2 })[i] * (1 + 0.16 * math.sin(t * 8.3 + i * 2))
				local lean = toward * ({ 0.55, -0.25, 1.1 })[i] + look:Cross(UP) * math.sin(t * 5 + i) * 0.25
				local foot = hand.Position + toward * ({ 0, -0.3, 0.35 })[i] - UP * 0.5
				lay(s, foot, foot + (UP + lean * 0.6).Unit * tall, (UP - lean * 0.5).Unit, (UP + lean * 1.2).Unit, look, tall * 0.35, ({ 2.4, 1.5, 1 })[i], 0.3, ease((t - FISTS) / 0.5) * out, 0.5, 0.9)
			end
		end
	end)

	Kit.after(cast.Trove, FINISH - 1.2, function() -- the dark pales to ash first, and its grade lets go: straight back to daylight breaks the flash cap
		if not cast.Own then return end
		if cast.Bag.Void then Stage.tint(cast.Trove, cast.Bag.Void, rgb(84, 74, 68), 1.15) end
		Screen.settle(cast.Trove, cast.Bag.Grade or Screen.grade(cast.Trove), Stage.Grades.Neutral, 1.15)
		Kit.after(cast.Trove, 0.8, function() Manga.fill(cast.Trove, rgb(84, 74, 68), 0.4, 0.45, 0.9) end) -- as in Supernova: over the walls' corners
	end)
	Kit.after(cast.Trove, FINISH, function()
		for _, list in { eyes, fists } do for _, one in list do for _, e in one.Live do e.Rate = 0 end end end
		fire.Rate, black.Rate = 0, 0
		if cast.Own then
			Stage.remove(cast.Bag.Void)
			if cast.Bag.Hud then cast.Bag.Hud() end
			if cast.Bag.Bloom and cast.Bag.Bloom.Parent then
				local b = cast.Bag.Bloom
				local ramp = Comfort.MinRamp or 0.35
				Kit.tween(cast.Trove, b, ramp, { Intensity = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
				Kit.after(cast.Trove, ramp, function() if b.Parent then b:Destroy() end end)
			end
		end
	end)
	Kit.after(cast.Trove, FINISH + 1.6, function() Kit.clean(cast.Trove) end)
end

-- The heat pulses, each its own blow: fire run out on the other side, the floor blown open in three places, the arm swung round.
function Sun.pulse(cast: any, at: Vector3)
	if cast.Pulses <= 1 or not cast.Bag.Floor then return end
	local floor, toward, sign = ground(cast, at) + UP * 0.05, cast.Bag.Toward, cast.Bag.Sign
	local last = cast.Pulses >= Sun.FinalPulse
	local side = turned(toward, UP, sign * (if last then 60 elseif cast.Pulses == 2 then 150 else -52))
	rim(cast, floor, side, UP, FIRE, if last then 6.5 else 4.6, 1, function(t) return 3 + (BLAZE - 3) * (1 - (1 - math.min(1, t / 0.2)) ^ 2), math.min(1, t / 0.08) * (1 - ease((t - 0.3) / 0.65)) end)
	if cast.Pulses == 2 then
		tongues(cast, floor, side, sign, { { 0, 1, 5.6, -3 }, { 33, 0.7, 3, 2.5 }, { -44, 0.86, 3.8, -2 }, { 74, 0.45, 2, 1.5 } })
		Parts.slab(cast, floor + side * 6.5, side, side, 1.9)
		Parts.rocks(cast, floor + side * 5, 5, 30, CHAR, side)
	elseif last then
		limb(cast, floor, 1.25, function(t)
			return turned(toward, UP, sign * (-55 + 205 * ease(t / 0.8))), BLAZE * (0.5 + 0.5 * ease(t / 0.16)), 7.5 * ease(t / 0.14) * (1 - 0.35 * ease(t / 0.9)), 1 - ease((t - 0.7) / 0.5)
		end, 0.55) -- slighter: it passes close behind his face
		shatter(cast, floor, side, BLAZE, FIRE, CHAR, 3.6, 0.6)
		geyser(cast, floor + side * 7, side, 15)
	else
		local h = brief(cast, 2.7, "Vents", floor)
		for n, v in { { 4, 0.42, 8 }, { -26, 0.7, 13 }, { 31, 0.88, 5.5 } } do -- degrees, share of the radius, how tall
			local way = turned(side, UP, v[1] * sign)
			Parts.split(cast, h, floor + way * 1.5 + UP * n * 0.007, way, BLAZE * v[2], 2 + n * 0.9, 2.6, FIRE.Edge)
			Kit.after(cast.Trove, (n - 1) * 0.08, function() geyser(cast, floor + way * BLAZE * v[2], way, v[3]) end)
			if n == 2 then Parts.slab(cast, floor + way * (BLAZE * v[2] - 3), way, side, 2.2) end
		end
	end
	Sfx.play(cast, "SunPulse", if last then 1.2 else 1)
	if cast.Own then Cinema.shake(cast.Cinema, if last then 0.6 else 0.35, 1.4, 2) end
end
function Sun.hit(cast: any, at: Vector3) struck(cast, at, FIRE) end

return table.freeze({ Looks = table.freeze({ CelestialSupernova = Nova, BlazingSunAwakening = Sun }) })
