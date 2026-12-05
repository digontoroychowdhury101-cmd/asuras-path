--!strict
-- Pure camera drift, parallax, travelling wind field and single-BulkMoveTo render loop
-- for the real-time title screen. Services are fetched inside start() only.

local TitleScene = require(script.Parent.TitleScene)

local TitleMotion = {}

TitleMotion.Limits = table.freeze({
	Lateral = 4,
	Push = 2,
	Yaw = math.rad(2),
	Bob = 0.08,
	Roll = math.rad(0.3),
	Parallax = 1.5,
	ParallaxYaw = math.rad(1.5),
	GustSpeed = 14,
	MaxSway = 0.6,
})

local TAU = math.pi * 2
local STEP_NAME = "AsuraTitle"
local PARALLAX_RATE = 5
local REDUCED_DRIFT_SCALE = 0.2
local WIND_DIR_X = TitleScene.WIND_DIR_X
local WIND_DIR_Z = TitleScene.WIND_DIR_Z
local GUST_WAVELENGTH = 90
local REDUCED_SWAY_SCALE = 0.3
local MAX_TWIST = 0.07
local RIBBON_FLAP = 9 -- rad/s: the ribbon's tail cracks about 1.4 times a second, its ripples faster
local STICK_DEADZONE = 0.12
local MOUSE_IDLE_SECONDS = 0.25

-- Pure offset CFrame relative to Scene.Home. Incommensurate periods (23, 37, 51, 61 s) avoid visible looping.
function TitleMotion.pose(t: number, mouse: Vector2, reduced: boolean?): CFrame
	local limits = TitleMotion.Limits
	local driftScale = if reduced then REDUCED_DRIFT_SCALE else 1

	local mx = math.clamp(mouse.X, -1, 1)
	local my = math.clamp(mouse.Y, -1, 1)
	local mLen = math.sqrt(mx * mx + my * my)
	if mLen > 1 then
		mx /= mLen
		my /= mLen
	end

	local waveX = 0.55 * math.sin(TAU * t / 23)
		+ 0.30 * math.sin(TAU * t / 37 + 1.1)
		+ 0.15 * math.sin(TAU * t / 61 + 2.4)
	local waveZ = 0.50 * math.sin(TAU * t / 37 + 0.7)
		+ 0.35 * math.sin(TAU * t / 51 + 1.9)
		+ 0.15 * math.sin(TAU * t / 23 + 3.1)
	local waveYaw = 0.50 * math.sin(TAU * t / 51 + 0.4)
		+ 0.32 * math.sin(TAU * t / 23 + 2.2)
		+ 0.18 * math.sin(TAU * t / 61 + 4.0)
	local waveBob = math.sin(TAU * t / 5)
	local waveRoll = 0.60 * math.sin(TAU * t / 61 + 0.9)
		+ 0.40 * math.sin(TAU * t / 37 + 2.7)

	local offsetX = waveX * limits.Lateral * driftScale + mx * limits.Parallax
	local offsetY = waveBob * limits.Bob * driftScale - my * limits.Parallax
	local offsetZ = waveZ * limits.Push * driftScale

	-- YXZ order keeps yaw and pitch decoupled from roll so reduced motion holds roll at exactly zero.
	local pitch = -my * limits.ParallaxYaw
	local yaw = waveYaw * limits.Yaw * driftScale - mx * limits.ParallaxYaw
	local roll = if reduced then 0 else waveRoll * limits.Roll

	return CFrame.new(offsetX, offsetY, offsetZ) * CFrame.fromEulerAnglesYXZ(pitch, yaw, roll)
end

-- A strong, constant wind along (0.8, 0.6) in XZ (creator, 5 Dec: "flowers are always swaying violently"). A steady
-- push leans everything downwind; gust fronts travel across the field at GustSpeed studs/s and a slow gust envelope
-- swells and eases the whole field; each clump flutters at its own rate, set by where it stands, so neighbours never
-- move in lockstep. Bounded by MaxSway.
function TitleMotion.wind(t: number, x: number, z: number): number
	local limits = TitleMotion.Limits
	local phase = (x * WIND_DIR_X + z * WIND_DIR_Z - limits.GustSpeed * t) / GUST_WAVELENGTH
	local theta = phase * TAU
	local gust = 0.82 + 0.18 * math.sin(TAU * t / 7.3) + 0.1 * math.sin(TAU * t / 2.9 + 1.3)
	local swell = 0.3 * math.sin(theta) + 0.1 * math.sin(theta * 2.13 + 0.9)
	local seed = x * 0.37 + z * 0.53
	local rate = 4.2 + 1.8 * math.sin(seed * 1.7)
	local flutter = 0.32 * math.sin(t * rate + seed) + 0.08 * math.sin(t * rate * 2.3 + seed * 2.1)
	return math.clamp((0.28 + swell + flutter) * gust * limits.MaxSway, -limits.MaxSway, limits.MaxSway)
end

function TitleMotion.start(scene: TitleScene.Scene, camera: Camera): () -> ()
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")

	-- The loading screen starts this before ReplicatedStorage has replicated, so the reduced-motion
	-- preference is looked up lazily and treated as off until it exists.
	local Effects: any = nil
	local function reducedMotion(): boolean
		if not Effects then
			local root = ReplicatedStorage:FindFirstChild("AsurasPath")
			local shared = root and root:FindFirstChild("Shared")
			local module = shared and shared:FindFirstChild("EffectsPreference")
			if not module then return false end
			local ok, loaded = pcall(require, module :: ModuleScript)
			if not ok then return false end
			Effects = loaded
		end
		return Effects.reducedMotion()
	end

	local previousCameraType = camera.CameraType
	local previousFieldOfView = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 70 -- the scene is framed for 70 degrees: torii on the right third at 16:9

	local count = #scene.Grass
	local parts: { BasePart } = table.create(count) :: { BasePart }
	local restCFrames: { CFrame } = table.create(count, CFrame.identity)
	local swayWeights: { number } = table.create(count, 0)
	local pivotCFrames: { CFrame } = table.create(count, CFrame.identity)
	local localRestCFrames: { CFrame } = table.create(count, CFrame.identity)
	local baseX: { number } = table.create(count, 0)
	local baseZ: { number } = table.create(count, 0)
	local twistSeed: { number } = table.create(count, 0)
	local outCFrames: { CFrame } = table.create(count, CFrame.identity)

	-- Precompute each blade's ground pivot B and rest-in-pivot frame once so step allocates no tables.
	for i = 1, count do
		local part = scene.Grass[i]
		local restCf = scene.Rest[i]
		local halfLength = part.Size.Y * 0.5
		local basePoint = restCf.Position - restCf.UpVector * halfLength
		parts[i] = part
		restCFrames[i] = restCf
		swayWeights[i] = scene.Sway[i]
		pivotCFrames[i] = CFrame.new(basePoint)
		localRestCFrames[i] = CFrame.new(-basePoint) * restCf
		baseX[i] = basePoint.X
		baseZ[i] = basePoint.Z
		twistSeed[i] = basePoint.X * 0.61 + basePoint.Z * 0.29
		outCFrames[i] = restCf
	end

	local ribbons = scene.Ribbons or {}

	local elapsed = 0
	local smoothX = 0
	local smoothY = 0
	local lastMouseLoc: Vector2? = nil
	local mouseIdle = MOUSE_IDLE_SECONDS
	local targetX = 0
	local targetY = 0

	local function readGamepadStick(): (boolean, number, number)
		local state = UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
		if state then
			for _, input in state do
				if input.KeyCode == Enum.KeyCode.Thumbstick2 then
					local pos = input.Position
					local mag = math.sqrt(pos.X * pos.X + pos.Y * pos.Y)
					if mag > STICK_DEADZONE then
						return true, math.clamp(pos.X, -1, 1), math.clamp(-pos.Y, -1, 1)
					end
					break
				end
			end
		end
		return false, 0, 0
	end

	local function sampleInput(dt: number)
		local lastInput = UserInputService:GetLastInputType()
		if lastInput == Enum.UserInputType.Touch then
			targetX, targetY = 0, 0
			return
		end

		local vp = camera.ViewportSize
		local mouseActive = false
		if UserInputService.MouseEnabled and vp.X > 0 and vp.Y > 0 then
			local loc = UserInputService:GetMouseLocation()
			if lastMouseLoc == nil or (loc - lastMouseLoc).Magnitude > 0.5 then
				lastMouseLoc = loc
				mouseIdle = 0
				mouseActive = true
				targetX = math.clamp((loc.X / vp.X) * 2 - 1, -1, 1)
				targetY = math.clamp((loc.Y / vp.Y) * 2 - 1, -1, 1)
			else
				mouseIdle += dt
			end
		else
			mouseIdle += dt
		end

		if not mouseActive and mouseIdle >= MOUSE_IDLE_SECONDS then
			local hasStick, gx, gy = readGamepadStick()
			if hasStick then
				targetX, targetY = gx, gy
			elseif lastInput == Enum.UserInputType.Gamepad1 then
				targetX, targetY = 0, 0
			end
		end
	end

	local sinceRefresh = 0
	local function step(dt: number)
		local clampedDt = math.clamp(dt, 0, 0.1)
		elapsed += clampedDt
		sinceRefresh += clampedDt
		if sinceRefresh >= 1 then
			sinceRefresh = 0
			TitleScene.refresh(scene) -- reassert the field's look over late server replication
		end

		sampleInput(clampedDt)
		local alpha = 1 - math.exp(-clampedDt * PARALLAX_RATE)
		smoothX += (targetX - smoothX) * alpha
		smoothY += (targetY - smoothY) * alpha

		local reduced = reducedMotion()
		camera.CFrame = scene.Home * TitleMotion.pose(elapsed, Vector2.new(smoothX, smoothY), reduced)
		-- The engine keeps geometry and lighting detail near Focus. Left at the spawn, it culled the field at low quality.
		camera.Focus = CFrame.new(scene.Focus)

		if count > 0 then
			-- One batched move of existing cards a frame: no instances are made, and no SurfaceGui redraws.
			local swayScale = if reduced then REDUCED_SWAY_SCALE else 1
			for i = 1, count do
				local weight = swayWeights[i] * swayScale
				local lean = TitleMotion.wind(elapsed, baseX[i], baseZ[i]) * weight
				local leanX = lean * WIND_DIR_Z
				local leanZ = -lean * WIND_DIR_X
				local twist = MAX_TWIST * weight * math.sin(elapsed * 3.1 + twistSeed[i])
				outCFrames[i] = pivotCFrames[i] * CFrame.Angles(leanX, twist, leanZ) * localRestCFrames[i]
			end
			Workspace:BulkMoveTo(parts, outCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end

		-- The ribbon streams downwind as the gusts rise, sags as they ease, and its tail whips across the wind.
		local flapScale = if reduced then REDUCED_SWAY_SCALE else 1
		for _, ribbon in ribbons do
			local strength = math.clamp(TitleMotion.wind(elapsed, ribbon.WindX, ribbon.WindZ) / TitleMotion.Limits.MaxSway, 0, 1)
			local stream = 0.5 + 0.5 * strength
			local phase = elapsed * RIBBON_FLAP + ribbon.Phase
			local flap = (math.sin(phase) + 0.35 * math.sin(phase * 2.3 + 0.7)) * flapScale
			local length = ribbon.Length
			ribbon.Tip.Position = ribbon.Root
				+ ribbon.Downwind * (length * stream)
				+ ribbon.Side * (length * 0.4 * flap)
				- ribbon.Up * (length * (1 - stream) * 0.8 - length * 0.1 * math.sin(phase * 0.6) * flapScale)
			ribbon.Beam.CurveSize0 = length * 0.22 * math.sin(phase * 1.7 + 0.4) * flapScale
			ribbon.Beam.CurveSize1 = length * 0.16 * math.sin(phase * 1.7 + 2.2) * flapScale
		end
	end

	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Last.Value, step)

	local stopped = false
	return function()
		if stopped then
			return
		end
		stopped = true
		RunService:UnbindFromRenderStep(STEP_NAME)
		camera.CameraType = previousCameraType
		camera.FieldOfView = previousFieldOfView
		if count > 0 then
			Workspace:BulkMoveTo(parts, restCFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

return TitleMotion
