--!strict
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Run = game:GetService("RunService")
local WorldState = require(script.Parent.WorldStateController)
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
-- An offline suite may load this controller without the catalog (test_boss_hazard_cancel); then no move is the Twins'.
local Catalog = (require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossAttackCatalog) :: any) or {}
local Effects = {}
-- Each move's hit-band height (BossHazards: a wave hits a player at most Height above the floor), for the jump cue.
local HEIGHTS: { [string]: number } = {}
-- Each thrown stone's flight (a Hurl leaves his hands Flight seconds before its impact; BossAttackService.start).
local FLIGHTS: { [string]: number } = {}
for _, list in Catalog do
	if type(list) ~= "table" then continue end
	for _, attack in list do
		if type(attack) == "table" and attack.Id and attack.Height then HEIGHTS[attack.Id] = attack.Height end
		if type(attack) == "table" and attack.Id and attack.Flight then FLIGHTS[attack.Id] = attack.Flight end
	end
end
local audioModule = if script.Parent.FindFirstChild then script.Parent:FindFirstChild("SpatialAudio") else nil
local Audio = if audioModule and audioModule:IsA("ModuleScript") then require(audioModule) :: any else nil
-- The Twins' specials by id (expansion M4-03): their warnings are drawn to the server's own reach. A Twin under the
-- oath inherits its partner's moves with the same ids, so the reads follow the move, not the fighter.
local TWINS: { [string]: boolean } = {}
for _, list in { Catalog.Zhao or {}, Catalog.Bull or {} } do
	for _, attack in list do TWINS[attack.Id] = true end
end
-- BossAttackService strikes a charge at every player whose root is within this many studs of the segment from where
-- the Twin stood to where its target stood (Rules.segmentHit). The two must change together.
local CHARGE_REACH = 5
-- Shock waves scheduled for later, keyed by the boss that cast them: a fight that ends cancels every one not yet drawn,
-- an attack the server cuts short cancels only that boss's.
local pendingWaves: { [thread]: number } = {}
local hazardAreas: { [Part]: number } = {}
-- The bars of a ring or a warning, by the boss who drew them, so they go when his attack is broken off. Their own table: WuEffects counts hazardAreas.
local marks: { [Part]: number } = setmetatable({}, { __mode = "k" }) :: any
local drawing: number? = nil -- whose cue is being drawn
local function mark(p: Part) if drawing then marks[p] = drawing end end
local phaseCovers: { [Model]: { Shell: Part, Offset: CFrame, Size: Vector3 } } = {}
local COLORS: { [string]: Color3 } = { ["Lightning+Iron"] = Color3.fromRGB(235, 197, 95), Frost = Color3.fromRGB(115, 220, 255), Thunder = Color3.fromRGB(100, 170, 255),
	Lightning = Color3.fromRGB(220, 205, 90), Void = Color3.fromRGB(138, 65, 215), Iron = Color3.fromRGB(165, 145, 95), Blood = Color3.fromRGB(210, 24, 46),
	-- The Titan's ember and molten orange (VFX standard, Ember and Bronze); without them his warnings fell back to red.
	Earth = Color3.fromRGB(209, 138, 86), Magma = Color3.fromRGB(255, 176, 102) }
-- A held hazard area (Ritual, Gravity, a frost Leap) is a dim ground glow, never a screen flash: its colour darkened by
-- AREA_DIM, at most AREA_GLOW opaque so the screen's luminance rises 0.05 at most (EffectsPreference.LuminanceCap), eased
-- in and out over AREA_RAMP (MoodMinRamp). Cairn's MagmaWake disc stepped the whole frame from 64 to 127 luma (11 Dec).
local AREA_GLOW, AREA_RAMP, AREA_DIM = 0.2, 0.4, 0.35
-- Pass the Bowl (HeaveStone; BOSS_SHEETS: "the floor heaves a boulder into his hands and he lobs it at where you were").
-- The stone is the kit boulder the server leaves in ReplicatedStorage as HurlStone (OverworldService), PBR maps and all: a
-- client cannot set a MeshPart's MeshId or a SurfaceAppearance. Until it arrives, a colour-map FileMesh stands in.
local STONE_MESH, STONE_MAP = "rbxassetid://83246825076375", "rbxassetid://101819035926952" -- Ash_Boulder_A__Stone (AshenKitRegistry)
local STONE_SCALE, STONE_RADIUS = 0.6, 3 -- the boulder stands about 9.9 studs at scale 1 (registry centre 4.93)
local CHUNKS, CHUNK_LIFE, GRAVITY = 6, 2.2, 60
local DUST, SMOKE = Color3.fromRGB(112, 98, 84), "rbxasset://textures/particles/smoke_main.dds"
type Chunk = { Part: BasePart, From: Vector3, Velocity: Vector3, Air: number, Rest: number }
type Throw = { Owner: number, From: Vector3, To: Vector3, Release: number, Impact: number, Axis: Vector3, Stone: BasePart,
	Radius: number, Landed: number?, Chunks: { Chunk } }
local throws: { Throw } = {}
local rocks: { BasePart } = {} -- pooled boulder parts, the stone and its chunks alike
local stepper: RBXScriptConnection? = nil
local FINALE_FLASH = 0.6 -- seconds before a finale's contact that its warning turns white (Phase 2 rule 6, 20 Dec)
local function spark(position: Vector3, color: Color3, size: Vector3, duration: number): Part
	local p = Instance.new("Part")
	-- No shadows: a ColossalHammer warning plus its wave is up to 64 moving, resizing parts (Twins-lag audit, 10 Dec).
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size, p.Position, p.Transparency = Enum.Material.Neon, color, size, position, 0.25
	p.Parent = workspace.CurrentCamera
	Debris:AddItem(p, duration)
	return p
end
-- Wave and warning bars fade out as they near the camera (orchestrator, 11 Dec): Cairn's wave top line crossed the play
-- camera and filled the lower third with solid colour for two frames (+0.16 screen luminance within 1/3 s, cap 0.05).
-- Every client fades against its own camera, so a second player's view and a camera inside the ring are covered alike.
local NEAR_CLEAR, NEAR_FULL = 3, 14
local bars: { [BasePart]: boolean } = {}
local barStep: RBXScriptConnection? = nil
-- The LocalTransparencyModifier for `bar` seen from `eye`: 1 (gone) within NEAR_CLEAR studs of its nearest point, 0 from
-- NEAR_FULL out, eased between.
function Effects.nearFade(bar: BasePart, eye: Vector3): number
	local half = bar.Size / 2
	local q = bar.CFrame:PointToObjectSpace(eye)
	local nearest = Vector3.new(math.clamp(q.X, -half.X, half.X), math.clamp(q.Y, -half.Y, half.Y), math.clamp(q.Z, -half.Z, half.Z))
	local k = math.clamp(((q - nearest).Magnitude - NEAR_CLEAR) / (NEAR_FULL - NEAR_CLEAR), 0, 1)
	return 1 - k * k * (3 - 2 * k)
end
local function nearFade(p: BasePart)
	bars[p] = true
	if p.Destroying then p.Destroying:Connect(function() bars[p] = nil end) end
	if barStep or not (Run and Run.RenderStepped) then return end -- the offline suites have no RunService
	barStep = Run.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not next(bars) then
			if barStep then barStep:Disconnect() end
			barStep = nil
		elseif camera then
			local eye = camera.CFrame.Position
			for bar in bars do bar.LocalTransparencyModifier = Effects.nearFade(bar, eye) end
		end
	end)
end
-- A travelling wave front: 32 bars leaving `origin` and running out to `radius` over `duration`. `from` (0..1) starts it
-- part of the way out, for a wave whose cue arrived after it began. With `height` a second thin line runs at the hit band's
-- top, so the wave reads as something a jump clears. Not a standing wall: in Studio (11 Dec) full-height bars read as flat
-- neon slabs and lifted screen luminance 0.09-0.23 as they passed the camera, past the 0.05 cap.
-- Each bar fades near the camera (nearFade): the top line crosses a camera standing inside the hit band.
local function ring(origin: Vector3, radius: number, duration: number, color: Color3, name: string?, from: number?, height: number?)
	local start = math.clamp(from or 0, 0, 1) * radius
	for _, level in { 0, height } :: { number } do
		local up = Vector3.new(0, level, 0)
		for i = 1, 32 do
			local angle = i * math.pi * 2 / 32
			local p = spark(origin + up + Vector3.new(math.cos(angle) * start, 0, math.sin(angle) * start), color, Vector3.new(1, 0.4, 1), duration + 0.2)
			mark(p)
			if name and level == 0 then p.Name = name end
			p.CFrame *= CFrame.Angles(0, -angle, 0)
			nearFade(p)
			Tween:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Position = origin + up + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
				Size = Vector3.new(1, 0.4, radius * math.pi / 16), Transparency = 0.8 }):Play()
		end
	end
end
-- The warning (orchestrator, 11 Dec): the true hit radius from the first frame, fading in over the first RING_RAMP of
-- the windup through Comfort.flash and held through the impact; never a ring growing out from the target, which read as
-- the wave leaving early. A wave a jump clears adds a faint line at the top of its hit band over the floor line.
-- `yaw` and `arc` (degrees): only that much of the circle, in front of him, for a cut that misses whoever stands behind.
local RING_RAMP = 0.4
local function boundary(origin: Vector3, radius: number, duration: number, color: Color3, name: string?, height: number?, yaw: number?, arc: number?)
	local length, ramp = radius * math.pi / 16, math.min(RING_RAMP, duration / 2)
	local ease = TweenInfo.new(ramp, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for i = 1, 32 do
		local angle = i * math.pi * 2 / 32
		if yaw and arc and math.sin(angle + yaw) < math.cos(math.rad(arc) * 0.5) - 1e-6 then continue end
		local at = origin + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		for _, line in { { 0, 0.4, 0.7 }, if height then { height, 0.25, 0.35 } else nil } :: { { number } } do
			local p = spark(at + Vector3.new(0, line[1], 0), color, Vector3.new(1, line[2], length), duration + 0.2)
			mark(p)
			if name and line[1] == 0 then p.Name = name end -- the floor line carries the tag (the Play probe counts it)
			p.CFrame *= CFrame.Angles(0, -angle, 0)
			p.Transparency = 1
			nearFade(p)
			Tween:Create(p, ease, { Transparency = 1 - Comfort.flash(line[3]) }):Play()
		end
	end
end
local function lane(origin: Vector3, aim: Vector3, color: Color3, duration: number)
	local endpoint = aim + (aim - origin) * 2
	local delta = endpoint - origin
	if delta.Magnitude < 1 then return nil end
	local p = spark((origin + endpoint) / 2, color, Vector3.new(28, 0.4, delta.Magnitude), duration)
	p.CFrame, p.Transparency = CFrame.lookAt(p.Position, endpoint), 0.65
	return p
end
-- A Twin's charge (expansion M4-03): the lane covers what the server strikes, the segment from origin to aim widened by
-- CHARGE_REACH on every side, so it over-reaches only at its square corners. A fill runs from the Twin's end and meets
-- the far end at impact, as a ring meets its edge. Both hold their transparency: nothing blinks.
local function chargeLane(origin: Vector3, aim: Vector3, color: Color3, duration: number): Part
	local flat = Vector3.new(aim.X - origin.X, 0, aim.Z - origin.Z)
	local direction = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
	local floor = origin.Y + 0.2
	local back = Vector3.new(origin.X, floor, origin.Z) - direction * CHARGE_REACH
	local front = Vector3.new(aim.X, floor, aim.Z) + direction * CHARGE_REACH
	local length = (front - back).Magnitude
	local p = spark((back + front) / 2, color, Vector3.new(CHARGE_REACH * 2, 0.4, length), duration)
	p.Name, p.Transparency = "TwinsChargeLane", 0.65
	p.CFrame = CFrame.lookAt(p.Position, front)
	local fill = spark(back, color, Vector3.new(CHARGE_REACH * 2, 0.5, 0.2), duration)
	fill.Name, fill.Transparency = "TwinsChargeFill", 0.45
	fill.CFrame = CFrame.lookAt(back + direction * 0.1, front)
	-- The fill goes with the lane: on a reset, a defeat, or when his charge is broken off (BossHazardCancel).
	fill.Parent = p
	Tween:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = p.CFrame, Size = Vector3.new(CHARGE_REACH * 2, 0.5, length) }):Play()
	return p
end

-- Where a thrown stone is at server time `now` on its lob from `from` to `to`, and how far through the flight (0..1). It
-- leaves at `release` and lands at `impact`, the server's times, so a late cue starts the stone part of the way along.
function Effects.hurlAt(from: Vector3, to: Vector3, release: number, impact: number, now: number): (Vector3, number)
	local t = math.clamp((now - release) / math.max(impact - release, 1e-3), 0, 1)
	local lift = 6 + 0.35 * Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude
	return from:Lerp(to, t) + Vector3.yAxis * (lift * 4 * t * (1 - t)), t
end
local function rock(scale: number): BasePart
	local p = table.remove(rocks)
	if not p then
		local shared = game:GetService("ReplicatedStorage")
		local template = if shared.FindFirstChild then shared:FindFirstChild("HurlStone") else nil
		if template and template:IsA("MeshPart") then
			p = (template :: MeshPart):Clone()
		else
			p = Instance.new("Part")
			p.Size = Vector3.one
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.MeshId, mesh.TextureId = Enum.MeshType.FileMesh, STONE_MESH, STONE_MAP
			-- Under the Underhall sconces the bare map blew out to cream (11 Dec take); 0.42 lost the grain, this keeps it.
			mesh.VertexColor = Vector3.new(0.7, 0.64, 0.58)
			mesh.Parent = p
		end
		local stone = p :: BasePart
		stone.Name, stone.Anchored, stone.CanCollide, stone.CanQuery, stone.CanTouch = "HurlStone", true, false, false, false
		-- grit and dust shed in flight, lit by the hall (smoke texture, never additive); it leaves as pale sandstone the
		-- sconces catch and settles to the floor's dust, so the dark stone has a lit wake (stone pair, 11 Dec)
		local grit = Instance.new("ParticleEmitter")
		grit.Name, grit.Texture, grit.Color, grit.LightInfluence, grit.LightEmission = "Grit", SMOKE,
			ColorSequence.new(Color3.fromRGB(176, 146, 112), DUST), 1, 0
		grit.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 3.6) })
		grit.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		grit.Lifetime, grit.Rate, grit.Speed, grit.Drag = NumberRange.new(0.5, 0.9), 45, NumberRange.new(0), 2
		grit.Enabled, grit.Parent = false, p
	end
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	if mesh then mesh.Scale = Vector3.one * scale else p.Size = (p :: MeshPart).MeshSize * scale end
	p.Transparency, p.CastShadow, p.Parent = 0, scale >= STONE_SCALE, workspace.CurrentCamera
	return p
end
-- The boulder's maps load when it is first drawn, so the first throw flew white for half a second (11 Dec take): fetch
-- them as soon as the server's template arrives. Offline suites stub task and ReplicatedStorage without these.
do
	local shared = game:GetService("ReplicatedStorage")
	if task and task.spawn and shared.WaitForChild then
		task.spawn(function()
			local template = shared:WaitForChild("HurlStone", math.huge)
			pcall(function() game:GetService("ContentProvider"):PreloadAsync({ template }) end)
		end)
	end
end
local function shelve(p: BasePart)
	local grit = p:FindFirstChild("Grit") :: ParticleEmitter?
	if grit then grit.Enabled = false end
	p.Parent = nil
	table.insert(rocks, p)
end
local function emit(e: ParticleEmitter, n: number) pcall(function() e:Emit(n) end) end -- offline suites' emitters have no Emit
-- The stone breaks where it lands: lit dust rises and rolls out along the floor, and CHUNKS pieces of it fall inside `radius`.
local function land(th: Throw, now: number, radius: number)
	th.Landed = now
	shelve(th.Stone)
	local floor = th.To - Vector3.yAxis * STONE_RADIUS
	for _ = 1, CHUNKS do
		local up = 18 + math.random() * 8
		local air = 2 * up / GRAVITY
		local angle = math.random() * math.pi * 2
		local reach = (0.45 + 0.5 * math.random()) * radius
		local scale = 0.2 + 0.12 * math.random() -- agy 11 Dec: smaller read as crumbs, not pieces of the boulder
		table.insert(th.Chunks, { Part = rock(scale), From = floor + Vector3.yAxis, Air = air, Rest = scale * 5,
			Velocity = Vector3.new(math.cos(angle) * reach / air, up, math.sin(angle) * reach / air) })
	end
	local holder = Instance.new("Part")
	holder.Name, holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = "HurlDust", true, false, false, false
	holder.Transparency, holder.Size, holder.Position = 1, Vector3.new(radius * 0.6, 0.2, radius * 0.6), floor + Vector3.yAxis * 0.5
	local k = radius / 10
	-- a thin, short dome and a wide skirt: the centre clears fast over the player's block or deflect (agy 11 Dec)
	for _, layer in { { "Dome", 8, 35, NumberRange.new(6, 12), 5, 13, 0.9, 1.3 }, { "Skirt", 24, 88, NumberRange.new(20, 30), 3, 9, 1.0, 1.5 } } do
		local e = Instance.new("ParticleEmitter")
		e.Name, e.Texture, e.Color, e.LightInfluence, e.LightEmission = layer[1], SMOKE, ColorSequence.new(DUST), 1, 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, layer[5] * k), NumberSequenceKeypoint.new(1, layer[6] * k) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime, e.Speed, e.SpreadAngle, e.Drag = NumberRange.new(layer[7], layer[8]), layer[4] :: NumberRange, Vector2.new(layer[3], layer[3]), 4
		e.Rotation, e.RotSpeed, e.Acceleration, e.Rate = NumberRange.new(0, 360), NumberRange.new(-30, 30), Vector3.new(0, 1, 0), 0
		e.Parent = holder
		emit(e, layer[2])
	end
	holder.Parent = workspace.CurrentCamera
	Debris:AddItem(holder, 2.5)
	-- Cairn's own boulder burst (uploaded and approved, group B, 20 Dec; AudioGain +3 dB), in place of the two stock layers it
	-- stood in for; heard further than SpatialAudio's 7-120 default, as a 5.8-scale boss's burst
	if Audio then
		local sound = Audio.at("Cairn_BoulderBurst", floor, 1)
		if sound then sound.RollOffMinDistance, sound.RollOffMaxDistance = 20, 220 end
	end
end
-- Every flying stone and falling chunk, moved once a frame by one connection that ends when none is left.
function Effects.step(now: number)
	for i = #throws, 1, -1 do
		local th = throws[i]
		if not th.Landed then
			local at, t = Effects.hurlAt(th.From, th.To, th.Release, th.Impact, now)
			th.Stone.CFrame = CFrame.new(at) * CFrame.fromAxisAngle(th.Axis, t * 1.5 * math.pi)
			if t >= 1 then land(th, now, th.Radius) end
		else
			local age = now - (th.Landed :: number)
			for _, c in th.Chunks do
				local a = math.min(age, c.Air)
				local at = c.From + c.Velocity * a - Vector3.yAxis * (0.5 * GRAVITY * a * a)
				c.Part.CFrame = CFrame.new(at + Vector3.yAxis * c.Rest) * CFrame.fromAxisAngle(c.Velocity.Unit, a * 9)
				c.Part.Transparency = math.clamp((age - (CHUNK_LIFE - 0.5)) / 0.5, 0, 1)
			end
			if age >= CHUNK_LIFE then
				for _, c in th.Chunks do shelve(c.Part) end
				table.remove(throws, i)
			end
		end
	end
	if #throws == 0 and stepper then
		stepper:Disconnect()
		stepper = nil
	end
end
local function handOf(model: Instance?): Vector3?
	if not model then return nil end
	for _, d in model:GetDescendants() do
		local name = string.lower(d.Name)
		if string.find(name, "hand", 1, true) and (string.find(name, "right", 1, true) or string.find(name, "[%._]r$")) then
			if d:IsA("BasePart") then return d.Position elseif d:IsA("Bone") then return d.WorldPosition end
		end
	end
	return nil
end
-- A Hurl's landing is fixed when he lets go (ShockwaveLock): the stone leaves his right hand, or the server's own release
-- point (his root + 3, BossAttackService.letGo) while his throw clip has none, and lands on the floor at the server's impact.
local function hurl(owner: number, d: { [string]: any }, entity: any)
	local impact = tonumber(d.impact)
	if not impact or type(d.x) ~= "number" or type(d.z) ~= "number" or type(d.ox) ~= "number" or type(d.oz) ~= "number" then return end
	local ground = tonumber(d.y) or 0
	local cast = (workspace :: any).Raycast
	if cast then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { workspace.CurrentCamera, if entity then entity.Model else nil } :: { Instance }
		local hit = workspace:Raycast(Vector3.new(d.x, ground + 20, d.z), Vector3.new(0, -60, 0), params)
		if hit then ground = hit.Position.Y end
	end
	local from = handOf(entity and entity.Model) or Vector3.new(d.ox, ground + 6, d.oz)
	local to = Vector3.new(d.x, ground + STONE_RADIUS, d.z)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local th: Throw = { Owner = owner, From = from, To = to, Release = impact - (FLIGHTS[tostring(d.move)] or 1), Impact = impact,
		Axis = if flat.Magnitude > 0.1 then flat.Unit:Cross(Vector3.yAxis) else Vector3.xAxis, Stone = rock(STONE_SCALE), Radius = tonumber(d.radius) or 10, Chunks = {} }
	local grit = th.Stone:FindFirstChild("Grit") :: ParticleEmitter?
	if grit then grit.Enabled = true end
	table.insert(throws, th)
	if Audio then Audio.play("GithubWhooshHeavy", th.Stone, 0.55) end -- GameFeel's heavy thrust whoosh level
	Effects.step(workspace:GetServerTimeNow())
	-- a puff at release, so the dark stone has a lit edge against the hall before the wake builds (agy 11 Dec)
	if grit then emit(grit, 10) end
	-- and a few dim embers off the floor he tore it from, falling away under the stone (stone pair B, approved 11 Dec)
	do
		local holder = Instance.new("Part")
		holder.Name, holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.Transparency = "HurlFlecks", true, false, false, false, 1
		holder.Size, holder.CFrame, holder.Parent = Vector3.one, th.Stone.CFrame, workspace.CurrentCamera
		local e = Instance.new("ParticleEmitter")
		e.Texture, e.Color = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(Color3.fromRGB(255, 150, 80), Color3.fromRGB(120, 50, 20))
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission, e.LightInfluence, e.Speed, e.SpreadAngle = 0.4, 0.3, NumberRange.new(6, 12), Vector2.new(60, 60)
		e.Lifetime, e.Acceleration, e.Drag, e.Rate, e.Enabled = NumberRange.new(0.5, 0.9), Vector3.new(0, -30, 0), 1.5, 0, false
		e.Parent = holder
		emit(e, 8)
		Debris:AddItem(holder, 1.2)
	end
	local beat = (Run :: any).RenderStepped
	if not stepper and beat and #throws > 0 then
		stepper = beat:Connect(function() Effects.step(workspace:GetServerTimeNow()) end)
	end
end

local function trackArea(part: Part?, owner: number)
	if not part then return end
	hazardAreas[part] = owner
	part.Destroying:Connect(function() hazardAreas[part] = nil end)
end

function Effects.phaseCover(model: Model, elapsed: number)
	local Rules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossEncounterRules)
	local cover = Rules.PhaseCover.VenerableBaize
	local camera, root = workspace.CurrentCamera, model:FindFirstChild("HumanoidRootPart")
	if elapsed < cover.Begin or elapsed >= cover.Ends or not camera or not root or not root:IsA("BasePart") then return end
	if workspace:GetAttribute("AsuraNewHitLooks") == true then
		(require(script.Parent.HitLooks) :: any).encase(camera, model, elapsed, cover)
		return
	end
	local current = phaseCovers[model]
	if current and not current.Shell.Parent then current = nil end
	if not current then
		local bounds, size = model:GetBoundingBox()
		local shell = Instance.new("Part")
		shell.Name = "BaizeCrystalCover"
		shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.CastShadow = true, false, false, false, false
		shell.Shape, shell.Material, shell.Color = Enum.PartType.Ball, Enum.Material.Ice, Color3.fromRGB(69, 16, 31)
		current = { Shell = shell, Offset = root.CFrame:ToObjectSpace(bounds), Size = size * math.sqrt(3) }
		phaseCovers[model] = current
		local removed = model.Destroying:Connect(function() shell:Destroy() end)
		shell.Destroying:Connect(function()
			removed:Disconnect()
			local registered = phaseCovers[model]
			if registered and registered.Shell == shell then phaseCovers[model] = nil end
		end)
		Debris:AddItem(shell, cover.Ends - elapsed)
	end
	local close = math.clamp((elapsed - cover.Begin) / (cover.Closed - cover.Begin), 0, 1)
	local open = math.clamp((elapsed - cover.Open) / (cover.Ends - cover.Open), 0, 1)
	current.Shell.Size = current.Size * math.max(0.1, close)
	current.Shell.CFrame = root.CFrame * current.Offset
	current.Shell.Transparency = math.max(1 - close, open)
	current.Shell.Parent = camera
end
-- `source` limits the cancel to one boss's waves; nil cancels every boss's.
function Effects.clear(source: number?)
	for pending, owner in pendingWaves do
		if source == nil or owner == source then
			task.cancel(pending)
			pendingWaves[pending] = nil
		end
	end
	for i = #throws, 1, -1 do
		local th = throws[i]
		if source == nil or th.Owner == source then
			if not th.Landed then shelve(th.Stone) end
			for _, c in th.Chunks do shelve(c.Part) end
			table.remove(throws, i)
		end
	end
	for _, list in { hazardAreas, marks } do
		for part, owner in list do
			if source == nil or owner == source then
				list[part] = nil
				part:Destroy()
			end
		end
	end
	if source == nil then
		for model, current in phaseCovers do
			phaseCovers[model] = nil
			current.Shell:Destroy()
		end
	end
end
function Effects.cue(cue: WorldState.Cue, state: WorldState.WorldState)
	drawing = cue.Source
	-- Queued waves end with the fight: on a reset, on the boss's defeat, or when this player leaves it.
	-- Another participant leaving keeps them, because this player still faces the attack.
	if cue.Kind == "BossReset" or cue.Kind == "BossDefeated"
		or (cue.Kind == "BossParticipantLeft" and cue.Source == state.LocalId) then
		Effects.clear()
		return
	elseif cue.Kind == "BossHazardCancel" then
		Effects.clear(cue.Source)
		return
	end
	local d = cue.Data
	if cue.Kind == "BossPhase" then
		Effects.clear(cue.Source)
		if d.boss == "VenerableBaize" or d.scene then return end -- a long change has its own picture (AnselmScene)
	end
	local entity = state:Get(cue.Source)
	local origin = if type(d.x) == "number" then Vector3.new(d.x, tonumber(d.y) or 0.5, tonumber(d.z) or 0) elseif entity and entity.Root then entity.Root.Position else Vector3.zero
	-- The Azure Wyrm's moves (every Wyrm cue names its stage) draw azure-white in WyrmEffects: marks, strikes, the breath sweep, the vanish.
	-- BossBoltBack: his own bolt, caught by a player and on its way back to him.
	local wyrmCue = ((d.stage ~= nil and (cue.Kind == "Telegraph" or cue.Kind == "BossHazard" or cue.Kind == "BossTeleport")) or cue.Kind == "BossBoltBack")
		and entity ~= nil and entity.Model ~= nil and entity.Model:GetAttribute("AsuraEncounter") == "AzureWyrm"
	local wyrmModule = if wyrmCue and script.Parent.FindFirstChild then script.Parent:FindFirstChild("WyrmEffects") else nil
	if wyrmModule and wyrmModule:IsA("ModuleScript") then
		(require(wyrmModule) :: any).cue(cue, origin, entity, nil, trackArea, hazardAreas)
		return
	end
	local wuMove = (d.move == "SoulSpears" or d.move == "StarlessSingularity" or d.move == "BloodflameRitual")
		and (cue.Kind == "Telegraph" or cue.Kind == "BossHazard" or cue.Kind == "BossProjectile")
	local wuTeleport = cue.Kind == "BossTeleport" and entity ~= nil and entity.Model ~= nil
		and entity.Model:GetAttribute("AsuraEncounter") == "SovereignWu"
	local wuModule = if (wuMove or wuTeleport) and script.Parent.FindFirstChild then script.Parent:FindFirstChild("WuEffects") else nil
	local wu = if wuModule and wuModule:IsA("ModuleScript") then require(wuModule) :: any else nil
	if wuMove and wu then
		local target = if type(d.target) == "number" then state:Get(d.target) else nil
		wu.cue(cue, origin, entity, if target then target.Root else nil, trackArea, hazardAreas)
		return
	end
	if wuTeleport and wu then
		wu.blink(cue, origin, entity, trackArea, hazardAreas)
		return
	end
	-- A blow that hunts one player (Drust's pounce, behind AsuraDrustHunt on the server): until `lock` its mark goes with him, then it lies where he
	-- was. Always in the torn ground, whatever AsuraNewWarnings says: a ring at the place where it began would lie.
	local hunts = if d.move == "Pounce" and tonumber(d.radius) and (cue.Kind == "Telegraph" or cue.Kind == "ShockwaveLock") and script.Parent.FindFirstChild
		then script.Parent:FindFirstChild("GroundWarning") else nil
	if hunts then
		local torn = require(hunts) :: any
		local function hold(part: Part) trackArea(part, cue.Source) end
		local prey = if cue.Kind == "Telegraph" and type(d.target) == "number" then state:Get(d.target) else nil
		if cue.Kind == "ShockwaveLock" then torn.warn(cue, origin, entity, hold)
		elseif prey and prey.Root and tonumber(d.lock) then torn.hunt(prey.Root, d.radius, d.lock, d, entity, hold) end
		return
	end
	if cue.Kind == "ShockwaveLock" then
		if d.kind == "Hurl" then hurl(cue.Source, d, entity) end
		return
	end
	local color = COLORS[tostring(d.element)] or Color3.fromRGB(220, 35, 52)
	-- A ring says the danger is a circle around this point. A foe's weapon swing covers an arc, a lane is a strip and a thrown
	-- wave lands away from the thrower, so none of them gets a ring; a swing that sweeps the full circle does. A barrage's shots follow
	-- their target and only they strike (BossHazards.step): no ground is safe or unsafe, and no front runs out.
	local shaped = d.kind == "Barrage" or d.kind == "WeaponThrust" or d.kind == "LaneWave" or d.kind == "ThrownWave"
		or (d.kind == "WeaponCut" and (tonumber(d.arc) or 0) < 360)
	-- The new warnings (off until Workspace.AsuraNewWarnings): in the ground, over what the server will strike.
	local groundModule = if d.kind and not shaped and script.Parent.FindFirstChild then script.Parent:FindFirstChild("GroundWarning") else nil
	local ground = if groundModule and groundModule:IsA("ModuleScript") then require(groundModule) :: any else nil
	local function own(part: Part) trackArea(part, cue.Source) end
	-- A flat filled shape (a Twin's lane, the disc a landing leaves burning) is torn ground too with Workspace.AsuraTornFills, off until it is filmed
	-- and rated; the rings wait for AsuraNewWarnings.
	local filled = if cue.Kind == "Telegraph" then (d.kind == "ShieldCharge" or d.kind == "PerilousThrust") and type(d.ox) == "number" and type(d.oz) == "number"
		else cue.Kind == "BossHazard" and (d.kind == "Gravity" or d.kind == "Ritual" or (d.kind == "Leap" and d.element == "Frost"))
	if ground and not ground.on(if entity and entity.Model then entity.Model:GetAttribute("AsuraEncounter") else nil, if entity and entity.Model then entity.Model:GetAttribute("AsuraBossPhase") else nil) and not (filled and workspace:GetAttribute("AsuraTornFills") == true) then ground = nil end
	if ground and cue.Kind == "Telegraph" and ground.warn(cue, origin, entity, own) then return end
	if cue.Kind == "Telegraph" and d.kind and not shaped then
		-- Count down to the server's impact instant. Timing (impact - send time) from arrival closes late by the
		-- cue's network delay. CombatHud and FighterAnimations use the same rule (TIMING_CONTRACT: telegraph
		-- countdowns end at the server impact time).
		local now = workspace:GetServerTimeNow()
		local duration = math.max(0.1, (tonumber(d.impact) or now + 1) - now)
		local around = if type(d.cx) == "number" and type(d.cz) == "number" then Vector3.new(d.cx, origin.Y, d.cz) else nil
		local twins = TWINS[tostring(d.move)] and type(d.ox) == "number" and type(d.oz) == "number"
		if d.kind == "Pattern" and type(d.parts) == "table" then -- every spot and lane warned from the cast to its own burst (BossHazards.partsCue)
			for _, part in d.parts do
				local at, left = Vector3.new(tonumber(part.x) or origin.X, origin.Y, tonumber(part.z) or origin.Z), math.max(0.1, (tonumber(part.t) or now) - now)
				if part.lane and tonumber(part.dx) and tonumber(part.length) then
					trackArea(lane(at, at + Vector3.new(part.dx, 0, part.dz) * (part.length / 3), color, left + part.length / (tonumber(part.speed) or 36)), cue.Source)
				else boundary(at, tonumber(part.r) or 4, left, color) end
			end
		elseif d.kind == "Breath" and type(d.ox) == "number" then lane(Vector3.new(d.ox, origin.Y + 0.4, d.oz), origin, color, duration)
		-- Lightning Spear strikes the same segment a charge does, so it draws the same lane (expansion R-01).
		elseif twins and (d.kind == "ShieldCharge" or d.kind == "PerilousThrust") then
			trackArea(chargeLane(Vector3.new(d.ox, origin.Y, d.oz), origin, color, duration), cue.Source)
		elseif d.kind == "Shockwave" and type(d.ox) == "number" and tonumber(d.radius) then
			-- A wave leaves from where its boss stands and runs its full radius (BossHazards measures from the boss), so its
			-- warning is centred there too: a full-radius boundary round the target would mark the wrong ground (11 Dec).
			boundary(Vector3.new(d.ox, origin.Y, d.oz), tonumber(d.radius) :: number, duration, color,
				if twins then "TwinsWave" else nil, tonumber(d.height) or HEIGHTS[tostring(d.move)] or 6)
		-- The warning draws the true hit radius (orchestrator, 8 Dec): Blood Wave's 90 and World Tremor's 240 warn at full
		-- size. Still 32 segments, each growing to a 32nd of the circumference, so a wide ring costs no more parts.
		-- A sweep, a cut or a grab is measured from his own feet (cx, cz), so it is marked there; a wave without its origin keeps the old mark.
		else boundary(around or origin, tonumber(d.radius) or 15, duration, color, nil, if d.kind == "Shockwave" then HEIGHTS[tostring(d.move)] or 6 else nil,
			tonumber(d.yaw), tonumber(d.arc)) end
		if d.finale then -- a phase's Once move: its warning turns white FINALE_FLASH before contact, the moment to dodge through
			local center = if d.kind == "Shockwave" and type(d.ox) == "number" then Vector3.new(d.ox, origin.Y, d.oz) else around or origin
			local pending: thread
			pending = task.delay(math.max(0, duration - FINALE_FLASH), function()
				pendingWaves[pending] = nil
				drawing = cue.Source
				boundary(center, tonumber(d.radius) or 15, math.min(FINALE_FLASH, duration), Color3.new(1, 1, 1), nil, nil, tonumber(d.yaw), tonumber(d.arc))
			end)
			pendingWaves[pending] = cue.Source
		end
	elseif cue.Kind == "BossHazard" and d.kind ~= "Pattern" and d.kind ~= "Barrage" then -- a Pattern's parts were drawn from its Telegraph
		local radius, speed = tonumber(d.radius) or 30, tonumber(d.speed) or 36
		if d.kind == "Breath" then trackArea(lane(origin, Vector3.new(d.ax, origin.Y, d.az), color, tonumber(d.duration) or 3), cue.Source)
		elseif d.kind == "Gravity" or d.kind == "Ritual" or (d.kind == "Leap" and d.element == "Frost") then
			local center = if d.kind == "Gravity" then Vector3.new(d.ax, 0.4, d.az) else origin
			local life = tonumber(d.duration) or 3
			if ground then ground.hold(center, radius, life, d.element, own); return end
			local p = spark(center, color:Lerp(Color3.new(), AREA_DIM), Vector3.new(0.4, radius * 2, radius * 2), life + 0.05)
			p.Shape, p.CFrame, p.Transparency = Enum.PartType.Cylinder, CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), 1
			local ramp = math.min(AREA_RAMP, life / 2)
			Tween:Create(p, TweenInfo.new(ramp, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ Transparency = 1 - Comfort.flash(AREA_GLOW) }):Play()
			-- the fade-out is a delayed tween on another property, so no queued job outlives a cancel (test_boss_hazard_cancel)
			Tween:Create(p, TweenInfo.new(ramp, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, life - ramp),
				{ LocalTransparencyModifier = 1 }):Play()
			trackArea(p, cue.Source)
		else
			-- Each front leaves at the server's start + i * interval (BossHazards), so the drawn front sits on the
			-- hit band. A front already under way when the cue arrives starts part of the way out.
			local name = if TWINS[tostring(d.move)] then "TwinsWave" else nil
			local height = if d.kind == "Shockwave" then tonumber(d.height) or HEIGHTS[tostring(d.move)] or 6 else nil
			local life = radius / speed
			local start = tonumber(d.start) or workspace:GetServerTimeNow()
			for i = 0, (tonumber(d.repeats) or 1) - 1 do
				if ground then
					local front = ground.wave(origin, radius, speed, start + i * (tonumber(d.interval) or 1), d.element, height or 6, own)
					if name and front then front.Name = name end
					continue
				end
				local wait = start + i * (tonumber(d.interval) or 1) - workspace:GetServerTimeNow()
				if wait >= 0 then
					local pending: thread
					pending = task.delay(wait, function()
						pendingWaves[pending] = nil
						drawing = cue.Source
						ring(origin, radius, life, color, name, nil, height)
					end)
					pendingWaves[pending] = cue.Source
				elseif -wait < life then
					ring(origin, radius, life + wait, color, name, -wait / life, height)
				end
			end
		end
	elseif cue.Kind == "BossProjectile" then
		local p = spark(origin, Color3.fromRGB(150, 110, 245), Vector3.new(0.6, 0.6, 4), 0.08)
		p.Transparency = 0.05
	elseif cue.Kind == "BossPhase" then
		-- At the reveal, not the start (orchestrator, 20 Dec): Hester's red ball grew from her root over the gather and cut
		-- through her body. Now a shell that starts on the sphere round her bounds and grows away from her, eased in and out.
		local model = entity and entity.Model
		if not model then return end
		local pending: thread
		pending = task.delay(math.max(0, cue.Time + (tonumber(d.reveal) or 0) - workspace:GetServerTimeNow()), function()
			pendingWaves[pending] = nil
			if not model.Parent then return end
			local box, size = model:GetBoundingBox() -- measured at the reveal, so it is the new form's bounds
			local reach = size.Magnitude -- the box's circumscribed sphere: no point of the body lies outside it
			local warnings = if script.Parent.FindFirstChild then script.Parent:FindFirstChild("GroundWarning") else nil
			local looks = if script.Parent.FindFirstChild then script.Parent:FindFirstChild("HitLooks") else nil
			if looks then (require(looks) :: any).frames("Great", box.Position, Vector3.yAxis, model) end -- the join: his new shape stands there when it ends
			local hers = warnings ~= nil and model:GetAttribute("AsuraEncounter") == "SovereignWu" and (require(warnings) :: any).on("SovereignWu") -- her new warnings bring her own colours to her change too
			if hers or workspace:GetAttribute("AsuraNewHitLooks") == true then
				require(script.Parent.HitLooks).turning(workspace, box.Position - Vector3.yAxis * size.Y * 0.5, math.max(size.X, size.Z) * 0.9, if hers then require(script.Parent.SpellFx).ECLIPSE.Violet else color)
				return
			end
			local p = spark(box.Position, color, Vector3.one * reach, 1.2)
			p.Shape, p.Transparency = Enum.PartType.Ball, 1
			Tween:Create(p, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * reach * 1.6 }):Play()
			Tween:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Transparency = 1 - Comfort.flash(0.4) }):Play()
			Tween:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, 0.35), { LocalTransparencyModifier = 1 }):Play()
		end)
		pendingWaves[pending] = cue.Source
	elseif cue.Kind == "BossTeleport" then -- BossEnrage is the Twins' alone, and TwinOath draws it
		-- One brief translucent bloom sized to the actor; the phase reads on the body (CostumeKit) and
		-- the perilous ring and warning stay visible through it (it used to fill 35 studs for 1.4 s).
		local span = if entity and entity.Model then math.clamp(entity.Model:GetExtentsSize().Y, 6, 24) else 8
		local hitModule = if script.Parent.FindFirstChild then script.Parent:FindFirstChild("HitLooks") else nil
		local hits = if hitModule then require(hitModule) :: any else nil
		if hits and hits.on() then -- smoke torn off him where he left and where he lands
			if entity and entity.Root and (entity.Root.Position - origin).Magnitude > 3 then hits.vanish(workspace.CurrentCamera, entity.Root.Position, span, COLORS.Void) end
			hits.vanish(workspace.CurrentCamera, origin, span, COLORS.Void)
			return
		end
		color = COLORS.Void -- the bloom marks the server's destination; a shade fades where the boss stood
		local departure = if entity and entity.Root and (entity.Root.Position - origin).Magnitude > 3 then entity.Root.Position else nil
		if departure then
			local shade = spark(departure, color, Vector3.new(2.4, span, 2.4), 0.6)
			shade.Transparency = 0.55
			Tween:Create(shade, TweenInfo.new(0.5), { Transparency = 1, Size = Vector3.new(0.4, span * 1.2, 0.4) }):Play()
		end
		local p = spark(origin, color, Vector3.one * 2, 0.9)
		p.Shape, p.Transparency = Enum.PartType.Ball, 1 - Comfort.flash(0.4) -- reduced flashes: fainter, still marked
		Tween:Create(p, TweenInfo.new(0.8), { Size = Vector3.one * span * 1.6, Transparency = 1 }):Play()
	end
end
return Effects
