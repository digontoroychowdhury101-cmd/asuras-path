--!strict
-- Skarn's fight effects, redone 10 Dec to the VFX standard (the nine reference clips; creator: "skarn vfx look awful").
-- A storm wyrm on a mountain crown: white-hot lightning with iron-grey arcs (BOSS_SHEETS 6, never blue), charged air,
-- rain-dark cloud, wind-driven grit off the stone, light thrown on the court. Everything is light and volume (Beams,
-- particles, lights); no solid shapes. Each cast builds (anticipation), lands with a short hold, and follows through.
-- The sweeps trace his real tail and wing tips (trace the tip, ribbon, faded tail). Timings are Combat's
-- (TIMING_CONTRACT 5.6) and the areas are the server's: only the look changed.
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)
-- The effects' own sounds (elevenlabs-sfx: Skarn_BoltStrike, Skarn_MarkCrackle, Skarn_BreathStream, Skarn_StormGather,
-- Skarn_TailCrackle, Skarn_GroundImpact, Skarn_SweepGust); silent until uploaded. His body's sounds are WyrmSounds'.
local function sibling(name: string): any
	local m = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild(name) else nil
	return if m and m:IsA("ModuleScript") then require(m) :: any else nil
end
local Audio = sibling("SpatialAudio")
-- the storm eye's slow court grade (mood tier: eased, capped, held before it reverses); absent in the offline suites
local Screen, Kit = sibling("ImpactFrame"), sibling("SkillKit")

local WyrmEffects = {}
local HOT = Color3.fromRGB(242, 245, 250) -- white-hot core
local IRON = Color3.fromRGB(176, 180, 188) -- iron-grey arcs and glow
local ASH = Color3.fromRGB(92, 95, 102) -- grit and dust off the stone
local CLOUD = Color3.fromRGB(46, 48, 54) -- rain-dark cloud
local SCORCH = Color3.fromRGB(14, 15, 17)
-- shortcut: the kit textures are local to this PC's Studio (rbxasset://textures/asuras/kit/) until the creator approves
-- uploading them; then each becomes its rbxassetid here and players see them. Smoke and the ring are Roblox's own.
local KIT = "rbxasset://textures/asuras/kit/"
local TEX = {
	-- Beam and Trail strips map an image's rows along their length (Studio check 10 Dec, work/styl-vfx/
	-- beam_texture_axis_check.jpg), so the strip textures are the kit's horizontal strips turned 90 degrees (_t).
	Bolt = { KIT .. "lightning_a_t.png", KIT .. "lightning_b_t.png", KIT .. "lightning_c_t.png" },
	Band = KIT .. "soft_band_t.png",
	Glow = KIT .. "glow_disc.png",
	Spark = KIT .. "spark_streak.png",
	Streak = KIT .. "streak_tile_t.png", -- tileable crop of slash_strip (work/vfx-kit/textures), turned
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
}
local FLOOR_LIFT = Vector3.new(0, 1.18, 0)
local UP = Vector3.yAxis
local REACH = 760
-- TIMING_CONTRACT 5.6 (Combat Systems, 8 Dec), from the Placidusax study rows 18-19: each thunder ring shows 1.2 s before
-- its own bolt; the breath's mouth glows for the last 0.8 s (CreatureMotion.BreathGlow drives the jaw on the same count).
-- Photosensitivity (EffectsPreference, tools/test_photosensitivity.luau D): an arc may re-cut (jump or swap texture) at
-- most once per MinRecut, never flickers, and lights ease rather than step. Live crackle comes from scrolling textures.
local RECUT = Comfort.MinRecut or 0.35
local RAMP = Comfort.MinRamp or 0.35
local STRIKE_LIGHT = 3
local SKY_LIGHT = 1.2 -- the thunder bolt's light from above, thrown over Skarn and the court
-- a thunder strike's floor lamp: lower than the other strikes', since the volley lands at the player and STRIKE_LIGHT
-- there washed the near floor (+0.09 screen luminance within 1/3 s in Studio, 11 Dec, past the 0.05 cap)
local THUNDER_LIGHT = 1.2
local CHAR = Color3.fromRGB(30, 31, 35) -- the thunder's dark body
-- big smoke takes only part of the scene light, so the strike lamps light it to storm grey rather than washing it
-- white beside the strike (look choice in the 11 Dec Thunder takes t8-t16)
local SMOKE_LIT = 0.45
local LINGER = 0.12 -- a warning's overlap with its strike
local function smooth(x: number): number
	local k = math.clamp(x, 0, 1)
	return k * k * (3 - 2 * k)
end
local function strikeRange(radius: number): number
	return math.clamp(radius * 1.8, 18, 60)
end
local THUNDER_LEAD = 1.2
local BREATH_GLOW = 0.8
-- The tip each sweep traces and the bone before it: the ribbon spans the two.
local SWIPE = { AzureTail = { { "Tail9", "Tail7" } }, WingSweep = { { "L_Wing3", "L_Wing2" }, { "R_Wing3", "R_Wing2" } } }

type Cue = { Kind: string, Time: number, Source: number, Data: { [string]: any } }
type Actor = { Model: Model, Root: BasePart? }
type Track = (Part?, number) -> ()
type Areas = { [Part]: number }
type Strip = { A: Attachment, B: Attachment, Beam: Beam }

local function now(): number
	return workspace:GetServerTimeNow()
end

local function sound(key: string, at: Vector3): Sound?
	return if Audio then Audio.at(key, at) else nil
end

-- Halved particle counts under reduced effects; every bright peak goes through Comfort.flash.
local function count(n: number): number
	local reduced = (Comfort :: any).reduced
	return if reduced and reduced() then math.ceil(n / 2) else math.ceil(n)
end

local function holder(parent: Instance, name: string, at: Vector3, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size or Vector3.one * 0.1
	p.Position = at
	p.Parent = parent
	return p
end

local function group(cue: Cue, name: string, at: Vector3, ends: number, track: Track): Part?
	local camera = workspace.CurrentCamera
	local remaining = ends - now()
	if not camera or remaining <= 0 or (camera.CFrame.Position - at).Magnitude > REACH then return nil end
	local p = holder(camera, name, at)
	track(p, cue.Source)
	Debris:AddItem(p, remaining)
	return p
end

local function animate(root: Part, start: number, ends: number, update: (number) -> ())
	local function step()
		local t = now()
		if not root.Parent or root.Parent ~= workspace.CurrentCamera or t >= ends then root:Destroy(); return end
		update(math.clamp((t - start) / math.max(ends - start, 0.01), 0, 1))
	end
	local connection = RunService.RenderStepped:Connect(step)
	root.Destroying:Connect(function() connection:Disconnect() end) -- Destroying fires once
	step()
end

local function strip(root: Part, name: string, texture: string, color: Color3, props: { [string]: any }?): Strip
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = root, root
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Texture = texture
	beam.Color = ColorSequence.new(color)
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Transparency = NumberSequence.new(1)
	-- every image spans its strip once: Beam's default wraps it every stud, so glows read as flat slabs with hard ends and
	-- the scorch as a pale tiled square (the 11 Dec Thunder takes)
	beam.TextureMode, beam.TextureLength = Enum.TextureMode.Stretch, 1
	if props then
		for k, v in props do (beam :: any)[k] = v end
	end
	beam.Parent = root
	return { A = a, B = b, Beam = beam }
end

local function opacity(s: Strip, o: number)
	s.Beam.Transparency = NumberSequence.new(1 - math.clamp(o, 0, 1))
end

-- A camera-facing strip from p0 to p1.
local function span(s: Strip, p0: Vector3, p1: Vector3, w0: number, w1: number?)
	s.A.WorldPosition, s.B.WorldPosition = p0, p1
	s.Beam.Width0, s.Beam.Width1 = w0, w1 or w0
end

-- A strip lying flat on the floor from p0 to p1. As in RobloxDraw's flat rings (Studio-checked): the attachment's X runs
-- along the beam (and its curve handles), its Y across it, which is where the width lies when FaceCamera is off.
local function flat(s: Strip, p0: Vector3, p1: Vector3, w0: number, w1: number?)
	local d = Vector3.new(p1.X - p0.X, 0, p1.Z - p0.Z)
	d = if d.Magnitude > 1e-3 then d.Unit else Vector3.xAxis
	local side = Vector3.new(-d.Z, 0, d.X)
	s.A.WorldCFrame, s.B.WorldCFrame = CFrame.fromMatrix(p0, d, side), CFrame.fromMatrix(p1, d, side)
	s.Beam.Width0, s.Beam.Width1 = w0, w1 or w0
end

-- A circular arc lying flat round `at`, from angle a0 through `sweep` (at most a quarter turn).
local function flatArc(s: Strip, at: Vector3, radius: number, a0: number, sweep: number, w: number)
	local function point(a: number): CFrame
		local radial = Vector3.new(math.cos(a), 0, math.sin(a))
		return CFrame.fromMatrix(at + radial * radius, Vector3.new(-radial.Z, 0, radial.X), radial)
	end
	s.A.WorldCFrame, s.B.WorldCFrame = point(a0), point(a0 + sweep)
	local handle = radius * 4 / 3 * math.tan(sweep / 4)
	s.Beam.CurveSize0, s.Beam.CurveSize1 = handle, handle
	s.Beam.Width0, s.Beam.Width1 = w, w
end

-- A camera-facing square of half-size `half` at `at`.
local function facing(s: Strip, at: Vector3, half: number)
	local camera = workspace.CurrentCamera
	local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
	span(s, at - right * half, at + right * half, half * 2)
end

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2])) end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightInfluence = 0
	for k, v in props do (e :: any)[k] = v end
	e.Parent = parent
	return e
end

local function burst(e: ParticleEmitter, n: number)
	pcall(function() e:Emit(count(n)) end) -- the Luau test harness's emitters have no Emit
end

local function light(parent: Instance, range: number): PointLight
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = HOT, range, 0, false
	l.Parent = parent
	return l
end

local function ray(forward: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(forward.X * c - forward.Z * s, 0, forward.Z * c + forward.X * s)
end

-- A part over the footprint (a full circle, or the bulk of a sector) for dust and grit to rise from.
local function footprintBox(root: Part, at: Vector3, forward: Vector3, radius: number, arc: number): Part
	if arc >= 2 * math.pi - 1e-3 then
		return holder(root, "Footprint", at, Vector3.new(radius * 1.4, 0.4, radius * 1.4))
	end
	local wide = radius * math.min(1, 2 * math.sin(arc / 2)) * 0.9
	local p = holder(root, "Footprint", at + forward * radius * 0.55, Vector3.new(wide, 0.4, radius * 0.75))
	p.CFrame = CFrame.lookAt(p.Position, p.Position + forward)
	return p
end

local function dust(parent: Instance, scale: number, props: { [string]: any }?): ParticleEmitter
	local e = emitter(parent, {
		Texture = TEX.Smoke, Color = ColorSequence.new(ASH), LightEmission = 0.15, LightInfluence = SMOKE_LIT,
		Size = seq({ { 0, 1.4 * scale }, { 1, 4 * scale } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.62 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.9, 1.6), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(3, 1.5, 0), Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
	})
	if props then for k, v in props do (e :: any)[k] = v end end
	return e
end

local function sparks(parent: Instance, props: { [string]: any }?): ParticleEmitter
	local e = emitter(parent, {
		Texture = TEX.Spark, Color = ColorSequence.new(HOT, IRON), LightEmission = 1,
		Orientation = Enum.ParticleOrientation.VelocityParallel, Size = seq({ { 0, 0.5 }, { 1, 0.15 } }),
		Transparency = seq({ { 0, 0 }, { 1, 1 } }), Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(30, 60),
		SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -60, 0), Drag = 2,
	})
	if props then for k, v in props do (e :: any)[k] = v end end
	return e
end

-- Lightning from `top` to `ground`: four jagged legs of crackle strips over a soft iron halo, with two forks. One cut:
-- it holds full for the first frames, then fades by `life`, and never re-strikes (photosensitivity).
type Bolt = { Cores: { Strip }, Forks: { Strip }, Life: number }
local function bolt(root: Part, top: Vector3, ground: Vector3, seed: number, width: number, life: number): Bolt
	local random = Random.new(seed)
	-- sixteen short legs so the line zigzags like ref05's bolts instead of bending a few times
	local points = { top }
	for i = 1, 15 do
		local base = top:Lerp(ground, i / 16)
		table.insert(points, base + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)) * width * 1.2)
	end
	table.insert(points, ground)
	-- no halo column: per-leg halos overlapped into boxes, and one straight glow read as a flat slab of light (Studio, 11 Dec)
	local b: Bolt = { Cores = {}, Forks = {}, Life = life }
	for i = 1, #points - 1 do
		local core = strip(root, "BoltCore", TEX.Bolt[1 + i % 3], HOT, { Brightness = 4 })
		local d = (points[i + 1] - points[i]) * 0.12 -- overlap the joins: the strip textures fade at their ends
		span(core, points[i] - d, points[i + 1] + d, if i == 1 then width * 0.25 else width, width)
		table.insert(b.Cores, core)
	end
	-- three forks down the bolt, each splitting once more partway out
	for i = 4, 12, 4 do
		local out = Vector3.new(random:NextNumber(-1, 1), -0.8, random:NextNumber(-1, 1)).Unit
		local tip = points[i] + out * random:NextNumber(12, 20)
		local fork = strip(root, "BoltFork", TEX.Bolt[1 + i % 3], IRON, { Brightness = 2 })
		span(fork, points[i], tip, width * 0.55, width * 0.2)
		local mid = points[i]:Lerp(tip, 0.55)
		local twig = strip(root, "BoltFork", TEX.Bolt[1 + (i + 1) % 3], IRON, { Brightness = 2 })
		local bend = Vector3.new(random:NextNumber(-1, 1), -0.6, random:NextNumber(-1, 1)).Unit
		span(twig, mid, mid + bend * random:NextNumber(6, 10), width * 0.3, width * 0.1)
		table.insert(b.Forks, fork)
		table.insert(b.Forks, twig)
	end
	return b
end

local function drawBolt(b: Bolt, age: number)
	local o = 0
	if age >= 0 and age < b.Life then
		o = if age < 0.07 then 1 else 1 - (age - 0.07) / math.max(b.Life - 0.07, 0.01) -- the hold, then the fade
	end
	for _, s in b.Cores do opacity(s, Comfort.flash(o)) end
	for _, s in b.Forks do opacity(s, Comfort.flash(o * 0.7)) end
end

-- The danger footprint (VFX_KIT_PLAN, ref08 and ref05): a dim hairline shows where from the first frame; a white-hot
-- hairline draws itself round it and closes on the impact, which is when; a soft glow breathes along the rim (particles,
-- never a solid band); short arcs crawl on the stone, crowding in over the last 0.6 s; grit and dust lift inside.
type Footprint = { Dim: { Strip }, Draw: { Strip }, Sides: { Strip }, Arcs: { Strip }, Rim: { ParticleEmitter },
	Dust: ParticleEmitter, Grit: ParticleEmitter, At: Vector3, Radius: number, A0: number, Arc: number, Random: Random }
local function footprint(root: Part, at: Vector3, forward: Vector3, radius: number, arc: number): Footprint
	local full = arc >= 2 * math.pi - 1e-3
	local a0 = math.atan2(forward.Z, forward.X) - (if full then 0 else arc / 2)
	local line = math.clamp(radius * 0.02, 0.35, 0.9)
	local f: Footprint = { Dim = {}, Draw = {}, Sides = {}, Arcs = {}, Rim = {}, Dust = nil :: any, Grit = nil :: any,
		At = at + UP * 0.06, Radius = radius, A0 = a0, Arc = arc, Random = Random.new(math.floor(at.X * 7 + at.Z * 11)) }
	local pieces = math.max(1, math.ceil(arc / (math.pi / 2) - 1e-6))
	for i = 0, pieces - 1 do
		local dim = strip(root, "EdgeDim", TEX.Band, IRON, { FaceCamera = false, Segments = 12, Brightness = 1 })
		local draw = strip(root, "EdgeDraw", TEX.Band, HOT, { FaceCamera = false, Segments = 12, Brightness = 3 })
		flatArc(dim, f.At, radius, a0 + arc * i / pieces, arc / pieces, line)
		flatArc(draw, f.At + UP * 0.01, radius, a0 + arc * i / pieces, arc / pieces, line * 1.3)
		table.insert(f.Dim, dim)
		table.insert(f.Draw, draw)
	end
	if not full then
		for _, a in { a0, a0 + arc } do
			local side = strip(root, "Side", "", IRON, { FaceCamera = false, Brightness = 1 })
			flat(side, f.At, f.At + Vector3.new(math.cos(a), 0, math.sin(a)) * radius, line)
			table.insert(f.Sides, side)
		end
	end
	for i = 1, 4 do
		table.insert(f.Arcs, strip(root, "Crawl", TEX.Bolt[1 + i % 3], HOT, { FaceCamera = false, Brightness = 3,
			TextureMode = Enum.TextureMode.Wrap, TextureLength = 6, TextureSpeed = 3 }))
	end
	-- the rim's glow: soft motes along the edge, so it breathes and never reads as a solid ring
	local motes = math.clamp(math.floor(radius * arc / 9), 6, 18)
	for i = 0, motes - 1 do
		local a = a0 + arc * (i + 0.5) / motes
		local spot = Instance.new("Attachment")
		spot.Parent = root
		spot.WorldPosition = f.At + Vector3.new(math.cos(a), 0, math.sin(a)) * radius
		table.insert(f.Rim, emitter(spot, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Brightness = 1.5,
			Size = seq({ { 0, line * 5 }, { 1, line * 10 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.82 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0, 1, 0),
		}))
	end
	local box = footprintBox(root, at, forward, radius, arc)
	local scale = math.clamp(radius / 12, 0.8, 4)
	f.Dust = dust(box, scale, { Color = ColorSequence.new(Color3.fromRGB(128, 130, 136)) })
	f.Grit = sparks(box, { Size = seq({ { 0, 0.25 }, { 1, 0.08 } }), Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(25, 25),
		Lifetime = NumberRange.new(0.2, 0.45), Acceleration = Vector3.new(0, -20, 0) })
	return f
end

-- Opaque along the first `fill` of a strip, clear beyond.
local function drawn(s: Strip, o: number, fill: number)
	if fill <= 0 then opacity(s, 0); return end
	if fill >= 0.995 then opacity(s, o); return end
	local clear = 1 - math.clamp(o, 0, 1)
	s.Beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, clear), NumberSequenceKeypoint.new(fill, clear),
		NumberSequenceKeypoint.new(math.min(fill + 0.004, 0.999), 1), NumberSequenceKeypoint.new(1, 1),
	})
end

-- t: 0 when the footprint first shows, 1 at the impact; left: seconds to the impact. o scales everything (0 hides it).
local function drawFootprint(f: Footprint, t: number, left: number, o: number, area: number)
	local late = math.clamp(1 - left / 0.6, 0, 1) -- the last 0.6 s
	for _, s in f.Dim do opacity(s, o * (0.35 + 0.25 * t)) end
	for _, s in f.Sides do opacity(s, o * (0.35 + 0.25 * t)) end
	for i, s in f.Draw do drawn(s, Comfort.flash(o * (0.7 + 0.3 * late)), t * #f.Draw - (i - 1)) end
	for _, e in f.Rim do e.Rate = if o > 0 then count(3 + 7 * t) else 0 end
	-- crawling arcs: one early, all four by the end; each lives RECUT seconds in one place, eased in and out, then moves
	for i, s in f.Arcs do
		local clock = now() / RECUT + i / #f.Arcs
		local cut = math.floor(clock)
		local live = o > 0 and (i <= 1 + math.floor(late * 3.99))
		if live and s.A:GetAttribute("Cut") ~= cut then
			s.A:SetAttribute("Cut", cut)
			local r = f.Random
			local a = f.A0 + f.Arc * r:NextNumber()
			local from = f.At + Vector3.new(math.cos(a), 0, math.sin(a)) * f.Radius
			local b = a + r:NextNumber(-1, 1) * math.min(0.5, 8 / f.Radius)
			local to = f.At + Vector3.new(math.cos(b), 0, math.sin(b)) * f.Radius * r:NextNumber(0.72, 0.95)
			flat(s, from, to, r:NextNumber(1.2, 2.2))
		end
		opacity(s, if live then Comfort.flash(o * (0.55 + 0.45 * late) * math.sin(math.pi * (clock - cut))) else 0)
	end
	f.Dust.Rate = if o > 0 then count(math.clamp(area * 0.02, 4, 40) * (0.4 + 0.6 * t)) else 0
	f.Grit.Rate = if o > 0 then count(math.clamp(area * 0.03, 6, 60) * late) else 0
end

local function mark(cue: Cue, at: Vector3, forward: Vector3, radius: number, arc: number, track: Track)
	local ends = cue.Data.impact
	if type(ends) ~= "number" then return end
	-- it lingers LINGER past the impact, fading, so the strike (a separate cue, a frame or more later) never opens on a gap
	local thunder = cue.Data.move == "DescendingThunder"
	local tail = LINGER
	local root = group(cue, "WyrmWarning", at, ends + tail, track)
	if not root then return end
	local f = footprint(root, at, forward, radius, arc)
	-- the volley's seven rings at full white read as hard outlines beside ref05 (orchestrator 11 Dec): softer, the tell leads
	-- feathered bands (agy, Codex 11 Dec): three times as wide and dimmer, so the band's soft falloff reads, not a line
	if thunder then
		for _, list in { f.Draw, f.Dim } do
			for _, s in list do s.Beam.Brightness, s.Beam.Width0, s.Beam.Width1 = 1.2, s.Beam.Width0 * 3, s.Beam.Width1 * 3 end
		end
	end
	local area = 0.5 * arc * radius * radius
	-- the floor light rises over the last MinRamp into the strike's (the breath has no strike: no lamp)
	local lamp = if cue.Data.move ~= "HeavenlyBreathRun" then light(root, strikeRange(radius)) else nil
	local power = if cue.Data.move == "DescendingThunder" then THUNDER_LIGHT else STRIKE_LIGHT
	local sky: PointLight? = nil
	local tell: Strip? = nil
	if thunder then
		-- the storm mass over each ring gave way to one eye over the whole volley (stormEye)
		local high = holder(root, "SkyLamp", at + UP * 45)
		sky = light(high, 60)
		-- the ring about to be hit: a soft glow drawing in from the rim and brightening over the last moments, never a fill
		tell = strip(root, "ThunderTell", TEX.Glow, HOT, { FaceCamera = false, Brightness = 1.5 })
	end
	-- row 18: the volley cues every ring at once; each waits, hidden, until THUNDER_LEAD before its own impact, so about
	-- five are down before the first bolt and they walk at the bolts' cadence. A cue arriving later shows its ring at once.
	local from = cue.Time
	if cue.Data.move == "DescendingThunder" and now() < ends - THUNDER_LEAD then from = ends - THUNDER_LEAD end
	local announced = false
	animate(root, from, ends + tail, function()
		local left = ends - now()
		local shown = now() >= from
		local o = if not shown then 0 elseif left >= 0 then 1 else math.max(0, 1 + left / LINGER)
		drawFootprint(f, math.clamp((now() - from) / math.max(ends - from, 1e-3), 0, 1), math.max(left, 0), o, area)
		-- after the impact the strike's own light carries on from this peak
		if lamp then lamp.Brightness = if left < 0 then 0 else Comfort.flash(power * smooth(1 - left / RAMP)) end
		if sky then sky.Brightness = if left < 0 then 0 else Comfort.flash(SKY_LIGHT * smooth(1 - left / RAMP)) end
		if tell then
			local closing = if shown and left >= 0 then smooth(1 - left / 0.6) else 0
			flat(tell, at + UP * 0.08 - Vector3.xAxis * radius * (1.1 - 0.4 * closing), at + UP * 0.08 + Vector3.xAxis * radius * (1.1 - 0.4 * closing),
				radius * 2 * (1.1 - 0.4 * closing))
			opacity(tell, Comfort.flash(0.32 * closing))
		end
		if shown and not announced then
			announced = true
			sound("Skarn_MarkCrackle", at)
		end
	end)
end

-- ref08's shock: two or three partial arcs a few hundredths apart, thin and bright, thinning further as they run out.
local function shockArcs(root: Part, at: Vector3, radius: number, seed: number): (number) -> ()
	local random = Random.new(seed)
	local arcs = {}
	for i = 1, 3 do
		table.insert(arcs, { S = strip(root, "ShockArc", TEX.Band, HOT, { FaceCamera = false, Segments = 10, Brightness = 3 }),
			A = random:NextNumber(0, 2 * math.pi), Sweep = math.rad(random:NextNumber(60, 88)), Lag = (i - 1) * 0.08 })
	end
	return function(age: number)
		for _, a in arcs do
			local k = math.clamp((age - a.Lag) / 0.38, 0, 1)
			local r = radius * (0.25 + 0.95 * (1 - (1 - k) ^ 3))
			-- thin and swelling, not a 2.2-stud white band at full strength from its first frame: beside the camera that read as a
			-- flat hard fill and lifted the screen past the 0.05 cap (Studio, 11 Dec)
			flatArc(a.S, at + UP * 0.1, r, a.A, a.Sweep, math.max(0.15, 1.1 * (1 - k)))
			opacity(a.S, if age >= a.Lag and k < 1 then Comfort.flash(0.55 * smooth(k / 0.6) * (1 - k * k)) else 0)
		end
	end
end

-- ref07's ground burst: short jagged arcs spraying out over the stone from where the lightning lands, struck once and
-- fading over a quarter second, under the dust.
local function spray(root: Part, at: Vector3, reach: number, seed: number): (number) -> ()
	local random = Random.new(seed)
	local arcs: { Strip } = {}
	for i = 1, 6 do arcs[i] = strip(root, "Spray", TEX.Bolt[1 + i % 3], HOT, { Brightness = 3 }) end
	local struck = false
	return function(age: number)
		local o = if age < 0.06 then 1 else math.max(0, 1 - (age - 0.06) / 0.22)
		if not struck then
			struck = true
			for _, s in arcs do
				local a = random:NextNumber(0, 2 * math.pi)
				local out = Vector3.new(math.cos(a), random:NextNumber(0.05, 0.5), math.sin(a)).Unit
				span(s, at + UP * 0.5, at + UP * 0.5 + out * reach * random:NextNumber(0.4, 1), random:NextNumber(0.8, 1.6))
			end
		end
		for _, s in arcs do opacity(s, Comfort.flash(o * 0.9)) end
	end
end

-- The thunder's other layers round its bolt (ref05, orchestrator 11 Dec: five layers, not one or two):
-- a dark body of storm-grey smoke boiling up from the strike and hanging round the bolt; a white-hot core that swells and fades;
-- grit flung out and falling; a dust ring rolling out low over the stone; and a light from above the strike that falls
-- on Skarn and the court, picked up from the mark's sky lamp and eased out.
local function thunderLayers(root: Part, at: Vector3, radius: number, random: Random): (number) -> ()
	local scale = math.clamp(radius / 12, 0.8, 4)
	local body = holder(root, "ThunderBody", at + UP * 3, Vector3.new(radius * 0.45, 4, radius * 0.45))
	burst(emitter(body, {
		Texture = TEX.Smoke, Color = ColorSequence.new(ASH, CLOUD), LightInfluence = SMOKE_LIT, LightEmission = 0,
		Size = seq({ { 0, 2 * scale }, { 1, 6 * scale } }), Transparency = seq({ { 0, 0.6 }, { 0.15, 0.42 }, { 0.6, 0.62 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(6, 16), SpreadAngle = Vector2.new(55, 55),
		Acceleration = Vector3.new(0, 5, 0), Drag = 1.4, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35),
	}), 24)
	local sleeve = holder(root, "ThunderSleeve", at + UP * 55, Vector3.new(6, 100, 6))
	burst(emitter(sleeve, {
		Texture = TEX.Smoke, Color = ColorSequence.new(CLOUD, ASH), LightInfluence = SMOKE_LIT, LightEmission = 0,
		Size = seq({ { 0, 4 }, { 1, 11 } }), Transparency = seq({ { 0, 0.7 }, { 0.2, 0.5 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180),
		Drag = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
	}), 18)
	burst(sparks(root, { Speed = NumberRange.new(45, 85), Lifetime = NumberRange.new(0.35, 0.7), SpreadAngle = Vector2.new(80, 80) }), 40)
	burst(emitter(root, {
		Texture = TEX.Spark, Color = ColorSequence.new(ASH, SCORCH), LightInfluence = 1, LightEmission = 0,
		Size = seq({ { 0, 0.8 }, { 1, 0.5 } }), Transparency = seq({ { 0, 0 }, { 0.8, 0 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(25, 45), SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, -90, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300),
	}), 30)
	-- the dust ring: emitters round the strike, each aimed outward along the stone
	for i = 0, 11 do
		local a = i * math.pi / 6 + random:NextNumber(-0.15, 0.15)
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local spot = Instance.new("Attachment")
		spot.Parent = root
		spot.WorldCFrame = CFrame.lookAt(at + UP * 0.8 + out * radius * 0.2, at + UP * 0.8 + out * radius)
		burst(dust(spot, scale * 1.3, { EmissionDirection = Enum.NormalId.Front, Speed = NumberRange.new(28, 46), Drag = 3.5,
			SpreadAngle = Vector2.new(18, 6), Acceleration = Vector3.new(0, 2, 0), Lifetime = NumberRange.new(1, 1.6),
			Color = ColorSequence.new(Color3.fromRGB(150, 152, 158), ASH), Transparency = seq({ { 0, 0.45 }, { 0.5, 0.65 }, { 1, 1 } }) }), 3)
	end
	-- the core: one glow particle, not a camera-facing beam, which Studio drew as a lit rectangle round the disc (11 Dec).
	-- Its life is one second, so the keys are seconds: it swells in over MinRamp (0.35 s), then fades over 0.6 s; the strike
	-- landing beside the camera lifted screen luminance 0.105 within 1/3 s at full strength from the first frame.
	burst(emitter(holder(root, "ThunderCore", at + UP * 1.5), {
		Texture = TEX.Glow, Color = ColorSequence.new(HOT), LightEmission = 1, Brightness = 2,
		Lifetime = NumberRange.new(1), Speed = NumberRange.new(0),
		Size = seq({ { 0, radius * 0.7 }, { 0.6, radius * 1.2 }, { 1, radius * 1.2 } }),
		Transparency = seq({ { 0, 1 }, { 0.18, 1 - Comfort.flash(0.15) }, { 0.35, 1 - Comfort.flash(0.5) },
			{ 0.6, 1 - Comfort.flash(0.28) }, { 0.95, 1 }, { 1, 1 } }),
	}), 1)
	local high = holder(root, "SkyLight", at + UP * 45)
	local sky = light(high, 60)
	return function(age: number)
		-- picked up from the mark's sky lamp at its peak, eased out with the floor light
		sky.Brightness = Comfort.flash(SKY_LIGHT * smooth(1 - age / 0.6))
	end
end

-- The volley's storm eye (creator 11 Dec: Skarn's effects must be "on par with the rising purple moon", video 10). What
-- that clip does, brought to the volley's 2.8 s: the world changes before anything lands (the court darkens and a deck
-- closes overhead through the lead); the centre is built of layers (a turning cloud wall, a pale churning core, rim arcs
-- drawn from two ends until they meet over Skarn); the ground answers (grit lifts toward it); a held breath before the
-- payoff (the core draws in over the last quarter second); one payoff (all seven bolts fall out of the eye); and a changed
-- world after (the eye collapses, rain sheets down, the light comes back slowly). Its colours, moon, cards and length are
-- not copied. The volley lands its first bolt on the target, then six round it, 32 and 56 out (BossAttackService).
-- Fitted to his clip (Wyrm chat, 11 Dec): he rears 0.25-1.0 s after the Telegraph (wings full at 1.0, about 40 studs up),
-- roars at 1.15 and the first bolt lands at 1.2. The eye opens with the rear, peaks with the wings, holds for the roar,
-- and sits 64 studs up, clear of his raised wings, as a sky event.
local EYE_HEIGHT, EYE_RADIUS, EYE_LEAD, EYE_HOLD, EYE_AFTER = 64, 72, 0.25, 0.2, 2.6
local VOLLEY = 6 * 0.24 -- first bolt to last (BossAttackCatalog DescendingThunder: Count 7, Interval 0.24)
local eye: { Centre: Vector3, First: number, Last: number }? = nil
local function stormEye(cue: Cue, at: Vector3, entity: Actor?, track: Track)
	local first = cue.Data.impact
	if type(first) ~= "number" then return end
	local last = first + VOLLEY
	local ends = last + EYE_AFTER
	-- leant toward Skarn so it hangs in the target's view, not above the back of their head
	local away = if entity and entity.Root then Vector3.new(entity.Root.Position.X - at.X, 0, entity.Root.Position.Z - at.Z) else Vector3.zero
	local lean = if away.Magnitude > 1 then away.Unit * math.min(away.Magnitude * 0.35, 30) else Vector3.zero
	local centre = at + lean + UP * EYE_HEIGHT
	local root = group(cue, "ThunderEye", centre, ends, track)
	if not root then return end
	local record = { Centre = centre, First = first, Last = last }
	eye = record
	root.Destroying:Connect(function() if eye == record then eye = nil end end)
	-- the wall: eight emitters round a ring that turns, their smoke locked to it so the whole mass wheels
	local spin = holder(root, "EyeSpin", centre)
	local spots, wall = {}, {}
	for i = 0, 7 do
		local spot = Instance.new("Attachment")
		spot.Parent = spin
		spots[i + 1] = spot
		wall[i + 1] = emitter(spot, {
			Texture = TEX.Smoke, Color = ColorSequence.new(Color3.fromRGB(78, 80, 88), CLOUD), LightInfluence = SMOKE_LIT, LightEmission = 0.08,
			LockedToPart = true, Size = seq({ { 0, 24 }, { 1, 42 } }), Transparency = seq({ { 0, 1 }, { 0.25, 0.2 }, { 0.75, 0.32 }, { 1, 1 } }),
			Lifetime = NumberRange.new(2.4, 3.2), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 30),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10), Drag = 1,
		})
	end
	-- the core: one glow particle driven every frame, and pale smoke churning inside it
	local core = emitter(holder(root, "EyeCore", centre - UP * 2), {
		Texture = TEX.Glow, Color = ColorSequence.new(IRON), LightEmission = 1, Brightness = 1.5,
		Lifetime = NumberRange.new(ends - cue.Time + 1), Speed = NumberRange.new(0), Transparency = NumberSequence.new(1),
	})
	burst(core, 1)
	local churn = emitter(spin, {
		Texture = TEX.Smoke, Color = ColorSequence.new(HOT, IRON), LightEmission = 0.55, LightInfluence = 0.2, LockedToPart = true,
		Size = seq({ { 0, 8 }, { 1, 20 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.5 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.6, 2.2), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 10),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
	})
	-- the rim: crackle strips drawn from behind the target round both sides until they meet over Skarn
	local arcs: { Strip } = {}
	for i = 1, 8 do
		arcs[i] = strip(root, "EyeArc", TEX.Bolt[1 + i % 3], HOT, { FaceCamera = false, Segments = 10, Brightness = 3, TextureSpeed = 1.2 })
	end
	local a0 = if lean.Magnitude > 0 then math.atan2(-lean.Z, -lean.X) else 0
	-- the ground answers: grit lifting off the court toward the eye through the build
	local lift = emitter(holder(root, "EyeGrit", at + UP * 0.5, Vector3.new(EYE_RADIUS * 1.2, 0.5, EYE_RADIUS * 1.2)), {
		Texture = TEX.Spark, Color = ColorSequence.new(ASH, SCORCH), LightInfluence = 1, LightEmission = 0,
		Size = seq({ { 0, 0.35 }, { 1, 0.2 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.1 }, { 0.8, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(15, 15),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 6, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
	})
	-- after: rain sheeting down out of the collapsing deck
	local rain = sparks(holder(root, "EyeRain", centre - UP * 4, Vector3.new(EYE_RADIUS * 1.6, 2, EYE_RADIUS * 1.6)), {
		Color = ColorSequence.new(IRON), LightEmission = 0.3, LightInfluence = 0.5, Size = seq({ { 0, 0.22 }, { 1, 0.22 } }),
		Transparency = seq({ { 0, 0.55 }, { 1, 0.8 } }), Speed = NumberRange.new(80, 95), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.zero, Drag = 0, Lifetime = NumberRange.new(0.5, 0.6),
	})
	local lamp = light(holder(root, "EyeLamp", centre - UP * 6), 80)
	local trove, grade
	if Screen and Kit then
		trove = Kit.trove()
		grade = Screen.grade(trove)
		Screen.settle(trove, grade, { Brightness = -0.1, Contrast = 0.12, Saturation = -0.35 }, math.max(0.4, first - EYE_HOLD - now()))
		root.Destroying:Connect(function() Kit.clean(trove) end)
	end
	-- the 1.6 s gather cut peaks 1.3-1.6 s in: started so the peak sits on the first bolt
	local gather = sound("Skarn_StormGather", centre)
	if gather then gather.TimePosition = math.max(0, 1.6 - (first - now())) end
	local turn, glow, before = 0, 0, now()
	local lifting, rolled = false, false
	animate(root, cue.Time, ends, function()
		local t = now()
		local dt = math.max(t - before, 0)
		before = t
		local build = smooth((t - cue.Time - EYE_LEAD) / math.max(first - EYE_HOLD - cue.Time - EYE_LEAD, 0.3))
		local held = if t < first then smooth((t - first + EYE_HOLD) / EYE_HOLD) else 0
		local after = smooth((t - last - 0.2) / 0.9)
		turn += dt * (0.12 + 0.35 * build + 0.7 * after)
		local r = EYE_RADIUS * (1 - 0.7 * after)
		spin.CFrame = CFrame.new(centre) * CFrame.Angles(0, turn, 0)
		for i, spot in spots do
			local a = (i - 1) * math.pi / 4
			spot.Position = Vector3.new(math.cos(a), 0, math.sin(a)) * EYE_RADIUS * 0.8
		end
		-- the wall thins where it hangs as the eye collapses (pulled inward, its smoke balled into a black mass, eye1 take)
		local thin = after
		for _, e in wall do
			e.Rate = if t < last then count(1 + 2 * build) else 0
			e.Transparency = seq({ { 0, 1 }, { 0.25, 0.2 + 0.8 * thin }, { 0.75, 0.32 + 0.68 * thin }, { 1, 1 } })
		end
		churn.Rate = if t < last + 0.2 then count(3 + 7 * build) else 0
		lift.Rate = if t < first then count(30 * build * (1 - held)) else 0
		rain.Rate = if t > last + 0.2 and after < 1 then count(260 * smooth((t - last - 0.2) / 0.4)) else 0
		-- the core grows through the build, draws in over the hold, burns through the volley and shrinks with the collapse;
		-- it follows its aim over MinRamp, so no step reaches the screen (photosensitivity)
		local aim = if t < first then (0.35 + 0.35 * build) * (1 - 0.5 * held) elseif t < last + 0.2 then 0.9 else 0.9 * (1 - after)
		glow += (aim - glow) * math.min(1, dt / RAMP)
		core.Size = NumberSequence.new(r * (0.25 + 0.2 * build) * (1 - 0.35 * held))
		core.Transparency = NumberSequence.new(1 - Comfort.flash(0.16 * glow))
		lamp.Brightness = Comfort.flash(0.9 * glow)
		local drawn = math.pi * build
		local o = if t < first then 0.75 * (1 - 0.4 * held) elseif t < last + 0.2 then 1 else 1 - after
		for side = 0, 1 do
			for k = 0, 3 do
				local s = arcs[side * 4 + k + 1]
				local part = math.clamp(drawn - k * math.pi / 4, 0, math.pi / 4)
				if part < 0.02 then
					opacity(s, 0)
				else
					flatArc(s, centre - UP * 3, r * 0.85, if side == 0 then a0 + k * math.pi / 4 else a0 - k * math.pi / 4 - part, part, 4.5)
					opacity(s, Comfort.flash(o * (0.4 + 0.6 * glow)))
				end
			end
		end
		if trove and grade and not lifting and t >= last + 0.3 then
			lifting = true
			Screen.settle(trove, grade, { Brightness = 0, Contrast = 0, Saturation = 0 }, 1.8)
		end
		if not rolled and t >= last + 0.15 then
			rolled = true
			sound("Skarn_ThunderRoll", centre)
		end
	end)
end

-- The hit: the drawn ring flashes white-hot and holds, partial shock arcs run out, chunky lit dust rolls off the stone,
-- sparks fly, light lands on the floor and his flank. Lightning (the volley and the dive) burns a branching scar into the
-- stone that glows, then cools to a dark scorch.
local function strike(cue: Cue, at: Vector3, forward: Vector3, radius: number, track: Track)
	local move = cue.Data.move
	local ends = cue.Time + (if move == "DescendingThunder" then 2.8 else 1.6)
	local root = group(cue, "WyrmImpact", at, ends, track)
	if not root then return end
	local arc = if move == "WingSweep" then math.rad(cue.Data.arc or 120) else 2 * math.pi
	local f = footprint(root, at, forward, radius, arc)
	local gust: ((number) -> ())? = nil
	local area = 0.5 * arc * radius * radius
	local shock = shockArcs(root, at, radius * 1.15, math.floor(at.X * 13 + at.Z * 3))
	local glow = light(root, strikeRange(radius))
	local box = footprintBox(root, at, forward, radius, arc)
	local scale = math.clamp(radius / 12, 0.8, 4)
	local clouds = dust(box, scale * 1.6, { Color = ColorSequence.new(Color3.fromRGB(138, 140, 146), Color3.fromRGB(96, 98, 104)),
		LightInfluence = SMOKE_LIT, LightEmission = 0, Speed = NumberRange.new(10, 24), SpreadAngle = Vector2.new(80, 80), Drag = 3,
		Lifetime = NumberRange.new(1.2, 2), Transparency = seq({ { 0, 0.35 }, { 0.6, 0.6 }, { 1, 1 } }) })
	local lightning = move == "DescendingThunder" or move == "Orbit"
	local burn, scar
	if lightning then
		local half = radius * 0.55
		burn = strip(root, "Burn", KIT .. "crack_decal_glow.png", HOT, { FaceCamera = false, Brightness = 3 })
		scar = strip(root, "Scar", KIT .. "crack_decal.png", SCORCH, { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
		local d = ray(forward, f.Random:NextNumber(0, 2 * math.pi))
		flat(burn, at + UP * 0.05 - d * half, at + UP * 0.05 + d * half, half * 2)
		flat(scar, at + UP * 0.04 - d * half, at + UP * 0.04 + d * half, half * 2)
	end
	if move == "WingSweep" then
		-- the gust: grit and dust driven out along his facing, with faint wind streaks
		clouds.EmissionDirection = Enum.NormalId.Front
		clouds.Speed, clouds.SpreadAngle = NumberRange.new(30, 55), Vector2.new(35, 10)
		burst(sparks(box, { Color = ColorSequence.new(IRON), LightEmission = 0.4, Size = seq({ { 0, 0.35 }, { 1, 0.1 } }),
			Transparency = seq({ { 0, 0.6 }, { 1, 1 } }), Speed = NumberRange.new(60, 90), SpreadAngle = Vector2.new(20, 5),
			EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.zero, Lifetime = NumberRange.new(0.3, 0.5) }), 40)
		sound("Skarn_SweepGust", at)
		local a0 = math.atan2(forward.Z, forward.X) - arc / 2
		local crescent = {}
		for i = 0, 1 do
			crescent[i + 1] = strip(root, "GustCrescent", TEX.Streak, IRON, { FaceCamera = false, Segments = 12, Brightness = 2.2,
				TextureMode = Enum.TextureMode.Stretch })
		end
		gust = function(age: number)
			local k = math.clamp(age / 0.45, 0, 1)
			local r = radius * (0.35 + 0.8 * (1 - (1 - k) ^ 2))
			for i, c in crescent do
				flatArc(c, at + UP * 0.3, r, a0 + arc * (i - 1) / 2, arc / 2, radius * 0.22 * (1 - 0.6 * k))
				opacity(c, Comfort.flash(0.85 * (1 - k * k)))
			end
		end
	elseif not lightning or move == "Orbit" then
		sound("Skarn_GroundImpact", at)
	end
	burst(clouds, math.clamp(area * 0.012, 10, 40))
	burst(sparks(root), if lightning then 26 else 14)
	-- the tail is a storm-charged blow too: its slam throws lightning over the stone (it read as dust alone, 11 Dec)
	local ground = if lightning or move == "AzureTail" then spray(root, at, radius * (if lightning then 1.4 else 0.9),
		math.floor(at.Z * 5 + at.X)) else nil
	local thunder = if move == "DescendingThunder" then thunderLayers(root, at, radius, f.Random) else nil
	-- the aftermath (orchestrator 11 Dec): pale ash and charge motes lifting slowly off the scar for two seconds
	local ash = if move == "DescendingThunder" then emitter(holder(root, "ThunderAsh", at + UP * 0.5, Vector3.new(radius * 0.8, 0.5, radius * 0.8)), {
		Texture = TEX.Glow, Color = ColorSequence.new(HOT, IRON), LightInfluence = 0, LightEmission = 1, Brightness = 1.5,
		Size = seq({ { 0, 0.7 }, { 1, 0.25 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.45 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(25, 25),
		Acceleration = Vector3.new(0, 1.5, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
	}) else nil
	local strikeBolt: Bolt? = nil
	if move == "DescendingThunder" and now() < cue.Time + 0.2 then
		-- out of the eye's underside, a third of the way from its centre toward the ring; the last bolt is the heaviest
		local e = eye
		local under = if e and Vector3.new(e.Centre.X - at.X, 0, e.Centre.Z - at.Z).Magnitude < 160 then e.Centre else nil
		local top = if under then Vector3.new(under.X + (at.X - under.X) * 0.35, under.Y - 4, under.Z + (at.Z - under.Z) * 0.35)
			else at + Vector3.new(5, 115, -3)
		-- the payoff is the first bolt, on the player's own spot, called by his roar; the circle round it carries the rhythm
		local heavy = e ~= nil and cue.Time <= e.First + 0.05
		strikeBolt = bolt(root, top, at, math.floor(at.X * 17 + at.Z * 13), if heavy then 4.6 else 3.2, if heavy then 0.34 else 0.24)
		sound("Skarn_BoltStrike", at)
	end
	animate(root, cue.Time, ends, function()
		local age = now() - cue.Time
		local hold = if age < 0.08 then 1 else math.max(0, 1 - (age - 0.08) / 0.4) -- the hold on the hit, then the fade
		drawFootprint(f, 1, 0, hold, area)
		f.Dust.Rate, f.Grit.Rate = 0, 0
		for _, e in f.Rim do e.Rate = 0 end
		shock(age)
		local slow = move == "DescendingThunder" -- its scar cools over two seconds, the others' over half of one
		if burn and scar then
			opacity(burn, Comfort.flash(0.55 * (if slow then smooth(1 - age / 2.2) * (0.45 + 0.55 * smooth(1 - age / 0.4)) else math.max(0, 1 - age / 0.5))))
			opacity(scar, 0.7 * math.min(1, age / 0.15) * math.max(0, 1 - math.max(age - (if slow then 1.8 else 0.6), 0) / 1))
		end
		if ash then ash.Rate = if age > 0.25 and age < 1.8 then count(16 * (1 - smooth((age - 0.25) / 1.6))) else 0 end
		-- the mark's lamp rose to this peak; easing down over 0.6 s, the volley's lights merge into one glow; the thunder's
		-- leaves a low glow on the scar that fades over two seconds
		glow.Brightness = if slow then Comfort.flash(THUNDER_LIGHT * math.max(smooth(1 - age / 0.6), 0.4 * smooth(1 - age / 2.6)))
			else Comfort.flash(STRIKE_LIGHT * smooth(1 - age / 0.6))
		if strikeBolt then drawBolt(strikeBolt, age) end
		if thunder then thunder(age) end
		if ground then ground(age) end
		if gust then gust(age) end
	end)
end

local function mouthOf(model: Model?): () -> Vector3?
	local muzzle = model and (model:FindFirstChild("Muzzle", true) or model:FindFirstChild("Jaw", true))
	return function()
		if not muzzle or not muzzle.Parent then return nil end
		if muzzle:IsA("Bone") then return muzzle.TransformedWorldCFrame.Position
		elseif muzzle:IsA("Attachment") then return muzzle.WorldPosition
		elseif muzzle:IsA("BasePart") then return muzzle.Position end
		return nil
	end
end

-- The breath: a white-hot stream in a crackling iron sheath and haze, from his jaw to where it meets the stone; there it
-- throws sparks, steam and grit, lays a scorch trail and lights the court. The lane under it shows where it bites.
local function breath(cue: Cue, at: Vector3, forward: Vector3, entity: Actor?, track: Track)
	local d = cue.Data
	local start, duration = d.start, d.duration
	local ends = start + duration
	local root = group(cue, "WyrmBreath", at, ends + 1.2, track)
	if not root then return end
	local arc, radius, halfWidth = math.rad(d.arc), d.radius, d.width
	local mouth = mouthOf(entity and entity.Model)
	local scorch = strip(root, "BreathScorch", "", SCORCH, { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
	local lane = strip(root, "BreathLane", TEX.Band, IRON, { FaceCamera = false, Brightness = 1.4 })
	local haze = strip(root, "BreathHaze", TEX.Band, IRON, { Brightness = 1.5 })
	local sheath = strip(root, "BreathSheath", TEX.Bolt[1], HOT, { Brightness = 2.5, Segments = 10,
		TextureMode = Enum.TextureMode.Wrap, TextureLength = 14, TextureSpeed = -4 })
	local core = strip(root, "BreathCore", TEX.Band, HOT, { Brightness = 4 })
	local jawGlow = strip(root, "BreathJaw", TEX.Glow, HOT, { Brightness = 3 })
	local tipPart = holder(root, "BreathTip", at, Vector3.new(6, 1, 6))
	local spray = sparks(tipPart, { SpreadAngle = Vector2.new(60, 60), Speed = NumberRange.new(25, 50) })
	local steam = dust(tipPart, 2, { Color = ColorSequence.new(IRON, ASH), Speed = NumberRange.new(6, 14), Lifetime = NumberRange.new(0.8, 1.4) })
	local trail = emitter(tipPart, { Texture = TEX.Smoke, Color = ColorSequence.new(SCORCH), LightInfluence = 1,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(0.05),
		Size = seq({ { 0, halfWidth * 0.9 }, { 1, halfWidth * 1.3 } }), Transparency = seq({ { 0, 0.4 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 1.8), Rotation = NumberRange.new(0, 360) })
	local tipLight = light(tipPart, 28)
	-- the stream's own smoke, driven out of the jaw along it: the beam alone read as a laser rod (side-by-side, 11 Dec)
	local jawPart = holder(root, "BreathMuzzle", at, Vector3.new(2, 2, 2))
	local plume = emitter(jawPart, { Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightEmission = 0.25, LightInfluence = 0.5,
		EmissionDirection = Enum.NormalId.Front, Size = seq({ { 0, 3 }, { 1, 14 } }), Transparency = seq({ { 0, 0.6 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(40, 70), SpreadAngle = Vector2.new(8, 8), Drag = 1.2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) })
	local roared = false
	local stream: Sound?, streamVolume = nil, 0
	animate(root, start, ends + 1.2, function()
		local age = now() - start
		if age >= 0 and not roared then
			roared = true
			stream = sound("Skarn_BreathStream", at)
			streamVolume = if stream then stream.Volume else 0
		end
		local t = math.clamp(age / duration, 0, 1)
		local reach = math.clamp(age / 0.12, 0, 1) -- the stream shoots out to the stone, then holds
		local o = if age < 0 then 0 elseif age < duration then 1 else math.max(0, 1 - (age - duration) / 0.25)
		local direction = ray(forward, arc * (t - 0.5))
		local tip = at + direction * radius
		local jaw = mouth() or (Vector3.new(at.X, d.oy, at.Z) + direction * 8)
		local reached = jaw:Lerp(tip, reach)
		flat(scorch, at, tip, halfWidth * 1.6)
		flat(lane, at + UP * 0.04, tip + UP * 0.04, halfWidth * 2)
		opacity(scorch, 0.45 * o)
		opacity(lane, 0.35 * o)
		span(haze, jaw, reached, 6, 13)
		span(sheath, jaw, reached, 2.5, 6)
		span(core, jaw, reached, 1.4, 2.4)
		facing(jawGlow, jaw, 3.5)
		opacity(haze, Comfort.flash(0.3 * o))
		opacity(sheath, Comfort.flash(0.75 * o))
		opacity(core, Comfort.flash(o))
		opacity(jawGlow, Comfort.flash(0.8 * o))
		tipPart.Position = tip
		jawPart.CFrame = CFrame.lookAt(jaw, tip)
		local on = o > 0 and reach >= 1 and age < duration
		spray.Rate = if on then count(70) else 0
		steam.Rate = if on then count(24) else 0
		trail.Rate = if on then count(18) else 0
		plume.Rate = if on then count(30) else 0
		tipLight.Brightness = Comfort.flash(2.6 * o)
		if stream and age > 3.1 then -- the take runs 3.4 s; it is cut at 3.2 s with a 0.1 s fade
			if age >= 3.2 then stream:Stop(); stream = nil else stream.Volume = streamVolume * (3.2 - age) / 0.1 end
		end
	end)
end

-- row 19: the mouth fills with white-hot light for the last BREATH_GLOW before the breath, keyed to the impact on the
-- server clock (a late tell shortens the rear-back, never this). Sparks and grit are drawn into the jaw as it builds.
local function mouthGlow(cue: Cue, entity: Actor?, track: Track)
	local ends = cue.Data.impact
	local model = entity and entity.Model
	if type(ends) ~= "number" or not model then return end
	local mouth = mouthOf(model)
	local at = mouth() or (entity and entity.Root and entity.Root.Position)
	if not at then return end
	local root = group(cue, "WyrmBreathGlow", at, ends, track)
	if not root then return end
	local glow = strip(root, "GlowCore", TEX.Glow, HOT, { Brightness = 3 })
	local halo = strip(root, "GlowHalo", TEX.Glow, IRON, { Brightness = 1.5 })
	local arcs: { Strip } = {}
	for i = 1, 3 do arcs[i] = strip(root, "GlowArc", TEX.Bolt[i], HOT, { Brightness = 2.5 }) end
	local well = holder(root, "Inhale", at, Vector3.one * 16)
	local inward = { Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Acceleration = Vector3.zero, SpreadAngle = Vector2.zero }
	local inhale = sparks(well, inward)
	inhale.Speed, inhale.Lifetime, inhale.Size = NumberRange.new(18, 26), NumberRange.new(0.35, 0.45), seq({ { 0, 0.12 }, { 1, 0.35 } })
	local grit = dust(well, 0.5, inward)
	grit.Speed, grit.Lifetime = NumberRange.new(16, 22), NumberRange.new(0.4, 0.5)
	local lamp = light(well, 6)
	local random = Random.new(math.floor(ends * 1000) % 100000)
	local reach: { Vector3 } = {}
	local cuts: { number } = {}
	animate(root, ends - BREATH_GLOW, ends, function(t)
		local p = mouth() or root.Position
		well.Position = p
		facing(glow, p, 0.6 + 3.2 * t)
		facing(halo, p, 1.5 + 6 * t)
		opacity(glow, Comfort.flash(0.95 * t))
		opacity(halo, Comfort.flash(0.45 * t))
		-- short arcs crackle round the jaw, each re-struck once per RECUT (staggered), more of them as it fills
		for i, s in arcs do
			local cut = math.floor(now() / RECUT + i / #arcs)
			if reach[i] == nil or cuts[i] ~= cut then
				cuts[i] = cut
				reach[i] = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)).Unit * (2 + 3 * t)
			end
			span(s, p, p + reach[i], 0.6 + 0.5 * t)
			opacity(s, Comfort.flash(if i <= 1 + math.floor(t * 2.99) then 0.85 * t else 0))
		end
		inhale.Rate = if t > 0 then count(10 + 40 * t) else 0
		grit.Rate = if t > 0 then count(16 * t) else 0
		lamp.Brightness, lamp.Range = Comfort.flash(2.2 * t), 6 + 16 * t
	end)
end

-- A burst of rain-dark cloud (the arrival and the departure).
local function stormCloud(root: Part, n: number)
	root.Size = Vector3.new(14, 10, 14)
	burst(emitter(root, {
		Texture = TEX.Smoke, Color = ColorSequence.new(CLOUD, ASH), LightInfluence = 0.5, LightEmission = 0.05,
		Size = seq({ { 0, 5 }, { 1, 16 } }), Transparency = seq({ { 0, 0.85 }, { 0.3, 0.4 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(14, 24), SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(2, 12, 0), Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
	}), n)
end

-- row 16: a storm gathers over the warned re-entry point from the warn cue until he drops out of it: a thickening
-- rain-dark cloud lit from inside, arcs in its belly, and rain driving down onto the mark.
local function gatheringStorm(cue: Cue, at: Vector3, track: Track)
	local ends = cue.Data.impact
	if type(ends) ~= "number" then return end
	local sky = at + Vector3.new(0, tonumber(cue.Data.height) or 52, 0)
	local root = group(cue, "WyrmStormTell", sky, ends, track)
	if not root then return end
	root.Size = Vector3.new(30, 6, 30)
	local cloud = emitter(root, {
		Texture = TEX.Smoke, Color = ColorSequence.new(CLOUD, Color3.fromRGB(30, 31, 35)), LightInfluence = 0.7,
		Size = seq({ { 0, 12 }, { 1, 30 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.3 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.8, 2.6), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(80, 20),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
	})
	-- the dark cloud alone vanished against a night sky (side-by-side, 11 Dec): a pale, self-lit core inside it reads as
	-- the storm's belly catching the lightning, and gives the mass an edge
	local lit = emitter(root, {
		Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightEmission = 0.35, LightInfluence = 0.3,
		Size = seq({ { 0, 8 }, { 1, 20 } }), Transparency = seq({ { 0, 1 }, { 0.3, 0.72 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2), Speed = NumberRange.new(1, 2), SpreadAngle = Vector2.new(60, 15),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
	})
	local rain = sparks(root, { Color = ColorSequence.new(IRON), LightEmission = 0.3, LightInfluence = 0.5,
		Size = seq({ { 0, 0.22 }, { 1, 0.22 } }), Transparency = seq({ { 0, 0.55 }, { 1, 0.8 } }), Speed = NumberRange.new(75, 90),
		EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.zero, Drag = 0,
		Lifetime = NumberRange.new(0.55, 0.65) })
	local belly = light(root, 45)
	local inner: { Strip } = {}
	for i = 1, 2 do inner[i] = strip(root, "CloudArc", TEX.Bolt[i + 1], HOT, { Brightness = 2 }) end
	local random = Random.new(math.floor(sky.X * 7 + sky.Z * 3))
	-- the 1.6 s cut (Skarn_StormGather_short_pick) peaks 1.3-1.6 s in: it starts with the tell, and a cue that arrives late
	-- skips the same amount of its head so the peak still sits on the arrival
	local gather = sound("Skarn_StormGather", at)
	if gather then gather.TimePosition = math.max(0, 1.6 - (ends - now())) end
	local cut, placed = -1, false
	animate(root, cue.Time, ends, function(t)
		cloud.Rate = count(6 + 24 * t)
		lit.Rate = count(3 + 12 * t)
		rain.Rate = count(140 * math.clamp((t - 0.25) / 0.5, 0, 1))
		-- a slow swell, then one soft glow in the cloud's belly over its last half (eased, never a pulse train)
		local pulse = smooth((t - 0.5) / 0.3) * smooth((1 - t) / 0.12)
		belly.Brightness = Comfort.flash(0.4 * t + 1.1 * pulse)
		local now_cut = math.floor(now() / RECUT)
		if now_cut ~= cut or not placed then
			cut, placed = now_cut, true
			for _, s in inner do
				local a = sky + Vector3.new(random:NextNumber(-10, 10), random:NextNumber(-2, 2), random:NextNumber(-10, 10))
				span(s, a, a + Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-3, 1), random:NextNumber(-9, 9)), 1.4)
			end
		end
		for _, s in inner do opacity(s, Comfort.flash(0.8 * math.max(pulse, 0.5 * smooth((t - 0.3) / 0.3)) * math.sin(math.pi * (now() / RECUT - cut)))) end
	end)
end

-- The swipe (creator video 09, sections 2 and 3): the tip and an inner point at 0.3 of the way out from the bone before
-- it are sampled at 30 Hz, and each pair of samples spans two flat Beams: an iron-grey streak band over the whole band
-- and a white-hot core on the tip-side 35%. Alpha is 0 at the start of the sweep and full at the tip (the start fade), so
-- the bright front rides with the tail; after the sweep the front runs off the end and eats the arc. A short crackle
-- rides the tip edge, and a glint flashes at the tip two frames before the sweep.
local SWIPE_HZ, SWIPE_MAX, SWIPE_EAT = 30, 26, 0.22
local function swipe(cue: Cue, entity: Actor?, track: Track)
	local tips = SWIPE[cue.Data.move]
	local ends = cue.Data.impact
	local model = entity and entity.Model
	if not tips or type(ends) ~= "number" or not model then return end
	local tail = cue.Data.move == "AzureTail"
	local from, to = ends - (if tail then 0.15 else 0.28), ends + (if tail then 0.75 else 0.35)
	local found: { { Bone } } = {}
	for _, names in tips do
		local tip, inner = model:FindFirstChild(names[1], true), model:FindFirstChild(names[2], true)
		if tip and inner and tip:IsA("Bone") and inner:IsA("Bone") then table.insert(found, { tip, inner }) end
	end
	if #found == 0 then return end
	local root = group(cue, "WyrmSwipe", found[1][1].TransformedWorldCFrame.Position, to + SWIPE_EAT + 0.3, track)
	if not root then return end
	type Sample = { T: Vector3, I: Vector3 }
	type Ribbon = { Bones: { Bone }, Samples: { Sample }, Glow: { Attachment }, Core: { Attachment }, Bands: { Beam },
		Cores: { Beam }, A: Attachment, B: Attachment, Crackle: Trail, Charge: ParticleEmitter, Grit: ParticleEmitter, Glint: ParticleEmitter }
	local ribbons: { Ribbon } = {}
	local function beam(a0: Attachment, a1: Attachment, texture: string, color: Color3, brightness: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Texture, b.Color, b.Brightness = texture, ColorSequence.new(color), brightness
		b.FaceCamera, b.LightEmission, b.LightInfluence, b.Segments = false, 1, 0, 1
		b.Transparency = NumberSequence.new(1)
		b.Parent = root
		return b
	end
	for _, bones in found do
		local r = { Bones = bones, Samples = {}, Glow = {}, Core = {}, Bands = {}, Cores = {} } :: any
		for i = 1, SWIPE_MAX do
			for _, list in { r.Glow, r.Core } do
				local at = Instance.new("Attachment")
				at.Parent = root
				list[i] = at
			end
			if i > 1 then
				local band = beam(r.Glow[i - 1], r.Glow[i], TEX.Streak, IRON, 2.2)
				band.TextureMode, band.TextureSpeed = Enum.TextureMode.Wrap, 1.5
				r.Bands[i - 1] = band
				r.Cores[i - 1] = beam(r.Core[i - 1], r.Core[i], TEX.Band, HOT, 3)
			end
		end
		r.A, r.B = Instance.new("Attachment"), Instance.new("Attachment")
		r.A.Parent, r.B.Parent = root, root
		local crackle = Instance.new("Trail")
		crackle.Attachment0, crackle.Attachment1 = r.A, r.B
		crackle.Texture, crackle.TextureMode, crackle.TextureLength = TEX.Bolt[1], Enum.TextureMode.Wrap, 9
		crackle.Lifetime, crackle.MinLength, crackle.Color = 0.14, 0.05, ColorSequence.new(HOT)
		crackle.Transparency = seq({ { 0, 1 - Comfort.flash(0.8) }, { 1, 1 } })
		crackle.LightEmission, crackle.LightInfluence, crackle.FaceCamera, crackle.Enabled = 1, 0, true, false
		crackle.Parent = root
		r.Crackle = crackle
		r.Charge = sparks(r.A, { Speed = NumberRange.new(6, 14), Size = seq({ { 0, 0.3 }, { 1, 0.1 } }), Lifetime = NumberRange.new(0.15, 0.3) })
		r.Grit = dust(r.A, 0.7, { Speed = NumberRange.new(4, 9) })
		r.Glint = emitter(r.A, { Texture = TEX.Glow, Color = ColorSequence.new(HOT), LightEmission = 1, Brightness = 3,
			Size = seq({ { 0, 2 }, { 0.5, 7 }, { 1, 0 } }), Lifetime = NumberRange.new(2 / 30), Speed = NumberRange.new(0), Rate = 0 })
		table.insert(ribbons, r)
	end
	-- the take's snap is 0.92 s in: starting it 0.13 s after the tell lands the snap on 1.05 s
	if tail then task.delay(math.max(cue.Time + 0.13 - now(), 0), sound, "Skarn_TailCrackle", root.Position) end
	local glinted, lastSample = false, -math.huge
	animate(root, cue.Time, to + SWIPE_EAT + 0.3, function()
		local t = now()
		local drawing = t >= from and t < to
		local sample = drawing and t - lastSample >= 1 / SWIPE_HZ
		if sample then lastSample = t end
		-- the front: at the tip while sweeping, then running off the end so the start fade eats the arc
		local eat = math.clamp((t - to) / SWIPE_EAT, 0, 1)
		local head, o = 1 + 0.55 * eat, Comfort.flash(1 - eat * eat)
		local function alpha(u: number): number
			local k = math.clamp((u - (head - 0.55)) / 0.55, 0, 1)
			return k * k * (3 - 2 * k)
		end
		for _, r in ribbons do
			local tip = r.Bones[1].TransformedWorldCFrame.Position
			local base = r.Bones[2].TransformedWorldCFrame.Position
			r.A.WorldPosition, r.B.WorldPosition = tip, tip:Lerp(base, 0.12)
			r.Crackle.Enabled = drawing
			if not glinted and t >= from - 2 / 30 then
				glinted = true
				burst(r.Glint, 1)
			end
			if sample then
				table.insert(r.Samples, { T = tip, I = tip:Lerp(base, 0.7) })
				if #r.Samples > SWIPE_MAX then table.remove(r.Samples, 1) end
			end
			local n = #r.Samples
			for i = 1, n do
				local s = r.Samples[i]
				local prev, nxt = r.Samples[math.max(i - 1, 1)], r.Samples[math.min(i + 1, n)]
				local along = nxt.T - prev.T
				local blade = s.T - s.I
				local width = blade.Magnitude
				if along.Magnitude > 1e-3 and width > 1e-3 then
					local x = along.Unit
					local y = blade - x * blade:Dot(x)
					y = if y.Magnitude > 1e-3 then y.Unit else x:Cross(UP).Unit
					r.Glow[i].WorldCFrame = CFrame.fromMatrix(s.I + blade * 0.5, x, y)
					r.Core[i].WorldCFrame = CFrame.fromMatrix(s.I + blade * 0.88, x, y)
				end
				if i > 1 then
					local u0, u1 = (i - 2) / (n - 1), (i - 1) / (n - 1)
					local band, core = r.Bands[i - 1], r.Cores[i - 1]
					local w0, w1 = (r.Samples[i - 1].T - r.Samples[i - 1].I).Magnitude, width
					band.Width0, band.Width1, core.Width0, core.Width1 = w0, w1, w0 * 0.2, w1 * 0.2
					band.TextureLength = math.max(along.Magnitude * 1.5, 1)
					band.Transparency = NumberSequence.new(1 - 0.8 * o * alpha(u0), 1 - 0.8 * o * alpha(u1))
					core.Transparency = NumberSequence.new(1 - 0.75 * o * alpha(u0) ^ 2, 1 - 0.75 * o * alpha(u1) ^ 2)
				end
			end
			for i = math.max(n, 1), SWIPE_MAX - 1 do
				r.Bands[i].Transparency, r.Cores[i].Transparency = NumberSequence.new(1), NumberSequence.new(1)
			end
			local build = if tail then math.clamp((t - (ends - 0.9)) / 0.9, 0, 1) else 0
			r.Charge.Rate = if drawing then count(60) elseif t < from then count(50 * build) else 0
			r.Grit.Rate = if drawing then count(30) else 0
		end
	end)
end

function WyrmEffects.teleport(cue: Cue, origin: Vector3, entity: Actor?, trackArea: Track, hazardAreas: Areas)
	local d = cue.Data
	local at = origin + FLOOR_LIFT
	if d.stage == "warn" then
		mark(cue, at, Vector3.zAxis, 14, 2 * math.pi, trackArea)
		gatheringStorm(cue, at, trackArea)
	elseif d.stage == "arrive" then
		for owned, owner in hazardAreas do
			if owner == cue.Source and owned.Name == "WyrmDeparture" then owned:Destroy() end
		end
		-- he drops out of the storm as lightning: one bolt, a ring and grit off the stone, the cloud tearing open
		local root = group(cue, "WyrmArrival", at, cue.Time + 1.4, trackArea)
		if not root then return end
		stormCloud(holder(root, "ArrivalCloud", at + Vector3.new(0, 52, 0)), 24)
		local landing = bolt(root, at + Vector3.new(3, 52, -4), at, math.floor(at.Z), 4, 0.26)
		local ring = shockArcs(root, at, 18, math.floor(at.Z))
		local ground = spray(root, at, 22, math.floor(at.X))
		local glow = light(root, strikeRange(14)) -- the warning mark's lamp (r14) rose to this
		burst(dust(holder(root, "ArrivalDust", at, Vector3.new(20, 0.4, 20)), 2,
			{ Speed = NumberRange.new(12, 26), SpreadAngle = Vector2.new(80, 80), Drag = 3 }), 40)
		burst(sparks(root), 24)
		animate(root, cue.Time, cue.Time + 1.4, function()
			local age = now() - cue.Time
			drawBolt(landing, age)
			ring(age)
			ground(age)
			glow.Brightness = Comfort.flash(STRIKE_LIGHT * smooth(1 - age / 0.6))
		end)
	elseif d.stage == "depart" then
		local from = Vector3.new(origin.X, d.oy, origin.Z)
		local root = group(cue, "WyrmDeparture", from, d.impact, trackArea)
		if not root then return end
		stormCloud(root, 24)
		local crackle = sparks(root, { Speed = NumberRange.new(8, 18), Lifetime = NumberRange.new(0.15, 0.3) })
		local model = entity and entity.Model
		if not model then return end
		local opacity0: { [BasePart]: number } = {}
		local function capture(item: Instance)
			if item:IsA("BasePart") and opacity0[item] == nil then opacity0[item] = item.LocalTransparencyModifier end
		end
		for _, item in model:GetDescendants() do capture(item) end
		local added = model.DescendantAdded:Connect(capture)
		root.Destroying:Connect(function() -- Destroying fires once
			added:Disconnect()
			for p, before in opacity0 do if p.Parent then p.LocalTransparencyModifier = before end end
		end)
		-- he crackles as he fades; the last of him leaves as a bolt up into the storm
		local exit: Bolt? = nil
		local exitAt = 0
		animate(root, cue.Time, d.impact, function(t)
			local fade = math.clamp((d.impact - cue.Time) * t / d.duration, 0, 1)
			local actorRoot = entity and entity.Root
			if actorRoot and actorRoot.Parent then root.Position = actorRoot.Position end
			for p, before in opacity0 do
				if p.Parent then p.LocalTransparencyModifier = math.max(before, fade) end
			end
			crackle.Rate = count(20 + 60 * fade)
			if fade >= 0.92 and not exit then
				exitAt = now()
				exit = bolt(root, root.Position, root.Position + Vector3.new(-3, 70, 4), math.floor(root.Position.X), 3, 0.22)
			end
			if exit then drawBolt(exit, now() - exitAt) end
		end)
	end
end

function WyrmEffects.cue(cue: Cue, origin: Vector3, entity: Actor?, _targetRoot: BasePart?, trackArea: Track, hazardAreas: Areas)
	if cue.Kind == "BossTeleport" then
		WyrmEffects.teleport(cue, origin, entity, trackArea, hazardAreas)
		return
	end
	local d = cue.Data
	local at = origin + FLOOR_LIFT
	local forward = Vector3.new(d.fx, 0, d.fz)
	if d.stage == "mark" or d.stage == "dive" then
		mark(cue, at, forward, d.radius, math.rad(d.arc or 360), trackArea)
		if cue.Kind == "Telegraph" and d.move == "DescendingThunder" then stormEye(cue, at, entity, trackArea) end
		if cue.Kind == "Telegraph" and d.move == "HeavenlyBreathRun" then mouthGlow(cue, entity, trackArea) end
		if cue.Kind == "Telegraph" and SWIPE[d.move] then swipe(cue, entity, trackArea) end
	elseif d.stage == "strike" then
		strike(cue, at, forward, d.radius, trackArea)
	elseif d.stage == "sweep" then
		breath(cue, at, forward, entity, trackArea)
	end
end

return WyrmEffects
