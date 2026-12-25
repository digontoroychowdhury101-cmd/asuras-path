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
local Weather = sibling("SkarnWeather") -- what only the storm draws, while his model carries AsuraStorm
-- In the storm there is one rain, WeatherController's: none of the old effects brings its own.
local function raining(entity: any): boolean return entity ~= nil and entity.Model ~= nil and entity.Model:GetAttribute("AsuraStorm") == true end

local WyrmEffects = {}
local HOT = Color3.fromRGB(252, 252, 252) -- white-hot core: neutral, the night sky already cools it (film E, agy 15 Dec)
local IRON = Color3.fromRGB(168, 168, 170) -- iron-grey arcs and glow
local ASH = Color3.fromRGB(92, 95, 102) -- grit and dust off the stone
local CLOUD = Color3.fromRGB(46, 48, 54) -- rain-dark cloud
local SCORCH = Color3.fromRGB(14, 15, 17)
-- The kit (work/vfx-kit/textures), uploaded on the creator's yes (18 Dec). Smoke and the ring are Roblox's own.
local TEX = {
	-- Beam and Trail strips map an image's rows along their length (Studio check 10 Dec, work/styl-vfx/
	-- beam_texture_axis_check.jpg), so the strip textures are the kit's horizontal strips turned 90 degrees (_t).
	Bolt = { "rbxassetid://83634330863858", "rbxassetid://123627333531333", "rbxassetid://115877516403394" }, -- lightning_a/b/c_t
	Band = "rbxassetid://139546609674187", -- soft_band_t
	Glow = "rbxassetid://86438915917473", -- glow_disc
	Spark = "rbxassetid://101037897911108", -- spark_streak
	Streak = "rbxassetid://72864526467906", -- streak_tile_t: tileable crop of slash_strip, turned
	Crack = "rbxassetid://127976703967127", -- crack_decal
	CrackGlow = "rbxassetid://131825078404642", -- crack_decal_glow
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
}
-- Fetched ahead: a strip whose picture has not arrived draws as a flat square. In Skarn's films (23 and 24 Dec) the first dive's burn
-- and scar were bare boards for half a second; the second dive, with the pictures loaded, was clean from its first frame.
local PICTURES: { string } = {}
for _, id in TEX :: any do if type(id) == "table" then for _, one in id do table.insert(PICTURES, one) end else table.insert(PICTURES, id) end end
local SOUNDS = { "Skarn_BoltStrike", "Skarn_BreathStream", "Skarn_EyeDrone", "Skarn_EyeFall", "Skarn_EyeOpen", "Skarn_GroundImpact", "Skarn_MarkCrackle",
	"Skarn_StormGather", "Skarn_SweepGust", "Skarn_TailCrackle", "Skarn_ThunderRoll" }
if task then -- absent in the offline suites
	task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(PICTURES :: any) end) end)
	if Audio then Audio.preload(SOUNDS) end
end

local FLOOR_LIFT = Vector3.new(0, 1.18, 0)
local UP = Vector3.yAxis
local REACH = 760
-- TIMING_CONTRACT 5.6 (Combat Systems, 8 Dec), from the Placidusax study rows 18-19: each thunder ring shows 1.2 s before
-- its own bolt; the breath's mouth glows for the last 0.8 s (CreatureMotion.BreathGlow drives the jaw on the same count).
-- Photosensitivity (EffectsPreference, tools/test_photosensitivity.luau D): an arc may re-cut (jump or swap texture) at
-- most once per MinRecut, never flickers, and lights ease rather than step. Live crackle comes from scrolling textures.
local RECUT = Comfort.MinRecut or 0.35
local RAMP = Comfort.MinRamp or 0.35
local TORN_LIGHT = 1.2 -- the new looks' floor light: STRIKE_LIGHT's rise alone lifted the offline screen past the flash cap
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

local function sound(key: string, at: Vector3, volume: number?): Sound?
	return if Audio then Audio.at(key, at, volume) else nil
end
-- A sound out of the storm's eye, which hangs about 157 studs from the court: past the 120 at which every other sound has died.
-- It carries at full strength across the whole court, still from the eye's side.
local function skySound(key: string, at: Vector3, volume: number?): Sound?
	local s = sound(key, at, volume)
	if s then s.RollOffMinDistance, s.RollOffMaxDistance = 250, REACH end
	return s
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
	-- the scorch as a pale tiled square (the 11 Dec Thunder takes). Speed 0: by default it also slides one length a second, seam and all.
	beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0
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

-- A circular arc round `at` in the plane of `u` and `v`, from angle a0 through `sweep` (at most a quarter turn); its width
-- lies in that plane.
local function discArc(s: Strip, at: Vector3, u: Vector3, v: Vector3, radius: number, a0: number, sweep: number, w: number)
	local function point(a: number): CFrame
		local radial = u * math.cos(a) + v * math.sin(a)
		return CFrame.fromMatrix(at + radial * radius, v * math.cos(a) - u * math.sin(a), radial)
	end
	s.A.WorldCFrame, s.B.WorldCFrame = point(a0), point(a0 + sweep)
	local handle = radius * 4 / 3 * math.tan(sweep / 4)
	s.Beam.CurveSize0, s.Beam.CurveSize1 = handle, handle
	s.Beam.Width0, s.Beam.Width1 = w, w
end
-- The same arc lying flat on the floor.
local function flatArc(s: Strip, at: Vector3, radius: number, a0: number, sweep: number, w: number)
	discArc(s, at, Vector3.xAxis, Vector3.zAxis, radius, a0, sweep, w)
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
local function bolt(root: Part, top: Vector3, ground: Vector3, seed: number, width: number, life: number, splits: { number }?): Bolt
	local random = Random.new(seed)
	-- each leg stretches one whole zigzag texture (192x1024, about 5:1), so a leg wants about four widths of length: shorter
	-- legs squash the zigzag into slabs (the 52-stud arrival, films F to H; texture sheet 16 Dec)
	local legs = math.clamp(math.floor((top - ground).Magnitude / (width * 4) + 0.5), 3, 16)
	local points = { top }
	for i = 1, legs - 1 do
		local base = top:Lerp(ground, i / legs)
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
	for _, k in splits or { 0.25, 0.5, 0.75 } do
		local i = 1 + math.floor(k * legs + 0.5)
		local out = Vector3.new(random:NextNumber(-1, 1), -0.8, random:NextNumber(-1, 1)).Unit
		-- forks grow with the bolt: at 12-20 studs the 7-wide arrival's forks were twigs (agy, film J)
		local tip = points[i] + out * random:NextNumber(math.max(12, width * 2.5), math.max(20, width * 4))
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
	-- the rim's glow: soft motes along the edge, so it breathes and never reads as a solid ring. Film D (agy, 13 Dec): small
	-- evenly spaced motes read as beads on a vector ring; fewer, far larger and fainter, at uneven spacing, they blur to haze
	local motes = math.clamp(math.floor(radius * arc / 14), 5, 12)
	for i = 0, motes - 1 do
		local a = a0 + arc * (i + 0.5 + (f.Random:NextNumber() - 0.5) * 0.7) / motes
		local spot = Instance.new("Attachment")
		spot.Parent = root
		spot.WorldPosition = f.At + Vector3.new(math.cos(a), 0, math.sin(a)) * radius
		table.insert(f.Rim, emitter(spot, {
			Texture = TEX.Glow, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Brightness = 1.5,
			Size = seq({ { 0, line * 14 }, { 1, line * 26 } }), Transparency = seq({ { 0, 1 }, { 0.35, 0.9 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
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

-- The new warnings (GroundWarning, behind AsuraNewWarnings): torn ground in place of the drawn circle and pie sides. His
-- thunder keeps its own look, which the creator has judged.
local Torn = sibling("GroundWarning")
local function torn(move: any): any
	return if Torn and Torn.on("AzureWyrm") and move ~= "DescendingThunder" then Torn else nil
end
local function bare(f: Footprint)
	for _, list in { f.Dim, f.Draw, f.Sides } do
		for _, s in list do s.Beam:Destroy() end
		table.clear(list)
	end
	for _, e in f.Rim do e:Destroy() end
	table.clear(f.Rim)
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

-- The storm's breath passes over whoever stands within `safe` studs of the ground under him, so nothing of its warning is left there.
local function hollow(laid: Part, at: Vector3, safe: number)
	for _, spot in laid:GetChildren() do
		if not spot:IsA("Attachment") then continue end
		local patch, reach = spot:FindFirstChildOfClass("ParticleEmitter"), 1
		if patch then reach = patch.Size.Keypoints[#patch.Size.Keypoints].Value * 0.4 end -- a soft patch is seen this far from its middle
		if ((spot.WorldPosition - at) * Vector3.new(1, 0, 1)).Magnitude < safe + reach then spot:Destroy() end
	end
	for _, strip in laid:GetChildren() do -- a strip that has lost an end goes with it
		if not strip:IsA("Beam") then continue end
		local a, b = strip.Attachment0, strip.Attachment1
		if not (a and a.Parent and b and b.Parent) then strip:Destroy() end
	end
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
	local safe, laid = tonumber(cue.Data.safe), nil :: Part?
	local ground = torn(cue.Data.move) or (if safe then Torn else nil)
	if ground then
		bare(f)
		ground.patch(at - FLOOR_LIFT, forward, radius, arc, "Thunder", ends, function(p: Part) laid = p; track(p, cue.Source) end, cue.Data.move == "Orbit")
	end
	-- the volley's seven rings at full white read as hard outlines beside ref05 (orchestrator 11 Dec): softer, the tell leads
	-- feathered bands (agy, Codex 11 Dec): three times as wide and dimmer, so the band's soft falloff reads, not a line
	-- pass 2 (orchestrator, 11 Dec): flat white circles are not effects. Same footprint and timing, in the eye's language:
	-- the drawn edge is iron-grey crackle crawling round the rim, and the "where" line is a soft scorch the eye's light shows.
	if thunder then
		-- pass 3 (agy, 12 Dec 22:0x): the bolt-textured edge still read as a crisp vector ring on film. The drawn edge is now
		-- a feathered band of light on the stone (the glow texture's falloff, six times as wide, dimmer); the crackle stays
		-- in the crawling arcs (f.Arcs), so the "when" still burns in without a hard line.
		for _, s in f.Draw do
			s.Beam.Texture, s.Beam.TextureMode = TEX.Glow, Enum.TextureMode.Stretch
			s.Beam.Color, s.Beam.Brightness = ColorSequence.new(HOT, IRON), 1.2
			s.Beam.Width0, s.Beam.Width1 = s.Beam.Width0 * 6, s.Beam.Width1 * 6
		end
		for _, s in f.Dim do
			s.Beam.Color, s.Beam.Brightness = ColorSequence.new(SCORCH), 1
			s.Beam.Width0, s.Beam.Width1 = s.Beam.Width0 * 5, s.Beam.Width1 * 5
		end
	end
	local area = 0.5 * arc * radius * radius
	-- the floor light rises over the last MinRamp into the strike's (the breath has no strike: no lamp)
	local lamp = if cue.Data.move ~= "HeavenlyBreathRun" then light(root, strikeRange(radius)) else nil
	local power = if cue.Data.move == "DescendingThunder" then THUNDER_LIGHT elseif ground then TORN_LIGHT else STRIKE_LIGHT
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
		if laid and safe then hollow(laid, at, safe) end -- every frame: it goes on laying ground round a player who runs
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
-- `frayed` (the new looks): torn strokes that die away at both ends, not lines with cut ones.
local function shockArcs(root: Part, at: Vector3, radius: number, seed: number, frayed: boolean?): (number) -> ()
	local random = Random.new(seed)
	local arcs = {}
	for i = 1, 3 do
		table.insert(arcs, { S = strip(root, "ShockArc", if frayed then TEX.Streak else TEX.Band, HOT, { FaceCamera = false, Segments = 10, Brightness = 3 }),
			A = random:NextNumber(0, 2 * math.pi), Sweep = math.rad(random:NextNumber(60, 88)), Lag = (i - 1) * 0.08,
			Reach = if frayed then ({ 0.95, 0.6, 0.78 })[i] else 1, Wide = if frayed then radius * ({ 0.17, 0.08, 0.05 })[i] else 1.1 })
		if frayed then arcs[i].Sweep *= ({ 1, 0.55, 0.35 })[i] end
	end
	return function(age: number)
		for _, a in arcs do
			local k = math.clamp((age - a.Lag) / 0.38, 0, 1)
			local r = radius * a.Reach * (0.25 + 0.95 * (1 - (1 - k) ^ 3))
			-- thin and swelling, not a 2.2-stud white band at full strength from its first frame: beside the camera that read as a
			-- flat hard fill and lifted the screen past the 0.05 cap (Studio, 11 Dec)
			flatArc(a.S, at + UP * 0.1, r, a.A, a.Sweep, math.max(0.15, a.Wide * (if frayed then 1 - 0.6 * k else 1 - k)))
			local o = if age >= a.Lag and k < 1 then Comfort.flash(0.55 * smooth(k / 0.6) * (1 - k * k)) else 0 -- frayed: gone while still wide; a thin line far off breaks into dots
			if frayed then a.S.Beam.Transparency = seq({ { 0, 1 }, { 0.6, 1 - o }, { 1, 1 } }) else opacity(a.S, o) end
		end
	end
end

-- ref07's ground burst: short jagged arcs spraying out over the stone from where the lightning lands, struck once and
-- fading over a quarter second, under the dust.
-- `thin` (the new looks): finer forks of uneven weight that swell over three frames, so the landing stays under the flash cap.
local function spray(root: Part, at: Vector3, reach: number, seed: number, thin: boolean?): (number) -> ()
	local random = Random.new(seed)
	local arcs: { Strip } = {}
	for i = 1, 6 do arcs[i] = strip(root, "Spray", TEX.Bolt[1 + i % 3], HOT, { Brightness = 3 }) end
	local struck = false
	return function(age: number)
		local o = if thin and age < 0.1 then smooth(age / 0.1) elseif age < 0.06 then 1 else math.max(0, 1 - (age - 0.06) / 0.22)
		if not struck then
			struck = true
			for _, s in arcs do
				local a = random:NextNumber(0, 2 * math.pi)
				local out = Vector3.new(math.cos(a), random:NextNumber(0.05, 0.5), math.sin(a)).Unit
				span(s, at + UP * 0.5, at + UP * 0.5 + out * reach * random:NextNumber(if thin then 0.2 else 0.4, if thin then 0.5 else 1), random:NextNumber(if thin then 0.3 else 0.8, if thin then 1 else 1.6))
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
-- roars at 1.15 and the first bolt lands at 1.2. The eye opens with the rear, peaks with the wings and holds for the roar.
-- Pass 3: overhead it was out of every camera (65 degrees above a player's eye line, eye3 take), so it stands on the horizon
-- behind Skarn, facing the target, 17 degrees up and wider than the frame; the court's own horizon cuts its foot, and he
-- stands black against it.
local EYE_DIST, EYE_HEIGHT, EYE_RADIUS, EYE_LEAD, EYE_HOLD, EYE_AFTER = 150, 48, 120, 0.25, 0.2, 3.0
local VOLLEY = 6 * 0.24 -- first bolt to last where the cue does not say `last` (BossAttackCatalog DescendingThunder: Count 7, Interval 0.24)
local eye: { Centre: Vector3, First: number, Last: number }? = nil
local function stormEye(cue: Cue, at: Vector3, entity: Actor?, track: Track)
	local first = cue.Data.impact
	if type(first) ~= "number" then return end
	local last = math.max(first, tonumber(cue.Data.last) or first + VOLLEY) -- in the storm the seventh bolt holds back
	local ends = last + EYE_AFTER
	-- behind Skarn as the target sees him (a target standing on him looks along the camera instead)
	local away = if entity and entity.Root then Vector3.new(entity.Root.Position.X - at.X, 0, entity.Root.Position.Z - at.Z) else Vector3.zero
	if away.Magnitude < 1 then
		local look = if workspace.CurrentCamera then workspace.CurrentCamera.CFrame.LookVector else Vector3.zAxis
		away = Vector3.new(look.X, 0, look.Z)
	end
	local toward = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
	local centre = at + toward * EYE_DIST + UP * EYE_HEIGHT
	local face = CFrame.lookAt(centre, at + UP * 8) -- the disc's plane is its right and up; its front looks at the target
	local root = group(cue, "ThunderEye", centre, ends, track)
	if not root then return end
	local record = { Centre = centre, First = first, Last = last }
	eye = record
	root.Destroying:Connect(function() if eye == record then eye = nil end end)
	-- Pass 2 (orchestrator, 11 Dec, after the eye2 side by side): no orb. The eye is two banded walls turning at two speeds,
	-- the outer one storm-dark, the inner one lit white-hot from within, so Skarn and the pillars stand black against it.
	local spin = holder(root, "EyeSpin", centre)
	local band = holder(root, "EyeBand", centre)
	local outer, inner, wall, glowWall = {}, {}, {}, {}
	for i = 1, 16 do
		local spot = Instance.new("Attachment")
		spot.Parent = spin
		outer[i] = spot
		wall[i] = emitter(spot, {
			Texture = TEX.Smoke, Color = ColorSequence.new(CHAR, CLOUD), LightInfluence = SMOKE_LIT, LightEmission = 0.04,
			LockedToPart = true, Size = seq({ { 0, 40 }, { 1, 70 } }), Transparency = seq({ { 0, 1 }, { 0.25, 0.15 }, { 0.75, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(2.6, 3.4), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 20),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8), Drag = 1,
		})
	end
	for i = 1, 12 do
		local spot = Instance.new("Attachment")
		spot.Parent = band
		inner[i] = spot
		glowWall[i] = emitter(spot, {
			Texture = TEX.Smoke, Color = ColorSequence.new(HOT, IRON), LightInfluence = 0.1, LightEmission = 0.6,
			LockedToPart = true, Size = seq({ { 0, 22 }, { 1, 40 } }), Transparency = NumberSequence.new(1),
			Lifetime = NumberRange.new(1.8, 2.4), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(180, 15),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25), Drag = 1,
		})
	end
	-- the rim: iron-grey crackle crawling round the outer wall, drawn from behind the target round both sides to meet
	local arcs: { Strip } = {}
	for i = 1, 8 do
		arcs[i] = strip(root, "EyeArc", TEX.Bolt[1 + i % 3], IRON, { FaceCamera = false, Segments = 12, Brightness = 3, TextureSpeed = 1.6 })
	end
	local a0 = -math.pi / 2 -- drawn up both sides from the horizon to meet at the top
	-- the ground answers: grit lifting off the court toward the eye through the build
	local lift = emitter(holder(root, "EyeGrit", at + UP * 0.5, Vector3.new(EYE_RADIUS * 1.2, 0.5, EYE_RADIUS * 1.2)), {
		Texture = TEX.Spark, Color = ColorSequence.new(ASH, SCORCH), LightInfluence = 1, LightEmission = 0,
		Size = seq({ { 0, 0.35 }, { 1, 0.2 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.1 }, { 0.8, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(15, 15),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, 6, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
	})
	-- the payoff: the eye drops through the court and leaves as one ground-wide wave of lit dust
	local waveRoot = holder(root, "EyeWave", at + UP * 1)
	local wave = {}
	for i = 1, 16 do
		local spot = Instance.new("Attachment")
		spot.Parent = waveRoot
		wave[i] = { Spot = spot, Dust = dust(spot, 3.2, { Color = ColorSequence.new(IRON, ASH), LightInfluence = SMOKE_LIT, LightEmission = 0.15,
			Speed = NumberRange.new(2, 8), SpreadAngle = Vector2.new(60, 60), Drag = 2, Lifetime = NumberRange.new(1.0, 1.6),
			Transparency = seq({ { 0, 0.4 }, { 0.6, 0.65 }, { 1, 1 } }) }) }
	end
	-- after: rain sheeting down out of the spent deck
	local rain = sparks(holder(root, "EyeRain", at + UP * 55, Vector3.new(EYE_RADIUS * 1.2, 2, EYE_RADIUS * 1.2)), {
		Color = ColorSequence.new(IRON), LightEmission = 0.3, LightInfluence = 0.5, Size = seq({ { 0, 0.22 }, { 1, 0.22 } }),
		Transparency = seq({ { 0, 0.55 }, { 1, 0.8 } }), Speed = NumberRange.new(80, 95), EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.zero, Drag = 0, Lifetime = NumberRange.new(0.5, 0.6),
	})
	-- the court lit from the eye: a light caps at 60 studs, so it hangs 45 over the court pointing down (a lamp in the eye
	-- itself, 64 up, never reached the floor in the eye2 take)
	local lampAt = holder(root, "EyeLamp", at + toward * 15 + UP * 45)
	lampAt.CFrame = CFrame.lookAt(lampAt.Position, lampAt.Position - UP)
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Angle, lamp.Range, lamp.Color, lamp.Brightness, lamp.Shadows = Enum.NormalId.Front, 120, 60, HOT, 0, false
	lamp.Parent = lampAt
	local trove, grade
	if Screen and Kit then
		-- the world changes first: the court goes near-black under the deck before anything lands (darkening is free under
		-- the flash rule)
		trove = Kit.trove()
		grade = Screen.grade(trove)
		-- -0.22 took a night court to black (eye3 take): the eye must have a world to stand out of
		Screen.settle(trove, grade, { Brightness = -0.08, Contrast = 0.15, Saturation = -0.45 }, math.max(0.4, first - EYE_HOLD - now()))
		root.Destroying:Connect(function() Kit.clean(trove) end)
	end
	-- the 1.6 s gather cut peaks 1.3-1.6 s in: started so the peak sits on the first bolt
	local gather = skySound("Skarn_StormGather", centre)
	if gather then gather.TimePosition = math.max(0, 1.6 - (first - now())) end
	-- the eye's own sounds (elevenlabs-sfx, agy's picks, 11 Dec): a drone under the build and volley (3 s, ends on a cut
	-- this fades), the tear as it opens (0.8 s from the rear), and the fall onto the court (peaks 0.33 s in)
	local drone = skySound("Skarn_EyeDrone", centre, 0.6)
	if drone then drone.TimePosition = math.max(0, now() - cue.Time) end
	local payoff = last + 0.05
	local turn, glow, before = 0, 0, now()
	local lifting, rolled, opened, fell = false, false, false, false
	animate(root, cue.Time, ends, function()
		local t = now()
		local dt = math.max(t - before, 0)
		before = t
		local build = smooth((t - cue.Time - EYE_LEAD) / math.max(first - EYE_HOLD - cue.Time - EYE_LEAD, 0.3))
		local held = if t < first then smooth((t - first + EYE_HOLD) / EYE_HOLD) else 0
		local drop = smooth((t - payoff) / 0.6) -- the eye falls to the court
		local spread = smooth((t - payoff - 0.3) / 1.0) -- and leaves it as a wave
		turn += dt * (0.1 + 0.25 * build + 0.6 * drop)
		-- the payoff: the eye rushes in at the court and breaks on it
		local low = centre:Lerp(at + UP * 6, drop)
		local r = EYE_RADIUS * (1 - 0.75 * drop)
		local plane = face - face.Position + low
		spin.CFrame = plane * CFrame.Angles(0, 0, turn)
		band.CFrame = plane * CFrame.new(0, 0, -6) * CFrame.Angles(0, 0, -1.7 * turn)
		for i, spot in outer do spot.Position = Vector3.new(math.cos(i * math.pi / 8), math.sin(i * math.pi / 8), 0) * r * 0.85 end
		for i, spot in inner do spot.Position = Vector3.new(math.cos(i * math.pi / 6), math.sin(i * math.pi / 6), 0) * r * 0.42 end
		for _, e in wall do
			e.Rate = if t < payoff then count(0.8 + 1.6 * build) else 0
			e.Transparency = seq({ { 0, 1 }, { 0.25, 0.15 + 0.85 * drop }, { 0.75, 0.3 + 0.7 * drop }, { 1, 1 } })
		end
		lift.Rate = if t < first then count(30 * build * (1 - held)) else 0
		rain.Rate = if not raining(entity) and t > payoff + 0.4 and spread < 1 then count(260 * smooth((t - payoff - 0.4) / 0.4)) else 0
		for i, w in wave do
			local a = i * math.pi / 8
			w.Spot.Position = Vector3.new(math.cos(a), 0, math.sin(a)) * (8 + EYE_RADIUS * 1.05 * spread)
			w.Dust.Rate = if spread > 0 and spread < 0.95 then count(22) else 0
		end
		-- one light, followed over MinRamp so no step reaches the screen: it climbs with the build, draws in for the roar,
		-- burns through the volley, rises once more as the eye comes down, then goes out with the wave
		local aim = if t < first then (0.3 + 0.4 * build) * (1 - 0.5 * held) elseif t < payoff then 0.8
			elseif drop < 1 then 0.8 + 0.2 * drop else 1 - spread
		glow += (aim - glow) * math.min(1, dt / RAMP)
		local lit = Comfort.flash(glow)
		for _, e in glowWall do
			e.Rate = if t < payoff then count(1 + 2 * build) else 0
			e.Transparency = seq({ { 0, 1 }, { 0.3, 1 - 0.6 * lit * (1 - drop) }, { 0.8, 1 - 0.45 * lit * (1 - drop) }, { 1, 1 } })
		end
		lamp.Brightness = 3 * lit
		local drawn = math.pi * build
		local o = if t < first then 0.75 * (1 - 0.4 * held) elseif t < payoff then 1 else 1 - drop
		for side = 0, 1 do
			for k = 0, 3 do
				local s = arcs[side * 4 + k + 1]
				local part = math.clamp(drawn - k * math.pi / 4, 0, math.pi / 4)
				if part < 0.02 or o <= 0 then
					opacity(s, 0)
				else
					discArc(s, low + plane.LookVector * 3, plane.RightVector, plane.UpVector, r * 0.85,
						if side == 0 then a0 + k * math.pi / 4 else a0 - k * math.pi / 4 - part, part, 6)
					opacity(s, Comfort.flash(o * (0.4 + 0.6 * glow)))
				end
			end
		end
		if trove and grade and not lifting and t >= payoff + 0.9 then
			lifting = true
			Screen.settle(trove, grade, { Brightness = 0, Contrast = 0, Saturation = 0 }, 1.8)
		end
		if drone then drone.Volume = 0.6 * (1 - smooth((t - cue.Time - 2.6) / 0.4)) end
		if not opened and t >= cue.Time + EYE_LEAD then
			opened = true
			if t < first then skySound("Skarn_EyeOpen", centre, 0.9) end
		end
		if not fell and t >= payoff then
			fell = true
			sound("Skarn_EyeFall", at, 0.9)
		end
		if not rolled and t >= last + 0.15 then
			rolled = true
			skySound("Skarn_ThunderRoll", centre)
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
	local broken = torn(move)
	if broken then
		bare(f)
		local floor = at - FLOOR_LIFT
		if move == "WingSweep" then -- the gust itself: a torn front of grit rolling out ahead of the wing
			broken.wave(floor, radius, radius / 0.6, cue.Time, "Gust", 9, function(p: Part) track(p, cue.Source) end, { Facing = forward, Width = arc, From = radius * 0.25 })
		elseif move == "Orbit" or move == "AzureTail" then
			sibling("HitLooks").ground(root, floor, if move == "Orbit" then forward else forward:Cross(UP), radius, IRON)
		end
	end
	local gust: ((number) -> ())? = nil
	local area = 0.5 * arc * radius * radius
	local shock = shockArcs(root, at, radius * 1.15, math.floor(at.X * 13 + at.Z * 3), broken ~= nil)
	local glow = light(root, strikeRange(radius))
	local box = footprintBox(root, at, forward, radius, arc)
	local scale = math.clamp(radius / 12, 0.8, 4)
	local clouds = dust(box, scale * 1.6, { Color = ColorSequence.new(Color3.fromRGB(138, 140, 146), Color3.fromRGB(96, 98, 104)),
		LightInfluence = SMOKE_LIT, LightEmission = 0, Speed = NumberRange.new(10, 24), SpreadAngle = Vector2.new(80, 80), Drag = 3,
		Lifetime = NumberRange.new(1.2, 2), Transparency = seq({ { 0, 0.35 }, { 0.6, 0.6 }, { 1, 1 } }) })
	local lightning = move == "DescendingThunder" or move == "Orbit"
	local burn, scar
	if lightning and not broken then
		local half = radius * 0.55
		burn = strip(root, "Burn", TEX.CrackGlow, HOT, { FaceCamera = false, Brightness = 3 })
		scar = strip(root, "Scar", TEX.Crack, SCORCH, { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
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
		for i = 1, if broken then 0 else 2 do -- the new gust has no arc in it: only what the wind drives over the floor
			crescent[i] = strip(root, "GustCrescent", TEX.Streak, IRON, { FaceCamera = false, Segments = 12, Brightness = 2.2,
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
	if not (broken and move == "WingSweep") then burst(clouds, math.clamp(area * 0.012, 10, 40)) end -- the new gust brings its own dust
	burst(sparks(root), if lightning then 26 else 14)
	-- the tail is a storm-charged blow too: its slam throws lightning over the stone (it read as dust alone, 11 Dec)
	local ground = if lightning or move == "AzureTail" then spray(root, at, radius * (if lightning then 1.4 else 0.9),
		math.floor(at.Z * 5 + at.X), broken ~= nil) else nil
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
		local under = if e and Vector3.new(e.Centre.X - at.X, 0, e.Centre.Z - at.Z).Magnitude < 220 then e.Centre else nil
		local top = if under then Vector3.new(under.X + (at.X - under.X) * 0.35, under.Y - 4, under.Z + (at.Z - under.Z) * 0.35)
			else at + Vector3.new(5, 115, -3)
		-- the payoff is the first bolt, on the player's own spot, called by his roar; the circle round it carries the rhythm
		local heavy = e ~= nil and cue.Time <= e.First + 0.05
		strikeBolt = bolt(root, top, at, math.floor(at.X * 17 + at.Z * 13), if heavy then 4.6 else 3.2, if heavy then 0.34 else 0.24)
		-- the circle's bolts sit about 5 dB under his arrival, which keeps full volume (styl take g1r3b2, 20 Dec: they landed
		-- as loud as it, one 1.4 dB louder); the first, heavy bolt is the roar's payoff and stays full
		sound("Skarn_BoltStrike", at, if heavy then nil else 0.55)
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
			else Comfort.flash((if broken then TORN_LIGHT else STRIKE_LIGHT) * smooth(1 - age / 0.6))
		if strikeBolt then drawBolt(strikeBolt, age) end
		if thunder then thunder(age) end
		if ground then ground(age) end
		if gust then gust(age) end
	end)
end

-- Between the fronts of his jaws, in the skin he wears. The costume under it has a part called Jaw too, 21 studs ahead of him: his breath hung in
-- the air there (film, 24 Dec). The lips sit this far along each bone, in studs on a body of scale 1.
local LIPS = { Head = Vector3.new(0, 1.03, 0.2), Jaw = Vector3.new(0, 0.92, -0.11) }
local function mouthOf(model: Model?): () -> Vector3?
	local skin = model and model:FindFirstChild("AsuraBossSkin")
	local head, jaw = skin and skin:FindFirstChild("Head", true), skin and skin:FindFirstChild("Jaw", true)
	local muzzle = model and (model:FindFirstChild("Muzzle", true) or model:FindFirstChild("Jaw", true))
	return function()
		if head and jaw and head:IsA("Bone") and jaw:IsA("Bone") and jaw.Parent then
			local scale = (model :: Model):GetScale()
			return (head.TransformedWorldCFrame * (LIPS.Head * scale)):Lerp(jaw.TransformedWorldCFrame * (LIPS.Jaw * scale), 0.5)
		end
		if not muzzle or not muzzle.Parent then return nil end
		if muzzle:IsA("Bone") then return muzzle.TransformedWorldCFrame.Position
		elseif muzzle:IsA("Attachment") then return muzzle.WorldPosition
		elseif muzzle:IsA("BasePart") then return muzzle.Position end
		return nil
	end
end

-- How far something swings, -1 to 1: for places only, never for brightness, and never faster than SWAY_MOST times a second (photosensitivity).
local SWAY_MOST = 1.4
local function sway(age: number, hertz: number, phase: number): number
	return math.sin(age * math.min(hertz, SWAY_MOST) * 2 * math.pi + phase)
end
-- A strip that leaves p0 along t0 and arrives at p1 along t1: it bows, where `span` is ruled.
local QUARTER = CFrame.Angles(0, math.rad(90), 0) -- a Beam leaves along its attachment's X axis
local function bow(s: Strip, p0: Vector3, t0: Vector3, p1: Vector3, t1: Vector3, w0: number, w1: number)
	s.A.WorldCFrame, s.B.WorldCFrame = CFrame.lookAt(p0, p0 + t0) * QUARTER, CFrame.lookAt(p1, p1 + t1) * QUARTER
	local pull = (p1 - p0).Magnitude * 0.36
	s.Beam.CurveSize0, s.Beam.CurveSize1 = pull, pull
	s.Beam.Width0, s.Beam.Width1 = w0, w1
end
-- Opacity `o` that comes in and dies away along the strip, so no end of it is ever a cut edge.
local function wash(s: Strip, o: number, from: number, to: number)
	local k = 1 - math.clamp(o, 0, 1)
	s.Beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(from, k), NumberSequenceKeypoint.new(to, k), NumberSequenceKeypoint.new(1, 1) })
end

-- The breath: a storm coughed onto the stone. It leaves his jaws as torn, boiling light, crashes down ahead of him and floods out over the
-- court along the floor, as far and as wide as it bites (BossAttackService: from under him to its full length at once, HalfWidth to either side, up
-- to Height), so nobody is hurt where the stone is still dark. Lightning runs over the flood. It was a straight white rod over the player's head, though it bites on the floor (film, 24 Dec).
local VEINS, LEGS = 2, 5
local function breath(cue: Cue, at: Vector3, forward: Vector3, entity: Actor?, track: Track)
	local d = cue.Data
	local start, duration = d.start, d.duration
	local ends = start + duration
	local root = group(cue, "WyrmBreath", at, ends + 1.6, track)
	if not root then return end
	local arc, radius, halfWidth = math.rad(d.arc), d.radius, d.width
	local safe = tonumber(d.safe) or 0 -- the storm's breath goes out over the heads of those this close under him: nothing of it lies there
	local mouth = mouthOf(entity and entity.Model)
	-- where it bites: a scorch and a dim wash of light on the stone, soft at every edge
	local scorch = strip(root, "BreathScorch", TEX.Band, SCORCH, { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
	local lane = strip(root, "BreathLane", TEX.Band, IRON, { FaceCamera = false, Brightness = 1.2 })
	-- out of his jaws: hot torn vapour with dark cloud round it, a short white throat, and three arcs that never lie on one line
	local jawPart = holder(root, "BreathMuzzle", at, Vector3.new(2, 2, 2))
	local throat = strip(root, "BreathCore", TEX.Band, HOT, { Brightness = 3 })
	local jawGlow = strip(root, "BreathJaw", TEX.Glow, HOT, { Brightness = 2 })
	local hot = emitter(jawPart, { Texture = TEX.Smoke, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Brightness = 1.6 * Comfort.flash(1),
		EmissionDirection = Enum.NormalId.Front, Size = seq({ { 0, 2 }, { 1, 10 } }), Transparency = seq({ { 0, 0.35 }, { 0.5, 0.6 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(75, 120), SpreadAngle = Vector2.new(7, 7),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-160, 160) })
	local plume = emitter(jawPart, { Texture = TEX.Smoke, Color = ColorSequence.new(IRON, CLOUD), LightEmission = 0.3, LightInfluence = 0.3,
		EmissionDirection = Enum.NormalId.Front, Size = seq({ { 0, 3 }, { 1, 19 } }), Transparency = seq({ { 0, 0.7 }, { 0.2, 0.35 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(40, 80), SpreadAngle = Vector2.new(13, 13), Drag = 0.8,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) })
	local arcs: { Strip } = {}
	for i = 1, 3 do arcs[i] = strip(root, "BreathArc", TEX.Bolt[i], HOT, { Brightness = 3, Segments = 12 }) end
	-- where it breaks on the stone
	local breakPart = holder(root, "BreathTip", at, Vector3.new(9, 1, 9))
	local spray = sparks(breakPart, { SpreadAngle = Vector2.new(65, 65), Speed = NumberRange.new(12, 70), Lifetime = NumberRange.new(0.15, 0.7) })
	local steam = dust(breakPart, 3, { Color = ColorSequence.new(IRON, ASH), Speed = NumberRange.new(8, 26), Lifetime = NumberRange.new(0.7, 1.4) })
	local breakLight = light(breakPart, 44)
	-- the flood: two long beds of it, near and far, that roll away from him and are left behind as he sweeps on
	local beds: { { Part: Part, From: number, To: number, Cloud: ParticleEmitter, Glow: ParticleEmitter, Sparks: ParticleEmitter } } = {}
	for i, share in { { 0, 0.42 }, { 0.36, 1 } } do
		local bed = holder(root, "BreathFlood", at, Vector3.new(halfWidth * 1.5, 1, radius * 0.5))
		beds[i] = { Part = bed, From = share[1], To = share[2],
			Cloud = emitter(bed, { Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightEmission = 0.35, LightInfluence = 0.25, EmissionDirection = Enum.NormalId.Front,
				Size = seq({ { 0, 6 }, { 0.4, 13 }, { 1, 21 } }), Transparency = seq({ { 0, 1 }, { 0.12, 0.3 }, { 0.55, 0.6 }, { 1, 1 } }), Lifetime = NumberRange.new(0.6, 1.4),
				Speed = NumberRange.new(18, 60), SpreadAngle = Vector2.new(16, 10), Drag = 1.3, Acceleration = UP * 5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-80, 80) }),
			Glow = emitter(bed, { Texture = TEX.Smoke, Color = ColorSequence.new(HOT, IRON), LightEmission = 1, Brightness = Comfort.flash(1), EmissionDirection = Enum.NormalId.Front,
				Size = seq({ { 0, 4 }, { 1, 12 } }), Transparency = seq({ { 0, 1 }, { 0.15, 0.55 }, { 1, 1 } }), Lifetime = NumberRange.new(0.25, 0.55),
				Speed = NumberRange.new(40, 90), SpreadAngle = Vector2.new(10, 5), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120) }),
			Sparks = sparks(bed, { EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(30, 40), Speed = NumberRange.new(15, 80), Lifetime = NumberRange.new(0.15, 0.6) }) }
	end
	local veins: { { Legs: { Strip }, Seed: number } } = {}
	for v = 1, VEINS do
		local legs = {}
		for i = 1, LEGS do legs[i] = strip(root, "BreathVein", TEX.Bolt[1 + (i + v) % 3], if v == 1 then HOT else IRON, { Brightness = 3, Segments = 8 }) end
		veins[v] = { Legs = legs, Seed = v * 2.7 }
	end
	local roared = false
	local stream: Sound?, streamVolume = nil, 0
	local over = false -- drawn once with everything out, then only its last vapour is left
	animate(root, start, ends + 1.6, function()
		if over then return end
		local age = now() - start
		over = age > math.max(duration + 0.35, 3.2) -- 3.2: the stream's last cut, below
		if age >= 0 and not roared then
			roared = true
			stream = sound("Skarn_BreathStream", at)
			-- it bites 180 studs from him, and every sound ends at 120: heard as far as his body's own sounds (WyrmSoundPlayer)
			if stream then stream.RollOffMinDistance, stream.RollOffMaxDistance = 80, 320 end
			streamVolume = if stream then stream.Volume else 0
		end
		local t = math.clamp(age / duration, 0, 1)
		local fell = math.clamp(age / 0.08, 0, 1) -- it falls to the stone and is over the whole length it bites a tenth of a second later
		local rolled = smooth((age - 0.03) / 0.12)
		local o = if age < 0 then 0 elseif age < duration then math.min(1, age / 0.12) else math.max(0, 1 - (age - duration) / 0.35)
		local direction = ray(forward, arc * (t - 0.5))
		local side = direction:Cross(UP)
		local jaw = mouth() or (Vector3.new(at.X, d.oy, at.Z) + direction * 8)
		local ahead = math.max((jaw - at):Dot(direction), 0)
		local near = math.min(ahead + math.max(jaw.Y - at.Y, 4) * 0.8, radius * 0.45)
		local breaks = at + direction * near
		local reached = jaw:Lerp(breaks, fell)
		local front = radius * math.max(rolled, 0.02)
		local tip = at + direction * front

		local foot = at + direction * math.min(safe, front)
		flat(scorch, foot, tip, halfWidth * 1.7); wash(scorch, 0.5 * o, 0.05, 0.95)
		flat(lane, foot + UP * 0.04, tip + UP * 0.04, halfWidth * 2); wash(lane, Comfort.flash(0.35 * o), 0.04, 0.96)

		local fall = reached - jaw
		local down = if fall.Magnitude > 1 then fall.Unit else direction
		jawPart.CFrame = CFrame.lookAt(jaw, jaw + down)
		span(throat, jaw, jaw:Lerp(reached, 0.55), 1.6, 5); throat.Beam.Transparency = seq({ { 0, 1 - Comfort.flash(0.75 * o) }, { 0.5, 1 - Comfort.flash(0.4 * o) }, { 1, 1 } })
		facing(jawGlow, jaw, 3); opacity(jawGlow, Comfort.flash(0.5 * o))
		for i, a in arcs do
			local swing = sway(age, 0.8 + i * 0.2, i * 2.1)
			bow(a, jaw, down + side * swing * 0.9 + UP * (0.5 - 0.3 * i), reached + side * swing * 3 * i, down - side * swing * 0.7, 3 + i, 7 - i)
			wash(a, Comfort.flash((1 - i * 0.2) * o), 0.08, 0.86)
		end

		breakPart.Position = breaks
		local on = age >= 0.03 and age < duration
		hot.Rate, plume.Rate = if age >= 0 and age < duration then count(75) else 0, if age >= 0 and age < duration then count(48) else 0
		spray.Rate, steam.Rate = if on then count(46) else 0, if on then count(26) else 0
		breakLight.Brightness = Comfort.flash(2.4 * o * math.min(1, math.max(age, 0) / RAMP))
		for i, bed in beds do
			local from, to = math.max(radius * bed.From, if safe > 0 then safe + 4 else 0), radius * bed.To -- from under him, where it bites first
			local far = math.min(to, front)
			local long = far - from
			if long > 2 then
				bed.Part.Size = Vector3.new(halfWidth * 1.5, 1, long)
				local middle = at + direction * (from + long * 0.5) + UP * 0.6
				bed.Part.CFrame = CFrame.lookAt(middle, middle + direction)
			end
			local running = on and long > 2
			bed.Cloud.Rate, bed.Glow.Rate, bed.Sparks.Rate = if running then count(50 + 30 * i) else 0, if running then count(36 + 20 * i) else 0, if running then count(12 * i) else 0
		end
		for v, vein in veins do -- each leg's ends crawl from side to side on their own beat, so the two never lie still or straight
			local function spot(i: number): Vector3
				local u = (i / LEGS) ^ 1.15
				local swing = sway(age, 0.33 + i * 0.06, vein.Seed * i) * 0.8
				return at + direction * (math.min(near, front) + math.max(front - near, 0) * u) + side * (halfWidth * swing) + UP * (0.9 + 0.7 * sway(age, 0.48, i * 1.9))
			end
			for i, leg in vein.Legs do
				local p0, p1 = spot(i - 1), spot(i)
				local along = if (p1 - p0).Magnitude > 0.5 then (p1 - p0).Unit else direction
				local wide = math.clamp((p1 - p0).Magnitude * 0.22, 1, 7) * (if v == 1 then 1 else 0.7)
				local lap = (p1 - p0).Magnitude * 0.16 -- the legs run over each other where they thin out: no gap and no cut end
				bow(leg, p0 - along * lap, along + side * math.sin(vein.Seed + i) * 0.5, p1 + along * lap, along - side * math.sin(vein.Seed + i) * 0.5, wide, wide)
				wash(leg, Comfort.flash((if v == 1 then 0.8 else 0.5) * o * rolled), 0.16, 0.84)
			end
		end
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
-- pass 3 (agy, 12 Dec: "timid scale", "a small static grey ball"): twice the volume, thrown wide and lopsided so it boils
-- off to one side and climbs, and a pale self-lit core (as the gathering storm's) that gives the mass an edge at night.
local function stormCloud(root: Part, n: number)
	root.Size = Vector3.new(30, 16, 30)
	burst(emitter(root, {
		Texture = TEX.Smoke, Color = ColorSequence.new(CLOUD, ASH), LightInfluence = 0.5, LightEmission = 0.05,
		Size = seq({ { 0, 10 }, { 0.4, 26 }, { 1, 34 } }), Transparency = seq({ { 0, 0.85 }, { 0.25, 0.35 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(16, 30), SpreadAngle = Vector2.new(70, 35),
		Acceleration = Vector3.new(7, 16, 3), Drag = 1.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-35, 35),
	}), n)
	burst(emitter(root, {
		Texture = TEX.Smoke, Color = ColorSequence.new(IRON, ASH), LightEmission = 0.35, LightInfluence = 0.3,
		Size = seq({ { 0, 6 }, { 1, 20 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.62 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(8, 16), SpreadAngle = Vector2.new(50, 25),
		Acceleration = Vector3.new(4, 20, 0), Drag = 1.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
	}), math.ceil(n / 2))
end

-- row 16: a storm gathers over the warned re-entry point from the warn cue until he drops out of it: a thickening
-- rain-dark cloud lit from inside, arcs in its belly, and rain driving down onto the mark.
local function gatheringStorm(cue: Cue, at: Vector3, track: Track, entity: any)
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
		rain.Rate = if raining(entity) then 0 else count(140 * math.clamp((t - 0.25) / 0.5, 0, 1))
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

-- StormVanish, in server seconds from the depart cue (Wyrm chat, 11 Dec): his fade starts at VANISH_OUT round the wing wrap,
-- and he fades back in over VANISH_REVEAL from the arrival (depart + 2.7) as the bolt lands.
local VANISH_OUT, VANISH_REVEAL = 1.3, 0.35
function WyrmEffects.teleport(cue: Cue, origin: Vector3, entity: Actor?, trackArea: Track, hazardAreas: Areas)
	local d = cue.Data
	local at = origin + FLOOR_LIFT
	if d.stage == "warn" then
		-- in the storm the player should run there: no danger ring, SkarnWeather's water and pale air stand for it
		if not (entity and entity.Model:GetAttribute("AsuraStorm")) then mark(cue, at, Vector3.zAxis, 14, 2 * math.pi, trackArea) end
		gatheringStorm(cue, at, trackArea, entity)
	elseif d.stage == "arrive" then
		for owned, owner in hazardAreas do
			if owner == cue.Source and owned.Name == "WyrmDeparture" then owned:Destroy() end
		end
		-- he drops out of the storm as lightning: one bolt, a ring and grit off the stone, the cloud tearing open
		local root = group(cue, "WyrmArrival", at, cue.Time + 3.4, trackArea)
		if not root then return end
		-- film L (agy): a lone puff in a clear sky; a heavier mass
		stormCloud(holder(root, "ArrivalCloud", at + Vector3.new(0, 52, 0)), 64)
		-- film D (agy, 13 Dec): a single thin line with no climax. A thicker core over a longer hold, a soft white-hot bloom
		-- that spreads on the stone where it lands, and a heavier iron-grey dust ring rolling out from it.
		-- wider than the thunder bolts, the climax of his vanish (agy, film E); the slabs in films F to I were the kit textures
		-- missing after a Studio update, not the width
		local landing = bolt(root, at + Vector3.new(3, 52, -4), at, math.floor(at.Z), 7, 0.34)
		-- film J (agy 3/10): one bolt read as a minor spawn. Three side bolts split off the trunk and strike the stone round
		-- him in the same instant (never after: no re-strike), so the arrival lands as a pillar with its own roots
		local sides: { Bolt } = {}
		for i = 1, 3 do
			local a = (at.X + i * 2.1) % (2 * math.pi)
			local from = (at + Vector3.new(3, 52, -4)):Lerp(at, 0.2 + 0.15 * i)
			local hit = at + Vector3.new(math.cos(a), 0, math.sin(a)) * (14 + 4 * i)
			table.insert(sides, bolt(root, from, hit, math.floor(at.Z) + i, 3.2, 0.26))
		end
		-- film K (agy 5/10, "a mid-tier spell"): the bolt starts at the storm, not the sky. It now falls from high above the
		-- cloud through it, inside a soft column of light that dwarfs the pillars, and a shockwave and a wall of dust roll out
		local cloudBase = at + Vector3.new(3, 52, -4)
		local upper = bolt(root, at + Vector3.new(-6, 170, 5), cloudBase, math.floor(at.Z) + 7, 7, 0.34)
		local column = strip(root, "ArrivalColumn", TEX.Band, HOT, { Brightness = 2 })
		span(column, at + UP * 170, at, 30, 16)
		-- the new arrival: no straight shaft; three crooked torn sheets of light lean in from different heights
		local broken = torn("Arrival")
		local sheets: { { any } } = {}
		if broken then
			column.Beam:Destroy()
			local r = Random.new(math.floor(at.X * 3 + at.Z))
			for i = 1, 3 do
				local s = strip(root, "ArrivalSheet", TEX.Streak, HOT, { Brightness = 1.6, Segments = 10, CurveSize0 = r:NextNumber(-26, 26), CurveSize1 = r:NextNumber(-18, 18) })
				local foot = at + Vector3.new(r:NextNumber(-7, 7), 0, r:NextNumber(-7, 7))
				span(s, foot + Vector3.new(r:NextNumber(-30, 30), r:NextNumber(70, 165), r:NextNumber(-20, 20)), foot, r:NextNumber(12, 34), r:NextNumber(3, 9))
				sheets[i] = { s, r:NextNumber(0.35, 0.8), r:NextNumber(0.25, 0.55) }
			end
		end
		-- film L (agy): one even-width ring read as a flat vector circle; each quarter runs its own width and lag
		local wave = {}
		local waveRandom = Random.new(math.floor(at.X + at.Z))
		for i = 1, 4 do
			wave[i] = { S = strip(root, "ArrivalWave", TEX.Band, IRON, { FaceCamera = false, Segments = 10, Brightness = 2.5 }),
				W = waveRandom:NextNumber(0.5, 1.4), Lag = waveRandom:NextNumber(0, 0.06), A = waveRandom:NextNumber(-0.25, 0.25), Far = 42, Sweep = nil :: number?, From = nil :: number? }
			if broken then
				wave[i].S.Beam.Texture, wave[i].Far, wave[i].A = TEX.Streak, waveRandom:NextNumber(20, 52), waveRandom:NextNumber(-0.7, 0.7)
				wave[i].W *= 2
				-- never a closed ring: one great arc and three rags, crowded to one side, each setting out from its own distance
				wave[i].A, wave[i].Sweep = ({ 0, 1.5, 0.7, 3 })[i] + wave[i].A * 0.4, ({ 1.5, 0.7, 0.45, 0.9 })[i]
				wave[i].From = waveRandom:NextNumber(3, 16)
			end
		end
		local wallHolder = holder(root, "ArrivalWall", at + UP * 1, Vector3.new(6, 1, 6))
		burst(dust(wallHolder, 4, { Shape = Enum.ParticleEmitterShape.Cylinder, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Speed = NumberRange.new(55, 75), SpreadAngle = Vector2.new(4, 4),
			Drag = 3.5, Lifetime = NumberRange.new(0.7, 1.0), Transparency = seq({ { 0, 0.6 }, { 0.4, 0.8 }, { 1, 1 } }) }), 36)
		burst(emitter(holder(root, "ArrivalBloom", at + UP * 1.5), {
			Texture = TEX.Glow, Color = ColorSequence.new(HOT, IRON), LightEmission = 0.8, LightInfluence = 0,
			Size = seq({ { 0, 8 }, { 1, 26 } }), Transparency = seq({ { 0, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.35, 0.5), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360),
		}), 3)
		local ring = shockArcs(root, at, 18, math.floor(at.Z), broken ~= nil)
		local ground = spray(root, at, 22, math.floor(at.X), broken ~= nil)
		local glow = light(root, strikeRange(14)) -- the warning mark's lamp (r14) rose to this
		-- film E (agy 15 Dec): the strike barely lit the arena; a wide neutral flash spills onto the pillars and stone
		local flash = light(holder(root, "ArrivalFlash", at + UP * 8), 70)
		burst(dust(holder(root, "ArrivalDust", at, Vector3.new(24, 0.4, 24)), 3,
			{ Speed = NumberRange.new(16, 32), SpreadAngle = Vector2.new(85, 85), Drag = 3,
				Transparency = seq({ { 0, 1 }, { 0.15, 0.78 }, { 1, 1 } }) }), 45)
		burst(sparks(root), 24)
		-- the strike's own sound, as the thunder's (silent until elevenlabs-sfx uploads and registers it)
		sound("Skarn_BoltStrike", at)
		sound("Skarn_GroundImpact", at)
		-- film J (16 Dec): textured, the bolt reads, but the moment was gone in half a second. The thunder's aftermath:
		-- a glowing crack that cools to a scar and ash lifting off it for two seconds, the stone keeping a low glow
		-- film L (agy): his 55-stud body hid the one 22-stud crack. Five seared cracks run out from under him to 36 studs
		-- film M (agy, 19 Dec): the glowing burn strips read as straight ground seams, so only the dark scars stay
		local a0 = (at.X * 7 + at.Z) % (2 * math.pi)
		local scars = {}
		for i = 1, 5 do
			local d = ray(Vector3.zAxis, a0 + i * 2 * math.pi / 5 + (i * 0.37) % 0.6 - 0.3)
			scars[i] = strip(root, "ArrivalScar", TEX.Crack, SCORCH, { FaceCamera = false, LightEmission = 0, LightInfluence = 1 })
			flat(scars[i], at + UP * 0.04 + d * 3, at + UP * 0.04 + d * 37, 14, 6)
		end
		-- low smoke over the scorch. Gate 0 (20 Dec) whited out the whole frame 2.5 s after the strike, and an effect never hides
		-- an attack: each sprite is at most 18% opaque (the wall 40%, the dust 22%) and the smoke is thin 1.5 s after the strike
		local haze = dust(holder(root, "ArrivalHaze", at + UP * 0.6, Vector3.new(44, 0.5, 44)), 3,
			{ Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(60, 60), Lifetime = NumberRange.new(0.8, 1.2),
				Transparency = seq({ { 0, 1 }, { 0.2, 0.82 }, { 1, 1 } }),
				Acceleration = Vector3.new(0, 0.6, 0), Drag = 1 })
		local ash = emitter(holder(root, "ArrivalAsh", at + UP * 0.5, Vector3.new(16, 0.5, 16)), {
			Texture = TEX.Glow, Color = ColorSequence.new(HOT, IRON), LightInfluence = 0, LightEmission = 1, Brightness = 1.5,
			Size = seq({ { 0, 0.8 }, { 1, 0.25 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.45 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.4, 2.2), Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(25, 25),
			Acceleration = Vector3.new(0, 1.5, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
		})
		animate(root, cue.Time, cue.Time + 3.4, function()
			local age = now() - cue.Time
			drawBolt(landing, age)
			drawBolt(upper, age)
			for _, s in sides do drawBolt(s, age) end
			for _, s in sheets do
				local o = 1 - Comfort.flash(s[2] * 0.3 * smooth(age / 0.2) * math.max(0, 1 - age / s[3]))
				s[1].Beam.Transparency = seq({ { 0, 1 }, { 0.3 + 0.5 * s[2], o }, { 1, 1 } })
			end
			if not broken then opacity(column, Comfort.flash(0.4 * (if age < 0.07 then 1 else math.max(0, 1 - (age - 0.07) / 0.45)))) end
			-- one full ring racing out to 48 studs over half a second, thinning as it goes
			for i, w in wave do
				local q = math.clamp((age - w.Lag) / 0.55, 0, 1)
				flatArc(w.S, at + UP * 0.15, (w.From or 6) + w.Far * (1 - (1 - q) ^ 3), if w.Sweep then w.A else (i - 1) * math.pi / 2 + w.A, w.Sweep or math.pi / 2, math.max(0.3, 4 * w.W * (1 - (if w.Sweep then 0.6 else 1) * q)))
				local o = if age >= w.Lag and q < 1 then Comfort.flash((if broken then 0.42 else 0.6) * (1 - q * q)) else 0
				if broken then w.S.Beam.Transparency = seq({ { 0, 1 }, { 0.2 + 0.4 * w.W / 2.8, 1 - o }, { 1, 1 } }) else opacity(w.S, o) end
			end
			ring(age)
			ground(age)
			-- film K: the scar was gone in a second; it glows and cools over three
			for i = 1, 5 do
				opacity(scars[i], 0.85 * math.min(1, age / 0.15) * math.max(0, 1 - math.max(age - 2.8, 0) / 0.6))
			end
			haze.Rate = if age > 0.2 and age < 0.6 then count(8 * (1 - smooth((age - 0.2) / 0.4))) else 0
			ash.Rate = if age > 0.25 and age < 2.6 then count(18 * (1 - smooth((age - 0.25) / 2.4))) else 0
			local power = if broken then TORN_LIGHT * 0.3 * smooth(age / 0.3) else STRIKE_LIGHT
			glow.Brightness = Comfort.flash(power * math.max(smooth(1 - age / 0.6), 0.35 * smooth(1 - age / 3.2)))
			flash.Brightness = Comfort.flash(power * (if broken then 1 else 1.5) * smooth(1 - age / 0.4))
		end)
	elseif d.stage == "depart" then
		local from = Vector3.new(origin.X, d.oy, origin.Z)
		local root = group(cue, "WyrmDeparture", from, d.impact, trackArea)
		if not root then return end
		stormCloud(root, 40)
		local crackle = sparks(root, { Speed = NumberRange.new(8, 18), Lifetime = NumberRange.new(0.15, 0.3) })
		local model = entity and entity.Model
		if not model then return end
		local opacity0: { [BasePart]: number } = {}
		local function capture(item: Instance)
			if item:IsA("BasePart") and opacity0[item] == nil then opacity0[item] = 0 end -- never the value it has now: a camera fade read here left him see-through for good
		end
		for _, item in model:GetDescendants() do capture(item) end
		local added = model.DescendantAdded:Connect(capture)
		-- he comes back out of the arrival bolt over VANISH_REVEAL, never in one step (the Wyrm chat's w29s take: he snapped
		-- in at full opacity on arrival); the group ends at the arrival, a frame before the server's jump
		root.Destroying:Connect(function() -- Destroying fires once
			added:Disconnect()
			local start = now()
			local back: RBXScriptConnection
			back = RunService.RenderStepped:Connect(function()
				local k = smooth((now() - start) / VANISH_REVEAL)
				for p, before in opacity0 do
					if p.Parent then p.LocalTransparencyModifier = before + (1 - before) * (1 - k) end
				end
				if k >= 1 then back:Disconnect() end
			end)
		end)
		-- he crackles as he fades; the last of him leaves as a bolt up into the storm
		local exit: Bolt? = nil
		local exitAt = 0
		animate(root, cue.Time, d.impact, function()
			-- he climbs visible (the server rises 0-1.2 s) and goes as his wings wrap (the clip's 1.45-1.65 s)
			local fade = smooth((now() - cue.Time - VANISH_OUT) / 0.4)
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

-- As soon as he stands in this client's world: every picture stays in use as a hair-thin, all but clear strip on his body. Fetching alone is
-- not enough, since the engine may drop a picture again while nothing on screen uses it (Roblox's page on ContentProvider.PreloadAsync).
function WyrmEffects.ready(root: BasePart)
	if root:FindFirstChild("WyrmPicture") then return end
	for _, id in PICTURES do
		local s = strip(root :: any, "WyrmPicture", id, IRON)
		s.B.Position = Vector3.new(0, 0.2, 0)
		s.Beam.Width0, s.Beam.Width1 = 0.02, 0.02
		opacity(s, 0.02)
	end
	if Weather then Weather.start(root) end
end

local HANDS = table.freeze({ group = group, bolt = bolt, drawBolt = drawBolt, mouthOf = mouthOf }) -- what SkarnWeather borrows
function WyrmEffects.cue(cue: Cue, origin: Vector3, entity: Actor?, _targetRoot: BasePart?, trackArea: Track, hazardAreas: Areas)
	if entity and entity.Root then WyrmEffects.ready(entity.Root) end -- his body may have streamed out and back
	if Weather and entity and Weather.cue(cue, origin, entity, trackArea, HANDS) then -- drawn there instead; the sounds are today's
		local at = origin + FLOOR_LIFT
		if cue.Data.bite == true then return end -- jaws: no crackle and no strike of lightning
		if cue.Data.gale then sound("Skarn_SweepGust", at)
		elseif cue.Data.stage == "mark" then sound("Skarn_MarkCrackle", at)
		elseif cue.Data.stage == "strike" then sound("Skarn_BoltStrike", at, 0.55) end
		return
	end
	if cue.Kind == "BossTeleport" then
		WyrmEffects.teleport(cue, origin, entity, trackArea, hazardAreas)
		return
	end
	local d = cue.Data
	local at = origin + FLOOR_LIFT
	local forward = Vector3.new(d.fx, 0, d.fz)
	if d.stage == "mark" or d.stage == "dive" then
		mark(cue, at, forward, d.radius, math.rad(d.arc or 360), trackArea)
		if cue.Kind == "Telegraph" and d.move == "DescendingThunder" and not d.stray then stormEye(cue, at, entity, trackArea) end
		if cue.Kind == "Telegraph" and d.move == "HeavenlyBreathRun" then mouthGlow(cue, entity, trackArea) end
		if cue.Kind == "Telegraph" and SWIPE[d.move] then swipe(cue, entity, trackArea) end
	elseif d.stage == "strike" then
		strike(cue, at, forward, d.radius, trackArea)
	elseif d.stage == "sweep" then
		breath(cue, at, forward, entity, trackArea)
	end
end

return WyrmEffects
