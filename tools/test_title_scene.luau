--!nonstrict
-- Lune regression for the real-time title screen scene and camera motion.
-- Run via emulator: python tools/lune_compat.py tools/test_title_scene.luau
-- Covers pose amplitude bounds, continuity, travelling wind bounds, reduced-motion scaling,
-- RenderStep/BulkMoveTo lifecycle, deprecated API guards, sway/instance budgets, camera post
-- effects, and exact Lighting/Atmosphere/Sky restoration on destroy.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function load(path: string, env: { [string]: any }?, source: string?): any
	local e = table.clone(env or {})
	e.Color3 = roblox.Color3
	e.Vector3 = roblox.Vector3
	e.Vector2 = roblox.Vector2
	e.UDim2 = roblox.UDim2
	e.CFrame = roblox.CFrame
	e.Enum = e.Enum or roblox.Enum
	e.Instance = e.Instance or roblox.Instance
	e.Random = e.Random or roblox.Random
	e.NumberRange = e.NumberRange or roblox.NumberRange
	e.NumberSequence = e.NumberSequence or roblox.NumberSequence
	e.NumberSequenceKeypoint = e.NumberSequenceKeypoint or roblox.NumberSequenceKeypoint
	e.ColorSequence = e.ColorSequence or roblox.ColorSequence
	e.ColorSequenceKeypoint = e.ColorSequenceKeypoint or roblox.ColorSequenceKeypoint
	-- Deferred work runs at once here, so a deferred reassert is visible to the next check.
	e.task = e.task or { defer = function(fn, ...) fn(...) end }
	return luau.load(source or fs.readFile(path), { debugName = path, environment = e })()
end

local function src(path: string): string
	return fs.readFile(path)
end

local function has(path: string, text: string): boolean
	return string.find(src(path), text, 1, true) ~= nil
end

local SCENE_PATH = "src/loading/TitleScene.luau"
local MOTION_PATH = "src/loading/TitleMotion.luau"
local stubScript = { Parent = { TitleScene = "TitleScene" } }

local function makeFakeHarness(withPreExistingLighting: boolean)
	local ws = roblox.Instance.new("Workspace")
	local camera = roblox.Instance.new("Camera")
	camera.Name = "Camera"
	camera.CameraType = roblox.Enum.CameraType.Custom
	camera.ViewportSize = roblox.Vector2.new(1920, 1080)
	camera.CFrame = roblox.CFrame.identity
	camera.Parent = ws
	ws.CurrentCamera = camera

	local bulkCalls: { { Parts: { any }, CFrames: { any }, Mode: any } } = {}
	function ws:BulkMoveTo(parts: { any }, cframes: { any }, mode: any)
		table.insert(bulkCalls, { Parts = parts, CFrames = table.clone(cframes), Mode = mode })
		for i = 1, #parts do
			parts[i].CFrame = cframes[i]
		end
	end

	local lighting = roblox.Instance.new("Lighting")
	local initialLighting = {
		ClockTime = 14.25,
		GeographicLatitude = 41.7,
		Brightness = 2.1,
		Ambient = roblox.Color3.fromRGB(70, 72, 80),
		OutdoorAmbient = roblox.Color3.fromRGB(112, 118, 128),
		ColorShift_Top = roblox.Color3.fromRGB(240, 238, 232),
		ColorShift_Bottom = roblox.Color3.fromRGB(60, 62, 68),
		ExposureCompensation = -0.15,
		FogStart = 120,
		FogEnd = 1800,
		FogColor = roblox.Color3.fromRGB(180, 190, 200),
	}
	for k, v in initialLighting do
		lighting[k] = v
	end

	local initialAtmos = nil
	local existingAtmos = nil
	local existingSky = nil
	if withPreExistingLighting then
		existingAtmos = roblox.Instance.new("Atmosphere")
		initialAtmos = {
			Density = 0.18,
			Offset = 0.05,
			Color = roblox.Color3.fromRGB(190, 205, 225),
			Decay = roblox.Color3.fromRGB(100, 110, 130),
			Glare = 0.1,
			Haze = 0.8,
		}
		for k, v in initialAtmos do
			existingAtmos[k] = v
		end
		existingAtmos.Parent = lighting

		existingSky = roblox.Instance.new("Sky")
		existingSky.Name = "WorldSky"
		existingSky.Parent = lighting
	end

	local boundSteps: { [string]: { Priority: number, Fn: (number) -> () } } = {}
	local bindNames: { string } = {}
	local unbindNames: { string } = {}
	local runService = {
		BindToRenderStep = function(_, name: string, priority: number, fn: (number) -> ())
			boundSteps[name] = { Priority = priority, Fn = fn }
			table.insert(bindNames, name)
		end,
		UnbindFromRenderStep = function(_, name: string)
			boundSteps[name] = nil
			table.insert(unbindNames, name)
		end,
	}

	local uis = {
		MouseEnabled = true,
		TouchEnabled = false,
		GamepadEnabled = true,
		_mouse = roblox.Vector2.new(960, 540),
		_lastInput = roblox.Enum.UserInputType.MouseMovement,
		_gamepad = {
			{ KeyCode = roblox.Enum.KeyCode.Thumbstick2, Position = roblox.Vector3.new(0, 0, 0) },
		},
	}
	function uis:GetMouseLocation()
		return self._mouse
	end
	function uis:GetLastInputType()
		return self._lastInput
	end
	function uis:GetGamepadState(_kind)
		return self._gamepad
	end

	local reducedFlag = false
	local effectsModule = {
		reducedMotion = function()
			return reducedFlag
		end,
	}
	local effectsToken = { __effectsModule = true }
	-- Motion looks the preference up lazily (FindFirstChild), since the loading screen starts it early.
	local function node(children: { [string]: any })
		return setmetatable(children, { __index = { FindFirstChild = function(self, name: string) return rawget(self, name) end } })
	end
	local repStorage = node({ AsurasPath = node({ Shared = node({ EffectsPreference = effectsToken }) }) })

	local services: { [string]: any } = {
		Workspace = ws,
		Lighting = lighting,
		RunService = runService,
		UserInputService = uis,
		ReplicatedStorage = repStorage,
	}
	local fakeGame = {
		GetService = function(_, name: string)
			return services[name]
		end,
	}

	return {
		game = fakeGame,
		workspace = ws,
		camera = camera,
		lighting = lighting,
		initialLighting = initialLighting,
		initialAtmos = initialAtmos,
		existingAtmos = existingAtmos,
		existingSky = existingSky,
		bulkCalls = bulkCalls,
		boundSteps = boundSteps,
		bindNames = bindNames,
		unbindNames = unbindNames,
		uis = uis,
		effectsToken = effectsToken,
		effectsModule = effectsModule,
		setReduced = function(v: boolean)
			reducedFlag = v
		end,
	}
end

local h = makeFakeHarness(true)
local loadServiceCalls = 0
local guardedGame = {
	GetService = function(_, name: string)
		loadServiceCalls += 1
		return h.game:GetService(name)
	end,
}
-- A TitleKit holding only the two relic meshes: the torii and field fall back to Parts, the relics come from the kit.
local kitHome = roblox.Instance.new("Folder")
kitHome.Name = "AsurasTitle"
local kit = roblox.Instance.new("Folder")
kit.Name = "TitleKit"
kit.Parent = kitHome
for _, spec in { { "SM_TitleRelic_Spear", roblox.Vector3.new(0.6, 12, 0.6) }, { "SM_TitleRelic_Jian", roblox.Vector3.new(1.6, 11, 0.3) } } do
	local mesh = roblox.Instance.new("MeshPart")
	mesh.Name = spec[1]
	mesh.Size = spec[2]
	mesh.CFrame = roblox.CFrame.new(0, spec[2].Y / 2 - 1, 0)
	mesh.Parent = kit
	if spec[1] == "SM_TitleRelic_Spear" then
		local knot = roblox.Instance.new("Attachment")
		knot.Name = "RibbonKnot"
		knot.Position = roblox.Vector3.new(0, 4.6, 0)
		knot.Parent = mesh
	end
end
local TitleScene = load(SCENE_PATH, { game = guardedGame, script = { Parent = kitHome } })
local TitleMotion = load(MOTION_PATH, {
	game = guardedGame,
	script = stubScript,
	require = function(target: any)
		if target == "TitleScene" then
			return TitleScene
		end
		if target == h.effectsToken then
			return h.effectsModule
		end
		error("unexpected require: " .. tostring(target))
	end,
})
check("neither module calls game:GetService at load time", loadServiceCalls == 0)

-- 12. TitleMotion.Limits bounds.
local L = TitleMotion.Limits
check("Limits table exported", type(L) == "table")
check("Limits.Lateral <= 4", L.Lateral > 0 and L.Lateral <= 4)
check("Limits.Push <= 2", L.Push > 0 and L.Push <= 2)
check("Limits.Yaw <= rad(2)", L.Yaw > 0 and L.Yaw <= math.rad(2) + 1e-9)
check("Limits.Bob == 0.08", math.abs(L.Bob - 0.08) < 1e-9)
check("Limits.Roll <= rad(0.3)", L.Roll > 0 and L.Roll <= math.rad(0.3) + 1e-9)
check("Limits.Parallax <= 1.5", L.Parallax > 0 and L.Parallax <= 1.5)
check("Limits.ParallaxYaw <= rad(1.5)", L.ParallaxYaw > 0 and L.ParallaxYaw <= math.rad(1.5) + 1e-9)
check("Limits.GustSpeed == 14", L.GustSpeed == 14)
check("Limits.MaxSway == 0.6", math.abs(L.MaxSway - 0.6) < 1e-9)

-- 1 & 4. pose() amplitude bounds over 10,000 t samples at centre and corners.
local EPS = 1e-4
local maxPosBound = L.Lateral + L.Push + L.Bob + L.Parallax + EPS
local maxYawBound = L.Yaw + L.ParallaxYaw + EPS
local maxPitchBound = L.ParallaxYaw + EPS
local maxRollBound = L.Roll + EPS
local mice = {
	roblox.Vector2.new(0, 0),
	roblox.Vector2.new(1, 1),
	roblox.Vector2.new(-1, -1),
	roblox.Vector2.new(1, -1),
}
local posePosOk, poseYawOk, posePitchOk, poseRollOk = true, true, true, true
local worstPos, worstYaw, worstPitch, worstRoll = 0, 0, 0, 0
for i = 0, 9999 do
	local t = i * 0.371 -- spans ~3710 s across all incommensurate beat periods
	for _, mouse in mice do
		local cf = TitleMotion.pose(t, mouse, false)
		local pMag = cf.Position.Magnitude
		local pitch, yaw, roll = cf:ToOrientation()
		if pMag > worstPos then worstPos = pMag end
		if math.abs(yaw) > worstYaw then worstYaw = math.abs(yaw) end
		if math.abs(pitch) > worstPitch then worstPitch = math.abs(pitch) end
		if math.abs(roll) > worstRoll then worstRoll = math.abs(roll) end
		if pMag > maxPosBound then posePosOk = false end
		if math.abs(yaw) > maxYawBound then poseYawOk = false end
		if math.abs(pitch) > maxPitchBound then posePitchOk = false end
		if math.abs(roll) > maxRollBound then poseRollOk = false end
	end
end
check("pose position stays within amplitude bound (" .. string.format("%.3f <= %.3f", worstPos, maxPosBound) .. ")", posePosOk)
check("pose yaw stays within Yaw + ParallaxYaw", poseYawOk)
check("pose pitch stays within ParallaxYaw", posePitchOk)
check("pose roll stays within Roll", poseRollOk)

-- Verify mouse parallax actually responds and stays within Parallax / ParallaxYaw.
local pZero = TitleMotion.pose(0, roblox.Vector2.new(0, 0), false)
local pRight = TitleMotion.pose(0, roblox.Vector2.new(1, 0), false)
local pShift = (pRight.Position - pZero.Position).Magnitude
check("mouse parallax shifts camera toward cursor within bound", pShift > 1.0 and pShift <= L.Parallax + EPS)

-- 2. Continuity over dt = 1/240 s.
local contPosOk, contRotOk = true, true
local worstDp, worstDr = 0, 0
local dtStep = 1 / 240
for i = 0, 1999 do
	local t = i * 0.517
	local a = TitleMotion.pose(t, roblox.Vector2.new(0.4, -0.3), false)
	local b = TitleMotion.pose(t + dtStep, roblox.Vector2.new(0.4, -0.3), false)
	local dp = (b.Position - a.Position).Magnitude
	local _, dr = (a.Rotation:Inverse() * b.Rotation):ToAxisAngle()
	if dp > worstDp then worstDp = dp end
	if dr > worstDr then worstDr = dr end
	if dp >= 0.02 then contPosOk = false end
	if dr >= 0.005 then contRotOk = false end
end
check("pose position continuity < 0.02 studs (" .. string.format("%.5f", worstDp) .. ")", contPosOk)
check("pose rotation continuity < 0.005 rad (" .. string.format("%.6f", worstDr) .. ")", contRotOk)

-- 3. wind(t, x, z) bounded by MaxSway over grid and non-constant.
local windOk = true
local windMin, windMax = math.huge, -math.huge
for ti = 0, 24 do
	local t = ti * 1.37
	for xi = -5, 5 do
		local x = xi * 28
		for zi = 0, 10 do
			local z = -zi * 26
			local w = TitleMotion.wind(t, x, z)
			if math.abs(w) > L.MaxSway + 1e-9 then
				windOk = false
			end
			if w < windMin then windMin = w end
			if w > windMax then windMax = w end
		end
	end
end
check("wind bounded by MaxSway across (t, x, z) grid", windOk)
check("wind varies smoothly across field and time", (windMax - windMin) > L.MaxSway * 0.8)
-- Strong, constant wind (creator, 5 Dec): every clump keeps swinging, and neighbours a few studs apart do not move together.
do
	local stillest, lockstep, samples = math.huge, 0, 0
	for xi = -4, 4 do
		for zi = 1, 8 do
			local x, z = xi * 23, -zi * 19
			local lo, hi = math.huge, -math.huge
			for ti = 0, 79 do
				local w = TitleMotion.wind(ti * 0.1, x, z)
				lo, hi = math.min(lo, w), math.max(hi, w)
			end
			stillest = math.min(stillest, hi - lo)
			local a, b = TitleMotion.wind(3.3, x, z), TitleMotion.wind(3.3, x + 3, z)
			samples += 1
			if math.abs(a - b) < 0.01 then lockstep += 1 end
		end
	end
	check("every point of the field swings at least 0.2 rad within 8 s (" .. string.format("%.3f", stillest) .. ")", stillest >= 0.2)
	check("neighbouring clumps are out of step", lockstep <= samples * 0.2)
end

-- 5. Reduced motion: drift <= 0.25 of full, roll == 0, parallax preserved.
local fullPosMax, redPosMax = 0, 0
local fullYawMax, redYawMax = 0, 0
local redRollMax = 0
local zeroMouse = roblox.Vector2.new(0, 0)
for i = 0, 1999 do
	local t = i * 0.43
	local cfFull = TitleMotion.pose(t, zeroMouse, false)
	local cfRed = TitleMotion.pose(t, zeroMouse, true)
	local _, yFull = cfFull:ToOrientation()
	local _, yRed, rRed = cfRed:ToOrientation()
	if cfFull.Position.Magnitude > fullPosMax then fullPosMax = cfFull.Position.Magnitude end
	if cfRed.Position.Magnitude > redPosMax then redPosMax = cfRed.Position.Magnitude end
	if math.abs(yFull) > fullYawMax then fullYawMax = math.abs(yFull) end
	if math.abs(yRed) > redYawMax then redYawMax = math.abs(yRed) end
	if math.abs(rRed) > redRollMax then redRollMax = math.abs(rRed) end
	local _, _, rRedCorner = TitleMotion.pose(t, roblox.Vector2.new(1, 1), true):ToOrientation()
	if math.abs(rRedCorner) > redRollMax then redRollMax = math.abs(rRedCorner) end
end
check("reduced motion position drift <= 0.25 of full", fullPosMax > 1 and redPosMax <= fullPosMax * 0.25 + 1e-6)
check("reduced motion yaw drift <= 0.25 of full", fullYawMax > 0.01 and redYawMax <= fullYawMax * 0.25 + 1e-6)
check("reduced motion roll is strictly 0", redRollMax < 1e-9)
local redParallax = (TitleMotion.pose(0, roblox.Vector2.new(1, 0), true).Position - TitleMotion.pose(0, zeroMouse, true).Position).Magnitude
check("reduced motion keeps mouse parallax active", math.abs(redParallax - L.Parallax) < 1e-6)

-- 8 & 9. TitleScene.build() budget, framing, camera post effects, and instance count.
check("TitleScene.SWAY_BUDGET exported and <= 900", type(TitleScene.SWAY_BUDGET) == "number" and TitleScene.SWAY_BUDGET <= 900)
local scene = TitleScene.build()
check("scene.Root parented to Workspace", scene.Root.Parent == h.workspace)
check("scene.Grass populated and within SWAY_BUDGET", #scene.Grass > 0 and #scene.Grass <= TitleScene.SWAY_BUDGET)
do
	local cards, painted = 0, 0
	for _, part in scene.Grass do
		if part.Name == "PampasCard" then
			cards += 1
			local label = part:FindFirstChild("Clump") and part.Clump:FindFirstChildOfClass("ImageLabel")
			if part.Transparency == 1 and label and string.find(label.Image, "rbxassetid://", 1, true) then painted += 1 end
		end
	end
	check("pampas clumps are painted cards (" .. cards .. ")", cards > 100 and painted == cards)
end
check("scene.Rest and scene.Sway match Grass count", #scene.Rest == #scene.Grass and #scene.Sway == #scene.Grass)
-- Grass parts take the place's AsuraMeadow override, whose dark texture multiplies the tint. At low graphics
-- quality nothing lifts it, so the field went near-black and the wedge tufts read as black shards (PLAYCHECK.md).
do
	local tufts, groundParts, dim = 0, 0, 0
	for _, part in scene.Root:GetDescendants() do
		if part.Name == "GroundTuft" then tufts += 1 end
	end
	for _, part in scene.Root.Ground:GetChildren() do
		groundParts += 1
		if part.Color.R < 0.7 then dim += 1 end
	end
	check("no wedge ground tufts in the title field (" .. tufts .. ")", tufts == 0)
	check("ground tint is bright enough for the meadow texture", groundParts > 0 and dim == 0)
end

local totalInstances = 1 + #scene.Root:GetDescendants() + #scene.Effects
check("total instance count under 2000 (" .. tostring(totalInstances) .. ")", totalInstances < 2000)

do
	local source = src(SCENE_PATH)
	local registry = string.match(source, "local FLOWER_CARDS%s*=%s*(%b{})") or ""
	local species, fixtureIds, variants = {}, {}, 0
	-- Leave one variant unassigned in the fixture so the build has to skip a placeholder beside live IDs.
	local fixture = string.gsub(registry, '{ Species = "([^"]+)", Id = "rbxassetid://%d+" }', function(name)
		variants += 1
		species[name] = true
		local id = "rbxassetid://" .. (if variants == 1 then 0 else 910000 + variants)
		if variants > 1 then
			fixtureIds[id] = name
		end
		return string.format('{ Species = "%s", Id = "%s" }', name, id)
	end)
	local distinctSpecies = 0
	for _ in species do distinctSpecies += 1 end
	check("FLOWER_CARDS has at least five distinct species", distinctSpecies >= 5)

	local function inspectFlowers(built)
		local count, wedges, unassigned = 0, 0, 0
		local unlit, knownImages = true, true
		local present = {}
		for _, part in built.Root:GetDescendants() do
			if part:IsA("WedgePart") then wedges += 1 end
			if part.Name == "FlowerCard" then
				local surface = part:FindFirstChildOfClass("SurfaceGui")
				unlit = unlit and surface ~= nil and surface.LightInfluence == 0
				local images = 0
				for _, image in (if surface then surface:GetChildren() else {}) do
					if image:IsA("ImageLabel") then
						images += 1
						count += 1
						local name = fixtureIds[image.Image]
						knownImages = knownImages and name ~= nil
						if name then present[name] = true end
						if image.Image == "rbxassetid://0" then unassigned += 1 end
					end
				end
				knownImages = knownImages and images >= 1 and images <= 3
			end
		end
		local distinct = 0
		for _ in present do distinct += 1 end
		return count, wedges, unassigned, unlit, knownImages, distinct
	end

	local _, wedges, unassigned = inspectFlowers(scene)
	check("no WedgePart exists anywhere in the title scene", wedges == 0)
	check("the actual registry draws no unassigned flowers", unassigned == 0)

	local fixtureSource = if registry == "" then source else
		string.gsub(source, "local FLOWER_CARDS%s*=%s*%b{}", function()
			return "local FLOWER_CARDS = " .. fixture
		end, 1)
	local flowerHarness = makeFakeHarness(false)
	local flowerSceneModule = load(SCENE_PATH, { game = flowerHarness.game }, fixtureSource)
	local flowerScene = flowerSceneModule.build()
	local count, _, emptyIds, unlit, knownImages, distinct = inspectFlowers(flowerScene)
	check("between 550 and 900 flower clumps with assigned images (" .. count .. ")", count >= 550 and count <= 900)
	local flowerSway = 0
	for _, part in flowerScene.Grass do
		if part.Name == "FlowerCard" then flowerSway += 1 end
	end
	check("flower cards lean in the wind (" .. flowerSway .. " in Grass)", flowerSway > 150)
	local streams = 0
	for _, d in flowerScene.Root:GetDescendants() do
		if d:IsA("ParticleEmitter") and (d.Name == "WindPetals" or d.Name == "PampasFluff") then streams += 1 end
	end
	check("petals and pampas fluff ride the wind", streams == 2)
	check("without the kit meshes no relic or ribbon is drawn (no Part stand-in)",
		flowerScene.Root:FindFirstChild("Relics") == nil and #flowerScene.Ribbons == 0)
	check("all flower cards have LightInfluence 0", count > 0 and unlit)
	check("mixed registry skips the unassigned entry and draws all species",
		count > 0 and emptyIds == 0 and knownImages and distinct == distinctSpecies)
	check("sway stays within SWAY_BUDGET with flowers", #flowerScene.Grass <= flowerSceneModule.SWAY_BUDGET)
	local instances = 1 + #flowerScene.Root:GetDescendants() + #flowerScene.Effects
	check("populated scene stays under 2000 instances (" .. instances .. ")", instances < 2000)
	flowerSceneModule.destroy(flowerScene)
end

-- Rule-of-thirds check at 16:9, 70 deg vertical FOV: Focus projects near NDC +1/3.
local focusCam = scene.Home:PointToObjectSpace(scene.Focus)
local tanHalfX = math.tan(math.rad(35)) * (16 / 9)
local ndcX = focusCam.X / (-focusCam.Z * tanHalfX)
check("torii Focus framed near right rule-of-thirds (" .. string.format("%.3f", ndcX) .. ")", math.abs(ndcX - (1 / 3)) < 0.05)

-- Post effects on CurrentCamera.
local wantedEffects = {
	SunRaysEffect = false,
	DepthOfFieldEffect = false,
	BloomEffect = false,
	ColorCorrectionEffect = false,
}
local allParentedToCam = true
local bloomIntensityOk = true
for _, eff in scene.Effects do
	if eff.Parent ~= h.camera then
		allParentedToCam = false
	end
	if wantedEffects[eff.ClassName] ~= nil then
		wantedEffects[eff.ClassName] = true
	end
	if eff.ClassName == "BloomEffect" and eff.Intensity > 1.5 then
		bloomIntensityOk = false
	end
end
check("all post effects parented to CurrentCamera", allParentedToCam and #scene.Effects == 4)
for cls, found in wantedEffects do
	check("post effect created: " .. cls, found)
end
check("BloomEffect Intensity <= 1.5", bloomIntensityOk)

-- Verify Lighting modified and Sky parked while active.
local lateSky = roblox.Instance.new("Sky")
lateSky.Name = "ServerDaySky"
lateSky.Parent = h.lighting
check("a server Sky that replicates after the build is parked at once", lateSky.Parent == nil)
check("build sets twilight ClockTime (sun just above the horizon)", h.lighting.ClockTime >= 17.4 and h.lighting.ClockTime <= 18.1)
check("build parks existing Sky child", h.existingSky.Parent == nil)

-- 6. TitleMotion.start / step / stop lifecycle (live fakes).
local stop = TitleMotion.start(scene, h.camera)
check("start sets CameraType to Scriptable", h.camera.CameraType == roblox.Enum.CameraType.Scriptable)
check("BindToRenderStep uses AsuraTitle", h.bindNames[1] == "AsuraTitle" and h.boundSteps.AsuraTitle ~= nil)

local stepFn = h.boundSteps.AsuraTitle.Fn
local relics = scene.Root:FindFirstChild("Relics")
local wired = 0
for _, ribbon in scene.Ribbons do
	local head, tail = ribbon.Beams[1], ribbon.Beams[2]
	if head and tail and head.Attachment0 == ribbon.Knots[1] and head.Attachment1 == ribbon.Knots[2]
		and tail.Attachment0 == ribbon.Knots[2] and tail.Attachment1 == ribbon.Knots[3] and head.Texture == nil then
		wired += 1
	end
end
local fallen = 0
for _, child in relics:GetChildren() do
	if child.Name:sub(1, 6) == "Fallen" and child:IsA("MeshPart") then fallen += 1 end
end
check("eight fallen weapons stand in the midfield, none carrying a ribbon knot (" .. fallen .. ")",
	fallen == 8 and #relics:GetChildren() == 10)
local red = TitleScene.RIBBON_RED
check("the ribbon is a dull oxblood, not a bright red", red.R < 0.45 and red.R > red.G * 2 and red.G < 0.15)
check("the ribbons are long (" .. scene.Ribbons[1].Length .. ")", scene.Ribbons[1].Length >= 9 and scene.Ribbons[2].Length >= 7)
check("the broken spear and the rusted jian stand in the foreground, from the kit",
	relics ~= nil and relics:FindFirstChild("SM_TitleRelic_Spear") ~= nil and relics:FindFirstChild("SM_TitleRelic_Jian") ~= nil
		and relics:FindFirstChildOfClass("Part") == nil)
check("two solid red ribbons hang from the spear (" .. wired .. ")", #scene.Ribbons == 2 and wired == 2)
local ribbonStart = scene.Ribbons[1].Knots[3].Position
local relicCount = #relics:GetDescendants()
stepFn(1 / 60)
check("first step calls BulkMoveTo exactly once", #h.bulkCalls == 1 and #h.bulkCalls[1].Parts == #scene.Grass)
stepFn(1 / 60)
check("second step calls BulkMoveTo once more", #h.bulkCalls == 2)
check("step updates camera CFrame from Home", h.camera.CFrame ~= scene.Home)
-- A Scriptable camera keeps whatever Focus it had (the spawn, about 24,000 studs away). The engine
-- scales geometry and lighting detail around Focus, so at low graphics quality the field went unrendered.
check("step holds camera Focus on the torii", h.camera.Focus ~= nil and (h.camera.Focus.Position - scene.Focus).Magnitude < 0.01)

-- Touch input contributes nothing to parallax.
h.uis._lastInput = roblox.Enum.UserInputType.Touch
h.uis._mouse = roblox.Vector2.new(1920, 0)
stepFn(1 / 60)
check("touch frame still calls BulkMoveTo once", #h.bulkCalls == 3)

-- Gamepad right stick takes over when mouse is idle.
h.uis._lastInput = roblox.Enum.UserInputType.Gamepad1
h.uis._gamepad[1].Position = roblox.Vector3.new(0.8, 0.4, 0)
stepFn(0.1)
stepFn(0.1)
stepFn(0.1)
check("gamepad fallback steps without extra BulkMoveTo", #h.bulkCalls == 6)
local ribbon1 = scene.Ribbons[1]
local tip = ribbon1.Knots[3].Position
local reach = (tip - ribbon1.Knots[1].Position).Magnitude
local chain = 0
for i = 1, #ribbon1.Points - 1 do
	chain += (ribbon1.Points[i + 1] - ribbon1.Points[i]).Magnitude
end
check("the ribbon moves in the wind and stays its length (reach " .. string.format("%.2f", reach) .. ", chain "
	.. string.format("%.2f", chain) .. ")",
	(tip - ribbonStart).Magnitude > 0.05 and reach > 0.5 * ribbon1.Length and reach <= ribbon1.Length + 0.01
		and math.abs(chain - ribbon1.Length) < 0.05 * ribbon1.Length and ribbon1.Beams[1].CurveSize0 > 0)
-- In a steady strong wind the chain streams downwind; in still air it hangs.
do
	local probe = { Points = {}, Prev = {}, Rest = 1, Downwind = roblox.Vector3.new(1, 0, 0), Side = roblox.Vector3.new(0, 0, 1),
		Up = roblox.Vector3.new(0, 1, 0), Length = 8, Width = 0.3, Phase = 0, WindX = 0, WindZ = 0 }
	for i = 1, 9 do
		probe.Points[i] = roblox.Vector3.new(0, -(i - 1), 0)
		probe.Prev[i] = probe.Points[i]
	end
	for k = 1, 240 do
		TitleMotion.stepRibbon(probe, k / 60, 1 / 60, 1, 0)
	end
	local gust = probe.Points[9]
	check("a full gust streams the ribbon near flat downwind (" .. string.format("%.2f, %.2f", gust.X, gust.Y) .. ")",
		gust.X > 6 and gust.Y > -4.5)
	for k = 241, 480 do
		TitleMotion.stepRibbon(probe, k / 60, 1 / 60, 0, 1)
	end
	local lull = probe.Points[9]
	check("in a lull it sags lower but still trails downwind (" .. string.format("%.2f, %.2f", lull.X, lull.Y) .. ")",
		lull.Y < gust.Y and lull.X > 1)
end
check("the ribbon makes no instances as it moves", #relics:GetDescendants() == relicCount)

stop()
check("stop calls UnbindFromRenderStep with AsuraTitle", h.unbindNames[1] == "AsuraTitle" and h.boundSteps.AsuraTitle == nil)
check("stop restores previous CameraType", h.camera.CameraType == roblox.Enum.CameraType.Custom)
check("stop restores all grass to Rest in one BulkMoveTo", #h.bulkCalls == 7 and h.bulkCalls[7].CFrames[1] == scene.Rest[1])

-- Idempotence: second stop() does nothing.
stop()
check("stop is idempotent", #h.unbindNames == 1 and #h.bulkCalls == 7)

-- 10. destroy() restores Lighting, Atmosphere, and parked Sky exactly.
TitleScene.destroy(scene)
check("destroy removes Root from Workspace", scene.Root.Parent == nil)
check("destroy clears Effects", #scene.Effects == 0 and #h.camera:GetChildren() == 0)
local lightingRestored = true
for k, v in h.initialLighting do
	if h.lighting[k] ~= v then
		lightingRestored = false
	end
end
check("destroy restores every saved Lighting property exactly", lightingRestored)
local atmosRestored = true
for k, v in h.initialAtmos do
	if h.existingAtmos[k] ~= v then
		atmosRestored = false
	end
end
check("destroy restores pre-existing Atmosphere properties", atmosRestored and h.existingAtmos.Parent == h.lighting)
check("destroy restores parked Sky parent", h.existingSky.Parent == h.lighting)

-- Also verify fresh Atmosphere creation & removal when Lighting starts without one, and custom origin shift.
local h2 = makeFakeHarness(false)
local TitleScene2 = load(SCENE_PATH, { game = h2.game })
local customOrigin = roblox.CFrame.new(500, 120, -900)
local scene2 = TitleScene2.build(customOrigin)
check("build creates Atmosphere when none exists", h2.lighting:FindFirstChildOfClass("Atmosphere") ~= nil)
check("custom origin shifts Home to the origin, lifted to eye height", (scene2.Home.Position - (customOrigin.Position + customOrigin.UpVector * 7.5)).Magnitude < 1e-4)
TitleScene2.destroy(scene2)
check("destroy removes created Atmosphere", h2.lighting:FindFirstChildOfClass("Atmosphere") == nil)

-- Source checks for Lighting key-list discipline.
local sceneSrc = src(SCENE_PATH)
local motionSrc = src(MOTION_PATH)
local targetBlock = string.match(sceneSrc, "local LIGHTING_TARGET:[^=]+=%s*(%b{})") or ""
local keysBlock = string.match(sceneSrc, "local LIGHTING_KEYS:[^=]+=%s*(%b{})") or ""
local allTargetKeysSaved = targetBlock ~= "" and keysBlock ~= ""
for key in string.gmatch(targetBlock, "([%a_][%w_]*)%s*=") do
	if not string.find(keysBlock, '"' .. key .. '"', 1, true) then
		allTargetKeysSaved = false
	end
end
check("every LIGHTING_TARGET key is listed in LIGHTING_KEYS", allTargetKeysSaved)
local destroyBody = string.match(sceneSrc, "function TitleScene%.destroy%b().-$") or ""
check("destroy iterates LIGHTING_KEYS", string.find(destroyBody, "LIGHTING_KEYS", 1, true) ~= nil)

-- 7 & 11. No deprecated APIs, BodyMovers, Lightning, or Strobe in either module.
local function hasDeprecatedCall(code: string, fnName: string): boolean
	local pos = 1
	while true do
		local s, e = string.find(code, fnName .. "%s*%(", pos)
		if not s then
			return false
		end
		local before = if s > 1 then string.sub(code, math.max(1, s - 6), s - 1) else ""
		local prevChar = if s > 1 then string.sub(code, s - 1, s - 1) else ""
		local isMethodOrField = prevChar == "." or prevChar == ":" or string.match(prevChar, "[%w_]") ~= nil
		if not isMethodOrField then
			return true
		end
		if prevChar == "." and not string.find(before, "task%.$", 1) then
			-- Allow non-global field calls only if not bare wait/spawn/delay; task.wait is safe.
			pos = e + 1
		else
			pos = e + 1
		end
	end
end

local bodyMovers = { "BodyVelocity", "BodyGyro", "BodyPosition", "BodyForce", "BodyAngularVelocity" }
for _, item in { { name = "TitleScene", code = sceneSrc }, { name = "TitleMotion", code = motionSrc } } do
	check(item.name .. " is --!strict", string.sub(item.code, 1, 9) == "--!strict")
	check(item.name .. " has no deprecated wait()", not hasDeprecatedCall(item.code, "wait"))
	check(item.name .. " has no deprecated spawn()", not hasDeprecatedCall(item.code, "spawn"))
	check(item.name .. " has no deprecated delay()", not hasDeprecatedCall(item.code, "delay"))
	local hasBM = false
	for _, bm in bodyMovers do
		if string.find(item.code, bm, 1, true) then
			hasBM = true
		end
	end
	check(item.name .. " has no legacy BodyMovers", not hasBM)
	local lower = string.lower(item.code)
	check(item.name .. " has no Lightning or Strobe", not string.find(lower, "lightning", 1, true) and not string.find(lower, "strobe", 1, true))
end

check("TitleMotion uses AsuraTitle for bind and unbind", has(MOTION_PATH, 'STEP_NAME = "AsuraTitle"')
	and has(MOTION_PATH, "BindToRenderStep(STEP_NAME") and has(MOTION_PATH, "UnbindFromRenderStep(STEP_NAME"))

print(string.format("passed %d, failed %d", passed, failed))
if failed > 0 then
	process.exit(1)
end
