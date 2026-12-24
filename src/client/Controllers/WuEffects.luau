--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local Catalog = require(Shared.BossAttackCatalog)
local Comfort = require(Shared.EffectsPreference)
local World = require(Shared.WorldDefinitions)
-- The blink's sounds (elevenlabs-sfx: WuTeleportGather, WuVanish, WuArrive and their _P2 takes); silent until uploaded.
local audioModule = if script and script.Parent and script.Parent.FindFirstChild then script.Parent:FindFirstChild("SpatialAudio") else nil
local Audio = if audioModule and audioModule:IsA("ModuleScript") then require(audioModule) :: any else nil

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
-- Hester's blink (Wu session and Combat 808d1469, 10 Dec 2026): a gather where she stands, then she vanishes into a seam
-- that closes in about two frames and steps out of one at the landing, already moving back, trailing a dark ripple.
WuEffects.BlinkGather = 0.5 -- the server's gather when its cue carries no `at`
WuEffects.VanishLife = 0.08
WuEffects.ArriveLife = 0.2
WuEffects.RippleLife = 0.25
local BLINK_INWARD = 0.2 -- the dark draws in to her chest, then parts along her hands for the rest of the gather

type Counts = { Parts: number, Emitters: number, Lights: number }
type Areas = { [Part]: number }
type Track = (Part?, number) -> ()
type Context = { Source: number, Camera: Camera, Track: Track, Areas: Areas }
type Caster = { Model: Model, Root: BasePart? }
type Cue = { Kind: string, Source: number, Data: { [string]: any }, Time: number }
local CAP: Counts = { Parts = 60, Emitters = 8, Lights = 3 }
local PART: Counts = { Parts = 1, Emitters = 0, Lights = 0 }
local LENS: Counts = { Parts = 2, Emitters = 3, Lights = 0 }
local RITUAL: Counts = { Parts = 10, Emitters = 5, Lights = 0 }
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

-- The gather's two beats, each 0 to 1: the inward draw, then the curtain parting along her hands.
function WuEffects.gatherBeats(elapsed: number, hold: number): (number, number)
	return WuEffects.drawProgress(elapsed / BLINK_INWARD),
		WuEffects.drawProgress((elapsed - BLINK_INWARD) / math.max(hold - BLINK_INWARD, 0.01))
end

-- How long the gather still has to run: to the server's `at`, never longer than the gather itself.
function WuEffects.gatherHold(at: number?, sent: number, now: number): number
	return math.clamp((at or sent + WuEffects.BlinkGather) - now, 0, WuEffects.BlinkGather)
end

-- A seam's width, 0 to 1: the vanish starts open and closes; the arrival opens fast and closes over the rest.
function WuEffects.seamOpening(elapsed: number, arriving: boolean): number
	if not arriving then return 1 - WuEffects.drawProgress(elapsed / WuEffects.VanishLife) end
	local t = math.clamp(elapsed / WuEffects.ArriveLife, 0, 1)
	return WuEffects.drawProgress(math.min(t / 0.25, (1 - t) / 0.75))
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

-- The whole floor burns, 260 studs across, and nothing near the player said so: five small flames stood at the figure's points, 130 studs off
-- (measured, 24 Dec 2026). Now the stone round him cracks and heats while it is warned, and tongues of fire and black smoke stand on it while it burns.
local FIRE = "rbxasset://textures/particles/explosion01_core_main.dds"
local CRACK = "rbxassetid://131825078404642" -- crack_decal_glow, as SpellFx's CrackGlow
local PATCHES = { Vector3.new(0, 0, 0), Vector3.new(16, 0, 9), Vector3.new(-15, 0, 11), Vector3.new(-3, 0, -18) }
local PATCH, CELL, CRACKS = 22, 19, 9 -- studs: a bed of flames, a square of cracked floor; how many squares round him
type Floor = { Beds: { Part }, Fires: { ParticleEmitter }, Cracks: { Arc }, Shown: { boolean }, Cell: Vector3? }

-- As soon as she stands in this client's world: the crack's picture stays in use as a hair-thin, all but clear strip on her, or the first floor she
-- burns could show it as flat squares (WyrmEffects.ready has the reason).
function WuEffects.ready(root: BasePart)
	if root:FindFirstChild("WuPicture") then return end
	local kept = arc(root :: any, CRIMSON)
	kept.Beam.Name, kept.Beam.Texture, kept.Beam.Transparency = "WuPicture", CRACK, NumberSequence.new(0.98)
	kept.Beam.Width0, kept.Beam.Width1, kept.Finish.Position = 0.02, 0.02, Vector3.new(0, 0.2, 0)
end

local function burning(root: Part, warning: boolean): Floor
	local floor: Floor = { Beds = {}, Fires = {}, Cracks = {}, Shown = {}, Cell = nil }
	local function emit(bed: Part, properties: { [string]: any })
		local e = Instance.new("ParticleEmitter")
		e.EmissionDirection, e.Rotation = Enum.NormalId.Top, NumberRange.new(-14, 14)
		for key, value in properties do (e :: any)[key] = value end
		e.Parent = bed
		table.insert(floor.Fires, e)
	end
	for i in PATCHES do
		local bed = part("WuRitualFloor", CRIMSON, Enum.Material.SmoothPlastic)
		bed.Size, bed.Transparency, bed.Parent = Vector3.new(PATCH, 0.2, PATCH), 1, root
		floor.Beds[i] = bed
		-- low licks while the stone heats, tongues taller than a man while it burns
		emit(bed, { Texture = FIRE, LightEmission = Comfort.flash(0.45), LightInfluence = 0.1, Rate = if warning then 5 else 30,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 176, 120)), ColorSequenceKeypoint.new(0.3, Color3.fromRGB(214, 48, 44)), ColorSequenceKeypoint.new(1, Color3.fromRGB(58, 6, 18)) }),
			Size = if warning then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(1, 0.2) })
				else NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.3, 3.4, 0.9), NumberSequenceKeypoint.new(1, 0.6) }),
			Squash = NumberSequence.new(if warning then 1 else 1.6), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 1 - Comfort.flash(0.85)), NumberSequenceKeypoint.new(0.6, 1 - Comfort.flash(0.55)), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.3, 0.7), Speed = if warning then NumberRange.new(1, 3) else NumberRange.new(5, 12), SpreadAngle = Vector2.new(7, 7), RotSpeed = NumberRange.new(-40, 40) })
	end
	-- soot over all of it: what makes the fire read against a dark floor and is left hanging when it dies
	emit(floor.Beds[1], { Texture = SMOKE, LightEmission = 0, LightInfluence = 0.4, Rate = if warning then 6 else 24, Color = ColorSequence.new(Color3.fromRGB(30, 20, 24), BLACK),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7, 2) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.5), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(14, 14) })
	for i = 1, CRACKS do
		local crack = arc(root, Color3.fromRGB(255, 92, 60))
		crack.Beam.Name, crack.Beam.Texture, crack.Beam.FaceCamera, crack.Beam.Segments = "WuRitualCrack", CRACK, false, 1
		crack.Beam.TextureMode, crack.Beam.TextureLength = Enum.TextureMode.Stretch, 1
		crack.Beam.Transparency = NumberSequence.new(1)
		floor.Cracks[i] = crack
	end
	return floor
end
-- The beds go with the point the camera looks at; the cracks stay where they are in the stone, and a new square opens far off as he moves on. Neither
-- passes the edge of what really burns: the safe corners of her court stay clear. `heat` 0-1.
local function lay(floor: Floor, center: Vector3, radius: number, heat: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local own = Vector3.new(eye.X + look.X * 12, center.Y, eye.Z + look.Z * 12) - center
	for i, bed in floor.Beds do
		local off = own + PATCHES[i]
		local reach = radius - PATCH / math.sqrt(2) -- a bed's own corner
		if off.Magnitude > reach then off = off.Unit * reach end
		bed.Position = center + off
	end
	local cell = Vector3.new(math.round(own.X / CELL), 0, math.round(own.Z / CELL))
	if cell ~= floor.Cell then
		floor.Cell = cell
		for i, crack in floor.Cracks do
			local x, z = cell.X + (i - 1) % 3 - 1, cell.Z + (i - 1) // 3 - 1
			local function chance(n: number): number return (math.sin(x * 12.99 + z * 78.23 + n * 37.7) * 43758.55) % 1 end -- a square always cracks the same way
			local half = CELL * (0.55 + 0.25 * chance(1))
			local at = Vector3.new((x + chance(2) * 0.5 - 0.25) * CELL, 0, (z + chance(3) * 0.5 - 0.25) * CELL)
			local yaw = chance(4) * TAU
			local along = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
			local side = Vector3.new(-along.Z, 0, along.X)
			floor.Shown[i] = at.Magnitude + half * math.sqrt(2) <= radius
			crack.Start.WorldCFrame, crack.Finish.WorldCFrame = CFrame.fromMatrix(center + at - along * half, along, side), CFrame.fromMatrix(center + at + along * half, along, side)
			crack.Beam.Width0, crack.Beam.Width1 = half * 2, half * 2
		end
	end
	for i, crack in floor.Cracks do crack.Beam.Transparency = NumberSequence.new(if floor.Shown[i] then 1 - Comfort.flash(0.9 * math.clamp(heat, 0, 1)) else 1) end
end

local function ritual(ctx: Context, center: Vector3, forward: Vector3, radius: number, duration: number, age: number, warning: boolean)
	local previous = findGroup(ctx, "WuRitualWarning")
	if previous then
		if not warning then forward = previous.CFrame.LookVector end
		previous:Destroy()
	end
	-- The embers burn on into the first flames, and the last flames burn out: neither goes in one frame.
	local tail = if warning then 0.15 else 1.3 -- the soot's longest life
	local root = group(ctx, if warning then "WuRitualWarning" else "WuRitual", duration - age + tail,
		RITUAL)
	if not root then return end
	root.CFrame = CFrame.lookAt(center, center + forward)
	local vertices = WuEffects.pentagon(center, radius, forward)
	local rim = circle(root, CRIMSON)
	local edges, floor = {}, burning(root, warning)
	for i in vertices do
		local edge = part("WuRitualEdge", CRIMSON, Enum.Material.Neon)
		edge.Parent = root
		edges[i] = edge
	end
	lay(floor, center, radius, if warning then 0 else 1)
	for _, fire in floor.Fires do
		if not warning and age < 0.5 then pcall(function() fire:Emit(18) end) end -- all 27 damage lands at once: the floor is on fire in that frame
	end
	animate(root, duration - age + tail, function(elapsed)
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
		-- the stone heats toward the blow, so it also says when; then it cools behind the last flames
		lay(floor, center, radius, if warning then (time / duration) ^ 1.4 * 0.75 else 1 - math.max(time - duration, 0) / 0.6)
		for _, fire in floor.Fires do fire.Enabled = time < duration end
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

type Flight = { From: Vector3, To: Vector3, Direction: Vector3, At: number, Hit: boolean, Loose: boolean? }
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
		if direction.Magnitude > 0.001 then
			flight.Direction = direction.Unit
			-- each spear that waited its beat is heard as it leaves; the first goes with the move's own sound
			if not flight.Loose and data.index ~= 1 and Audio then Audio.at("GithubWhooshLight", origin, 0.6) end
			flight.Loose = true
		end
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

local function soft(parent: Instance, color: Color3, emission: number): Arc
	local piece = arc(parent :: Part, color)
	piece.Beam.Texture, piece.Beam.Segments, piece.Beam.LightEmission = SMOKE, 1, Comfort.flash(emission)
	return piece
end

local function dark(parent: Instance, edge: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Rate, e.LightInfluence, e.LightEmission = SMOKE, 0, 0, 0
	e.Color = ColorSequence.new(BLACK, edge:Lerp(BLACK, 0.7))
	e.RotSpeed, e.Rotation = NumberRange.new(-60, 60), NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

local function blinkGather(ctx: Context, entity: Caster?, origin: Vector3, span: number, hold: number, edge: Color3, phaseTwo: boolean)
	local root = replaceGroup(ctx, "WuBlinkGather", hold, { Parts = 1, Emitters = 1, Lights = 0 })
	if not root then return end
	local model = if entity then entity.Model else nil
	local function bone(name: string): Bone?
		local found = if model then model:FindFirstChild(name, true) else nil
		return if found and found:IsA("Bone") then found else nil
	end
	local chest, left, right = bone("Spine2"), bone("L_Hand"), bone("R_Hand") -- her skin's names (Play, 10 Dec)
	root.Shape, root.Size = Enum.PartType.Ball, Vector3.one * span * 0.45
	local inward = dark(root, edge)
	inward.Shape, inward.ShapeInOut, inward.ShapeStyle = Enum.ParticleEmitterShape.Sphere, Enum.ParticleEmitterShapeInOut.Inward, Enum.ParticleEmitterShapeStyle.Surface
	inward.Speed, inward.Lifetime = NumberRange.new(span * 0.9), NumberRange.new(0.22, 0.3)
	inward.Size, inward.Transparency = NumberSequence.new(span * 0.24, span * 0.05), NumberSequence.new(0.2, 1)
	inward.ZOffset = span * 0.25 -- in front of her robe as well as behind it (agy, Play 10 Dec)
	local curtains = { soft(root, BLACK, 0), soft(root, BLACK, 0) }
	for _, piece in curtains do piece.Beam.ZOffset = span * 0.2 end
	-- Phase 1 brightens her five star charms, phase 2 her halo pieces: a soft glow on each bone, gone with the gather.
	for k = 1, if phaseTwo then 8 else 5 do
		local b = bone(string.format(if phaseTwo then "Halo_%02d" else "Charm_%02d", k)) -- padded, as WuOrbits names them
		if not b then continue end
		local glow = Instance.new("ParticleEmitter")
		glow.Texture, glow.Rate, glow.LightInfluence, glow.LightEmission = SMOKE, 40, 0, 1
		-- A small glint, not a cloud: at 1.6 studs the five charms read as white puffs in Play (10 Dec).
		glow.Color = ColorSequence.new(if phaseTwo then CRIMSON else Color3.fromRGB(139, 61, 255))
		glow.Lifetime, glow.Speed = NumberRange.new(0.12, 0.16), NumberRange.new(0)
		glow.Size, glow.Transparency = NumberSequence.new(0.45, 0.1), NumberSequence.new(1 - Comfort.flash(0.55), 1)
		glow.Parent = b
		Debris:AddItem(glow, hold)
	end
	animate(root, hold, function(elapsed)
		local draw, spread = WuEffects.gatherBeats(elapsed, hold)
		local at = if chest and chest.Parent then chest.TransformedWorldCFrame.Position else origin + Vector3.yAxis * span * 0.55
		root.CFrame = CFrame.new(at)
		inward.Rate = if draw < 1 then 140 else 60
		local side = if entity and entity.Root then entity.Root.CFrame.RightVector else Vector3.xAxis
		for n, piece in curtains do
			local hand = if n == 1 then left else right
			local tip = if hand and hand.Parent then hand.TransformedWorldCFrame.Position else at + side * (if n == 1 then -1 else 1) * span * 0.35
			-- Past the hand (1.3x): with her hands at her sides the curtain otherwise hides behind her robe.
			piece.Start.WorldPosition, piece.Finish.WorldPosition = at, at:Lerp(tip, 0.3 + 1.0 * spread)
			piece.Beam.Width0, piece.Beam.Width1 = span * 0.45 * spread, span * 0.8 * spread
			piece.Beam.Transparency = NumberSequence.new(1 - Comfort.flash(0.8) * spread)
		end
	end)
end

local function seam(ctx: Context, name: string, at: Vector3, span: number, edge: Color3, arriving: boolean)
	local life = if arriving then WuEffects.ArriveLife else WuEffects.VanishLife
	local root = group(ctx, name, life, PART)
	if not root then return end
	root.CFrame = CFrame.new(at)
	-- Starless dark down the middle, a faint soft edge of her phase colour round it; both soft-edged, no rim.
	local core, rim = soft(root, BLACK, 0), soft(root, edge, 0.7)
	for _, piece in { core, rim } do
		piece.Start.Position, piece.Finish.Position = Vector3.new(0, -span * 0.45, 0), Vector3.new(0, span * 0.6, 0)
		-- The arrival seam sits where her body lands; drawn toward the camera so she reads as stepping out of it.
		piece.Beam.ZOffset = if arriving then span * 0.3 else 0
	end
	-- Two core layers: the soft smoke texture alone read as a thin haze (agy, Play 10 Dec).
	local deep = soft(root, BLACK, 0)
	deep.Start.Position, deep.Finish.Position, deep.Beam.ZOffset = core.Start.Position, core.Finish.Position, core.Beam.ZOffset
	animate(root, life, function(elapsed)
		local open = WuEffects.seamOpening(elapsed, arriving)
		core.Beam.Width0, core.Beam.Width1 = span * 0.18 * open, span * 0.18 * open
		deep.Beam.Width0, deep.Beam.Width1 = span * 0.1 * open, span * 0.1 * open
		rim.Beam.Width0, rim.Beam.Width1 = span * 0.5 * open, span * 0.5 * open
		core.Beam.Transparency = NumberSequence.new(1 - 0.97 * open)
		deep.Beam.Transparency = NumberSequence.new(1 - 0.97 * open)
		rim.Beam.Transparency = NumberSequence.new(1 - Comfort.flash(0.6) * open)
	end)
end

local function ripple(ctx: Context, entity: Caster?, at: Vector3, span: number, edge: Color3)
	-- Left in place as she moves back, so it trails along her travel; the group outlives the emitter by the puffs' life.
	local root = group(ctx, "WuBlinkRipple", WuEffects.RippleLife + 0.4, { Parts = 1, Emitters = 1, Lights = 0 })
	if not root then return end
	-- At her feet and spreading outward over the ground: at her waist with no speed it hid inside her body (agy, Play 10 Dec).
	local trail = dark(root, edge)
	trail.Shape, trail.ShapeInOut, trail.ShapeStyle = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeInOut.Outward, Enum.ParticleEmitterShapeStyle.Surface
	trail.Speed, trail.Lifetime, trail.Rate, trail.Drag = NumberRange.new(span * 0.9), NumberRange.new(0.35, 0.45), 90, 3
	trail.Size, trail.Transparency = NumberSequence.new(span * 0.2, span * 0.4), NumberSequence.new(0.35, 1)
	local body = if entity then entity.Root else nil
	animate(root, WuEffects.RippleLife + 0.4, function(elapsed)
		root.CFrame = CFrame.new((if body and body.Parent then body.Position else at) - Vector3.yAxis * span * 0.4)
		trail.Enabled = elapsed < WuEffects.RippleLife
	end)
end

-- BossTeleport for Hester. "gather" holds where she stands until the cue's `at`; "arrive", or a server that sends one cue
-- with no stage, is the vanish at ox, oy, oz and the arrival at the cue's point, in the same instant.
function WuEffects.blink(cue: Cue, origin: Vector3, entity: Caster?, track: Track, areas: Areas)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local ctx: Context = { Source = cue.Source, Camera = camera, Track = track, Areas = areas }
	local d = cue.Data
	local phaseTwo = entity ~= nil and entity.Model:GetAttribute("AsuraBossPhase") == 2
	local edge, suffix = if phaseTwo then CRIMSON else VIOLET, if phaseTwo then "_P2" else ""
	local span = if entity then math.clamp(entity.Model:GetExtentsSize().Y, 6, 24) else 8
	if d.stage == "gather" then
		local hold = WuEffects.gatherHold(tonumber(d.at), cue.Time, workspace:GetServerTimeNow())
		if Audio then Audio.at("WuTeleportGather" .. suffix, origin) end
		blinkGather(ctx, entity, origin, span, hold, edge, phaseTwo)
		return
	end
	local gathering = findGroup(ctx, "WuBlinkGather") -- the vanish ends the gather even if this clock ran behind
	if gathering then gathering:Destroy() end
	local departure = if type(d.ox) == "number" then Vector3.new(d.ox, tonumber(d.oy) or origin.Y, tonumber(d.oz) or origin.Z)
		elseif entity and entity.Root then entity.Root.Position else nil
	if departure and (departure - origin).Magnitude > 3 then
		if Audio then Audio.at("WuVanish" .. suffix, departure) end
		seam(ctx, "WuVanish", departure, span, edge, false)
	end
	if Audio then Audio.at("WuArrive" .. suffix, origin) end
	seam(ctx, "WuArrive", origin, span, edge, true)
	ripple(ctx, entity, origin, span, edge)
end

return WuEffects
