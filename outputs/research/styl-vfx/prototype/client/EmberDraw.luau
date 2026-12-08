--!strict
-- ModuleScript: ReplicatedStorage/StylVfxProto/Client/EmberDraw
-- The ember-and-stone look for a slam telegraph (8 Dec rework, after the creator rejected the flat disc and donut).
-- Same interface as RobloxDraw: Draw.new(options) returns draw(cue), which returns a visual { Linger, Plan, apply,
-- destroy } for TelegraphPlayer. shared/EmberLook decides every number; this module only builds and moves instances.
-- Look-dev uses Studio's built-in textures (rbxasset://), so nothing is uploaded. Everything is made on this client
-- under one Model, so nothing replicates or streams, and destroy() removes it all, particles included.
local RunService = game:GetService("RunService")
local Shared = (script.Parent :: Instance).Parent:WaitForChild("Shared")
local Look = require(Shared:WaitForChild("EmberLook")) :: any

local Draw = {}
Draw.Counts = { Drawn = 0, Parts = 0, Emitters = 0, Shakes = 0 }

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKS = "rbxasset://textures/particles/fire_sparks_main.dds"
local MOTES = "rbxasset://textures/particles/sparkles_main.dds"
local NOISE = "rbxasset://textures/noise.dds"
local HANDLE = 0.5523
local LIFT = 0.04
local HEAD_HEIGHT = 9
local FRONT_EMITTERS = 24
local DUST_NEUTRAL = Color3.fromRGB(150, 136, 118)
local EMBER_HOT = Color3.fromRGB(255, 170, 80)
local EMBER = Color3.fromRGB(255, 96, 32)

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
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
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

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	Draw.Counts.Emitters += 1
	return e
end

-- A flat ring of four Beam quarter-arcs on `base` (width along the radius, so it lies on the ground).
type Ring = { Attachments: { Attachment }, Beams: { Beam }, Radius: number }
local function arcFrame(radius: number, angle: number): CFrame
	local c, s = math.cos(angle), math.sin(angle)
	return CFrame.fromMatrix(Vector3.new(c * radius, 0, s * radius), Vector3.new(-s, 0, c), Vector3.new(c, 0, s))
end
local function ring(base: BasePart, name: string, radius: number, props: { [string]: any }): Ring
	local attachments: { Attachment } = {}
	for i = 0, 3 do
		local a = Instance.new("Attachment")
		a.Name = name .. i
		a.CFrame = arcFrame(radius, i * math.pi / 2)
		a.Parent = base
		attachments[i + 1] = a
	end
	local beams: { Beam } = {}
	for i = 1, 4 do
		local b = Instance.new("Beam")
		b.Name = name .. "Arc" .. i
		b.Attachment0 = attachments[i]
		b.Attachment1 = attachments[i % 4 + 1]
		b.CurveSize0 = radius * HANDLE
		b.CurveSize1 = radius * HANDLE
		b.Segments = 24
		b.FaceCamera = false
		for k, v in props do
			(b :: any)[k] = v
		end
		b.Parent = base
		beams[i] = b
	end
	return { Attachments = attachments, Beams = beams, Radius = radius }
end
local function resize(r: Ring, radius: number)
	if math.abs(r.Radius - radius) < 1e-3 then
		return
	end
	r.Radius = radius
	for i, a in r.Attachments do
		a.CFrame = arcFrame(radius, (i - 1) * math.pi / 2)
	end
	for _, b in r.Beams do
		b.CurveSize0 = radius * HANDLE
		b.CurveSize1 = radius * HANDLE
	end
end

-- The ground's base colour at the slam centre (dust takes its tint), or nil when no ray hits.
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

-- A broken, jagged transparency along a beam: the ember line reads as a crack, not a drawn circle.
local function jagged(seed: number, base: number): NumberSequence
	local rand = Look.rng(seed)
	local points = {}
	for i = 0, 19 do
		local t = i / 19
		local gap = rand() < 0.18
		table.insert(points, { t, if gap then 0.85 else base + rand() * 0.25 })
	end
	return seq(points)
end

function Draw.new(options: Options): (cue: any) -> any
	return function(cue: any): any
		local spec = cue.Spec
		local radius: number = spec.Radius
		local wave = spec.Speed ~= nil
		local density = math.clamp(options.Density(), 0, 1)
		local seed = (cue.Id * 7919) % 100000 + 17
		local model = Instance.new("Model")
		model.Name = "EmberSlam" .. cue.Id
		local centre = CFrame.new(cue.X, cue.Y + LIFT, cue.Z)
		local base = part("Base", model)
		base.Transparency = 1
		base.Size = Vector3.one
		base.CFrame = centre

		local ground = groundColor(cue, { options.Root, model }) or DUST_NEUTRAL
		local dust = ground:Lerp(DUST_NEUTRAL, 0.45):Lerp(Color3.new(1, 1, 1), 0.12)
		local stone = ground:Lerp(Color3.fromRGB(70, 66, 62), 0.6)

		-- Qi at the hammer head: a light and inward-flying embers. The head sits above the impact point.
		local head = part("QiHead", model)
		head.Transparency = 1
		head.Shape = Enum.PartType.Ball
		head.Size = Vector3.new(9, 9, 9)
		head.CFrame = centre + Vector3.new(0, HEAD_HEIGHT, 0)
		local light = Instance.new("PointLight")
		light.Color = EMBER
		light.Shadows = false
		light.Brightness = 0
		light.Parent = head
		local motes = emitter(head, {
			Texture = MOTES,
			Shape = Enum.ParticleEmitterShape.Sphere,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Speed = NumberRange.new(7, 10),
			Lifetime = NumberRange.new(0.45, 0.6),
			Size = seq({ { 0, 0.35 }, { 1, 0.05 } }),
			Transparency = seq({ { 0, 0.6 }, { 0.3, 0 }, { 1, 0.2 } }),
			Color = ColorSequence.new(EMBER, EMBER_HOT),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 3,
			RotSpeed = NumberRange.new(-180, 180),
		})

		-- Dust trickling at the boss's feet through the windup.
		local feet = part("Feet", model)
		feet.Transparency = 1
		feet.Size = Vector3.new(7, 0.2, 7)
		feet.CFrame = centre
		local trickle = emitter(feet, {
			Texture = SMOKE,
			Shape = Enum.ParticleEmitterShape.Box,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			EmissionDirection = Enum.NormalId.Top,
			Speed = NumberRange.new(0.6, 1.6),
			Lifetime = NumberRange.new(1, 1.6),
			Size = seq({ { 0, 1 }, { 1, 2.6 } }),
			Transparency = seq({ { 0, 1 }, { 0.25, 0.75 }, { 1, 1 } }),
			Color = ColorSequence.new(dust),
			LightEmission = 0,
			LightInfluence = 1,
			Drag = 1,
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-20, 20),
		})

		-- The crack sigil: thin glowing stone seams that grow outward, then cool. One pattern out to the crater (or the
		-- slam's radius); Look.frame's Reach decides how much of it shows.
		local crackReach = if wave then Look.CraterReach else math.max(radius, Look.CraterReach)
		local segments = Look.cracks(seed, crackReach, if wave then 7 else 9)
		local seams: { { Part: Part, Seg: any } } = {}
		for i, seg in segments do
			local p = part("Seam" .. i, model)
			p.Material = Enum.Material.Neon
			p.Transparency = 1
			p.Size = Vector3.new(seg.Width, 0.05, 0.05)
			table.insert(seams, { Part = p, Seg = seg })
		end

		-- Impact: a lit dust plume, sparks and a low ring of dust that rolls out along the ground.
		local plume = emitter(feet, {
			Texture = SMOKE,
			Shape = Enum.ParticleEmitterShape.Box,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(55, 55),
			Speed = NumberRange.new(8, 20),
			Lifetime = NumberRange.new(1.3, 2.3),
			Size = seq({ { 0, 3 }, { 0.4, 8 }, { 1, 12 } }),
			Transparency = seq({ { 0, 0.15 }, { 0.6, 0.55 }, { 1, 1 } }),
			Color = ColorSequence.new(dust:Lerp(Color3.new(1, 1, 1), 0.1), dust),
			LightEmission = 0,
			LightInfluence = 1,
			Drag = 2.6,
			Acceleration = Vector3.new(0, -3, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-35, 35),
		})
		local sparks = emitter(feet, {
			Texture = SPARKS,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(70, 70),
			Speed = NumberRange.new(26, 44),
			Lifetime = NumberRange.new(0.25, 0.55),
			Size = seq({ { 0, 0.5 }, { 1, 0.1 } }),
			Transparency = seq({ { 0, 0 }, { 1, 0.6 } }),
			Color = ColorSequence.new(EMBER_HOT, EMBER),
			LightEmission = 1,
			LightInfluence = 0,
			Brightness = 4,
			Acceleration = Vector3.new(0, -60, 0),
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			Squash = seq({ { 0, -1.5 }, { 1, -0.5 } }),
		})
		local skirt = emitter(feet, {
			Texture = SMOKE,
			Shape = Enum.ParticleEmitterShape.Disc,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
			Speed = NumberRange.new(14, 24),
			Lifetime = NumberRange.new(0.8, 1.3),
			Size = seq({ { 0, 2.5 }, { 1, 5.5 } }),
			Transparency = seq({ { 0, 0.35 }, { 1, 1 } }),
			Color = ColorSequence.new(dust),
			LightEmission = 0,
			LightInfluence = 1,
			Drag = 3.5,
			Rotation = NumberRange.new(0, 360),
		})

		-- Debris chunks on scripted arcs (the same on every client, and pinnable for stills).
		local chunks = Look.chunks(seed + 1, if density < 1 then 7 else 12)
		local rocks: { { Part: Part, Chunk: any } } = {}
		for i, c in chunks do
			local p = part("Debris" .. i, model)
			p.Material = Enum.Material.Slate
			p.Color = stone
			p.Size = Vector3.new(c.Size, c.Size * 0.7, c.Size * 0.85)
			p.Transparency = 1
			table.insert(rocks, { Part = p, Chunk = c })
		end

		-- The wave: an ember crack line exactly at the front, a soft glow under it, dust emitters that ride it, and
		-- pebbles that hop as it passes.
		local front: Ring? = nil
		local glow: Ring? = nil
		local riders: { Attachment } = {}
		local riderEmitters: { ParticleEmitter } = {}
		local stones: { { Part: Part, Pebble: any } } = {}
		local frontLine = jagged(seed + 2, 0)
		local glowLine = NumberSequence.new(0.7)
		if wave then
			front = ring(base, "Front", 1, {
				Width0 = Look.FrontWidth,
				Width1 = Look.FrontWidth,
				Color = ColorSequence.new(EMBER_HOT),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 0,
				Texture = NOISE,
				TextureMode = Enum.TextureMode.Wrap,
				TextureLength = 6,
				TextureSpeed = 1.5,
				Transparency = NumberSequence.new(1),
				ZOffset = 1,
			})
			glow = ring(base, "Glow", 1, {
				Width0 = Look.GlowWidth,
				Width1 = Look.GlowWidth,
				Color = ColorSequence.new(EMBER),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 0,
				Transparency = NumberSequence.new(1),
				ZOffset = 0.5,
			})
			local count = math.max(8, math.floor(FRONT_EMITTERS * density))
			for i = 1, count do
				local a = Instance.new("Attachment")
				a.Name = "Rider" .. i
				a.Parent = base
				table.insert(riders, a)
				table.insert(riderEmitters, emitter(a, {
					Texture = SMOKE,
					EmissionDirection = Enum.NormalId.Top,
					SpreadAngle = Vector2.new(30, 30),
					Speed = NumberRange.new(2.5, 6),
					Lifetime = NumberRange.new(0.7, 1.1),
					Size = seq({ { 0, 2.2 }, { 1, 5 } }),
					Transparency = seq({ { 0, 0.4 }, { 0.5, 0.6 }, { 1, 1 } }),
					Color = ColorSequence.new(dust:Lerp(Color3.new(0, 0, 0), 0.15)),
					LightEmission = 0,
					LightInfluence = 1,
					Drag = 2,
					Acceleration = Vector3.new(0, -2.5, 0),
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-25, 25),
					Rate = 5,
				}))
			end
			for i, pebble in Look.pebbles(seed + 3, radius, if density < 1 then 14 else 28) do
				local p = part("Pebble" .. i, model)
				p.Material = Enum.Material.Slate
				p.Color = stone
				p.Size = Vector3.new(pebble.Size, pebble.Size * 0.75, pebble.Size)
				p.Transparency = 1
				table.insert(stones, { Part = p, Pebble = pebble })
			end
		end

		model.Parent = options.Root
		Draw.Counts.Drawn += 1

		-- Camera shake on impact: a decaying offset applied after the camera scripts each frame and undone the next, so a
		-- scripted camera does not drift.
		local shakeName = "EmberShake" .. cue.Id
		local shakeAmp = 0
		local lastWritten: CFrame? = nil
		local lastOffset = CFrame.identity
		local bound = false
		local shakeRand = Look.rng(seed + 4)
		local function bindShake()
			if bound then
				return
			end
			bound = true
			Draw.Counts.Shakes += 1
			RunService:BindToRenderStep(shakeName, Enum.RenderPriority.Camera.Value + 1, function()
				local camera = if options.Camera then options.Camera() else workspace.CurrentCamera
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
					* CFrame.Angles(0, 0, (shakeRand() - 0.5) * 0.02 * amp)
				camera.CFrame = cf * offset
				lastWritten = camera.CFrame
				lastOffset = offset
			end)
		end
		local function unbindShake()
			if bound then
				bound = false
				RunService:UnbindFromRenderStep(shakeName)
				-- Undo the last offset if the camera still holds it, so a scripted camera ends where it started.
				local camera = if options.Camera then options.Camera() else workspace.CurrentCamera
				if camera and lastWritten and camera.CFrame == lastWritten then
					camera.CFrame = camera.CFrame * lastOffset:Inverse()
				end
				lastWritten = nil
			end
		end

		local impacted = false
		local frontOn = false
		local visual: any = { Linger = Look.linger(spec), Plan = {} }
		function visual.apply(_: any, s: any, _inside: boolean)
			local f = Look.frame(spec, s)
			-- Windup: qi gathers and dust trickles.
			light.Brightness = f.Light
			light.Range = f.LightRange
			head.CFrame = if f.After < 0 then centre + Vector3.new(0, HEAD_HEIGHT * (1 - 0.15 * f.Gather), 0) else centre + Vector3.new(0, 2, 0)
			motes.Rate = if f.After < 0 then (12 + 70 * f.Gather) * density * f.Alive else 0
			motes.Enabled = f.After < 0 and f.Alive > 0.05
			trickle.Rate = if f.After < 0 then (3 + 10 * f.Gather) * density * f.Alive else 0
			trickle.Enabled = f.After < 0 and f.Alive > 0.05

			-- The seams: grow with Reach, glow with Heat, then go dark stone.
			local r, g, b = Look.emberColor(f.Heat)
			local seamColor = Color3.fromRGB(r, g, b)
			local hot = f.Heat > 0.18
			for _, item in seams do
				local seg = item.Seg
				local shown = Look.shown(seg, f.Reach)
				local p = item.Part
				if shown <= 0 or f.Alive <= 0.02 or f.Settle <= 0.01 then
					p.Transparency = 1
				else
					local x0, z0 = seg.X0, seg.Z0
					local dx, dz = (seg.X1 - x0) * shown, (seg.Z1 - z0) * shown
					local length = math.sqrt(dx * dx + dz * dz)
					local mid = centre.Position + Vector3.new(x0 + dx / 2, 0.02, z0 + dz / 2)
					p.Size = Vector3.new(seg.Width * (0.6 + 0.4 * f.Heat), 0.05, math.max(0.05, length))
					p.CFrame = CFrame.lookAt(mid, mid + Vector3.new(dx, 0, dz))
					p.Material = if hot then Enum.Material.Neon else Enum.Material.Slate
					p.Color = seamColor
					p.Transparency = 1 - f.Alive * f.Settle
				end
			end

			-- Impact, once: bursts and the shake. A late first frame (a pin, a hitch) skips the bursts.
			if f.After >= 0 and not impacted then
				impacted = true
				if f.After < 0.25 and f.Alive > 0 then
					plume:Emit(math.floor(28 * density + 0.5))
					sparks:Emit(math.floor(24 * density + 0.5))
					skirt:Emit(math.floor(30 * density + 0.5))
					bindShake()
				end
			end
			shakeAmp = f.Shake * (if density < 1 then 0.5 else 1)
			if bound and f.After > Look.ShakeSeconds then
				unbindShake()
			end

			-- Debris arcs.
			for _, item in rocks do
				local c = item.Chunk
				local out, up, landed, fade = Look.chunkAt(c, f.After)
				local p = item.Part
				if f.After < 0 or fade <= 0 then
					p.Transparency = 1
				else
					local dir = Vector3.new(math.cos(c.Angle), 0, math.sin(c.Angle))
					local spin = c.Spin * math.min(f.After, 2 * c.Up / Look.Gravity)
					p.CFrame = CFrame.new(centre.Position + dir * (2 + out) + Vector3.new(0, up + c.Size * 0.3, 0))
						* CFrame.Angles(spin, spin * 0.7, 0)
					p.Transparency = 1 - fade
					p.Color = if landed then stone else stone:Lerp(Color3.fromRGB(255, 120, 50), 0.25 * f.Heat)
				end
			end

			-- The wave.
			if front and glow then
				local fr = f.FrontRadius
				if fr then
					resize(front, fr)
					resize(glow, fr)
					if not frontOn then
						frontOn = true
						for _, beam in front.Beams do
							beam.Transparency = frontLine
						end
						for _, beam in glow.Beams do
							beam.Transparency = glowLine
						end
					end
					-- A 4 Hz pulse in brightness, so the front reads by motion as well as colour.
					local pulse = 0.8 + 0.2 * math.sin(f.Time * 2 * math.pi * 4)
					for _, beam in front.Beams do
						beam.Brightness = f.FrontBrightness * pulse
					end
					for _, beam in glow.Beams do
						beam.Brightness = 1.2 * f.Alive
					end
				elseif frontOn then
					frontOn = false
					for _, beam in front.Beams do
						beam.Brightness = 0
						beam.Transparency = NumberSequence.new(1)
					end
					for _, beam in glow.Beams do
						beam.Brightness = 0
						beam.Transparency = NumberSequence.new(1)
					end
				end
				for i, a in riders do
					local angle = (i - 1) * 2 * math.pi / #riders + 0.13 * math.sin(f.Time * 3 + i)
					a.Position = Vector3.new(math.cos(angle) * (fr or 0), 0.3, math.sin(angle) * (fr or 0))
					riderEmitters[i].Enabled = f.DustAtFront
				end
				for _, item in stones do
					local pb = item.Pebble
					local passedAt = (spec.WindupFrames / Look.Fps) + pb.Radius / spec.Speed
					local since = f.Time - passedAt
					local p = item.Part
					local fade = f.Settle
					if since < 0 or fade <= 0 or f.Alive <= 0.02 then
						p.Transparency = 1
					else
						local dir = Vector3.new(math.cos(pb.Angle), 0, math.sin(pb.Angle))
						local h = Look.hop(since)
						p.CFrame = CFrame.new(centre.Position + dir * (pb.Radius + math.min(since, 0.34) * 2.5)
							+ Vector3.new(0, h + pb.Size * 0.35, 0)) * CFrame.Angles(since * 9, since * 5, 0)
						p.Transparency = 1 - fade
					end
				end
			end
		end
		function visual.destroy(_: any)
			unbindShake()
			model:Destroy()
		end
		return visual
	end
end

return Draw
