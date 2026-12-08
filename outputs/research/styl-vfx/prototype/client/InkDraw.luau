--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/InkDraw
-- The ColossalHammer slam rebuilt against the creator's nine reference clips (8 Dec 16:41 standard; plan in
-- outputs/research/styl-vfx/VFX_KIT_PLAN.md). Ember-bronze theme: white-hot cores, ember rims, dark bronze ink.
--   Windup: streaks spiral in to the hammer head and a soft light grows (cards tapered to nothing at their ends); a
--     spiral centred under the hammer (ground discs that turn by their Part's CFrame) fades in, contracts from 28 to 8
--     studs across and spins faster, with a soft radius tell at the cue's true radius (an ink band and a camera-facing
--     0.8-stud ember line). Over the last 0.15 s the spiral, tell and pillar line dim to 15 percent: the quiet beat.
--     Everything windup is cut on the impact frame.
--   Impact: a two-frame flash, a glassy white-gold dome, a radial fan of 16 needles 16-24 studs long (Beams only: one
--     unbroken ink stroke inside an ember line-glow sheath) that clears by +0.55 s, an ink shock ring easing out from 10
--     to 26 studs, a 16-stud ink splash, shards flung low, cracks, flakes and a shake.
--   Wave: on the server's front at the hitbox's speed, a smooth 6-stud band (hot lip, ember mid band, ink tail) of
--     untextured arcs, a broken trailing arc, and twisted rock-ink spikes of varied size erupting and sinking along it.
--   Aftermath: a balanced ring of crater spikes (dim edge glow cooling ember -> ash -> cold ink, never red) holds to
--     +1.6 s and sinks by +2.6 s; embers and smoky-ink smoke lift until +1.85 s and are gone by about +3.15 s; the
--     cracks cool the same way.
--   v9 (9 Dec): the orchestrator's v8 frame check (items 1-5), agy's v8 notes a-f and perf-lag's audit (Beam-only
--     needles, 26-stud card cap, hidden state written once) are marked "v9" below.
-- Same interface as RobloxDraw and EmberDraw. Numbers come from shared/KitTimeline and shared/EmberLook; this module
-- builds and moves instances only. Look-dev textures live in Studio's own content folder (rbxasset://textures/
-- asuras/), so nothing is uploaded; the final set goes up as one batch after the creator's yes.
local RunService = game:GetService("RunService")
local Shared = (script.Parent :: Instance).Parent:WaitForChild("Shared")
local Look = require(Shared:WaitForChild("EmberLook")) :: any
local Kit = require(Shared:WaitForChild("KitTimeline")) :: any
local SoundCues = require(Shared:WaitForChild("SoundCues")) :: any
local CuePlayer = require((script.Parent :: Instance):WaitForChild("CuePlayer")) :: any

local Draw = {}
Draw.Counts = { Drawn = 0, Parts = 0, Emitters = 0, Shakes = 0, Beams = 0 }

-- The orchestrator's texture set v1 (work/vfx-kit/textures, 17:18), copied into Studio's content folder for look-dev.
local TEX = "rbxasset://textures/asuras/kit/"
local T = {
	-- Long tapered needles for the burst and the ridge (the kit's notched shards read as arrow cursors on a Beam).
	Shards = { TEX .. "needle_strip_inked.png" },
	ShardParticle = TEX .. "shard_c.png",
	CrescentCore = TEX .. "slash_crescent_core.png",
	CrescentRim = TEX .. "slash_crescent_rim.png",
	Ring = TEX .. "slash_strip.png",
	Brush = TEX .. "brush_stroke.png",
	Flare = TEX .. "flare4.png",
	Streak = TEX .. "spark_streak.png",
	Cracks = TEX .. "crack_decal.png",
	Crater = TEX .. "ink_splash.png",
	Smoke = TEX .. "smoke_toon_4x4.png",
	Spiral = TEX .. "spiral.png",
	-- v7: the star stamp read as a black stamp; an irregular brush splash replaces it.
	Star = TEX .. "ink_splash.png",
	-- v8: swirl_shell.png is opaque grey to its edges (the faint square card behind the dome, agy f_026); the spiral
	-- texture, clear at its edges, carries the dome's inner swirl.
	Bubble = TEX .. "spiral.png",
	-- v7b: the glassy dome's fresnel rim (clear centre), and a soft glow line for the wave's trailing bands.
	BubbleRim = TEX .. "bubble_rim.png",
	LineGlow = TEX .. "slash_line_glow.png",
	ImpactStar = TEX .. "impact_star_inked.png",
	-- Tier-2 redraw (9 Dec): a and b read faint on a pale sky, so the crawl uses the thicker cores of c and d.
	Lightning = { TEX .. "lightning_c.png", TEX .. "lightning_d.png", TEX .. "lightning_c.png", TEX .. "lightning_d.png" },
	Seal = TEX .. "seal_decal.png",
	SealInk = TEX .. "seal_decal_inked.png",
	GlowDisc = TEX .. "glow_disc.png",
	Wisp = TEX .. "smoke_wisp_4x4.png",
	RingInk = TEX .. "shock_ring_inked.png",
	-- v6 kit (18:48): the dense spiky impact star, the bold crack plate, the broken wave ring and the shard sprites.
	ImpactPlain = TEX .. "impact_star.png",
	CracksGlow = TEX .. "crack_decal_glow.png",
	RingBroken = TEX .. "shock_ring_broken.png",
	ShardSprites = { TEX .. "shard_a_inked.png", TEX .. "shard_b_inked.png", TEX .. "shard_c_inked.png" },
}
local LIFT = 0.05
local HEAD_HEIGHT = 9
-- The ember-and-bronze kit from VFX_STANDARD.md section 2: core flash, glow, swatch and ink.
local HOT = Color3.fromHex("FFF3DC")
local EMBER = Color3.fromHex("FFB066")
local EMBER_SWATCH = Color3.fromHex("D18A56")
local BRONZE_INK = Color3.fromHex("252B30")
-- v9 (agy's v8 note c): crimson is reserved for ultimates, so nothing cools through red. Cooling runs ember swatch ->
-- ASH (warm umber) -> COLD_INK; ASH also replaces the v6 red-brown on the trailing ring and the flung shards.
local ASH = Color3.fromHex("3A2A22")
local COLD_INK = Color3.fromHex("1C2024")
-- The needle core's opaque sumi (agy's v8 note e).
local NEEDLE_INK = Color3.fromHex("181C20")
-- Ember swatch at `cool` 0, ash at 0.5, cold ink at 1.
local function cooled(cool: number): Color3
	local c = math.clamp(cool, 0, 1)
	return if c < 0.5 then EMBER_SWATCH:Lerp(ASH, c * 2) else ASH:Lerp(COLD_INK, (c - 0.5) * 2)
end
local DUST_NEUTRAL = Color3.fromRGB(150, 136, 118)

export type Options = {
	Root: Instance,
	Density: () -> number,
	Camera: (() -> Camera?)?,
}

local function part(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	Draw.Counts.Parts += 1
	return p
end

local function seq(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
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
	Draw.Counts.Emitters += 1
	return e
end

-- A beam between two attachments of its own on `base`.
type Strip = { A0: Attachment, A1: Attachment, Beam: Beam }
type Spike = {
	Parts: { { Part: BasePart, Layer: number, Rot: number, Side: number } },
	Angle: number,
	Width: number,
	Height: number,
	Lean: number,
	Phase: number,
	Ring: number,
	Twist: number,
	Halo: Strip,
}
local function strip(base: BasePart, name: string, props: { [string]: any }): Strip
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = name .. "A", name .. "B"
	a0.Parent, a1.Parent = base, base
	local b = Instance.new("Beam")
	b.Name = name
	b.Attachment0, b.Attachment1 = a0, a1
	b.Segments = 1
	b.Transparency = NumberSequence.new(1)
	set(b, props)
	b.Parent = base
	Draw.Counts.Beams += 1
	return { A0 = a0, A1 = a1, Beam = b }
end

-- v9 (perf-lag's VFX cost audit): a hidden beam is written once, not every frame. Every transparency write goes through
-- `hideBeam` or `showBeam`, which keep a weak record of the beams that are already hidden.
local hiddenBeams: { [Beam]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local HIDDEN = NumberSequence.new(1)
local function hideBeam(b: Beam)
	if not hiddenBeams[b] then
		b.Transparency = HIDDEN
		hiddenBeams[b] = true
	end
end
local function showBeam(b: Beam, t: NumberSequence)
	b.Transparency = t
	hiddenBeams[b] = nil
end

-- v9: transparency for a camera-facing glow card at `opacity`, clear at both ends and full only in the middle, so the card's
-- texture never shows a straight edge however bright it is drawn (a beam's transparency runs along its length only).
local function softCard(opacity: number): NumberSequence
	local o = math.clamp(opacity, 0, 1)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, 1 - 0.35 * o),
		NumberSequenceKeypoint.new(0.5, 1 - o),
		NumberSequenceKeypoint.new(0.78, 1 - 0.35 * o),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- An attachment frame on a ground circle: primary axis along the tangent, secondary axis radial, so a beam between
-- two of them lies flat.
local function arcFrame(radius: number, angle: number, y: number?): CFrame
	local c, s = math.cos(angle), math.sin(angle)
	return CFrame.fromMatrix(Vector3.new(c * radius, y or 0, s * radius), Vector3.new(-s, 0, c), Vector3.new(c, 0, s))
end

-- Bend `st` into the arc of `radius` from angle a0 through `span` radians (cubic Bezier handles).
local function placeArc(st: Strip, radius: number, a0: number, span: number, y: number?)
	st.A0.CFrame = arcFrame(radius, a0, y)
	st.A1.CFrame = arcFrame(radius, a0 + span, y)
	local handle = radius * 4 / 3 * math.tan(span / 4)
	st.Beam.CurveSize0 = handle
	st.Beam.CurveSize1 = handle
end

-- A flat textured square like placeFlat, turned `turn` radians about the vertical.
local function placeFlatTurned(st: Strip, half: number, y: number, turn: number)
	local x, z = Vector3.new(math.cos(turn), 0, math.sin(turn)), Vector3.new(-math.sin(turn), 0, math.cos(turn))
	st.A0.CFrame = CFrame.fromMatrix(-x * half + Vector3.new(0, y, 0), x, z)
	st.A1.CFrame = CFrame.fromMatrix(x * half + Vector3.new(0, y, 0), x, z)
	st.Beam.Width0 = half * 2
	st.Beam.Width1 = half * 2
end

-- A flat textured square of half-size `half` lying on the ground at `y`.
local function placeFlat(st: Strip, half: number, y: number)
	st.A0.CFrame = CFrame.fromMatrix(Vector3.new(-half, y, 0), Vector3.xAxis, Vector3.zAxis)
	st.A1.CFrame = CFrame.fromMatrix(Vector3.new(half, y, 0), Vector3.xAxis, Vector3.zAxis)
	st.Beam.Width0 = half * 2
	st.Beam.Width1 = half * 2
end

local function groundColor(cue: any, skip: { Instance }): Color3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(cue.X, cue.Y + 3, cue.Z), Vector3.new(0, -8, 0), params)
	if hit and hit.Instance:IsA("Terrain") then
		local ok, value = pcall(function()
			return (hit.Instance :: Terrain):GetMaterialColor(hit.Material)
		end)
		return if ok then value else nil
	elseif hit and hit.Instance:IsA("BasePart") then
		return (hit.Instance :: BasePart).Color
	end
	return nil
end

-- A beam whose texture has not loaded draws as a solid sheet for its first frames (agy, v6: the cream floor at the
-- windup start), so every look-dev texture is preloaded once, when the drawer is made.
local preloaded = false
local function preload()
	if preloaded then
		return
	end
	preloaded = true
	local list = {}
	for _, v in (T :: any) do
		if type(v) == "table" then
			for _, id in v do
				table.insert(list, id)
			end
		else
			table.insert(list, v)
		end
	end
	task.spawn(function()
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)
end

function Draw.new(options: Options): (cue: any) -> any
	preload()
	return function(cue: any): any
		local spec = cue.Spec
		local radius: number = spec.Radius
		local wave = spec.Speed ~= nil
		local density = math.clamp(options.Density(), 0, 1)
		local reduced = density < 1
		local seed = (cue.Id * 7919) % 100000 + 17
		local rand = Look.rng(seed + 11)
		local model = Instance.new("Model")
		model.Name = "InkSlam" .. cue.Id
		local centre = CFrame.new(cue.X, cue.Y + LIFT, cue.Z)
		local base = part("Base", model)
		base.Transparency = 1
		base.Size = Vector3.one
		base.CFrame = centre

		local ground = groundColor(cue, { options.Root, model }) or DUST_NEUTRAL
		local dust = DUST_NEUTRAL:Lerp(ground, 0.2):Lerp(Color3.new(1, 1, 1), 0.2)
		local stone = ground:Lerp(Color3.fromRGB(58, 50, 44), 0.7)
		-- v4 (orchestrator 17:44, "ink in daylight"): residue ink takes some of the ground's colour so it reads as a scorch,
		-- not a hole; pure ink is kept for the backing under bright shapes, where it makes them read against daylight.
		local scorch = BRONZE_INK:Lerp(ground, 0.35)
		local origin = if wave then math.min(6, radius) else radius

		-- Windup: the gather at the hammer head.
		local head = part("QiHead", model)
		head.Transparency = 1
		head.Shape = Enum.PartType.Ball
		head.Size = Vector3.new(10, 10, 10)
		head.CFrame = centre + Vector3.new(0, HEAD_HEIGHT, 0)
		local light = Instance.new("PointLight")
		light.Color = EMBER
		light.Shadows = false
		light.Brightness = 0
		light.Parent = head
		local gather = emitter(head, {
			Texture = T.Streak,
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Speed = NumberRange.new(12, 16),
			Lifetime = NumberRange.new(0.3, 0.4),
			Size = seq({ { 0, 0.9 }, { 1, 0.25 } }),
			Transparency = seq({ { 0, 1 }, { 0.25, 0 }, { 1, 0.3 } }),
			Color = ColorSequence.new(EMBER, HOT),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 3,
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq({ { 0, -2 }, { 1, -1 } }),
		})

		-- v9 (orchestrator v8 check, item 1): flare4's alpha keeps an 8-20 percent pedestal out to 0.8 of its radius, and at
		-- Brightness 3 an additive card turned that into a flat fill with a cut rim: two glowing boxes against a dark ground.
		-- Both cards are dimmer now and taper to nothing well inside their ends (see `softCard`).
		local headGlow = strip(base, "HeadGlow", {
			Texture = T.GlowDisc, FaceCamera = true, Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 1, ZOffset = 2,
		})
		local headCore = strip(base, "HeadCore", {
			Texture = T.Flare, FaceCamera = true, Color = ColorSequence.new(HOT), LightEmission = 1, LightInfluence = 0, Brightness = 1.4, ZOffset = 2.2,
		})
		-- v4 (orchestrator 17:45, fix 2): a warning seal at the true hit radius from the first windup frame (ink seal under an
		-- ember seal), and an inked ring closing inward that reaches the impact zone at the moment of impact.
		local closing = strip(base, "ClosingRing", {
			Texture = T.RingInk, Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 3, ZOffset = 0.5,
		})
		local sealInk = strip(base, "SealInk", {
			Texture = T.SealInk, Color = ColorSequence.new(BRONZE_INK), LightEmission = 0, LightInfluence = 0, ZOffset = 0.12,
		})
		local sealGlow = strip(base, "SealGlow", {
			Texture = T.Seal, Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 2, ZOffset = 0.3,
		})

		-- v8 (agy's v7 second opinion, fix 1): the hit-radius brush ring aliased into a 1-pixel dotted wire and the crawl
		-- bolts read as two glowing cards flanking the pillar, so both are gone; the wave itself carries the radius.
		-- ref03's charge as a spiral centred under the hammer: four discs lying on the ground, each a SurfaceGui image on a
		-- thin Part that turns by its CFrame (no UV pan or wrap, so no square border can clip an arm, and an image that has
		-- not loaded draws nothing): ink arms, ember outer arms trailing them, an amber inner swirl, a 3-stud hot core.
		local function groundDisc(name: string, image: string, colour: Color3, lit: boolean, brightness: number): { Part: Part, Image: ImageLabel }
			local p = part(name, model)
			p.Transparency = 1
			p.Size = Vector3.new(1, 0.05, 1)
			p.CFrame = centre
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Top
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(512, 512)
			gui.LightInfluence = if lit then 1 else 0
			gui.Brightness = brightness
			gui.Parent = p
			local img = Instance.new("ImageLabel")
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Image = image
			img.ImageColor3 = colour
			img.ImageTransparency = 1
			img.Parent = gui
			return { Part = p, Image = img }
		end
		local spiral = {
			groundDisc("SpiralInk", T.Spiral, BRONZE_INK, true, 1),
			groundDisc("SpiralOuter", T.Spiral, EMBER_SWATCH, false, 1.6),
			groundDisc("SpiralInner", T.Spiral, EMBER, false, 2),
			groundDisc("SpiralCore", T.GlowDisc, HOT, false, 2.5),
		}
		-- v8 (orchestrator 01:09): the radius tell. The spiral reads as a small danger area, so the cue's true radius gets
		-- a soft ring: a sumi-ink band 1 stud wide over a wider, faint ember band whose outer stud shows as the edge, both
		-- untextured smooth arcs (nothing thinner than a stud), always dimmer than the spiral.
		local TELL_SEGMENTS = 16
		local tellInk: { Strip } = {}
		local tellEdge: { Strip } = {}
		for i = 1, TELL_SEGMENTS do
			table.insert(tellInk, strip(base, "TellInk" .. i, {
				Width0 = 1, Width1 = 1, Color = ColorSequence.new(BRONZE_INK), LightEmission = 0, LightInfluence = 0, Segments = 10, ZOffset = 0.2,
			}))
			-- v9 (agy note a): a flat band seen almost edge-on aliased to one pixel on the far arc, so the ember edge is a
			-- camera-facing line 0.8 studs wide just above the ground: the same thickness near and far.
			table.insert(tellEdge, strip(base, "TellEdge" .. i, {
				Width0 = 0.8, Width1 = 0.8, FaceCamera = true, Color = ColorSequence.new(EMBER_SWATCH), LightEmission = 0.4, LightInfluence = 0,
				Brightness = 1, Segments = 10, ZOffset = 0.15,
			}))
		end
		-- v8: a soft-edged line texture, so the pillar never reads as a hard-edged card.
		local pillar = strip(base, "WindupPillar", {
			Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 1.5, ZOffset = 1,
		})
		-- v9: camera-facing cards stay within 26 studs (perf-lag's audit; was 30 tall).
		pillar.A0.Position, pillar.A1.Position = Vector3.new(0, 0.2, 0), Vector3.new(0, 26, 0)
		local column = part("WindupColumn", model)
		column.Transparency = 1
		column.Shape = Enum.PartType.Cylinder
		column.Size = Vector3.new(18, 16, 16)
		column.CFrame = centre * CFrame.new(0, 9, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local columnInk = emitter(column, {
			Texture = T.Streak, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Speed = NumberRange.new(10, 16),
			Lifetime = NumberRange.new(0.4, 0.6), Size = seq({ { 0, 1.1 }, { 1, 0.3 } }), Acceleration = Vector3.new(0, 35, 0),
			Transparency = seq({ { 0, 1 }, { 0.2, 0.1 }, { 1, 0.5 } }), Color = ColorSequence.new(BRONZE_INK),
			LightEmission = 0, LightInfluence = 0, Orientation = Enum.ParticleOrientation.VelocityParallel,
		})
		local disc = part("ChargeDisc", model)
		disc.Transparency = 1
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.2, 2 * (origin * 1.8 + 8), 2 * (origin * 1.8 + 8))
		disc.CFrame = centre * CFrame.Angles(0, 0, math.pi / 2)
		local rising = emitter(disc, {
			Texture = T.Streak, Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			EmissionDirection = Enum.NormalId.Right, SpreadAngle = Vector2.new(15, 15), Speed = NumberRange.new(8, 16),
			Lifetime = NumberRange.new(0.6, 1), Size = seq({ { 0, 0.6 }, { 1, 0.15 } }),
			Transparency = seq({ { 0, 0 }, { 1, 1 } }), Color = ColorSequence.new(HOT, EMBER),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, Orientation = Enum.ParticleOrientation.VelocityParallel,
		})
		local inkStreaks = emitter(disc, {
			Texture = T.Streak, Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, Speed = NumberRange.new(14, 20),
			Lifetime = NumberRange.new(0.35, 0.5), Size = seq({ { 0, 0.9 }, { 1, 0.3 } }),
			Transparency = seq({ { 0, 1 }, { 0.2, 0.1 }, { 1, 0.4 } }), Color = ColorSequence.new(BRONZE_INK),
			LightEmission = 0, LightInfluence = 0, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq({ { 0, -2.5 }, { 1, -1.5 } }),
		})

		-- ref08's first frame: a star on the ground, a dome rim and an impact star at contact.
		local splashTurn = rand() * 2 * math.pi
		local star = strip(base, "StarDecal", {
			Texture = T.Star, Color = ColorSequence.new(BRONZE_INK), LightEmission = 0, LightInfluence = 0, ZOffset = 0.35,
		})
		-- v7 (fix 1): the dome is a white-hot filled glow (FFF3DC) 14-18 studs across, with a thin ember rim.
		-- v7b (orchestrator 00:33, fix 1): a glassy white-gold sphere: a bright fresnel rim round a clear centre with a
		-- faint inner glow and swirl, about 0.6 of the needle fan's reach by +0.07 s, gone by +0.3 s.
		local bubble = strip(base, "Bubble", {
			Texture = T.GlowDisc, FaceCamera = true, Color = ColorSequence.new(HOT), LightEmission = 1, LightInfluence = 0, Brightness = 2, ZOffset = 2.5,
		})
		-- v9 (agy's v8 note b, found by switching the dome cards off one at a time in the sandbox): bubble_rim.png keeps an
		-- alpha-15 fresnel fill inside a rim at 0.9 of the card, so at Brightness 4 the fill read as a pale square card
		-- between near-straight sides. Brightness 2 and at most 75 percent opacity keep the rim and lose the card.
		local domeRim = strip(base, "DomeRim", {
			Texture = T.BubbleRim, FaceCamera = true, Color = ColorSequence.new(HOT, EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 2, ZOffset = 2.6,
		})
		local domeSwirl = strip(base, "DomeSwirl", {
			Texture = T.Bubble, FaceCamera = true, Color = ColorSequence.new(EMBER), LightEmission = 0.6, LightInfluence = 0, Brightness = 1.5, ZOffset = 2.55,
		})

		local flick = strip(base, "SumiFlick", {
			Texture = T.Brush, FaceCamera = true, Color = ColorSequence.new(BRONZE_INK), LightEmission = 0, LightInfluence = 0, ZOffset = 4,
		})
		-- v9: within the 26-stud card cap (was 36 long).
		flick.A0.Position, flick.A1.Position = Vector3.new(-12, 2.5, 0), Vector3.new(12, 9, 0)
		flick.Beam.Width0, flick.Beam.Width1 = 7, 3

		-- Impact: flare, crescent, crater and cracks.
		local flare = strip(base, "Flare", {
			-- v9 (agy note b): flare4's pedestal showed as a faint tan card under the dome at Brightness 6; dimmer, and
			-- tapered by softCard.
			Texture = T.Flare, FaceCamera = true, Color = ColorSequence.new(HOT),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, ZOffset = 3,
		})
		local crescent = strip(base, "CrescentRim", {
			Texture = T.CrescentRim, FaceCamera = true, Color = ColorSequence.new(EMBER),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, ZOffset = 2,
		})
		local crescentCore = strip(base, "CrescentCore", {
			Texture = T.CrescentCore, FaceCamera = true, Color = ColorSequence.new(BRONZE_INK),
			LightEmission = 0, LightInfluence = 0, ZOffset = 2.1,
		})
		for _, st in { crescent, crescentCore } do
			st.A0.Position = Vector3.new(-14, 9, 0)
			st.A1.Position = Vector3.new(14, 9, 0)
			st.Beam.Width0, st.Beam.Width1 = 28, 28
			-- v5: the tall crescent read as a grey chrome sickle above the crown; the dome and crown carry the burst.
			st.Beam.Enabled = false
		end
		local crater = strip(base, "Crater", {
			Texture = T.Crater, Color = ColorSequence.new(scorch),
			LightEmission = 0, LightInfluence = 1, ZOffset = 0.1,
		})
		local cracks = strip(base, "Cracks", {
			Texture = T.CracksGlow, Color = ColorSequence.new(EMBER),
			LightEmission = 1, LightInfluence = 0, Brightness = 2, ZOffset = 0.3,
		})
		local craterReach = if wave then Look.CraterReach else math.max(radius, Look.CraterReach)

		-- v5 crystal crown: faceted shards splayed 25-65 degrees out from vertical around the impact ring. Each is a
		-- cross of wedge pairs: a white-hot Neon core, an ember Neon rim a size up, and an ink root at the base.
		-- v7 (review fix 1): a full radial fan of long thin needles round the impact.
		-- v8 (agy fix 4): an opaque ink core inside an ember glow sheath, so each needle keeps its edge against the sky under
		-- bloom. All needles clear by +0.55 s (fix 3): the crater shards below carry the residue.
		-- v9 (orchestrator 01:52, agy note e, perf-lag's audit): Beams only, two per needle in place of 12 rebuilt wedges:
		-- a camera-facing #FFB066 line-glow sheath 1.2-1.6 studs wide at the base and one unbroken opaque #181C20 ink stroke
		-- at 45 percent of it (0.55-0.75 studs), tapering to a point. 16 needles (the spec's cap; 8 reduced), 16-24 studs
		-- long and splayed 18-72 degrees, so the burst is wider from longer needles, not more of them.
		local shards: { { Sheath: Strip, Core: Strip, Frame: CFrame, Length: number, Width: number, Delay: number } } = {}
		local shardCount = if reduced then 8 else 16
		for i = 1, shardCount do
			local angle = (i - 1) / shardCount * 2 * math.pi + (rand() - 0.5) * 0.3
			local tilt = math.rad(18 + rand() * 54)
			local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local dir = (Vector3.yAxis * math.cos(tilt) + outward * math.sin(tilt)).Unit
			local at = outward * (math.min(origin, 5) * (0.25 + rand() * 0.4))
			-- Local Y runs along the needle.
			local frame = CFrame.fromMatrix(at, outward:Cross(Vector3.yAxis).Unit, dir)
			table.insert(shards, {
				Sheath = strip(base, "NeedleSheath" .. i, {
					Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0,
					Brightness = 4, ZOffset = 0,
				}),
				-- The two strips are coplanar and sort by their centres, which differ along a needle tilted toward the
				-- camera; a 1.5-stud ZOffset gap keeps the ink drawn over the glow on every needle (sandbox check, 02:25).
				Core = strip(base, "NeedleCore" .. i, {
					FaceCamera = true, Color = ColorSequence.new(NEEDLE_INK), LightEmission = 0, LightInfluence = 0, ZOffset = 1.5,
				}),
				Frame = frame,
				Length = 16 + rand() * 8,
				Width = 1.2 + rand() * 0.4,
				Delay = 0.02 + rand() * 0.015,
			})
		end
		-- v8: tapered spikes for the wave ridge and the crater ring. Each is a cross of wedge pairs in two layers: an ink
		-- body over the lower 72 percent and a narrower ember layer that shows above half height, so the tips glow and the
		-- bodies read dark against the ground and the sky.
		-- v9 (orchestrator v8 check, item 3): identical upright cones with glowing tips read as crayons. Each spike is now a
		-- single dark rock-ink body (tone varied per spike) with a random twist about its own axis, its size varied about
		-- 30 percent and its lean 15-30 degrees outward; the ember is a dim soft halo behind the body (a camera-facing line
		-- glow, wider than the spike), so only the silhouette's edges glow, cooling to ash.
		local SPIKE_LAYERS = {
			{ Material = Enum.Material.SmoothPlastic, Width = 1, Length = 1, Thick = 0.5, Transparency = 0 },
		}
		local function vary(mean: number): number
			return mean * (0.7 + 0.6 * rand())
		end
		local function spike(name: string, angle: number, width: number, height: number, lean: number, phase: number): Spike
			local list = {}
			local tone = BRONZE_INK:Lerp(stone, 0.12 + 0.2 * rand())
			for layer = 1, #SPIKE_LAYERS do
				for _, rot in { 0, math.pi / 2 } do
					for _, side in { -1, 1 } do
						local w = Instance.new("WedgePart")
						w.Name = name .. "_" .. layer
						w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
						w.Material = SPIKE_LAYERS[layer].Material
						w.Color = tone
						w.Reflectance = 0
						w.Transparency = 1
						w.Parent = model
						Draw.Counts.Parts += 1
						table.insert(list, { Part = w, Layer = layer, Rot = rot, Side = side })
					end
				end
			end
			local halo = strip(base, name .. "Halo", {
				Texture = T.LineGlow, FaceCamera = true, Color = ColorSequence.new(EMBER_SWATCH), LightEmission = 1, LightInfluence = 0,
				Brightness = 0.9,
			})
			return {
				Parts = list, Angle = angle, Width = width, Height = height, Lean = lean, Phase = phase, Ring = 0,
				Twist = rand() * math.pi / 2, Halo = halo,
			}
		end
		-- Stand `sp` at `radius` along its angle, `grow` (0 to 1) of its height out of the ground; `cool` (0 to 1) turns
		-- the edge glow to ash and dims it; hidden when `grow` is 0.
		local function poseSpike(sp: Spike, radius: number, grow: number, cool: number)
			local show = grow > 0.01
			local outward = Vector3.new(math.cos(sp.Angle), 0, math.sin(sp.Angle))
			local dir = (Vector3.yAxis * math.cos(sp.Lean) + outward * math.sin(sp.Lean)).Unit
			local frame = CFrame.fromMatrix(outward * radius, outward:Cross(Vector3.yAxis).Unit, dir)
				* CFrame.new(0, -(1 - grow) * sp.Height, 0)
			for _, item in sp.Parts do
				local w = item.Part
				if not show then
					if w.Transparency ~= 1 then
						w.Transparency = 1
					end
				else
					local L = SPIKE_LAYERS[item.Layer]
					local len = sp.Height * L.Length
					local half = sp.Width * L.Width * 0.5
					w.Size = Vector3.new(L.Thick, len, half)
					local cf = frame * CFrame.Angles(0, item.Rot + sp.Twist, 0) * CFrame.new(0, len / 2, item.Side * half / 2)
					if item.Side > 0 then
						cf *= CFrame.Angles(0, math.pi, 0)
					end
					w.CFrame = base.CFrame * cf
					w.Transparency = L.Transparency
				end
			end
			local halo = sp.Halo
			if show then
				halo.A0.Position = frame.Position
				halo.A1.Position = (frame * CFrame.new(0, sp.Height * 0.88, 0)).Position
				halo.Beam.Width0, halo.Beam.Width1 = sp.Width * 1.6, sp.Width * 0.3
				halo.Beam.Color = ColorSequence.new(cooled(cool))
				showBeam(halo.Beam, NumberSequence.new(1 - 0.5 * (1 - 0.6 * cool) * math.min(1, grow * 1.5)))
			else
				hideBeam(halo.Beam)
			end
		end
		-- v8 (agy fix 3): the residue is a balanced ring of crater shards on a 7-12 stud ring, leaning out; they rise at
		-- +0.05 s, hold to +1.6 s and sink by +2.6 s while their edge glow cools. v9: 1.6 studs at the base and 5 tall on
		-- average, each varied about 30 percent, leaning 15-30 degrees.
		local craterShards: { Spike } = {}
		local craterCount = if reduced then 6 else 9
		for i = 1, craterCount do
			local sp = spike("CraterShard" .. i, (i - 1) / craterCount * 2 * math.pi + (rand() - 0.5) * 0.35, vary(1.6), vary(5), math.rad(15 + rand() * 15), 0)
			sp.Ring = 7 + rand() * 5
			table.insert(craterShards, sp)
		end

		-- v6: the impact star as two single particles (camera-facing squares that stay centred at any range): the plain
		-- star for three frames, and the inked star a frame later at a 16-degree turn, fading out by 0.09 s.
		local starAt = Instance.new("Attachment")
		starAt.Name = "ImpactStarAt"
		starAt.Position = Vector3.new(0, 4, 0)
		starAt.Parent = base
		local starPlain = emitter(starAt, {
			Texture = T.ImpactPlain, Speed = NumberRange.new(0), Lifetime = NumberRange.new(3 / 60), LockedToPart = true,
			-- v9 (perf-lag's audit): 26 studs, the spec's cap for a single flash sprite (was 56).
			Size = NumberSequence.new(26), Transparency = NumberSequence.new(0), ZOffset = 3.2,
			Color = ColorSequence.new(HOT, EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 4,
			Rotation = NumberRange.new(0),
		})
		local starInk = emitter(starAt, {
			Texture = T.ImpactStar, Speed = NumberRange.new(0), Lifetime = NumberRange.new(0.09), LockedToPart = true,
			-- v9: 26 studs, the card cap (was 38).
			Size = NumberSequence.new(26), ZOffset = 3.5,
			Transparency = seq({ { 0, 1 }, { 0.18, 1 }, { 0.19, 0 }, { 0.55, 0 }, { 1, 1 } }),
			Color = ColorSequence.new(EMBER), LightEmission = 0.6, LightInfluence = 0, Brightness = 3,
			Rotation = NumberRange.new(16),
		})

		-- v6: shard sprites flung outward and low along the ground at the impact (inked for daylight).
		local flung: { ParticleEmitter } = {}
		local flingCount = if reduced then 5 else 9
		for i = 1, flingCount do
			local angle = (i - 1) / flingCount * 2 * math.pi + rand() * 0.4
			local outward = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local a = Instance.new("Attachment")
			a.Name = "Fling" .. i
			a.CFrame = CFrame.lookAt(outward * 1.5 + Vector3.new(0, 0.8, 0), outward * 2.5 + Vector3.new(0, 1.05, 0))
			a.Parent = base
			table.insert(flung, emitter(a, {
				Texture = T.ShardSprites[(i - 1) % 3 + 1], EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(22, 8),
				Speed = NumberRange.new(30, 52), Lifetime = NumberRange.new(0.5, 0.85), Drag = 2.2, Acceleration = Vector3.new(0, -45, 0),
				Size = seq({ { 0, 2.2 }, { 1, 1.2 } }), Transparency = seq({ { 0, 0 }, { 0.75, 0.1 }, { 1, 1 } }),
				Color = ColorSequence.new(HOT, ASH), LightEmission = 0.35, LightInfluence = 0, Brightness = 2,
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-320, 320), Rate = 0,
			}))
		end

		-- The one-frame release ring at contact.
		local spikeRing = strip(base, "SpikeRing", {
			Texture = TEX .. "spike_ring_inked.png", Color = ColorSequence.new(HOT), LightEmission = 1, LightInfluence = 0, Brightness = 4, ZOffset = 0.6,
		})
		-- Ink partner under the glowing cracks.
		local crackInk = strip(base, "CrackInk", {
			Texture = T.Cracks, Color = ColorSequence.new(BRONZE_INK), LightEmission = 0, LightInfluence = 0, ZOffset = 0.25,
		})

		-- Emitters at the feet: toon dust, sparks and flakes.
		local feet = part("Feet", model)
		feet.Transparency = 1
		feet.Size = Vector3.new(6, 0.2, 6)
		feet.CFrame = centre
		local plume = emitter(feet, {
			Texture = T.Smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(60, 60),
			Speed = NumberRange.new(8, 16), Lifetime = NumberRange.new(0.7, 1.1),
			Size = seq({ { 0, 2 }, { 1, 5 } }), Transparency = seq({ { 0, 0.35 }, { 0.6, 0.55 }, { 1, 1 } }),
			Color = ColorSequence.new(dust), LightEmission = 0, LightInfluence = 1, Drag = 3,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
		})
		local skirt = emitter(feet, {
			Texture = T.Smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Speed = NumberRange.new(16, 26), Lifetime = NumberRange.new(0.6, 0.9),
			Size = seq({ { 0, 1.5 }, { 1, 3.5 } }), Transparency = seq({ { 0, 0.35 }, { 0.6, 0.55 }, { 1, 1 } }),
			Color = ColorSequence.new(dust), LightEmission = 0, LightInfluence = 1, Drag = 3.5,
			Rotation = NumberRange.new(0, 360),
		})
		local sparks = emitter(feet, {
			Texture = T.Streak, EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(75, 75),
			Speed = NumberRange.new(30, 52), Lifetime = NumberRange.new(0.25, 0.5),
			Size = seq({ { 0, 0.7 }, { 1, 0.2 } }), Transparency = seq({ { 0, 0 }, { 1, 0.5 } }),
			Color = ColorSequence.new(HOT, EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 4,
			Acceleration = Vector3.new(0, -70, 0), Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq({ { 0, -2.5 }, { 1, -1 } }),
		})
		local flakes = emitter(feet, {
			Texture = T.ShardParticle, Brightness = 0.4,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(70, 70),
			Speed = NumberRange.new(20, 36), Lifetime = NumberRange.new(0.9, 1.4),
			Size = NumberSequence.new(0.9), Transparency = seq({ { 0, 0 }, { 0.85, 0 }, { 1, 1 } }),
			Color = ColorSequence.new(BRONZE_INK:Lerp(stone, 0.4)), LightEmission = 0, LightInfluence = 1,
			Acceleration = Vector3.new(0, -60, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-300, 300),
		})

		local embers = emitter(feet, {
			Texture = T.Streak, Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20),
			Speed = NumberRange.new(5, 9), Lifetime = NumberRange.new(0.8, 1.2),
			Size = seq({ { 0, 0.9 }, { 1, 0.25 } }), Transparency = seq({ { 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 } }),
			Color = ColorSequence.new(EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 2.5,
			Acceleration = Vector3.new(0, 2, 0), Orientation = Enum.ParticleOrientation.VelocityParallel,
		})
		local emberDisc = part("EmberDisc", model)
		emberDisc.Transparency = 1
		emberDisc.Size = Vector3.new(14, 0.2, 14)
		emberDisc.CFrame = centre
		embers.Parent = emberDisc
		-- v9 (orchestrator v8 check, item 4): the settle wisps read as thin white scribbles in daylight and outlived the
		-- planned end. They are soft toon-smoke cards in smoky ink (#2A2E33, agy note d), faded in and out, half lit so the sun
		-- cannot whiten them; a few #FFB066 embers rise with them.
		local wisps = emitter(emberDisc, {
			Texture = T.Smoke, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
			Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
			EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(15, 15),
			Speed = NumberRange.new(2, 4), Lifetime = NumberRange.new(0.9, 1.3), Drag = 1,
			Size = seq({ { 0, 2.5 }, { 1, 5.5 } }), Transparency = seq({ { 0, 1 }, { 0.2, 0.62 }, { 0.6, 0.75 }, { 1, 1 } }),
			Color = ColorSequence.new(Color3.fromHex("2A2E33")), LightEmission = 0, LightInfluence = 0.5,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
		})

		-- Rocks on scripted arcs (pinnable for stills).
		local rocks: { { Part: Part, Chunk: any } } = {}
		-- Cube rocks read as Roblox parts beside the references, so the flakes carry the debris for now.
		for i, c in Look.chunks(seed + 1, 0) do
			local p = Instance.new("WedgePart")
			p.Name = "Rock" .. i
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = model
			Draw.Counts.Parts += 1
			p.Material = Enum.Material.Slate
			p.MaterialVariant = ""
			p.Reflectance = 0
			p.Color = stone:Lerp(BRONZE_INK, 0.45)
			p.Size = Vector3.new(c.Size * 0.22, c.Size * 1.1, c.Size * 0.7)
			p.Transparency = 1
			table.insert(rocks, { Part = p, Chunk = c })
		end

		-- The wave: three staggered arcs (the lead one is the front), an ink band behind the front, a ridge of spikes
		-- riding it and dust kicked up along it.
		local arcs: { { Strip } } = {}
		-- v8 (agy fix 2): the band is six concentric untextured arcs (no texture, so no pixel blocks), 6 studs deep: a
		-- 0.6-stud hot lip, a 3-stud ember-to-swatch mid band and a 2.4-stud ink tail.
		local BAND = {
			{ Back = 0.3, Width = 0.6, Color = HOT, Emission = 1, Brightness = 4, Opacity = 1 },
			{ Back = 1.1, Width = 1.0, Color = EMBER, Emission = 1, Brightness = 2, Opacity = 0.8 },
			{ Back = 2.1, Width = 1.0, Color = EMBER:Lerp(EMBER_SWATCH, 0.5), Emission = 1, Brightness = 1.6, Opacity = 0.6 },
			{ Back = 3.1, Width = 1.0, Color = EMBER_SWATCH, Emission = 0.7, Brightness = 1.2, Opacity = 0.42 },
			{ Back = 4.2, Width = 1.2, Color = BRONZE_INK, Emission = 0, Brightness = 1, Opacity = 0.55 },
			{ Back = 5.4, Width = 1.2, Color = BRONZE_INK, Emission = 0, Brightness = 1, Opacity = 0.3 },
		}
		local BAND_SEGMENTS = 8
		local band: { { Strip } } = {}
		local surge: Strip = nil :: any
		local ridge: { Spike } = {}
		local riders: { Attachment } = {}
		local riderEmitters: { ParticleEmitter } = {}
		if wave then
			-- v6: the front is two flat shock_ring_broken decals on the ground (hot outer edge, fading inner side): the lead
			-- in amber on the server's front, the second in ash (v9; red-brown before) lagging 0.08 s and turned, so the breaks don't line up.
			for k = 1, 2 do
				table.insert(arcs, { strip(base, "FrontRing" .. k, {
					Texture = T.RingBroken,
					Color = ColorSequence.new(if k == 1 then EMBER else ASH),
					LightEmission = if k == 1 then 1 else 0.3, LightInfluence = 0,
					Brightness = if k == 1 then 4 else 1.5, ZOffset = 1 - k * 0.2,
				}) })
			end
			-- v7 (fix 4): the front itself is one thin, bright, continuous ring hugging the ground: a hot lip under 1 stud
			-- tall on a flat ember glow. The broken decal above only trails it.
			-- v9 (orchestrator v8 check, item 5): drawn hot, its broken arcs read as detached white crescent swooshes at the
			-- impact; it is an ink shock ring now, the shadow of the burst rather than more light.
			surge = strip(base, "SurgeRing", {
				Texture = T.RingBroken, Color = ColorSequence.new(BRONZE_INK, ASH), LightEmission = 0, LightInfluence = 0, Brightness = 1, ZOffset = 1.3,
			})
			for k, layer in BAND do
				local list = {}
				for i = 1, BAND_SEGMENTS do
					table.insert(list, strip(base, "Band" .. k .. "_" .. i, {
						Width0 = layer.Width, Width1 = layer.Width, Color = ColorSequence.new(layer.Color),
						LightEmission = layer.Emission, LightInfluence = 0, Brightness = layer.Brightness, Segments = 10,
						ZOffset = 1.2 - k * 0.1,
					}))
				end
				band[k] = list
			end
			-- v8 (agy fix 2): 14 tapered rock-and-ink shards 1.5 studs behind the edge; each rises in 0.08 s, holds 0.2 s and
			-- sinks over 0.25 s, staggered round the ring. v9 (item 3): 2.2 studs at the base and 6.5 tall on average, each
			-- varied about 30 percent, leaning 15-30 degrees out.
			local count = if reduced then 7 else 14
			for i = 1, count do
				table.insert(ridge, spike("Ridge" .. i, (i - 1) / count * 2 * math.pi + (rand() - 0.5) * 0.3, vary(2.2), vary(6.5), math.rad(15 + rand() * 15), rand()))
			end
			-- v9 (perf-lag's audit): 10 riders on the full path (the spec's cap), 5 reduced.
			for i = 1, if reduced then 5 else 10 do
				local a = Instance.new("Attachment")
				a.Name = "Rider" .. i
				a.Parent = base
				table.insert(riders, a)
				table.insert(riderEmitters, emitter(a, {
					Texture = T.Streak, Orientation = Enum.ParticleOrientation.VelocityParallel,
					EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(25, 25),
					Speed = NumberRange.new(18, 30), Lifetime = NumberRange.new(0.2, 0.35),
					Size = seq({ { 0, 0.8 }, { 1, 0.2 } }), Transparency = seq({ { 0, 0 }, { 1, 1 } }),
					Color = ColorSequence.new(HOT, EMBER), LightEmission = 1, LightInfluence = 0, Brightness = 3,
					Drag = 3, Acceleration = Vector3.new(0, 12, 0), Rate = 8,
				}))
				table.insert(riderEmitters, emitter(a, {
					Texture = T.Wisp, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4, FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
					EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(30, 30),
					Speed = NumberRange.new(3, 6), Lifetime = NumberRange.new(0.6, 0.9), Drag = 2,
					Size = seq({ { 0, 1.6 }, { 1, 3.4 } }), Transparency = seq({ { 0, 0.35 }, { 0.6, 0.55 }, { 1, 1 } }),
					Color = ColorSequence.new(Color3.fromHex("877151")), LightEmission = 0, LightInfluence = 0, Rotation = NumberRange.new(0, 360), Rate = 3,
				}))
			end
		end

		-- The impact frame: a brightness pulse on this client's camera (off on the reduced path).
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "InkSlamGrade" .. cue.Id
		grade.Parent = workspace.CurrentCamera

		model.Parent = options.Root
		Draw.Counts.Drawn += 1

		-- Camera shake, applied after the camera scripts and undone next frame so a scripted camera does not drift.
		local shakeName = "InkShake" .. cue.Id
		local shakeAmp = 0
		local lastWritten: CFrame? = nil
		local lastOffset = CFrame.identity
		local bound = false
		local shakeRand = Look.rng(seed + 4)
		local function cameraNow(): Camera?
			return if options.Camera then options.Camera() else workspace.CurrentCamera
		end
		local function bindShake()
			if bound then
				return
			end
			bound = true
			Draw.Counts.Shakes += 1
			RunService:BindToRenderStep(shakeName, Enum.RenderPriority.Camera.Value + 1, function()
				local camera = cameraNow()
				if not camera then
					return
				end
				local cf = camera.CFrame
				if lastWritten and cf == lastWritten then
					cf = cf * lastOffset:Inverse()
				end
				local distance = (cf.Position - centre.Position).Magnitude
				local amp = shakeAmp * math.clamp(1 - distance / 160, 0.25, 1)
				local offset = CFrame.new((shakeRand() - 0.5) * 2 * amp, (shakeRand() - 0.5) * 2 * amp, 0)
					* CFrame.Angles(0, 0, (shakeRand() - 0.5) * 0.03 * amp)
				camera.CFrame = cf * offset
				lastWritten = camera.CFrame
				lastOffset = offset
			end)
		end
		local function unbindShake()
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(shakeName)
				local camera = cameraNow()
				if camera and lastWritten and camera.CFrame == lastWritten then
					camera.CFrame = camera.CFrame * lastOffset:Inverse()
				end
				lastWritten = nil
			end
		end

		local impacted = false
		-- Sound on every beat (VFX rule 15): cue names from shared/SoundCues, silent until the audio owner adds assets.
		local cues = SoundCues.slam(spec.WindupFrames / Kit.Fps)
		local cueLast = -math.huge
		local visual: any = { Linger = Look.linger(spec), Plan = {} }
		function visual.apply(_: any, s: any, _inside: boolean)
			local f = Look.frame(spec, s)
			local after = f.After
			local alive = f.Alive
			cueLast = CuePlayer.step(cues, cueLast, after, centre.Position)
			-- v7 (fix 3): the quiet beat. Over the last 0.15 s before impact everything but the gather core and the
			-- pillar's thin line dims out, so the frame before the hit is dark and still.
			local quiet = if after < 0 and after > -Kit.DipSeconds then -after / Kit.DipSeconds else 1

			-- Gather and light.
			-- Capped so the impact never pools a tint across the ground.
			light.Brightness = f.Light * 0.45
			light.Range = math.min(f.LightRange, 16)
			gather.Rate = if after < 0 then (10 + 90 * f.Gather * f.Gather) * density * alive else 0
			gather.Enabled = after < 0 and alive > 0.05
			local hg = if after < 0 then (0.25 + 0.75 * s.Fill) * alive else 0
			if hg > 0.01 then
				local hr = 2 + 5 * s.Fill * s.Fill
				for n, st in { headGlow, headCore } do
					local r = if n == 1 then hr else hr * 0.55
					st.A0.Position, st.A1.Position = Vector3.new(-r, HEAD_HEIGHT, 0), Vector3.new(r, HEAD_HEIGHT, 0)
					st.Beam.Width0, st.Beam.Width1 = r * 2, r * 2
					showBeam(st.Beam, softCard(hg * (if n == 1 then 0.8 else 1)))
				end
			else
				hideBeam(headGlow.Beam)
				hideBeam(headCore.Beam)
			end
			-- The warning seal: drawn in over the first half of the windup, turning, flaring at commit, gone at impact.
			-- From the first windup frame; after impact it stays faint while the wave still has ground to cover.
			-- v7 (fix 2): the lotus-and-pentagon seal read as carpet in the wide shots; the brush ring alone carries it.
			local sealShown = 0
			if sealShown > 0.01 then
				local sealHalf = radius
				local turn = CFrame.Angles(0, f.Time * 0.6, 0)
				for _, st in { sealInk, sealGlow } do
					st.A0.CFrame = turn * CFrame.fromMatrix(Vector3.new(-sealHalf, 0.03, 0), Vector3.xAxis, Vector3.zAxis)
					st.A1.CFrame = turn * CFrame.fromMatrix(Vector3.new(sealHalf, 0.03, 0), Vector3.xAxis, Vector3.zAxis)
					st.Beam.Width0, st.Beam.Width1 = sealHalf * 2, sealHalf * 2
				end
				showBeam(sealInk.Beam, NumberSequence.new(1 - 0.16 * sealShown))
				showBeam(sealGlow.Beam, NumberSequence.new(1 - sealShown * (0.03 + 0.16 * s.Fill ^ 3)))
				sealGlow.Beam.Brightness = 0.6 + 1.6 * s.Fill ^ 3
			else
				hideBeam(sealInk.Beam)
				hideBeam(sealGlow.Beam)
			end
			hideBeam(closing.Beam)
			-- Vertical presence: a faint pillar, ink streaks drawn up and in, embers rising. v8: the pillar dims to 15 percent
			-- over the quiet beat and is cut at impact.
			local hush = 0.15 + 0.85 * quiet
			if after < 0 and alive > 0.01 then
				local pw = 2.5 + 3 * s.Fill
				pillar.Beam.Width0, pillar.Beam.Width1 = pw, pw * 0.4
				showBeam(pillar.Beam, seq({ { 0, 1 - 0.5 * s.Fill * alive * hush }, { 1, 1 } }))
			else
				hideBeam(pillar.Beam)
			end
			columnInk.Rate = if after < 0 then (6 + 30 * s.Fill) * density * alive * quiet else 0
			columnInk.Enabled = after < 0 and alive > 0.05
			rising.Rate = if after < 0 then (4 + 30 * s.Fill) * density * alive * quiet else 0
			rising.Enabled = after < 0 and alive > 0.05

			-- The spiral (agy v8 fix 1): fades in over 0.15 s from the windup's start, contracts from 28 to 8 studs across
			-- between -1.65 s and -0.35 s, turns faster as the windup fills, dims to 15 percent over the quiet beat and is
			-- cut on the impact frame.
			local windupSeconds = spec.WindupFrames / Kit.Fps
			local since = after + windupSeconds
			local vis = if after < 0 then math.clamp(since / 0.15, 0, 1) * hush * alive else 0
			if vis > 0.01 then
				local k = math.clamp((since - 0.15) / (windupSeconds - 0.5), 0, 1)
				local d = 28 - 20 * k * k * (3 - 2 * k)
				local spin = f.Time * (1.5 + 5 * s.Fill * s.Fill)
				for n, layer in spiral do
					local size = if n == 1 then d * 1.06 elseif n == 2 then d elseif n == 3 then d * 0.5 else 3
					local turn = if n == 1 then -spin + 0.55 elseif n == 3 then -spin * 1.4 else -spin
					layer.Part.Size = Vector3.new(size, 0.05, size)
					layer.Part.CFrame = centre * CFrame.new(0, 0.03 + 0.02 * n, 0) * CFrame.Angles(0, turn, 0)
					local o = if n == 1 then 0.75 elseif n == 2 then 0.9 elseif n == 3 then 0.85 else 0.4 + 0.6 * s.Fill
					layer.Image.ImageTransparency = 1 - o * vis
				end
			else
				for _, layer in spiral do
					if layer.Image.ImageTransparency ~= 1 then
						layer.Image.ImageTransparency = 1
					end
				end
			end
			-- The radius tell rides the spiral's visibility: in with it, 15 percent in the quiet beat, cut at impact.
			local tseg = 2 * math.pi / TELL_SEGMENTS
			for i = 1, TELL_SEGMENTS do
				local ink, edge = tellInk[i], tellEdge[i]
				if vis > 0.01 then
					placeArc(ink, radius - 0.2, (i - 1) * tseg, tseg, 0.03)
					placeArc(edge, radius + 0.4, (i - 1) * tseg, tseg, 0.45)
					showBeam(ink.Beam, NumberSequence.new(1 - 0.55 * vis))
					showBeam(edge.Beam, NumberSequence.new(1 - 0.35 * vis))
				else
					hideBeam(ink.Beam)
					hideBeam(edge.Beam)
				end
			end
			inkStreaks.Rate = if after < 0 then (8 + 40 * s.Fill) * density * alive * quiet else 0
			inkStreaks.Enabled = after < 0 and alive > 0.05

			-- ref08's first frame: star decal, dome rim and impact star, all at full size on frame one.
			if after >= 0 and after < 3.2 and alive > 0 then
				-- The ink splash: about 60 percent of the old star's reach, turned per slam, fading over 0.4 s.
				-- v7b: the ink lingers to the after beat, fading slowly.
				local k = after / 3.2
				-- v8: 16 studs across (agy fix 3), centred.
				placeFlatTurned(star, 8, 0.05, splashTurn)
				showBeam(star.Beam, NumberSequence.new(0.3 + 0.7 * k * k))
			else
				hideBeam(star.Beam)
			end
			if after >= 0 and after < 0.3 and alive > 0 then
				-- Radius 3 on frame one, 8 (0.6 of the fan's reach) by +0.07 s, 9.5 by +0.3 s; the rim holds to +0.12 s,
				-- then fades out by +0.3 s. The centre stays mostly clear.
				local grow = math.min(1, after / 0.07)
				local br = 3 + 5 * (1 - (1 - grow) ^ 2) + 1.5 * math.clamp((after - 0.07) / 0.23, 0, 1)
				local fade = math.clamp((after - 0.12) / 0.18, 0, 1)
				for n, st in { domeRim, bubble, domeSwirl } do
					local r = if n == 2 then br * 0.8 else br
					st.A0.Position, st.A1.Position = Vector3.new(-r, br * 0.7, 0), Vector3.new(r, br * 0.7, 0)
					st.Beam.Width0, st.Beam.Width1 = r * 2, r * 2
				end
				showBeam(domeRim.Beam, NumberSequence.new(0.25 + 0.75 * fade))
				showBeam(bubble.Beam, NumberSequence.new(if after < 2 / 60 then 0.2 else 0.75 + 0.25 * fade))
				showBeam(domeSwirl.Beam, NumberSequence.new(0.6 + 0.4 * fade))
			else
				hideBeam(bubble.Beam)
				hideBeam(domeRim.Beam)
				hideBeam(domeSwirl.Beam)
			end

			-- The impact frame: dip before, flash after (off when reduced).
			local lift = if reduced then 0 else Kit.flash(after) * alive
			local bw = if reduced then 0 else Kit.impactFrame(after) * alive
			grade.Brightness = lift
			grade.Contrast = if lift > 0 then lift * 0.3 + bw * 0.4 else 0
			grade.Saturation = -bw
			-- The ink whip: one brush stroke across the burst from 0.03 to 0.08 s (agy, v6).
			showBeam(flick.Beam, NumberSequence.new(if after >= 0.03 and after < 0.08 and alive > 0 then 0 else 1))

			-- Impact, once: bursts and the shake. A late first frame (a pin, a hitch) skips the bursts.
			if after >= 0 and not impacted then
				impacted = true
				if after < 0.25 then
					plume:Emit(math.floor(5 * density + 0.5))
					skirt:Emit(math.floor(9 * density + 0.5))
					sparks:Emit(math.floor(26 * density + 0.5))
					flakes:Emit(math.floor(22 * density + 0.5))
					for _, e in flung do
						e:Emit(if reduced then 1 else 2)
					end
					starPlain:Emit(1)
					starInk:Emit(1)
					bindShake()
				end
			end
			shakeAmp = 0.9 * Kit.trauma(after) * (if reduced then 0.5 else 1)
			if bound and after > Kit.ShakeSeconds then
				unbindShake()
			end

			-- Flare and crescent.
			local fs, fo = Kit.flare(after)
			if fo > 0 then
				local half = 5 * fs + 0.5
				flare.A0.Position = Vector3.new(-half, 3.5, 0)
				flare.A1.Position = Vector3.new(half, 3.5, 0)
				flare.Beam.Width0, flare.Beam.Width1 = half * 2, half * 2
				showBeam(flare.Beam, softCard(fo))
			else
				hideBeam(flare.Beam)
			end
			local co, wipe = Kit.crescent(after)
			if co > 0 then
				local t = seq({ { 0, 1 - co * Kit.clamp01(wipe * 3) }, { 0.5, 1 - co }, { 1, 1 - co * wipe } })
				showBeam(crescent.Beam, t)
				showBeam(crescentCore.Beam, t)
			else
				hideBeam(crescent.Beam)
				hideBeam(crescentCore.Beam)
			end

			-- Crater and cracks: open with Reach, glow with Heat, then cool to bronze ink and settle.
			if after >= 0 and f.Settle > 0 then
				local half = math.min(craterReach, f.Reach) * 1.05
				placeFlat(cracks, half, 0.03)
				placeFlat(crackInk, half * 1.03, 0.025)
				showBeam(crackInk.Beam, NumberSequence.new(1 - 0.85 * f.Settle))
				placeFlat(crater, half * 0.7, 0.02)
				local glowK = math.clamp(1 - after / 0.6, 0, 1)
				cracks.Beam.Color = ColorSequence.new(cooled(1 - glowK))
				cracks.Beam.Brightness = 1 + 3 * glowK
				showBeam(cracks.Beam, NumberSequence.new(1 - glowK * f.Settle))
				showBeam(crater.Beam, NumberSequence.new(1 - 0.75 * f.Settle))
				local spread = 1 + 0.06 * math.min(after, 3)
				placeFlat(crater, half * 0.7 * spread, 0.02)
			else
				hideBeam(cracks.Beam)
				hideBeam(crackInk.Beam)
				hideBeam(crater.Beam)
			end

			-- v8 (agy fix 3): embers and smoke wisps keep lifting off the crater and dissolving.
			-- v9 (item 4): they stop at +1.85 s, so with their lifetimes the last is gone by about +3.15 s (inside settle).
			local lifting = after >= 0.15 and after < 1.85 and f.Settle > 0
			embers.Rate = if lifting then (4 + 8 * f.Heat) * density * f.Settle else 0
			embers.Enabled = embers.Rate > 0.5
			wisps.Rate = if lifting then 9 * density * f.Settle else 0
			wisps.Enabled = wisps.Rate > 0.2

			-- Needle fan: snaps in at +0.02 s, holds to +0.18 s, eases out (sinking along itself) by +0.5 s.
			for _, sh in shards do
				local a = after - sh.Delay
				local x = math.clamp((a - 0.16) / 0.32, 0, 1)
				local sink = 1 - (1 - x) * (1 - x)
				if a >= 0 and sink < 1 and alive > 0 then
					local root = sh.Frame * CFrame.new(0, -sink * sh.Length, 0)
					sh.Sheath.A0.Position = root.Position
					sh.Sheath.A1.Position = (root * CFrame.new(0, sh.Length, 0)).Position
					sh.Sheath.Beam.Width0, sh.Sheath.Beam.Width1 = sh.Width, 0.15
					showBeam(sh.Sheath.Beam, NumberSequence.new(0.1 + 0.45 * sink))
					sh.Core.A0.Position = root.Position
					sh.Core.A1.Position = (root * CFrame.new(0, sh.Length * 0.93, 0)).Position
					sh.Core.Beam.Width0, sh.Core.Beam.Width1 = sh.Width * 0.45, 0.05
					showBeam(sh.Core.Beam, NumberSequence.new(sink * 0.5))
				else
					hideBeam(sh.Sheath.Beam)
					hideBeam(sh.Core.Beam)
				end
			end
			-- The crater ring (v8): rises at +0.05 s, holds to +1.6 s, sinks by +2.6 s; the edge glow cools ember -> ash -> cold ink (v9).
			for _, sp in craterShards do
				local a = after - 0.05
				local grow = if a < 0 or alive <= 0 then 0 elseif a < 0.08 then 1 - (1 - a / 0.08) ^ 2 elseif a < 1.55 then 1 else 1 - math.clamp((a - 1.55) / 1.0, 0, 1)
				poseSpike(sp, sp.Ring, grow, math.clamp((a - 0.2) / 1.4, 0, 1))
			end
			local ringOn = not reduced and after >= 0 and after < 1 / 30 and alive > 0
			if ringOn then
				placeFlat(spikeRing, (origin + 4) * 2.2, 0.08)
			end
			showBeam(spikeRing.Beam, NumberSequence.new(if ringOn then 0 else 1))

			-- Rocks.
			for _, item in rocks do
				local ch = item.Chunk
				local out, up, _, fade = Look.chunkAt(ch, after)
				local p = item.Part
				if after < 0 or fade <= 0 then
					if p.Transparency ~= 1 then
						p.Transparency = 1
					end
				else
					local dir = Vector3.new(math.cos(ch.Angle), 0, math.sin(ch.Angle))
					local spin = ch.Spin * math.min(after, 2 * ch.Up / Look.Gravity)
					p.CFrame = CFrame.new(centre.Position + dir * (2 + out) + Vector3.new(0, up + ch.Size * 0.3, 0))
						* CFrame.Angles(spin, spin * 0.7, 0)
					p.Transparency = 1 - fade
				end
			end

			-- The wave.
			if wave then
				local front = f.FrontRadius
				local pulse = 0.8 + 0.2 * math.sin(f.Time * 2 * math.pi * 4)
				-- agy (v6): the wave popped off in one frame at the edge. Everything on the front fades over its last 0.35 s.
				local endFade = if front then math.clamp((radius - front) / (spec.Speed * 0.35), 0, 1) else 0
				-- agy (v6): a dead gap while the front is still inside the dome. A burst ring surges from 12 to 24 studs over
				-- 0.05-0.30 s and is gone by 0.45 s; the hot front stays on the server's hit front, so it never leads the hit.
				-- v9 (orchestrator 01:52, f): the band stays linear at Combat's speed; the ink shock ring carries the surge,
				-- easing out from 10 to 26 studs over +0.03 to +0.28 s.
				local sk = (after - 0.03) / 0.25
				if after >= 0.03 and after < 0.45 and alive > 0 then
					local half = (10 + 16 * (1 - (1 - math.min(sk, 1)) ^ 2)) / 0.92
					placeFlat(surge, half, 0.07)
					showBeam(surge.Beam, NumberSequence.new(1 - 0.6 * alive * (1 - math.clamp((after - 0.25) / 0.2, 0, 1))))
				else
					hideBeam(surge.Beam)
				end
				for k, list in arcs do
					-- The broken arc trails the front by 4 studs (agy, v6).
					local r = if k == 2 and front then (if front - 4 > 1 then front - 4 else nil) else Kit.arcRadius(k, front, spec.Speed)
					local st = list[1]
					-- v7: the lead decal is replaced by the thin front ring; the trailing decal fades out before it can read
					-- as thick sickles near the camera.
					local trail = if k == 1 or r == nil then 0 else math.clamp(1 - (r - 14) / 16, 0, 1)
					if r == nil or r < 1 or trail <= 0 then
						hideBeam(st.Beam)
					else
						-- The decal's ring sits at about 0.92 of its half-size; flat on the ground, never at eye height.
						local half = r / 0.92
						local turn = k * 0.9 + f.Time * 0.15
						st.A0.CFrame = CFrame.fromMatrix(Vector3.new(-half * math.cos(turn), 0.06 + k * 0.01, -half * math.sin(turn)), Vector3.new(math.cos(turn), 0, math.sin(turn)), Vector3.new(-math.sin(turn), 0, math.cos(turn)))
						st.A1.CFrame = CFrame.fromMatrix(Vector3.new(half * math.cos(turn), 0.06 + k * 0.01, half * math.sin(turn)), Vector3.new(math.cos(turn), 0, math.sin(turn)), Vector3.new(-math.sin(turn), 0, math.cos(turn)))
						st.Beam.Width0, st.Beam.Width1 = half * 2, half * 2
						st.Beam.Brightness = (if k == 1 then 4 * pulse else 1.5) * alive
						showBeam(st.Beam, NumberSequence.new(1 - alive * 0.7 * trail * endFade))
					end
				end
				-- The band (v8): six concentric untextured arcs riding the server's front. The march keeps the hitbox's speed
				-- (Combat owns it); the surge comes from the lip's brightness over its first 0.4 s and the shards rising.
				local bseg = 2 * math.pi / BAND_SEGMENTS
				local surgeGlow = 1 + 0.8 * math.clamp(1 - (after - 0.03) / 0.4, 0, 1)
				for k, layer in BAND do
					local r = if front then front - layer.Back else nil
					for n, st in band[k] do
						if r == nil or r < 1 then
							hideBeam(st.Beam)
						else
							placeArc(st, r, (n - 1) * bseg, bseg, 0.07 - k * 0.006)
							showBeam(st.Beam, NumberSequence.new(1 - layer.Opacity * alive * endFade))
							if k == 1 then
								st.Beam.Brightness = layer.Brightness * pulse * surgeGlow
							end
						end
					end
				end
				-- The ridge (v8): each shard erupts 1.5 studs behind the edge, rises in 0.08 s, holds 0.2 s, sinks over
				-- 0.25 s, rests, and erupts again where the front has got to; staggered so the ring never empties.
				local cycle = 0.75
				for _, sp in ridge do
					if front == nil or front < 8 then
						poseSpike(sp, 0, 0, 0)
					else
						local c = (f.Time + sp.Phase * cycle) % cycle
						local grow = if c < 0.08 then 1 - (1 - c / 0.08) ^ 2 elseif c < 0.28 then 1 elseif c < 0.53 then 1 - (c - 0.28) / 0.25 else 0
						poseSpike(sp, front - 1.5, grow * alive * endFade, 0)
					end
				end
				for i, a in riders do
					local angle = (i - 1) * 2 * math.pi / #riders + 0.15 * math.sin(f.Time * 3 + i)
					local pos = Vector3.new(math.cos(angle) * (front or 0), 0.3, math.sin(angle) * (front or 0))
					a.CFrame = CFrame.lookAt(pos, pos + Vector3.new(math.cos(angle), 0.35, math.sin(angle)))
					riderEmitters[2 * i - 1].Enabled = f.DustAtFront
					riderEmitters[2 * i].Enabled = f.DustAtFront
				end
			end
		end
		function visual.destroy(_: any)
			unbindShake()
			grade:Destroy()
			model:Destroy()
		end
		return visual
	end
end

return Draw
