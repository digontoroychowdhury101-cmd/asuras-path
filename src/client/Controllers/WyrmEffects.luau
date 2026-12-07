--!strict
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference)

local WyrmEffects = {}
local AZURE = Color3.fromRGB(90, 170, 255)
local WHITE = Color3.fromRGB(255, 255, 255)
local FLOOR_LIFT = Vector3.new(0, 1.18, 0)
local REACH = 760
-- TIMING_CONTRACT 5.6 (Combat Systems, 8 Dec), from the Placidusax study rows 18-19: each thunder ring shows 1.2 s before
-- its own bolt; the breath's mouth glows for the last 0.8 s (CreatureMotion.BreathGlow drives the jaw on the same count).
local THUNDER_LEAD = 1.2
local BREATH_GLOW = 0.8

type Cue = { Kind: string, Time: number, Source: number, Data: { [string]: any } }
type Actor = { Model: Model, Root: BasePart? }
type Track = (Part?, number) -> ()
type Areas = { [Part]: number }

local function part(parent: Instance, name: string, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Material, p.Color = name, Enum.Material.Neon, color
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function group(cue: Cue, name: string, at: Vector3, ends: number, track: Track): Part?
	local camera = workspace.CurrentCamera
	local remaining = ends - workspace:GetServerTimeNow()
	if not camera or remaining <= 0 or (camera.CFrame.Position - at).Magnitude > REACH then return nil end
	local p = part(camera, name, AZURE)
	p.Size, p.Position = Vector3.one * 0.1, at
	track(p, cue.Source)
	Debris:AddItem(p, remaining)
	return p
end

local function animate(root: Part, start: number, ends: number, update: (number) -> ())
	local function step()
		local now = workspace:GetServerTimeNow()
		if not root.Parent or root.Parent ~= workspace.CurrentCamera or now >= ends then root:Destroy(); return end
		update(math.clamp((now - start) / math.max(ends - start, 0.01), 0, 1))
	end
	local connection = RunService.RenderStepped:Connect(step)
	root.Destroying:Connect(function() connection:Disconnect() end) -- Destroying fires once
	step()
end

local function segment(p: Part, a: Vector3, b: Vector3, width: number, thickness: number?)
	local offset = b - a
	p.Size = Vector3.new(width, thickness or width, math.max(0.05, offset.Magnitude))
	p.CFrame = if offset.Magnitude > 0.01 then CFrame.lookAt((a + b) / 2, b) else CFrame.new(a)
end

local function ray(forward: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(forward.X * c - forward.Z * s, 0, forward.Z * c + forward.X * s)
end

local function outline(parent: Part, at: Vector3, forward: Vector3, radius: number, arc: number)
	local count = if arc >= 2 * math.pi then 20 else 12
	local first = at + ray(forward, -arc / 2) * radius
	local previous = first
	for i = 1, count do
		local nextPoint = at + ray(forward, arc * (i / count - 0.5)) * radius
		local edge = part(parent, "Edge", AZURE)
		segment(edge, previous, nextPoint, 0.35, 0.08)
		edge.Transparency = 0.23
		previous = nextPoint
	end
	if arc < math.pi * 2 then
		for _, edgePoint in { first, previous } do
			local edge = part(parent, "Side", AZURE)
			segment(edge, at, edgePoint, 0.26, 0.08)
			edge.Transparency = 0.35
		end
	end
end

local function disc(parent: Part, at: Vector3, color: Color3): Part
	local p = part(parent, "Charge", color)
	p.Shape = Enum.PartType.Cylinder
	p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi * 0.5)
	return p
end

local function mark(cue: Cue, at: Vector3, forward: Vector3, radius: number, arc: number, track: Track)
	local ends = cue.Data.impact
	if type(ends) ~= "number" then return end
	local root = group(cue, "WyrmWarning", at, ends, track)
	if not root then return end
	outline(root, at, forward, radius, arc)
	if arc < 2 * math.pi then
		local first = part(root, "OpeningLine", WHITE)
		segment(first, at, at + ray(forward, -arc / 2) * radius, 0.6, 0.1)
		first.Transparency = 0.5
		return
	end
	local fill = disc(root, at, AZURE)
	-- row 18: the volley cues every ring at once; each waits, hidden, until THUNDER_LEAD before its own impact, so about
	-- five are down before the first bolt and they walk at the bolts' cadence. A cue arriving later shows its ring at once.
	local from = cue.Time
	local hidden: { [BasePart]: number }? = nil
	if cue.Data.move == "DescendingThunder" and workspace:GetServerTimeNow() < ends - THUNDER_LEAD then
		from = ends - THUNDER_LEAD
		hidden = {}
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") then (hidden :: any)[p] = p.Transparency; p.Transparency = 1 end
		end
	end
	animate(root, from, ends, function(t)
		if hidden then
			if workspace:GetServerTimeNow() < from then return end
			for p, v in hidden do p.Transparency = v end
			hidden = nil
		end
		local width = math.max(0.1, 2 * radius * t)
		fill.Size, fill.Transparency = Vector3.new(0.08, width, width), 0.88 - 0.13 * t
	end)
end

local function bolt(parent: Part, from: Vector3, to: Vector3, seed: number, width: number)
	local random = Random.new(seed)
	local previous = from
	for i = 1, 8 do
		local base = from:Lerp(to, i / 8)
		local nextPoint = if i == 8 then to else base + Vector3.new(random:NextNumber(-6, 6), 0, random:NextNumber(-6, 6))
		local halo, core = part(parent, "BoltHalo", AZURE), part(parent, "BoltCore", WHITE)
		segment(halo, previous, nextPoint, width * 2.6)
		segment(core, previous, nextPoint, width)
		halo.Transparency, core.Transparency = 1 - Comfort.flash(0.45), 1 - Comfort.flash(0.9)
		if i == 3 or i == 6 then
			local branch = part(parent, "Fork", AZURE)
			segment(branch, nextPoint, base + Vector3.new(random:NextNumber(-13, 13), -13, random:NextNumber(-13, 13)), width * 0.5)
			branch.Transparency = 1 - Comfort.flash(0.65)
		end
		previous = nextPoint
	end
end

local function strike(cue: Cue, at: Vector3, forward: Vector3, radius: number, track: Track)
	local ends = cue.Time + 0.52
	local root = group(cue, "WyrmImpact", at, ends, track)
	if not root then return end
	local move = cue.Data.move
	local arc = if move == "WingSweep" then math.rad(cue.Data.arc) else 2 * math.pi
	outline(root, at, forward, radius, arc)
	if move == "DescendingThunder" and workspace:GetServerTimeNow() < cue.Time + 0.18 then
		local flash = part(root, "Discharge", AZURE)
		bolt(flash, at + Vector3.new(5, 115, -3), at, math.floor(at.X * 17 + at.Z * 13), 0.56)
		Debris:AddItem(flash, cue.Time + 0.18 - workspace:GetServerTimeNow())
	end
	local parts = root:GetChildren()
	animate(root, cue.Time, ends, function(t)
		for _, edge in parts do
			if edge:IsA("BasePart") and edge.Name == "Edge" then edge.Transparency = 0.24 + 0.76 * t end
		end
	end)
end

local function breath(cue: Cue, at: Vector3, forward: Vector3, entity: Actor?, track: Track)
	local d = cue.Data
	local start, duration = d.start, d.duration
	local ends = start + duration
	local root = group(cue, "WyrmBreath", at, ends, track)
	if not root then return end
	local ground = part(root, "BreathLane", AZURE)
	local halo, core = part(root, "BreathHalo", AZURE), part(root, "BreathCore", WHITE)
	local impact = disc(root, at, WHITE)
	local arc, radius, halfWidth = math.rad(d.arc), d.radius, d.width
	local model = entity and entity.Model
	local muzzle = model and (model:FindFirstChild("Muzzle", true) or model:FindFirstChild("Jaw", true))
	ground.Transparency, halo.Transparency, core.Transparency = 0.7, 1 - Comfort.flash(0.5), 1 - Comfort.flash(1)
	impact.Size, impact.Transparency = Vector3.new(0.12, halfWidth, halfWidth), 1 - Comfort.flash(0.7)
	animate(root, start, ends, function(t)
		local direction = ray(forward, arc * (t - 0.5))
		local tip = at + direction * radius
		local mouth = Vector3.new(at.X, d.oy, at.Z) + direction * 8
		if muzzle and muzzle.Parent then
			if muzzle:IsA("Bone") then mouth = muzzle.TransformedWorldCFrame.Position
			elseif muzzle:IsA("Attachment") then mouth = muzzle.WorldPosition
			elseif muzzle:IsA("BasePart") then mouth = muzzle.Position end
		end
		segment(ground, at, tip, halfWidth * 2, 0.14)
		segment(halo, mouth, tip, 2.45)
		segment(core, mouth, tip, 0.64)
		impact.Position = tip
	end)
end

local function stormCloud(root: Part)
	root.Size = Vector3.new(14, 10, 14)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(42, 54, 72), Color3.fromRGB(134, 163, 191))
	smoke.Size = NumberSequence.new(4, 15)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.3, 0.46), NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime, smoke.Speed = NumberRange.new(0.55, 1.15), NumberRange.new(15, 26)
	smoke.SpreadAngle, smoke.Acceleration = Vector2.new(30, 30), Vector3.new(2, 16, 0)
	smoke.Rate = 0
	smoke.Parent = root
	smoke:Emit(24)
end

local function mouthOf(model: Model?): (() -> Vector3?)
	local muzzle = model and (model:FindFirstChild("Muzzle", true) or model:FindFirstChild("Jaw", true))
	return function()
		if not muzzle or not muzzle.Parent then return nil end
		if muzzle:IsA("Bone") then return muzzle.TransformedWorldCFrame.Position
		elseif muzzle:IsA("Attachment") then return muzzle.WorldPosition
		elseif muzzle:IsA("BasePart") then return muzzle.Position end
		return nil
	end
end

-- row 19: the mouth fills with azure-white light for the last BREATH_GLOW before the breath, keyed to the impact on the
-- server clock (a late tell shortens the rear-back, never this).
local function mouthGlow(cue: Cue, entity: Actor?, track: Track)
	local ends = cue.Data.impact
	local model = entity and entity.Model
	if type(ends) ~= "number" or not model then return end
	local mouth = mouthOf(model)
	local at = mouth() or (entity and entity.Root and entity.Root.Position)
	if not at then return end
	local root = group(cue, "WyrmBreathGlow", at, ends, track)
	if not root then return end
	local halo, core = part(root, "GlowHalo", AZURE), part(root, "GlowCore", WHITE)
	halo.Shape, core.Shape = Enum.PartType.Ball, Enum.PartType.Ball
	animate(root, ends - BREATH_GLOW, ends, function(t)
		local p = mouth() or root.Position
		halo.Position, core.Position = p, p
		halo.Size, core.Size = Vector3.one * (1 + 5 * t), Vector3.one * (0.5 + 2.2 * t)
		halo.Transparency = if t <= 0 then 1 else 1 - Comfort.flash(0.55 * t)
		core.Transparency = if t <= 0 then 1 else 1 - Comfort.flash(0.9 * t)
	end)
end

-- row 16: a storm gathers over the warned re-entry point, from the warn cue until he drops out of it.
local function gatheringStorm(cue: Cue, at: Vector3, track: Track)
	local ends = cue.Data.impact
	if type(ends) ~= "number" then return end
	local sky = at + Vector3.new(0, tonumber(cue.Data.height) or 52, 0)
	local root = group(cue, "WyrmStormTell", sky, ends, track)
	if not root then return end
	local flash = part(root, "Discharge", AZURE)
	stormCloud(root)
	local smoke = root:FindFirstChildOfClass("ParticleEmitter")
	if smoke then
		smoke.Size, smoke.SpreadAngle = NumberSequence.new(10, 28), Vector2.new(70, 20)
		smoke.Lifetime, smoke.Speed = NumberRange.new(1.2, 2), NumberRange.new(6, 12)
	end
	animate(root, cue.Time, ends, function(t)
		if smoke then smoke.Rate = 6 + 34 * t end
		-- a flicker inside the cloud in its last third, rising as it thickens
		flash.Size, flash.Position = Vector3.one * (4 + 8 * t), sky
		flash.Transparency = if t > 0.66 and math.sin(t * 61) > 0.6 then 1 - Comfort.flash(0.35 * t) else 1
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
		local root = group(cue, "WyrmArrival", at, cue.Time + 0.8, trackArea)
		if root then
			stormCloud(root)
			local flash = part(root, "Discharge", AZURE)
			bolt(flash, at + Vector3.new(3, 52, -4), at, math.floor(at.Z), 0.42)
			Debris:AddItem(flash, 0.17)
		end
	elseif d.stage == "depart" then
		local from = Vector3.new(origin.X, d.oy, origin.Z)
		local root = group(cue, "WyrmDeparture", from, d.impact, trackArea)
		if not root then return end
		stormCloud(root)
		local model = entity and entity.Model
		if not model then return end
		local opacity: { [BasePart]: number } = {}
		local function capture(item: Instance)
			if item:IsA("BasePart") and opacity[item] == nil then opacity[item] = item.LocalTransparencyModifier end
		end
		for _, item in model:GetDescendants() do capture(item) end
		local added = model.DescendantAdded:Connect(capture)
		root.Destroying:Connect(function() -- Destroying fires once
			added:Disconnect()
			for p, before in opacity do if p.Parent then p.LocalTransparencyModifier = before end end
		end)
		animate(root, cue.Time, d.impact, function(t)
			local fade = math.clamp((d.impact - cue.Time) * t / d.duration, 0, 1)
			local actorRoot = entity and entity.Root
			if actorRoot and actorRoot.Parent then root.Position = actorRoot.Position end
			for p, before in opacity do
				if p.Parent then p.LocalTransparencyModifier = math.max(before, fade) end
			end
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
		if d.move == "HeavenlyBreathRun" and cue.Kind == "Telegraph" then mouthGlow(cue, entity, trackArea) end
	elseif d.stage == "strike" then
		strike(cue, at, forward, d.radius, trackArea)
	elseif d.stage == "sweep" then
		breath(cue, at, forward, entity, trackArea)
	end
end

return WyrmEffects
