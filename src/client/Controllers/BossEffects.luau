--!strict
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local WorldState = require(script.Parent.WorldStateController)
local Comfort = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.EffectsPreference) :: any
-- An offline suite may load this controller without the catalog (test_boss_hazard_cancel); then no move is the Twins'.
local Catalog = (require(game:GetService("ReplicatedStorage").AsurasPath.Shared.BossAttackCatalog) :: any) or {}
local Effects = {}
-- Each move's hit-band height (BossHazards: a wave hits a player at most Height above the floor), for the jump cue.
local HEIGHTS: { [string]: number } = {}
for _, list in Catalog do
	if type(list) ~= "table" then continue end
	for _, attack in list do
		if type(attack) == "table" and attack.Id and attack.Height then HEIGHTS[attack.Id] = attack.Height end
	end
end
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
local phaseCovers: { [Model]: { Shell: Part, Offset: CFrame, Size: Vector3 } } = {}
local COLORS: { [string]: Color3 } = { ["Lightning+Iron"] = Color3.fromRGB(235, 197, 95), Frost = Color3.fromRGB(115, 220, 255), Thunder = Color3.fromRGB(100, 170, 255),
	Lightning = Color3.fromRGB(220, 205, 90), Void = Color3.fromRGB(138, 65, 215), Iron = Color3.fromRGB(165, 145, 95), Blood = Color3.fromRGB(210, 24, 46),
	-- The Titan's ember and molten orange (VFX standard, Ember and Bronze); without them his warnings fell back to red.
	Earth = Color3.fromRGB(209, 138, 86), Magma = Color3.fromRGB(255, 176, 102) }
-- A held hazard area (Ritual, Gravity, a frost Leap) is a dim ground glow, never a screen flash: its colour darkened by
-- AREA_DIM, at most AREA_GLOW opaque so the screen's luminance rises 0.05 at most (EffectsPreference.LuminanceCap), eased
-- in and out over AREA_RAMP (MoodMinRamp). Cairn's MagmaWake disc stepped the whole frame from 64 to 127 luma (11 Dec).
local AREA_GLOW, AREA_RAMP, AREA_DIM = 0.2, 0.4, 0.35
local function spark(position: Vector3, color: Color3, size: Vector3, duration: number): Part
	local p = Instance.new("Part")
	-- No shadows: a ColossalHammer warning plus its wave is up to 64 moving, resizing parts (Twins-lag audit, 10 Dec).
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Size, p.Position, p.Transparency = Enum.Material.Neon, color, size, position, 0.25
	p.Parent = workspace.CurrentCamera
	Debris:AddItem(p, duration)
	return p
end
-- A travelling wave front: 32 bars leaving `origin` and running out to `radius` over `duration`. `from` (0..1) starts it
-- part of the way out, for a wave whose cue arrived after it began. With `height` a second thin line runs at the hit band's
-- top, so the wave reads as something a jump clears. Not a standing wall: in Studio (11 Dec) full-height bars read as flat
-- neon slabs and lifted screen luminance 0.09-0.23 as they passed the camera, past the 0.05 cap.
-- shortcut: the top line still crosses a camera standing inside the hit band (peak +0.076 screen luminance, under the 1/3 s
-- rise cap); fade it near the camera when each boss's effect is redone.
local function ring(origin: Vector3, radius: number, duration: number, color: Color3, name: string?, from: number?, height: number?)
	local start = math.clamp(from or 0, 0, 1) * radius
	for _, level in { 0, height } :: { number } do
		local up = Vector3.new(0, level, 0)
		for i = 1, 32 do
			local angle = i * math.pi * 2 / 32
			local p = spark(origin + up + Vector3.new(math.cos(angle) * start, 0, math.sin(angle) * start), color, Vector3.new(1, 0.4, 1), duration + 0.2)
			if name and level == 0 then p.Name = name end
			p.CFrame *= CFrame.Angles(0, -angle, 0)
			Tween:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Position = origin + up + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius),
				Size = Vector3.new(1, 0.4, radius * math.pi / 16), Transparency = 0.8 }):Play()
		end
	end
end
-- The warning (orchestrator, 11 Dec): the true hit radius from the first frame, fading in over the first RING_RAMP of
-- the windup through Comfort.flash and held through the impact; never a ring growing out from the target, which read as
-- the wave leaving early. A wave a jump clears adds a faint line at the top of its hit band over the floor line.
local RING_RAMP = 0.4
local function boundary(origin: Vector3, radius: number, duration: number, color: Color3, name: string?, height: number?)
	local length, ramp = radius * math.pi / 16, math.min(RING_RAMP, duration / 2)
	local ease = TweenInfo.new(ramp, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for i = 1, 32 do
		local angle = i * math.pi * 2 / 32
		local at = origin + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		for _, line in { { 0, 0.4, 0.7 }, if height then { height, 0.25, 0.35 } else nil } :: { { number } } do
			local p = spark(at + Vector3.new(0, line[1], 0), color, Vector3.new(1, line[2], length), duration + 0.2)
			if name and line[1] == 0 then p.Name = name end -- the floor line carries the tag (the Play probe counts it)
			p.CFrame *= CFrame.Angles(0, -angle, 0)
			p.Transparency = 1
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
	-- The fill goes with the lane on a reset or defeat. The server sends no cancel for a charge, so a staggered Twin's
	-- lane stays up until its impact time, as the old ring did.
	fill.Parent = p
	Tween:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = p.CFrame, Size = Vector3.new(CHARGE_REACH * 2, 0.5, length) }):Play()
	return p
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
	for part, owner in hazardAreas do
		if source == nil or owner == source then
			hazardAreas[part] = nil
			part:Destroy()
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
		if d.boss == "VenerableBaize" then return end
	end
	local entity = state:Get(cue.Source)
	local origin = if type(d.x) == "number" then Vector3.new(d.x, tonumber(d.y) or 0.5, tonumber(d.z) or 0) elseif entity and entity.Root then entity.Root.Position else Vector3.zero
	-- The Azure Wyrm's moves (every Wyrm cue names its stage) draw azure-white in WyrmEffects: marks, strikes, the breath sweep, the vanish.
	local wyrmCue = d.stage ~= nil and (cue.Kind == "Telegraph" or cue.Kind == "BossHazard" or cue.Kind == "BossTeleport")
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
	local color = COLORS[tostring(d.element)] or Color3.fromRGB(220, 35, 52)
	-- A ring says the danger is a circle around this point. A foe's weapon swing covers an arc, a lane is a strip and a thrown
	-- wave lands away from the thrower, so none of them gets a ring; a swing that sweeps the full circle does.
	local shaped = d.kind == "WeaponThrust" or d.kind == "LaneWave" or d.kind == "ThrownWave"
		or (d.kind == "WeaponCut" and (tonumber(d.arc) or 0) < 360)
	if cue.Kind == "Telegraph" and d.kind and not shaped then
		-- Count down to the server's impact instant. Timing (impact - send time) from arrival closes late by the
		-- cue's network delay. CombatHud and FighterAnimations use the same rule (TIMING_CONTRACT: telegraph
		-- countdowns end at the server impact time).
		local now = workspace:GetServerTimeNow()
		local duration = math.max(0.1, (tonumber(d.impact) or now + 1) - now)
		local twins = TWINS[tostring(d.move)] and type(d.ox) == "number" and type(d.oz) == "number"
		if d.kind == "Breath" and type(d.ox) == "number" then lane(Vector3.new(d.ox, origin.Y + 0.4, d.oz), origin, color, duration)
		-- Lightning Spear strikes the same segment a charge does, so it draws the same lane (expansion R-01).
		elseif twins and (d.kind == "ShieldCharge" or d.kind == "PerilousThrust") then
			trackArea(chargeLane(Vector3.new(d.ox, origin.Y, d.oz), origin, color, duration), cue.Source)
		elseif d.kind == "Shockwave" and type(d.ox) == "number" and tonumber(d.radius) then
			-- A wave leaves from where its boss stands and runs its full radius (BossHazards measures from the boss), so its
			-- warning is centred there too: a full-radius boundary round the target would mark the wrong ground (11 Dec).
			boundary(Vector3.new(d.ox, origin.Y, d.oz), tonumber(d.radius) :: number, duration, color,
				if twins then "TwinsWave" else nil, HEIGHTS[tostring(d.move)] or 6)
		-- The warning draws the true hit radius (orchestrator, 8 Dec): Blood Wave's 90 and World Tremor's 240 warn at full
		-- size. Still 32 segments, each growing to a 32nd of the circumference, so a wide ring costs no more parts.
		else boundary(origin, tonumber(d.radius) or 15, duration, color, nil, if d.kind == "Shockwave" then HEIGHTS[tostring(d.move)] or 6 else nil) end
	elseif cue.Kind == "BossHazard" then
		local radius, speed = tonumber(d.radius) or 30, tonumber(d.speed) or 36
		if d.kind == "Breath" then trackArea(lane(origin, Vector3.new(d.ax, origin.Y, d.az), color, tonumber(d.duration) or 3), cue.Source)
		elseif d.kind == "Gravity" or d.kind == "Ritual" or (d.kind == "Leap" and d.element == "Frost") then
			local center = if d.kind == "Gravity" then Vector3.new(d.ax, 0.4, d.az) else origin
			local life = tonumber(d.duration) or 3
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
			local height = if d.kind == "Shockwave" then HEIGHTS[tostring(d.move)] or 6 else nil
			local life = radius / speed
			local start = tonumber(d.start) or workspace:GetServerTimeNow()
			for i = 0, (tonumber(d.repeats) or 1) - 1 do
				local wait = start + i * (tonumber(d.interval) or 1) - workspace:GetServerTimeNow()
				if wait >= 0 then
					local pending: thread
					pending = task.delay(wait, function()
						pendingWaves[pending] = nil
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
	elseif cue.Kind == "BossPhase" or cue.Kind == "BossEnrage" or cue.Kind == "BossTeleport" then
		-- One brief translucent bloom sized to the actor; the phase reads on the body (CostumeKit) and
		-- the perilous ring and warning stay visible through it (it used to fill 35 studs for 1.4 s).
		local span = if entity and entity.Model then math.clamp(entity.Model:GetExtentsSize().Y, 6, 24) else 8
		if cue.Kind == "BossTeleport" then
			color = COLORS.Void -- the bloom marks the server's destination; a shade fades where the boss stood
			local departure = if entity and entity.Root and (entity.Root.Position - origin).Magnitude > 3 then entity.Root.Position else nil
			if departure then
				local shade = spark(departure, color, Vector3.new(2.4, span, 2.4), 0.6)
				shade.Transparency = 0.55
				Tween:Create(shade, TweenInfo.new(0.5), { Transparency = 1, Size = Vector3.new(0.4, span * 1.2, 0.4) }):Play()
			end
		end
		local p = spark(origin, color, Vector3.one * 2, 0.9)
		p.Shape, p.Transparency = Enum.PartType.Ball, 1 - Comfort.flash(0.4) -- reduced flashes: fainter, still marked
		Tween:Create(p, TweenInfo.new(0.8), { Size = Vector3.one * span * 1.6, Transparency = 1 }):Play()
	end
end
return Effects
