--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/HeroFx
-- Three hero recreations on the shared kit, shot beside their reference clips before any wiring (brief 8 Dec 16:58):
--   inkX    a player hit (ref01): a compact X, about 2.5 body heights, a thick ink core in a jade rim, 50 degrees
--           either side of vertical, crossing at the upper chest in front of the target, lower arms clear of the
--           ground; an afterimage behind the second stroke, the hit star at the crossing, sparks, ink flecks and a
--           wind puff; a small shake.
--   dash    a jade wind dash (ref08): a big start burst with a low spray of shards, overlapping corkscrew wind rings
--           packed small at the fighter and opening toward the tail, a dash cone bright on the fighter and fraying
--           back, an ink drag line along the path, an end burst.
--   ascend  a crimson ultimate (ref02 pillar, ref06 shapes): a seal draws under a dimmed picture while a vortex 18
--           studs across (camera-facing spirals over ground spiral ribbons) spins up and folds into a bright core, then on one frame a spike ring and a crimson pillar (white only in its centre third) of churning
--           blade strands with ink strands through it, swirling crescents at its base, an ink star with glowing cracks,
--           a shock ring, radial needles and rising sparks.
-- Every effect is a value with Duration, apply(t), freeze() and destroy(): apply draws the effect at `t` seconds, so
-- look-dev can stop on any beat; HeroFx.play drives it in real time. Timings come from shared/HeroTimeline and
-- shared/KitTimeline; this module builds and moves instances only. Textures are the orchestrator's kit, local to Studio's
-- content folder for look-dev (rbxasset://textures/asuras/kit/), so nothing is uploaded.
local RunService = game:GetService("RunService")
local Shared = (script.Parent :: Instance).Parent:WaitForChild("Shared")
local Hero = require(Shared:WaitForChild("HeroTimeline")) :: any
local Kit = require(Shared:WaitForChild("KitTimeline")) :: any
local SoundCues = require(Shared:WaitForChild("SoundCues")) :: any
local CuePlayer = require((script.Parent :: Instance):WaitForChild("CuePlayer")) :: any

local HeroFx = {}

local TEX = "rbxasset://textures/asuras/kit/"
local T = {
	LineCore = TEX .. "slash_line_core.png",
	LineGlow = TEX .. "slash_line_glow.png",
	CrescentRim = TEX .. "slash_crescent_rim.png",
	CrescentInk = TEX .. "slash_crescent_inked.png",
	ImpactInk = TEX .. "impact_star_inked.png",
	ImpactGlow = TEX .. "impact_star_glow.png",
	Streak = TEX .. "spark_streak.png",
	Splash = TEX .. "ink_splash.png",
	WindArcs = TEX .. "wind_arcs.png",
	WindRing = TEX .. "wind_ring.png",
	Brush = TEX .. "brush_stroke.png",
	Flare = TEX .. "flare4.png",
	GlowDisc = TEX .. "glow_disc.png",
	ShockBroken = TEX .. "shock_ring_broken.png",
	ShockInk = TEX .. "shock_ring_inked.png",
	Seal = TEX .. "seal_decal.png",
	SealInk = TEX .. "seal_decal_inked.png",
	Accretion = TEX .. "accretion_ring.png",
	StarInk = TEX .. "star_decal_inked.png",
	CracksGlow = TEX .. "crack_decal_glow.png",
	-- The kit's needle strip for Beams (base at U 0, tip at U 1), inked so it reads against daylight.
	Needle = TEX .. "needle_strip_inked.png",
}

-- Kit palettes (VFX_STANDARD.md section 2): ink, swatch, glow, core.
local JADE = { Ink = Color3.fromHex("252B30"), Swatch = Color3.fromHex("668B7F"), Glow = Color3.fromHex("5FE0B9"), Core = Color3.fromHex("EFFFF8") }
local CRIMSON = { Ink = Color3.fromHex("1A0B0E"), Swatch = Color3.fromHex("9E4041"), Glow = Color3.fromHex("FF3B4E"), Core = Color3.fromHex("FFE3E6") }
local UP = Vector3.yAxis

export type Fx = {
	Duration: number,
	Model: Model,
	apply: (self: Fx, t: number) -> (),
	freeze: (self: Fx) -> (),
	destroy: (self: Fx) -> (),
}

local function part(name: string, parent: Instance, cf: CFrame, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size or Vector3.one
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

local function set(instance: Instance, props: { [string]: any })
	for k, v in props do
		(instance :: any)[k] = v
	end
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	set(e, props)
	e.Parent = parent
	return e
end

type Strip = { A0: Attachment, A1: Attachment, Beam: Beam }
local function strip(base: BasePart, name: string, props: { [string]: any }): Strip
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = name .. "A", name .. "B"
	a0.Parent, a1.Parent = base, base
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0, b.Attachment1 = a0, a1
	b.Segments = 1
	b.Transparency = NumberSequence.new(1)
	b.LightInfluence = 0
	set(b, props)
	b.Parent = base
	return { A0 = a0, A1 = a1, Beam = b }
end

local function hide(st: Strip)
	st.Beam.Transparency = NumberSequence.new(1)
end

local function alpha(st: Strip, opacity: number)
	st.Beam.Transparency = NumberSequence.new(1 - math.clamp(opacity, 0, 1))
end

local function width(st: Strip, w: number)
	st.Beam.Width0, st.Beam.Width1 = w, w
end

-- A straight beam from `p0` to `p1` (local to an unrotated base).
local function line(st: Strip, p0: Vector3, p1: Vector3, w: number)
	st.A0.CFrame, st.A1.CFrame = CFrame.new(p0), CFrame.new(p1)
	width(st, w)
end

-- A flat square of half-size `half` on the base's ground plane at `centre`, turned `angle` radians about the vertical.
local function flat(st: Strip, centre: Vector3, half: number, angle: number)
	local d = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local side = Vector3.new(-d.Z, 0, d.X)
	st.A0.CFrame = CFrame.fromMatrix(centre - d * half, d, side)
	st.A1.CFrame = CFrame.fromMatrix(centre + d * half, d, side)
	width(st, half * 2)
end

-- A camera-facing square of half-size `half` at `centre` (unrotated base), its texture turned `angle` on screen.
local function facing(st: Strip, centre: Vector3, half: number, angle: number, camera: CFrame)
	local d = camera.RightVector * math.cos(angle) + camera.UpVector * math.sin(angle)
	st.A0.CFrame, st.A1.CFrame = CFrame.new(centre - d * half), CFrame.new(centre + d * half)
	width(st, half * 2)
end

-- A circular arc of `radius` from angle a0 through `span`, in the holder's local X-Z plane, lying flat in that plane.
local function arc(st: Strip, radius: number, a0: number, span: number)
	local function at(a: number): CFrame
		local c, s = math.cos(a), math.sin(a)
		local radial = Vector3.new(c, 0, s)
		local tangent = Vector3.new(-s, 0, c)
		return CFrame.fromMatrix(radial * radius, tangent, radial)
	end
	st.A0.CFrame, st.A1.CFrame = at(a0), at(a0 + span)
	local handle = radius * 4 / 3 * math.tan(span / 4)
	st.Beam.CurveSize0, st.Beam.CurveSize1 = handle, handle
end

-- A spiral arm in the holder's local frame: from radius r0 at angle a0 and height h0 to radius r1 at a0 + span and
-- height h1 (span at most pi). The band stands up like a funnel wall, so it reads from the side and from above.
local function spiral(st: Strip, r0: number, r1: number, a0: number, span: number, h0: number, h1: number)
	local dr, dh = (r1 - r0) / span, (h1 - h0) / span
	local function at(a: number, r: number, h: number): CFrame
		local c, s = math.cos(a), math.sin(a)
		local radial = Vector3.new(c, 0, s)
		local tangent = (Vector3.new(-s, 0, c) * r + radial * dr + UP * dh).Unit
		local wall = UP + radial * 0.5
		wall = (wall - tangent * wall:Dot(tangent)).Unit
		return CFrame.fromMatrix(radial * r + UP * h, tangent, wall)
	end
	st.A0.CFrame, st.A1.CFrame = at(a0, r0, h0), at(a0 + span, r1, h1)
	local handle = (r0 + r1) / 2 * 4 / 3 * math.tan(span / 4)
	st.Beam.CurveSize0, st.Beam.CurveSize1 = handle, handle
end

-- Transparency for a stroke wiping in from its start: opaque up to `wipe`, clear after.
local function wipeSeq(opacity: number, wipe: number): NumberSequence
	local clear = 1 - math.clamp(opacity, 0, 1)
	if wipe >= 0.999 then
		return NumberSequence.new(clear)
	end
	local edge = math.clamp(wipe, 0.02, 0.9)
	return seq({ { 0, clear }, { edge, clear }, { math.min(edge + 0.08, 1), 1 }, { 1, 1 } })
end

local function cameraFrame(): CFrame
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame else CFrame.new()
end

local function rng(seed: number): () -> number
	local state = seed % 2147483646 + 1
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

-- Shared lifetime: model, threshold crossings, freeze, a capped camera shake and an optional picture grade.
type Core = {
	Model: Model,
	Last: number,
	Emitters: { ParticleEmitter },
	Shake: number,
	ShakeName: string,
	Grade: ColorCorrectionEffect?,
}

local count = 0
local function core(root: Instance, name: string): Core
	count += 1
	local model = Instance.new("Model")
	model.Name = name .. count
	model.Parent = root
	local c: Core = { Model = model, Last = -1, Emitters = {}, Shake = 0, ShakeName = "HeroShake" .. count, Grade = nil }
	-- After the camera module and any look-dev camera pin, so the shake shows in captures too.
	RunService:BindToRenderStep(c.ShakeName, Enum.RenderPriority.Last.Value + 2, function()
		local camera = workspace.CurrentCamera
		if camera and c.Shake > 0.001 then
			local t = os.clock() * 40
			camera.CFrame *= CFrame.new(math.noise(t, 1.3) * c.Shake, math.noise(t, 7.1) * c.Shake, 0)
		end
	end)
	return c
end

local function crossed(c: Core, t: number, at: number): boolean
	return c.Last < at and t >= at
end

local function grade(c: Core): ColorCorrectionEffect?
	if c.Grade == nil and workspace.CurrentCamera then
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = c.Model.Name .. "Grade"
		g.Parent = workspace.CurrentCamera
		c.Grade = g
	end
	return c.Grade
end

local function finish(c: Core)
	RunService:UnbindFromRenderStep(c.ShakeName)
	c.Shake = 0
	if c.Grade then
		c.Grade:Destroy()
		c.Grade = nil
	end
	c.Model:Destroy()
end

local function freezeAll(c: Core)
	for _, e in c.Emitters do
		e.TimeScale = 0
		e.Enabled = false
	end
	c.Shake = 0
end

local function track(c: Core, e: ParticleEmitter): ParticleEmitter
	table.insert(c.Emitters, e)
	return e
end

-- A plain ink-dark mannequin for look-dev (a target and a dasher), never the player's avatar.
function HeroFx.mannequin(cf: CFrame, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "HeroMannequin"
	local colour = Color3.fromHex("3A3F45")
	local pieces = {
		{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0) },
		{ "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0) },
		{ "LeftArm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0) },
		{ "RightArm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0) },
		{ "LeftLeg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0) },
		{ "RightLeg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0) },
	}
	for _, piece in pieces do
		local p = part(piece[1] :: string, m, cf * CFrame.new(piece[3] :: Vector3), piece[2] :: Vector3)
		p.Transparency = 0
		p.Color = colour
		p.Material = Enum.Material.SmoothPlastic
		if piece[1] == "Torso" then
			m.PrimaryPart = p
		end
	end
	m.WorldPivot = cf
	m.Parent = parent
	return m
end

-------------------------------------------------------------------------------------------------------------------------
-- inkX: a player hit on a target at `At` (chest height). The X stands symmetric about the vertical; `Swing` (radians on
-- screen) aims the wind puff.
-- `Ground` is the ground's height under the target (default: three studs below `At`); the X's lower arms clear it.
export type InkXOptions = { Root: Instance, At: Vector3, Ground: number?, Swing: number?, Reduced: boolean? }

function HeroFx.inkX(options: InkXOptions): Fx
	local X = Hero.X
	local P = JADE
	local c = core(options.Root, "InkX")
	local base = part("Base", c.Model, CFrame.new(options.At))
	local swing = options.Swing or -0.35
	local reduced = options.Reduced == true
	local ground = options.Ground or options.At.Y - 3

	-- Two strokes, X.Tilt either side of vertical, crossing at the upper chest just in front of the body; each is
	-- X.Length long, its lower arm shortened (and its upper arm lengthened) only as far as it takes to clear the ground.
	-- A bright jade rim with a thick ink core inside it, X.InkFrac of its width.
	local lines = {}
	for i, a in { math.pi / 2 - X.Tilt, math.pi / 2 + X.Tilt } do
		lines[i] = {
			Glow = strip(base, "XGlow" .. i, { Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 1, Brightness = 3 }),
			Ink = strip(base, "XInk" .. i, { Texture = T.LineCore, FaceCamera = true, Color = ColorSequence.new(P.Ink), LightEmission = 0, LightInfluence = 0, ZOffset = 2 }),
			Angle = a,
		}
	end
	-- Where the two strokes run at `cam`: the crossing (local to the base), and each line's unit direction (lower end to
	-- upper end) with its upper and lower arm lengths.
	local function layout(cam: CFrame): (Vector3, { { D: Vector3, Up: number, Low: number } })
		local toward = -cam.LookVector
		local cross = UP * X.Lift + Vector3.new(toward.X, 0, toward.Z).Unit * X.Toward
		local height = options.At.Y + cross.Y - ground
		local out = {}
		for i, l in lines do
			local d = cam.RightVector * math.cos(l.Angle) + cam.UpVector * math.sin(l.Angle)
			if d.Y < 0 then
				d = -d
			end
			local up, low = Hero.xArms(height, d.Y)
			out[i] = { D = d, Up = up, Low = low }
		end
		return cross, out
	end
	-- The afterimage trails the second stroke only: a near and a far copy, both gone in X.SmearLife.
	local smearNear = strip(base, "XSmearNear", { Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(P.Swatch, P.Glow), LightEmission = 0.6, Brightness = 1.5, ZOffset = -1 })
	local smearFar = strip(base, "XSmearFar", { Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(P.Swatch), LightEmission = 0.4, Brightness = 1, ZOffset = -2 })
	local starInk = strip(base, "StarInk", { Texture = T.ImpactInk, FaceCamera = true, Color = ColorSequence.new(P.Ink), LightEmission = 0, ZOffset = 1 })
	local starGlow = strip(base, "StarGlow", { Texture = T.ImpactGlow, FaceCamera = true, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 3 })
	local puff = strip(base, "WindPuff", { Texture = T.WindArcs, FaceCamera = true, Color = ColorSequence.new(Color3.fromHex("DDE7E3")), LightEmission = 0.3 })
	local sparks = track(c, emitter(base, {
		Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel, SpreadAngle = Vector2.new(180, 180),
		Speed = NumberRange.new(26, 46), Lifetime = NumberRange.new(0.14, 0.3), Drag = 7,
		Size = seq({ { 0, 0.9 }, { 1, 0.15 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 1, LightInfluence = 0, Brightness = 4,
	}))
	local flecks = track(c, emitter(base, {
		Texture = T.Splash, SpreadAngle = Vector2.new(70, 70), Speed = NumberRange.new(10, 22),
		Lifetime = NumberRange.new(0.3, 0.5), Acceleration = Vector3.new(0, -45, 0), Drag = 2,
		Size = seq({ { 0, 0.7 }, { 1, 0.3 } }), Transparency = seq({ { 0, 0 }, { 0.8, 0.2 }, { 1, 1 } }),
		Rotation = NumberRange.new(0, 360), Color = ColorSequence.new(P.Ink), LightEmission = 0, LightInfluence = 0,
	}))

	local fx = { Duration = X.Duration, Model = c.Model } :: any
	function fx.apply(_self: Fx, t: number)
		local cam = cameraFrame()
		-- The X: a black core a third of the stroke's width inside a jade rim; the lines drift apart along themselves as
		-- they thin, so they keep crossing at the chest.
		local inkW, slide = Hero.cross(t)
		local glowW, glowO = Hero.crossGlow(t)
		local strokeW = X.Width * glowW
		local cross, arms = layout(cam)
		for i, l in lines do
			local arm = arms[i]
			-- Slides apart along itself; the lower end never slides below its ground-clear tip.
			local shift = arm.D * slide * (if i == 1 then 1 else -1)
			local p0 = cross - arm.D * arm.Low + (if i == 1 then shift else Vector3.zero)
			local p1 = cross + arm.D * arm.Up + shift
			if glowO > 0 then
				line(l.Glow, p0, p1, strokeW)
				alpha(l.Glow, glowO)
			else
				hide(l.Glow)
			end
			if inkW > 0 then
				-- The ink core thins more slowly than the rim, so it stays a thick dark line through the hold.
				line(l.Ink, p0, p1, X.Width * X.InkFrac * math.sqrt(inkW))
				alpha(l.Ink, 1)
			else
				hide(l.Ink)
			end
		end
		-- The afterimage behind the second stroke, on the side it swept in from, widening as it fades.
		local sk, so = Hero.crossSmear(t)
		if so > 0 then
			local angle: number = lines[2].Angle
			local arm = arms[2]
			local d = arm.D
			local back = cam.RightVector * -math.sin(angle) + cam.UpVector * math.cos(angle)
			if back.Y < 0 then
				back = -back -- trail upward, so the smear never sinks into the ground
			end
			local shift = -d * slide
			local near = back * (0.5 + 1.0 * sk)
			local far = back * (1.3 + 2.2 * sk)
			line(smearNear, cross - d * arm.Low * 0.95 + near, cross + d * arm.Up * 0.95 + shift + near, 1.0 + 1.2 * sk)
			line(smearFar, cross - d * arm.Low * 0.85 + far, cross + d * arm.Up * 0.85 + shift + far, 1.4 + 2.0 * sk)
			alpha(smearNear, 0.55 * so)
			alpha(smearFar, 0.3 * so)
		else
			hide(smearNear)
			hide(smearFar)
		end
		-- The hit star: ink over jade, full on the X's first frame, collapsing in a seventh of a second.
		local after = t - X.CrossAt
		if after >= 0 and after < 0.14 then
			local k = after / 0.14
			facing(starGlow, cross, 3.6 * (1 - 0.5 * k), 0.4, cam)
			facing(starInk, cross, 2.4 * (1 - 0.6 * k), 0.4, cam)
			alpha(starGlow, 1 - k)
			alpha(starInk, 1 - k * k)
		else
			hide(starGlow)
			hide(starInk)
		end
		-- A wind puff pushed out behind the target along the swing.
		if after >= 0 and after < 0.28 then
			local k = after / 0.28
			local d = cam.RightVector * math.cos(swing) + cam.UpVector * math.sin(swing)
			facing(puff, cross + d * (1.5 + 3 * k), 3 + 2.5 * k, swing + math.pi / 2, cam)
			alpha(puff, 0.75 * (1 - k))
		else
			hide(puff)
		end
		if crossed(c, t, X.CrossAt) then
			sparks:Emit(if reduced then 8 else 16)
			flecks:Emit(if reduced then 4 else 9)
		end
		c.Shake = if after >= 0 and after < 0.18 then 0.3 * (1 - after / 0.18) ^ 2 * (if reduced then 0.5 else 1) else 0
		CuePlayer.step(SoundCues.InkX, c.Last, t, options.At)
		c.Last = t
	end
	function fx.freeze(_self: Fx)
		freezeAll(c)
	end
	function fx.destroy(_self: Fx)
		finish(c)
	end
	return fx :: Fx
end

-------------------------------------------------------------------------------------------------------------------------
-- dash: from `From` to `To` (ground points). `Body` (optional) is moved along the path, facing the dash.
export type DashOptions = { Root: Instance, From: Vector3, To: Vector3, Body: Model?, Reduced: boolean? }

function HeroFx.dash(options: DashOptions): Fx
	local D = Hero.Dash
	local P = JADE
	local c = core(options.Root, "Dash")
	local from, to = options.From, options.To
	local flatDelta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = flatDelta.Magnitude
	local dir = if length > 1e-3 then flatDelta / length else Vector3.zAxis
	local right = dir:Cross(UP).Unit
	local reduced = options.Reduced == true
	local rings = if reduced then math.ceil(D.Rings / 2) else D.Rings
	local base = part("Base", c.Model, CFrame.new(from))
	local chest = UP * 3

	-- Ring holders: local Y along the dash, so a ring drawn in local X-Z stands across the path. Each ring leans 30
	-- degrees along the path and the lean turns 0.6 rad per ring about the path, so the overlapping rings read as a corkscrew.
	local ringParts = {}
	for i = 1, rings do
		-- Densest near the fighter at the far end: the spacing tightens toward the arrival.
		local centre = from + dir * length * Hero.dashRingAt(i, rings) + chest
		local frame = CFrame.fromMatrix(centre, right, dir) * CFrame.Angles(0, i * 0.6, 0) * CFrame.Angles(math.rad(30), 0, 0)
		local holder = part("Ring" .. i, c.Model, frame)
		ringParts[i] = {
			Wind = {
				strip(holder, "WindA", { Texture = T.WindRing, Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 1, Brightness = 2.5, Segments = 12 }),
				strip(holder, "WindB", { Texture = T.WindRing, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 1, Brightness = 2.5, Segments = 12 }),
			},
			Ink = strip(holder, "Ink", { Texture = T.Brush, Color = ColorSequence.new(P.Ink), LightEmission = 0, Segments = 16, ZOffset = 1 }),
		}
	end
	local cone = strip(base, "Cone", { Texture = TEX .. "dash_cone.png", FaceCamera = true, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 1, Brightness = 3 })
	local inkStrand = strip(base, "InkStrand", { Texture = T.LineCore, FaceCamera = true, Color = ColorSequence.new(P.Ink), LightEmission = 0, ZOffset = 1 })
	local drag = strip(base, "Drag", { Texture = T.Brush, Color = ColorSequence.new(P.Ink), LightEmission = 0 })
	-- Departure: a ground scuff and an outward burst of shard sprites from the start, two shapes, leaning back and up.
	local scuff = strip(base, "Scuff", { Texture = T.Splash, Color = ColorSequence.new(P.Ink), LightEmission = 0, ZOffset = 0.2 })
	-- Aimed low and back so the shards spray across the ground either side of the start, as in ref08.
	local popAt = Instance.new("Attachment")
	popAt.CFrame = CFrame.lookAt(UP * 0.9, UP * 1.3 - dir)
	popAt.Parent = base
	local pops = {}
	for k, shard in { "shard_b_inked.png", "shard_c_inked.png" } do
		pops[k] = track(c, emitter(popAt, {
			Texture = TEX .. shard, EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(115, 45),
			Speed = NumberRange.new(26, 48), Lifetime = NumberRange.new(0.4, 0.65), Drag = 3, Acceleration = Vector3.new(0, -35, 0),
			Size = seq({ { 0, if k == 1 then 2.4 else 1.8 }, { 1, 1 } }), Transparency = seq({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
			Color = ColorSequence.new(P.Core, P.Swatch), LightEmission = 0.4, LightInfluence = 0, Brightness = 2,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-360, 360),
		}))
	end
	local bursts = {}
	for k, at in { from, to } do
		local holder = part("Burst" .. k, c.Model, CFrame.new(at + chest))
		local aim = Instance.new("Attachment")
		aim.Name = "Aim"
		-- Sparks fly back from the start and on from the end.
		aim.CFrame = CFrame.lookAt(Vector3.zero, if k == 1 then -dir else dir)
		aim.Parent = holder
		bursts[k] = {
			Flare = strip(holder, "Flare", { Texture = T.Flare, FaceCamera = true, Color = ColorSequence.new(P.Core), LightEmission = 1, Brightness = 4, ZOffset = 1 }),
			Glow = strip(holder, "Glow", { Texture = T.GlowDisc, FaceCamera = true, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 2 }),
			Ring = strip(holder, "Ring", { Texture = T.ShockBroken, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 2 }),
			Arcs = strip(holder, "Arcs", { Texture = T.WindArcs, FaceCamera = true, Color = ColorSequence.new(P.Core), LightEmission = 0.6 }),
			Sparks = track(c, emitter(aim, {
				Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel, SpreadAngle = Vector2.new(40, 40),
				EmissionDirection = Enum.NormalId.Front, Speed = NumberRange.new(18, 34), Lifetime = NumberRange.new(0.15, 0.3), Drag = 6,
				Size = seq({ { 0, 0.8 }, { 1, 0.15 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
				Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 1, LightInfluence = 0, Brightness = 3,
			})),
		}
	end

	local fx = { Duration = D.Duration, Model = c.Model } :: any
	function fx.apply(_self: Fx, t: number)
		local cam = cameraFrame()
		local body = Hero.dashBody(t)
		if options.Body then
			local at = from + dir * length * body
			options.Body:PivotTo(CFrame.lookAt(at, at + dir) * CFrame.Angles(math.rad(-12 * (1 - body)), 0, 0))
		end
		for i, r in ringParts do
			local scale, opacity, spin = Hero.dashRing(i, rings, t)
			if opacity > 0 then
				local radius = Hero.dashRingSize(i, rings) * scale
				for k, w in r.Wind do
					arc(w, radius, spin + i * 0.6 + (k - 1) * math.pi, math.pi * 0.92)
					width(w, 1.0 + 1.1 * (scale - 1))
					alpha(w, opacity)
				end
				arc(r.Ink, radius - 0.55, -spin * 0.6 + i * 0.6, math.pi * 1.4)
				width(r.Ink, 0.32)
				alpha(r.Ink, opacity * 0.85)
			else
				for _, w in r.Wind do
					hide(w)
				end
				hide(r.Ink)
			end
		end
		local head, tail, trail = Hero.dashTrail(t)
		if trail > 0 and head - tail > 0.01 then
			local p0 = dir * length * tail + chest
			local p1 = dir * length * head + chest
			line(cone, p0, p1, 1.4)
			alpha(cone, trail)
			line(inkStrand, p0 - UP * 0.4, p1, 0.4)
			alpha(inkStrand, trail)
			drag.A0.CFrame = CFrame.fromMatrix(dir * length * tail + UP * 0.05, dir, right)
			drag.A1.CFrame = CFrame.fromMatrix(dir * length * head + UP * 0.05, dir, right)
			width(drag, 1.8)
			alpha(drag, 0.55 * trail)
		else
			hide(cone)
			hide(inkStrand)
			hide(drag)
		end
		local screenDir = math.atan2(cam.UpVector:Dot(dir), cam.RightVector:Dot(dir))
		for k, b in bursts do
			local age = if k == 1 then t else t - D.Travel
			local scale, opacity = Hero.dashBurst(age)
			if opacity > 0 then
				local big = if k == 1 then D.StartScale else 1
				facing(b.Flare, Vector3.zero, 3.6 * scale * big, 0, cam)
				facing(b.Glow, Vector3.zero, 3 * scale * big, 0, cam)
				alpha(b.Flare, opacity)
				alpha(b.Glow, opacity * 0.8)
				flat(b.Ring, -chest + UP * 0.05, (2.5 + 8 * (scale - 1)) * big, 0)
				alpha(b.Ring, opacity)
				facing(b.Arcs, Vector3.zero, 2.8 * scale * big, screenDir + (if k == 1 then math.pi else 0) - math.pi / 2, cam)
				alpha(b.Arcs, opacity * 0.8)
			else
				hide(b.Flare)
				hide(b.Glow)
				hide(b.Ring)
				hide(b.Arcs)
			end
		end
		if crossed(c, t, 0) then
			bursts[1].Sparks:Emit(if reduced then 9 else 18)
			-- Twenty shards (ten reduced), split across the two shapes.
			for _, pop in pops do
				pop:Emit(if reduced then 5 else 10)
			end
		end
		local sk = t / 0.5
		if sk < 1 then
			flat(scuff, UP * 0.04, (2.2 + 1.2 * sk) * D.StartScale, 0.6)
			alpha(scuff, 0.75 * (1 - sk * sk))
		else
			hide(scuff)
		end
		if crossed(c, t, D.Travel) then
			bursts[2].Sparks:Emit(if reduced then 7 else 14)
		end
		CuePlayer.step(SoundCues.Dash, c.Last, t, if t >= D.Travel then options.To else options.From)
		c.Last = t
	end
	function fx.freeze(_self: Fx)
		freezeAll(c)
	end
	function fx.destroy(_self: Fx)
		finish(c)
	end
	return fx :: Fx
end

-------------------------------------------------------------------------------------------------------------------------
-- ascend: a crimson ultimate rising from the ground point `At`.
export type AscendOptions = { Root: Instance, At: Vector3, Reduced: boolean? }

function HeroFx.ascend(options: AscendOptions): Fx
	local U = Hero.Ult
	local P = CRIMSON
	local c = core(options.Root, "Ascend")
	local reduced = options.Reduced == true
	local origin = CFrame.new(options.At + UP * 0.06)
	local base = part("Base", c.Model, origin)
	local rand = rng(7177)

	local sealInk = strip(base, "SealInk", { Texture = T.SealInk, Color = ColorSequence.new(P.Ink), LightEmission = 0 })
	local sealGlow = strip(base, "SealGlow", { Texture = T.Seal, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 2, ZOffset = 1 })
	local gather = strip(base, "Gather", { Texture = T.Accretion, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 1, Brightness = 2.5, ZOffset = 1 })
	local starInk = strip(base, "StarInk", { Texture = T.StarInk, Color = ColorSequence.new(P.Ink), LightEmission = 0, ZOffset = 2 })
	local cracks = strip(base, "Cracks", { Texture = T.CracksGlow, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 2, ZOffset = 3 })
	local shock = strip(base, "Shock", { Texture = T.ShockInk, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 3, ZOffset = 3 })
	-- Only the core strand is full additive glow, a third of the body's width. Additive light washes to white or pink
	-- over a daylight sky, so the deep crimson body and its glow are mostly alpha-blended, with ink-dark rims.
	local coreBeam = strip(base, "PillarCore", { Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(P.Core), LightEmission = 1, Brightness = 1.6, ZOffset = 2 })
	local glowBeam = strip(base, "PillarGlow", { FaceCamera = true, Color = ColorSequence.new(P.Glow, P.Swatch), LightEmission = 0.4, LightInfluence = 0, Brightness = 1.4 })
	local bodyBeam = strip(base, "PillarBody", { FaceCamera = true, Color = ColorSequence.new(P.Swatch, P.Swatch:Lerp(P.Ink, 0.45)), LightEmission = 0.3, LightInfluence = 0, Brightness = 1, ZOffset = -1 })
	local rims = {}
	for k = 1, 2 do
		rims[k] = strip(base, "PillarRim" .. k, { Texture = T.LineCore, FaceCamera = true, Color = ColorSequence.new(P.Ink), LightEmission = 0, LightInfluence = 0, ZOffset = 1 })
	end
	local spikeRing = strip(base, "SpikeRing", { Texture = TEX .. "spike_ring_inked.png", Color = ColorSequence.new(P.Glow), LightEmission = 0.6, Brightness = 4, ZOffset = 3 })
	-- The charge vortex, 18 studs across: a camera-facing spiral (ink under glow, an accretion rim, a hot inner shell)
	-- standing round the caster, over ground spiral ribbons, each with an ink brush partner just inside it.
	local vortex = {
		Ink = strip(base, "VortexInk", { Texture = TEX .. "spiral.png", FaceCamera = true, Color = ColorSequence.new(P.Ink), LightEmission = 0, LightInfluence = 0, ZOffset = 0.5 }),
		Glow = strip(base, "VortexGlow", { Texture = TEX .. "spiral.png", FaceCamera = true, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 0.5, LightInfluence = 0, Brightness = 2, ZOffset = 1 }),
		Rim = strip(base, "VortexRim", { Texture = T.Accretion, FaceCamera = true, Color = ColorSequence.new(P.Swatch, P.Glow), LightEmission = 0.5, LightInfluence = 0, Brightness = 1.8, ZOffset = 0.8 }),
		-- The kit's swirl_shell.png is opaque to its edges (a square card), so the inner shell is the spiral again.
		Shell = strip(base, "VortexShell", { Texture = TEX .. "spiral.png", FaceCamera = true, Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 0.8, LightInfluence = 0, Brightness = 2, ZOffset = 1.2 }),
	}
	local ribbons = {}
	local ribbonCount = if reduced then math.ceil(U.Ribbons / 2) else U.Ribbons
	for k = 1, ribbonCount do
		-- Each ribbon rides its own holder, which rises toward chest height through the charge.
		local holder = part("RibbonHolder" .. k, c.Model, origin)
		ribbons[k] = {
			Holder = holder,
			Glow = strip(holder, "Ribbon" .. k, {
				Texture = TEX .. "ribbon_band.png", TextureMode = Enum.TextureMode.Wrap, TextureLength = 6,
				Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, P.Swatch), ColorSequenceKeypoint.new(0.6, P.Glow), ColorSequenceKeypoint.new(1, P.Core) }),
				LightEmission = 0.6, LightInfluence = 0, Brightness = 2.2, Segments = 20, ZOffset = 1,
			}),
			Ink = strip(holder, "RibbonInk" .. k, { Texture = T.Brush, Color = ColorSequence.new(P.Ink), LightEmission = 0, LightInfluence = 0, Segments = 20, ZOffset = 0.5 }),
		}
	end
	local strands = {}
	local strandCount = if reduced then 8 else 14
	for k = 1, strandCount do
		local ink = k % 3 == 0
		strands[k] = {
			Strip = strip(base, "Strand" .. k, {
				Texture = if ink then T.LineCore else T.LineGlow,
				FaceCamera = true,
				Color = ColorSequence.new(if ink then P.Ink elseif k % 3 == 1 then P.Swatch else P.Glow),
				LightEmission = if ink then 0 else 0.45,
				Brightness = if ink then 1 else 3,
				ZOffset = if ink then 4 else 3,
			}),
			Angle = rand() * math.pi * 2,
			Radius = 1.4 + rand() * 3.2,
			Height = 26 + rand() * 30,
			Width = if ink then 0.7 + rand() * 0.6 else 1 + rand() * 1.8,
			Lean = (rand() - 0.5) * 0.5,
			Phase = rand(),
		}
	end
	local crescents = {}
	for k, spec in { { 5, 5.5 }, { 7.5, -4.2 }, { 10, 3.4 } } do
		crescents[k] = {
			Rim = strip(base, "CrescentRim" .. k, { Texture = T.CrescentRim, Color = ColorSequence.new(P.Glow), LightEmission = 1, Brightness = 3, ZOffset = 4 }),
			Ink = strip(base, "CrescentInk" .. k, { Texture = T.CrescentInk, Color = ColorSequence.new(P.Ink), LightEmission = 0, ZOffset = 5 }),
			Radius = spec[1],
			Spin = spec[2],
			Start = k * 2.1,
		}
	end
	local needles = {}
	local needleCount = if reduced then 9 else 16
	for k = 1, needleCount do
		needles[k] = {
			Strip = strip(base, "Needle" .. k, { Texture = T.Needle, FaceCamera = true, Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 0.6, Brightness = 3, ZOffset = 3 }),
			Angle = (k - 1) / needleCount * math.pi * 2 + (rand() - 0.5) * 0.3,
			Length = 8 + rand() * 7,
			Delay = rand() * 0.04,
		}
	end
	-- Disc emitters take their radius from the part they sit on.
	local riseDisc = part("RiseDisc", c.Model, origin, Vector3.new(8, 0.2, 8))
	local gatherDisc = part("GatherDisc", c.Model, origin + UP * 0.5, Vector3.new(22, 0.2, 22))
	local rise = track(c, emitter(riseDisc, {
		Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel,
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(12, 12),
		Speed = NumberRange.new(30, 60), Lifetime = NumberRange.new(0.5, 0.9), Drag = 1,
		Size = seq({ { 0, 1.1 }, { 1, 0.2 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 0.6, LightInfluence = 0, Brightness = 3,
	}))
	local inward = track(c, emitter(gatherDisc, {
		Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel,
		Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Speed = NumberRange.new(14, 22), Lifetime = NumberRange.new(0.4, 0.6),
		Size = seq({ { 0, 0.8 }, { 1, 0.2 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Glow, P.Core), LightEmission = 1, LightInfluence = 0, Brightness = 2.5,
	}))
	local coreGlow = strip(base, "CoreGlow", { Texture = T.GlowDisc, FaceCamera = true, Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 1, Brightness = 2, ZOffset = 5 })
	-- The roar: shards and streaks erupting outward from the pillar's foot.
	local roarAt = Instance.new("Attachment")
	roarAt.CFrame = CFrame.new(0, 1.5, 0)
	roarAt.Parent = base
	-- Chunky rock-and-ink shards, mostly alpha-blended so they keep their body against the sky, plus a few big slabs.
	local roarShards = track(c, emitter(roarAt, {
		Texture = TEX .. "shard_a_inked.png", EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(75, 75),
		Speed = NumberRange.new(32, 56), Lifetime = NumberRange.new(0.7, 1.1), Drag = 1.4, Acceleration = Vector3.new(0, -55, 0),
		Size = seq({ { 0, 4.2 }, { 1, 2.6 } }), Transparency = seq({ { 0, 0 }, { 0.75, 0.05 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Glow, P.Swatch:Lerp(P.Ink, 0.3)), LightEmission = 0.15, LightInfluence = 0, Brightness = 1.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-160, 160),
	}))
	local roarSlabs = track(c, emitter(roarAt, {
		Texture = TEX .. "shard_c_inked.png", EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60),
		Speed = NumberRange.new(26, 44), Lifetime = NumberRange.new(0.8, 1.2), Drag = 1.2, Acceleration = Vector3.new(0, -60, 0),
		Size = seq({ { 0, 5.8 }, { 1, 3.8 } }), Transparency = seq({ { 0, 0 }, { 0.8, 0.05 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Swatch, P.Ink), LightEmission = 0.1, LightInfluence = 0, Brightness = 1.4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
	}))
	local roarStreaks = track(c, emitter(roarAt, {
		Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel, EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(80, 80), Speed = NumberRange.new(55, 85), Lifetime = NumberRange.new(0.25, 0.45), Drag = 2,
		Size = seq({ { 0, 1.4 }, { 1, 0.3 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
		Color = ColorSequence.new(P.Core, P.Glow), LightEmission = 0.5, LightInfluence = 0, Brightness = 3,
	}))
	local light = Instance.new("PointLight")
	light.Color = P.Glow
	light.Shadows = false
	light.Brightness = 0
	light.Range = 14
	light.Parent = base

	local fx = { Duration = U.Duration, Model = c.Model } :: any
	function fx.apply(_self: Fx, t: number)
		local fill = Hero.ultCharge(t)
		local pw, po = Hero.pillar(t)
		local after = t - U.Charge
		-- The seal: drawn in over the charge, held under the pillar, fading with it.
		local sealO = if t < U.Charge then math.clamp(t / U.Charge, 0, 1) else po
		if sealO > 0 then
			flat(sealInk, Vector3.zero, 10, t * 0.35)
			flat(sealGlow, Vector3.new(0, 0.02, 0), 10, t * 0.35)
			alpha(sealInk, 0.8 * sealO)
			alpha(sealGlow, sealO * (0.35 + 0.65 * fill))
		else
			hide(sealInk)
			hide(sealGlow)
		end
		local ring = Hero.ultRing(t)
		if ring then
			hide(gather)
			-- Spiral arms evenly spaced, spinning faster as they close from RingFrom to RingTo; each arm's tail trails
			-- outward and lower, its head at the ring radius.
			local spin = t * 3 + fill * 5
			local span = math.pi * 0.85
			for k, rb in ribbons do
				local r = ring * (1 - 0.06 * (k - 1))
				local tail = r * 1.25 + 1
				local a0 = spin + (k - 1) * math.pi * 2 / #ribbons
				rb.Holder.CFrame = origin * CFrame.new(0, 0.4 + (U.RiseTo - 0.4) * fill - 0.15 * (k - 1), 0) * CFrame.Angles(0.12 * math.sin(k * 1.7), 0, 0.12 * math.cos(k * 1.7))
				local o = 0.45 + 0.55 * fill
				spiral(rb.Glow, tail, r, a0, span, -0.8, 0.4)
				width(rb.Glow, 2.4 + 1.2 * fill)
				rb.Glow.Beam.Transparency = seq({ { 0, 1 }, { 0.3, 1 - o }, { 1, 1 - o } })
				spiral(rb.Ink, tail * 0.9, math.max(r * 0.9 - 0.3, 0.6), a0 - 0.12, span, -0.95, 0.25)
				width(rb.Ink, 0.8 + 0.4 * fill)
				rb.Ink.Beam.Transparency = seq({ { 0, 1 }, { 0.3, 0.15 }, { 1, 0.15 } })
			end
		else
			hide(gather)
			for _, rb in ribbons do
				hide(rb.Glow)
				hide(rb.Ink)
			end
		end
		local vr, vo, vspin = Hero.ultVortex(t)
		if vo > 0 then
			local cam = cameraFrame()
			local centre = UP * U.VortexY
			facing(vortex.Ink, centre, vr * 1.04, vspin + 0.35, cam)
			facing(vortex.Glow, centre, vr, vspin, cam)
			facing(vortex.Rim, centre, vr * 1.1, -vspin * 0.5, cam)
			facing(vortex.Shell, centre, vr * 0.5, -vspin * 1.3, cam)
			alpha(vortex.Ink, 0.55 * vo)
			alpha(vortex.Glow, 0.85 * vo)
			alpha(vortex.Rim, 0.6 * vo)
			alpha(vortex.Shell, 0.7 * vo)
		else
			hide(vortex.Ink)
			hide(vortex.Glow)
			hide(vortex.Rim)
			hide(vortex.Shell)
		end
		inward.Rate = if t < U.Charge and not reduced then 20 + 90 * fill else 0
		inward.Enabled = inward.Rate > 0
		-- The picture dims (value and saturation, never a hue tint), then the flash (U.FlashLift at most, two frames, no
		-- fade tail: it only cancels the dim, so the sky never whitens) and one black-and-white frame with a light
		-- contrast push.
		local g = grade(c)
		if g then
			local dim = Hero.ultDim(t)
			local lift = if reduced then 0 else math.min(Hero.ultFlash(t), U.FlashLift)
			local bw = if reduced or after < 0 then 0 else Kit.impactFrame(after)
			g.Brightness = -U.Dim * dim + lift
			g.Saturation = -U.Desaturate * dim - bw
			g.Contrast = 0.12 * dim + lift * 0.3 + bw * 0.15
		end
		-- The pillar: a white-hot core in a crimson glow, blade strands churning round it, ink strands through it.
		if po > 0 then
			local bodyW = 13 * pw
			line(coreBeam, Vector3.zero, UP * 60, bodyW / 3)
			line(bodyBeam, Vector3.zero, UP * 62, bodyW)
			bodyBeam.Beam.Transparency = seq({ { 0, 1 - po * 0.8 }, { 0.6, 1 - po * 0.5 }, { 1, 1 } })
			coreBeam.Beam.Transparency = seq({ { 0, 1 - po }, { 0.6, 1 - po * 0.8 }, { 1, 1 } })
			line(glowBeam, Vector3.zero, UP * 64, bodyW * 0.62)
			glowBeam.Beam.Transparency = seq({ { 0, 1 - po * 0.7 }, { 0.55, 1 - po * 0.4 }, { 1, 1 } })
			-- Ink-dark rims on the body's two screen edges.
			local cam = cameraFrame()
			local side = Vector3.new(cam.RightVector.X, 0, cam.RightVector.Z)
			side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
			for k, rim in rims do
				local off = side * (bodyW / 2 - 0.4) * (if k == 1 then 1 else -1)
				line(rim, off, off + UP * 58, 1.1 * pw)
				rim.Beam.Transparency = seq({ { 0, 1 - po * 0.9 }, { 0.6, 1 - po * 0.5 }, { 1, 1 } })
			end
			for _, s in strands do
				local a = s.Angle + t * 2.2
				local foot = Vector3.new(math.cos(a), 0, math.sin(a)) * s.Radius
				local top = Vector3.new(math.cos(a + s.Lean), 0, math.sin(a + s.Lean)) * s.Radius * 0.7 + UP * s.Height * math.min(pw, 1.1)
				line(s.Strip, foot, top, s.Width * pw * Hero.strand(t, s.Phase))
				alpha(s.Strip, po)
			end
			for _, cr in crescents do
				local angle = cr.Start + cr.Spin * after
				flat(cr.Rim, Vector3.new(0, 0.3, 0), cr.Radius, angle)
				flat(cr.Ink, Vector3.new(0, 0.32, 0), cr.Radius * 0.94, angle + 0.25)
				alpha(cr.Rim, po)
				alpha(cr.Ink, po * 0.9)
			end
		else
			hide(coreBeam)
			hide(glowBeam)
			hide(bodyBeam)
			for _, rim in rims do
				hide(rim)
			end
			for _, s in strands do
				hide(s.Strip)
			end
			for _, cr in crescents do
				hide(cr.Rim)
				hide(cr.Ink)
			end
		end
		local ringOn = not reduced and after >= 0 and after < 1 / 30
		if ringOn then
			flat(spikeRing, Vector3.new(0, 0.1, 0), 16, 0)
			alpha(spikeRing, 1)
		else
			hide(spikeRing)
		end
		-- The ground under it: an ink star and glowing cracks that outlast the pillar a little.
		if after >= 0 then
			local groundO = if t < U.Collapse then 1 else math.clamp(1 - (t - U.Collapse) / (U.Duration - U.Collapse), 0, 1)
			flat(starInk, Vector3.new(0, 0.08, 0), 11, 0.3)
			flat(cracks, Vector3.new(0, 0.1, 0), 13, 1.1)
			alpha(starInk, 0.85 * groundO)
			alpha(cracks, groundO)
		else
			hide(starInk)
			hide(cracks)
		end
		local sr, so = Hero.ultShock(t)
		if so > 0 then
			flat(shock, Vector3.new(0, 0.12, 0), sr, 0)
			alpha(shock, so)
		else
			hide(shock)
		end
		for _, n in needles do
			local scale, sink, opacity = Kit.shard(after, n.Delay, 1.1)
			if opacity > 0 then
				local d = Vector3.new(math.cos(n.Angle), 0, math.sin(n.Angle))
				local inner = d * 3.5 + UP * (0.6 - sink)
				local outer = d * (3.5 + n.Length * scale) + UP * (2.4 * scale - sink * 2)
				line(n.Strip, inner, outer, 1.6 * scale)
				alpha(n.Strip, opacity)
			else
				hide(n.Strip)
			end
		end
		rise.Rate = if after >= 0 and t < U.Collapse then (if reduced then 25 else 60) else 0
		rise.Enabled = rise.Rate > 0
		if crossed(c, t, U.Charge) then
			rise:Emit(if reduced then 15 else 40)
			roarShards:Emit(if reduced then 7 else 14)
			roarSlabs:Emit(if reduced then 3 else 6)
			roarStreaks:Emit(if reduced then 14 else 34)
		end
		if t < U.Charge and fill > 0.02 then
			-- The bright core the vortex converges on, at the ribbons' chest height.
			facing(coreGlow, UP * U.VortexY, 0.6 + 2.6 * fill * fill, 0, cameraFrame())
			alpha(coreGlow, 0.3 + 0.6 * fill)
		else
			hide(coreGlow)
		end
		light.Brightness = if po > 0 then 1.4 * po else 0.6 * fill
		local trauma = if after >= 0 then Kit.trauma(after) else 0
		local rumble = if after >= 0 and t < U.Collapse then 0.12 else 0.05 * fill
		c.Shake = (1.1 * trauma + rumble) * (if reduced then 0.5 else 1)
		CuePlayer.step(SoundCues.Ascend, c.Last, t, options.At)
		c.Last = t
	end
	function fx.freeze(_self: Fx)
		freezeAll(c)
	end
	function fx.destroy(_self: Fx)
		finish(c)
	end
	return fx :: Fx
end

-------------------------------------------------------------------------------------------------------------------------
-- Drive an effect in real time. With `stopAt`, it draws that moment, freezes (particles stop where they are) and stays
-- for a still; otherwise it is destroyed after its Duration. Returns a function that stops and destroys it early.
function HeroFx.play(fx: Fx, stopAt: number?): () -> ()
	local t = 0
	local done = false
	local conn: RBXScriptConnection? = nil
	local function stop()
		if not done then
			done = true
			if conn then
				conn:Disconnect()
			end
			fx:destroy()
		end
	end
	fx:apply(0)
	conn = RunService.RenderStepped:Connect(function(dt: number)
		t += dt
		if stopAt and t >= stopAt then
			fx:apply(stopAt)
			fx:freeze()
			if conn then
				conn:Disconnect()
			end
			return
		end
		if t >= fx.Duration then
			stop()
			return
		end
		fx:apply(t)
	end)
	return stop
end

return HeroFx
