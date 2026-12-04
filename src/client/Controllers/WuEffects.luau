--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Catalog = require(Shared.BossAttackCatalog)
local Comfort = require(Shared.EffectsPreference)
local World = require(Shared.WorldDefinitions)

local WuEffects = {}
local TAU = 2 * math.pi
local VIOLET = Color3.fromRGB(162, 90, 238)
local CRIMSON = Color3.fromRGB(186, 22, 51)
local BLACK = Color3.fromRGB(9, 4, 13)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPECK = "rbxasset://textures/particles/sparkles_main.dds"
local TRAIL_LIFE = 0.16
local SPEAR_SAMPLE = 0.10
local COLLAPSE = 0.30
WuEffects.TeleportLifetime = 0.35

type Counts = { Parts: number, Emitters: number, Lights: number }
type Areas = { [Part]: number }
type Track = (Part?, number) -> ()
type Context = { Source: number, Camera: Camera, Track: Track, Areas: Areas }
type Caster = { Model: Model, Root: BasePart? }
type Cue = { Kind: string, Source: number, Data: { [string]: any }, Time: number }
local CAP: Counts = { Parts = 60, Emitters = 8, Lights = 3 }
local PART: Counts = { Parts = 1, Emitters = 0, Lights = 0 }
local SLIT: Counts = { Parts = 2, Emitters = 0, Lights = 0 }
local LENS: Counts = { Parts = 2, Emitters = 3, Lights = 0 }
local RITUAL: Counts = { Parts = 11, Emitters = 5, Lights = 0 }
local moves: { [string]: typeof(Catalog.Wu[1]) } = {}
for _, move in Catalog.Wu do moves[move.Id] = move end

local function flatDirection(forward: Vector3): Vector3
	local flat = Vector3.new(forward.X, 0, forward.Z)
	return if flat.Magnitude > 0.001 then flat.Unit else -Vector3.zAxis
end

function WuEffects.pentagon(center: Vector3, radius: number, forward: Vector3): { Vector3 }
	forward = flatDirection(forward)
	local right = forward:Cross(Vector3.yAxis)
	local vertices = {}
	for index = 0, 4 do
		local angle = index * TAU / 5
		vertices[index + 1] = center + radius * (forward * math.cos(angle) + right * math.sin(angle))
	end
	return vertices
end

function WuEffects.lensRadii(radius: number): (number, number, number)
	return radius * 0.35, radius, radius * 0.72
end

function WuEffects.spearGatherOffset(index: number, progress: number): Vector3
	local lane = math.clamp(index, 1, 5) - 3
	local settle = WuEffects.drawProgress(progress)
	return Vector3.new(lane * (3.1 - 0.65 * settle), 0.36 * math.abs(lane) * (1 - settle),
		-2.7 + 0.45 * math.abs(lane) + (1 - settle) * 1.15)
end

function WuEffects.drawProgress(progress: number): number
	local t = math.clamp(progress, 0, 1)
	return t * t * (3 - 2 * t)
end

function WuEffects.collapseScale(elapsed: number): number
	return 1 - WuEffects.drawProgress(elapsed / COLLAPSE)
end

function WuEffects.slitOpening(elapsed: number): number
	local t = math.clamp(elapsed / WuEffects.TeleportLifetime, 0, 1)
	return WuEffects.drawProgress(math.min(t / 0.42, (1 - t) / 0.58))
end

function WuEffects.plan(used: Counts, requested: number, cost: Counts): (number, Counts)
	local admitted = math.max(0, math.floor(math.min(requested,
		if cost.Parts > 0 then (CAP.Parts - used.Parts) / cost.Parts else math.huge,
		if cost.Emitters > 0 then (CAP.Emitters - used.Emitters) / cost.Emitters else math.huge,
		if cost.Lights > 0 then (CAP.Lights - used.Lights) / cost.Lights else math.huge)))
	return admitted, {
		Parts = used.Parts + admitted * cost.Parts,
		Emitters = used.Emitters + admitted * cost.Emitters,
		Lights = used.Lights + admitted * cost.Lights,
	}
end

local function usage(ctx: Context): Counts
	local used = { Parts = 0, Emitters = 0, Lights = 0 }
	for root, owner in ctx.Areas do
		if owner ~= ctx.Source or not root.Parent then continue end
		used.Parts += 1
		for _, child in root:GetDescendants() do
			if child:IsA("BasePart") then used.Parts += 1
			elseif child:IsA("ParticleEmitter") then used.Emitters += 1
			elseif child:IsA("PointLight") then used.Lights += 1 end
		end
	end
	return used
end

local function part(name: string, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Transparency = name, color, material, 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

local function group(ctx: Context, name: string, lifetime: number, cost: Counts): Part?
	if lifetime <= 0 or WuEffects.plan(usage(ctx), 1, cost) == 0 then return nil end
	local root = part(name, BLACK, Enum.Material.SmoothPlastic)
	root.Size = Vector3.one * 0.05
	root.Parent = ctx.Camera
	ctx.Track(root, ctx.Source)
	Debris:AddItem(root, lifetime)
	return root
end

local function findGroup(ctx: Context, name: string): Part?
	for root, owner in ctx.Areas do
		if owner == ctx.Source and root.Name == name and root.Parent then return root end
	end
	return nil
end

local function replaceGroup(ctx: Context, name: string, lifetime: number, cost: Counts): Part?
	local previous = findGroup(ctx, name)
	if previous then previous:Destroy() end
	return group(ctx, name, lifetime, cost)
end

local function animate(root: Part, lifetime: number, update: (number) -> ())
	update(0)
	if not root.Parent then return end
	local started, camera = os.clock(), workspace.CurrentCamera
	local connection = RunService.RenderStepped:Connect(function()
		if not root.Parent then return end
		local elapsed = os.clock() - started
		if workspace.CurrentCamera ~= camera or elapsed >= lifetime then root:Destroy()
		else update(elapsed) end
	end)
	root.Destroying:Connect(function() connection:Disconnect() end)
end

type Arc = { Start: Attachment, Finish: Attachment, Beam: Beam }
local function arc(parent: Part, color: Color3): Arc
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = parent, parent
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1, beam.Segments, beam.FaceCamera = a, b, 16, true
	beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), Comfort.flash(0.65), 0
	beam.Parent = parent
	return { Start = a, Finish = b, Beam = beam }
end

local function arcFrame(radius: number, angle: number): CFrame
	local sine, cosine = math.sin(angle), math.cos(angle)
	return CFrame.fromMatrix(Vector3.new(radius * sine, 0, -radius * cosine), Vector3.new(cosine, 0, sine), Vector3.yAxis)
end

local function setArc(piece: Arc, radius: number, angle: number, sweep: number, width: number, alpha: NumberSequence)
	piece.Beam.Enabled = sweep > 0.001
	if not piece.Beam.Enabled then return end
	piece.Start.CFrame, piece.Finish.CFrame = arcFrame(radius, angle), arcFrame(radius, angle + sweep)
	local handle = radius * (4 / 3) * math.tan(sweep / 4)
	piece.Beam.CurveSize0, piece.Beam.CurveSize1 = handle, handle
	piece.Beam.Width0, piece.Beam.Width1, piece.Beam.Transparency = width, width, alpha
end

local function circle(parent: Part, color: Color3): { Arc }
	return { arc(parent, color), arc(parent, color), arc(parent, color), arc(parent, color) }
end

local function drawCircle(pieces: { Arc }, radius: number, progress: number, width: number, opacity: number)
	local alpha = NumberSequence.new(1 - Comfort.flash(opacity))
	for i, piece in pieces do
		local fraction = math.clamp(progress * 4 - (i - 1), 0, 1)
		setArc(piece, radius, (i - 1) * TAU / 4, fraction * TAU / 4, width, alpha)
	end
end

local function gravity(ctx: Context, center: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local name = "WuGravityWarning"
	if warning then
		local root = replaceGroup(ctx, name, duration - age, PART)
		if not root then return end
		root.Position = center
		local rim = circle(root, VIOLET)
		animate(root, duration - age, function(elapsed)
			local charge = WuEffects.drawProgress((elapsed + age) / duration)
			drawCircle(rim, radius, 1, 0.24 + 0.12 * charge, 0.38 + 0.26 * charge)
		end)
		return
	end
	local previous = findGroup(ctx, name)
	if previous then previous:Destroy() end
	local lifetime = duration + COLLAPSE - age
	local root = group(ctx, "WuGravityLens", lifetime, LENS)
	if not root then return end
	root.Position = center
	local discRadius, rimRadius, innerRadius = WuEffects.lensRadii(radius)
	local disc = part("WuLensDisc", BLACK, Enum.Material.SmoothPlastic)
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = CFrame.new(center - Vector3.yAxis * 0.035) * CFrame.Angles(0, 0, math.pi / 2)
	disc.Parent = root
	local rim = circle(root, VIOLET)
	local inner = { arc(root, VIOLET), arc(root, VIOLET), arc(root, VIOLET) }
	local particles = {}
	for index = 0, 2 do
		local point = arcFrame(radius * 0.94, index * TAU / 3).Position + Vector3.yAxis * 0.22
		local anchor = Instance.new("Attachment")
		anchor.CFrame, anchor.Parent = CFrame.lookAt(point, Vector3.zero), root
		local dust = Instance.new("ParticleEmitter")
		dust.Texture, dust.Color = SPECK, ColorSequence.new(VIOLET, BLACK)
		dust.EmissionDirection, dust.SpreadAngle = Enum.NormalId.Front, Vector2.new(6, 4)
		dust.Lifetime, dust.Speed, dust.Rate = NumberRange.new(0.43, 0.50), NumberRange.new(radius * 1.05, radius * 1.2), 14
		dust.Acceleration = -flatDirection(point) * radius * 2
		dust.LightEmission, dust.LightInfluence = Comfort.flash(0.36), 0
		dust.Size = NumberSequence.new(0.26, 0.05)
		dust.Transparency = NumberSequence.new(1 - Comfort.flash(0.64), 1)
		dust.Parent = anchor
		particles[index + 1] = dust
	end
	animate(root, lifetime, function(elapsed)
		local time = elapsed + age
		local scale = WuEffects.collapseScale(time - duration)
		local diameter = math.max(0.05, discRadius * 2 * scale)
		disc.Size, disc.Transparency = Vector3.new(0.10, diameter, diameter), 1 - Comfort.flash(0.94 * scale)
		drawCircle(rim, rimRadius * scale, 1, 0.33 * scale, 0.93 * scale)
		local alpha = NumberSequence.new(1 - Comfort.flash(0.56 * scale))
		for i, piece in inner do
			setArc(piece, innerRadius * scale, time * 0.42 + (i - 1) * TAU / 3, TAU * 0.26, 0.15 * scale, alpha)
		end
		for _, dust in particles do dust.Enabled = time < duration - 0.2 end
	end)
end

local function flame(parent: Part, point: Vector3): (Part, ParticleEmitter)
	local ember = part("WuRitualEmber", CRIMSON, Enum.Material.Neon)
	ember.Shape, ember.Size = Enum.PartType.Ball, Vector3.one * 0.7
	ember.Position, ember.Parent = point, parent
	local anchor = Instance.new("Attachment")
	anchor.Position, anchor.Parent = Vector3.new(0, -0.25, 0), ember
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, CRIMSON),
		ColorSequenceKeypoint.new(0.44, Color3.fromRGB(91, 6, 26)),
		ColorSequenceKeypoint.new(1, BLACK),
	})
	smoke.EmissionDirection, smoke.SpreadAngle = Enum.NormalId.Top, Vector2.new(7, 7)
	smoke.Lifetime, smoke.Speed, smoke.Rate = NumberRange.new(0.52, 0.72), NumberRange.new(6, 11), 30
	smoke.Acceleration, smoke.RotSpeed = Vector3.yAxis * 6, NumberRange.new(-75, 75)
	smoke.LightEmission, smoke.LightInfluence = Comfort.flash(0.22), 0.12
	smoke.Size = NumberSequence.new(0.7, 2.35)
	smoke.Transparency = NumberSequence.new(1 - Comfort.flash(0.86), 1)
	smoke.Parent = anchor
	return ember, smoke
end

local function ritual(ctx: Context, center: Vector3, forward: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local previous = findGroup(ctx, "WuRitualWarning")
	if previous then
		if not warning then forward = previous.CFrame.LookVector end
		previous:Destroy()
	end
	local root = group(ctx, if warning then "WuRitualWarning" else "WuRitual", duration - age,
		if warning then { Parts = 6, Emitters = 0, Lights = 0 } else RITUAL)
	if not root then return end
	root.CFrame = CFrame.lookAt(center, center + forward)
	local vertices = WuEffects.pentagon(center, radius, forward)
	local rim = circle(root, CRIMSON)
	local edges, embers, smoke = {}, {}, {}
	for i, point in vertices do
		local edge = part("WuRitualEdge", CRIMSON, Enum.Material.Neon)
		edge.Parent = root
		edges[i] = edge
		if not warning then embers[i], smoke[i] = flame(root, point + Vector3.yAxis * 0.54) end
	end
	animate(root, duration - age, function(elapsed)
		local time = elapsed + age
		local draw = if warning then WuEffects.drawProgress(time / duration) else 1
		local opacity = if warning then 0.54 else 0.82 * WuEffects.drawProgress((duration - time) / 0.32)
		drawCircle(rim, radius, draw, 0.26, opacity)
		for i, edge in edges do
			local start, finish = vertices[i], vertices[i % 5 + 1]
			local fraction = math.clamp(draw * 5 - (i - 1), 0, 1)
			local tip = start:Lerp(finish, fraction)
			edge.Size = Vector3.new(0.22, 0.065, math.max(0.05, (tip - start).Magnitude))
			edge.CFrame = CFrame.lookAt((start + tip) * 0.5, (start + tip) * 0.5 + (finish - start))
			edge.Transparency = if fraction > 0 then 1 - Comfort.flash(opacity) else 1
		end
		for i, ember in embers do
			ember.Position = vertices[i] + Vector3.yAxis * (0.54 + 0.85 * WuEffects.drawProgress(time / 0.42))
			ember.Transparency = 1 - Comfort.flash(opacity)
			smoke[i].Enabled = time < duration - 0.40
		end
	end)
end

local function spearColor(entity: Caster?): (Color3, number)
	if entity and entity.Model:GetAttribute("AsuraBossPhase") == 2 then return CRIMSON, 3.7 end
	return VIOLET, 5.2
end

local function gather(ctx: Context, entity: Caster?, cast: Vector3, forward: Vector3, duration: number, age: number)
	local sourceRoot = if entity then entity.Root else nil
	local root = replaceGroup(ctx, "WuSpearGather", duration - age, { Parts = 6, Emitters = 0, Lights = 0 })
	if not root then return end
	local color, length = spearColor(entity)
	local chest = if entity then entity.Model:FindFirstChild("Spine2", true) else nil
	local silhouettes = {}
	for i = 1, 5 do
		local spear = part("WuSpearSilhouette", color, Enum.Material.Neon)
		spear.Size, spear.Parent = Vector3.new(0.14, 0.14, length * 0.86), root
		silhouettes[i] = spear
	end
	animate(root, duration - age, function(elapsed)
		if sourceRoot and not sourceRoot.Parent then root:Destroy(); return end
		local origin = if chest and chest:IsA("Bone") and chest.Parent then chest.TransformedWorldCFrame.Position
			elseif sourceRoot then sourceRoot.Position + Vector3.yAxis * (sourceRoot.Size.Y * 0.95)
			else cast + Vector3.yAxis * 8
		local frame = CFrame.lookAt(origin, origin + forward)
		local progress = (elapsed + age) / duration
		for i, spear in silhouettes do
			local position = frame:PointToWorldSpace(WuEffects.spearGatherOffset(i, progress))
			local aim = (frame * CFrame.Angles(0, (3 - i) * math.rad(5), 0)).LookVector
			spear.CFrame = CFrame.lookAt(position, position + aim)
			spear.Transparency = 1 - Comfort.flash(0.44 * WuEffects.drawProgress(progress * 2))
		end
	end)
end

type Flight = { From: Vector3, To: Vector3, Direction: Vector3, At: number, Hit: boolean }
local flights: { [Part]: Flight } = {}

local function projectile(ctx: Context, cue: Cue, origin: Vector3, entity: Caster?, target: BasePart?)
	local volley = findGroup(ctx, "WuSpearVolley")
	if not volley then return end
	local data = cue.Data
	local name = `WuSpear_{data.attack}_{data.index}`
	local current = volley:FindFirstChild(name)
	local core = if current and current:IsA("Part") then current else nil
	local flight = if core then flights[core] else nil
	local now = os.clock()
	if core and flight then
		if flight.Hit then return end
		local direction = origin - flight.To
		if direction.Magnitude > 0.001 then flight.Direction = direction.Unit end
		flight.From, flight.To, flight.At, flight.Hit = core.Position, origin, now, data.state == "hit"
		return
	end

	local used = usage(ctx)
	if WuEffects.plan(used, 1, PART) == 0 then return end
	local lit = data.index == 1 and WuEffects.plan(used, 1, { Parts = 1, Emitters = 0, Lights = 1 }) == 1
	local color, length = spearColor(entity)
	local spear = part(name, color, Enum.Material.Neon)
	local toward = if target then target.Position - origin else Vector3.zero
	local direction = if toward.Magnitude > 0.001 then toward.Unit
		elseif entity and entity.Root then entity.Root.CFrame.LookVector else -Vector3.zAxis
	spear.Size, spear.CFrame = Vector3.new(0.30, 0.22, length), CFrame.lookAt(origin, origin + direction)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, 0.14, length / 2), Vector3.new(0, -0.14, length / 2)
	a.Parent, b.Parent = spear, spear
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.FaceCamera = a, b, TRAIL_LIFE, true
	local tail = if length < 4 then Color3.fromRGB(82, 7, 25) else Color3.fromRGB(83, 142, 124)
	trail.Color = ColorSequence.new(color, tail)
	trail.LightEmission, trail.LightInfluence, trail.MinLength = Comfort.flash(0.55), 0, 0.04
	trail.Transparency, trail.WidthScale = NumberSequence.new(1 - Comfort.flash(0.65), 1), NumberSequence.new(1, 0)
	trail.Parent = spear
	local light: PointLight? = nil
	if lit then
		light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 7, Comfort.flash(0.36)
		light.Parent = spear
	end
	local motion: Flight = { From = origin, To = origin, Direction = direction, At = now, Hit = data.state == "hit" }
	flights[spear] = motion
	spear.Parent = volley
	spear.Destroying:Connect(function() flights[spear] = nil end)
	-- The tracked volley owns the flight deadline. Stale samples can expire a spear sooner.
	animate(spear, math.huge, function()
		local elapsed = os.clock() - motion.At
		local fade = if motion.Hit then 0.04 else 0.20
		local opacity = 1 - WuEffects.drawProgress((elapsed - fade) / SPEAR_SAMPLE)
		if elapsed >= fade + SPEAR_SAMPLE + TRAIL_LIFE then spear:Destroy(); return end
		local position = motion.From:Lerp(motion.To, math.min(1, elapsed / SPEAR_SAMPLE))
		spear.CFrame = CFrame.lookAt(position, position + motion.Direction)
		spear.Transparency = 1 - Comfort.flash(0.88 * opacity)
		trail.Enabled = elapsed < fade + SPEAR_SAMPLE
		if light then light.Brightness = Comfort.flash(0.36 * opacity) end
	end)
end

function WuEffects.cue(cue: Cue, origin: Vector3, entity: Caster?, target: BasePart?, track: Track, areas: Areas)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local ctx: Context = { Source = cue.Source, Camera = camera, Track = track, Areas = areas }
	local d = cue.Data
	if cue.Kind == "BossProjectile" then
		projectile(ctx, cue, origin, entity, target)
		return
	end
	local move = moves[d.move]
	local warning = cue.Kind == "Telegraph"
	local radius = tonumber(d.radius) or move.Radius
	local start = tonumber(d.start) or cue.Time
	local age = math.max(0, workspace:GetServerTimeNow() - (if warning then cue.Time else start))
	local duration = if warning then (tonumber(d.impact) or cue.Time + move.Windup) - cue.Time
		else tonumber(d.duration) or move.Duration or radius / (tonumber(d.speed) or move.Speed or 36) + 1
	local bias = Vector3.yAxis * 0.13
	local caster = Vector3.new(tonumber(d.ox) or origin.X, origin.Y, tonumber(d.oz) or origin.Z)
	local forward = if warning and (origin - caster).Magnitude > 0.01 then flatDirection(origin - caster)
		elseif entity and entity.Root then flatDirection(entity.Root.CFrame.LookVector) else -Vector3.zAxis
	if d.move == "SoulSpears" then
		if warning then gather(ctx, entity, caster, forward, duration, age)
		else
			local silhouettes = findGroup(ctx, "WuSpearGather")
			if silhouettes then silhouettes:Destroy() end
			replaceGroup(ctx, "WuSpearVolley", duration - age, PART)
		end
	elseif d.move == "StarlessSingularity" then
		local center = if warning then origin + Vector3.yAxis * 0.3
			else Vector3.new(tonumber(d.ax) or origin.X, origin.Y, tonumber(d.az) or origin.Z)
		gravity(ctx, center + bias, radius, duration, age, warning)
	elseif d.move == "BloodflameRitual" then
		-- Ritual damage uses the arena center at impact, even when Wu casts from its edge.
		local arena = World.Bosses.SovereignWu.Arena.Center
		local center = if warning then Vector3.new(arena.X, origin.Y + 0.3, arena.Z) else origin
		ritual(ctx, center + bias, forward, radius, duration, age, warning)
	end
end

function WuEffects.teleport(source: number, departure: Vector3?, span: number, legacyParts: number, track: Track, areas: Areas): number
	local camera = workspace.CurrentCamera
	if not camera then return legacyParts end
	local ctx: Context = { Source = source, Camera = camera, Track = track, Areas = areas }
	local admitted, reserved = WuEffects.plan(usage(ctx), legacyParts, PART)
	if not departure or WuEffects.plan(reserved, 1, SLIT) == 0 then return admitted end
	local lifetime = WuEffects.TeleportLifetime
	local edge = group(ctx, "WuVoidFold", lifetime, SLIT)
	if not edge then return admitted end
	local cut = part("WuVoidFoldCore", BLACK, Enum.Material.SmoothPlastic)
	edge.Shape, edge.Material, edge.Color = Enum.PartType.Ball, Enum.Material.Neon, VIOLET
	edge.CFrame = CFrame.lookAt(departure, departure + flatDirection(camera.CFrame.Position - departure))
	cut.Shape, cut.CFrame, cut.Parent = Enum.PartType.Ball, edge.CFrame, edge
	animate(edge, lifetime, function(elapsed)
		local open = WuEffects.slitOpening(elapsed)
		edge.Size = Vector3.new(0.05 + open * 0.56, 0.05 + open * span * 0.86, 0.11)
		cut.Size = Vector3.new(0.05 + open * 0.30, 0.05 + open * span * 0.72, 0.14)
		edge.Transparency, cut.Transparency = 1 - Comfort.flash(0.88 * open), 1 - Comfort.flash(0.98 * open)
	end)
	return admitted
end

return WuEffects
