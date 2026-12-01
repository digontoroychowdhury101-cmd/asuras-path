--!nonstrict
-- Studio QA, client, during Play (R&D pass, Dec 2026). Run with execute_luau after setting _G.AsuraRdView to a
-- view name below. It starts a background sample and returns at once; read the JSON in _G.AsuraRdResult once
-- _G.AsuraRdBusy is false. Later views can be started with _G.AsuraRdRun("<view>") without pasting the file again.
-- Each view moves the local character to its stand point (so streaming and region lighting apply), asks the
-- server to stream that area in, anchors the character, hides the HUD, fixes the camera, waits for the scene to
-- settle, then samples frame time, render CPU and GPU time, scene counters and memory by tag. Camera, HUD and
-- anchoring are restored afterwards.
-- Evidence type: seeded Studio diagnostic on this PC, not a device benchmark. Studio must be the foreground
-- window, or Windows throttles rendering to about 15 fps and the numbers mean nothing (frame time near 66 ms).
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")

local VIEWS = {
	-- S1: the Sanctuary forge beside Master Smith Gao (NarrativeCatalog.NPCs.Gao), the slice's spending spot.
	S1_forge = { stand = Vector3.new(-80, 606, 912), from = Vector3.new(-62, 616, 935), to = Vector3.new(-86, 605, 899), seconds = 30 },
	-- S2: the Bellwood exit reveal from the Windows handoff, and Vesperhold (mac-98's camera, looking +X).
	S2_bellwood = { stand = Vector3.new(-3650, 160, -2375), from = Vector3.new(-3650, 158.5, -2375), to = Vector3.new(-4200, 300, -2200), seconds = 12 },
	S2_vesperhold = { stand = Vector3.new(-3140, 700, -6400), from = Vector3.new(-3140, 700, -6400), to = Vector3.new(-2900, 700, -6400), seconds = 12 },
}
local SETTLE = 8

local function stat(key: string): number?
	local ok, value = pcall(function() return (Stats :: any)[key] end)
	return if ok and type(value) == "number" then value else nil
end
local function dist(values: { number })
	table.sort(values)
	local total = 0
	for _, v in values do total += v end
	local n = #values
	return { n = n, mean = if n > 0 then total / n else 0, p50 = values[math.max(1, math.ceil(n * 0.5))],
		p95 = values[math.max(1, math.ceil(n * 0.95))], max = values[n] }
end
local function round(t)
	for k, v in t do
		if type(v) == "number" then t[k] = math.round(v * 100) / 100 elseif type(v) == "table" then round(v) end
	end
	return t
end

local function run(name: string): string
	local view = VIEWS[name]
	assert(view, "view must be S1_forge, S2_bellwood or S2_vesperhold")
	assert(not _G.AsuraRdBusy, "a sample is already running")
	_G.AsuraRdBusy, _G.AsuraRdResult = true, nil
	task.spawn(function()
		local ok, result = pcall(function()
			local player = Players.LocalPlayer
			local cam = workspace.CurrentCamera
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local wasAnchored = root and root.Anchored
			if root then
				root.Anchored = true
				character:PivotTo(CFrame.new(view.stand))
			end
			pcall(function() player:RequestStreamAroundAsync(view.stand, 15) end)
			local hidden = {}
			for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
				if g:IsA("ScreenGui") and g.Enabled then
					g.Enabled = false
					table.insert(hidden, g)
				end
			end
			local pose = CFrame.lookAt(view.from, view.to)
			RunService:BindToRenderStep("AsuraRdBaseline", Enum.RenderPriority.Last.Value + 50, function()
				cam.CameraType = Enum.CameraType.Scriptable
				cam.FieldOfView = 70
				cam.CFrame = pose
			end)
			task.wait(SETTLE)

			local frame, cpu, gpu, shadows = {}, {}, {}, {}
			-- Each ClockTime write moves the sun and invalidates the shadow cascades, so count them over the window.
			local clockWrites = 0
			local clockConn = game:GetService("Lighting"):GetPropertyChangedSignal("ClockTime"):Connect(function() clockWrites += 1 end)
			local started = os.clock()
			while os.clock() - started < view.seconds do
				local dt = RunService.RenderStepped:Wait()
				table.insert(frame, dt * 1000)
				table.insert(cpu, (stat("RenderCPUFrameTime") or 0) * 1000)
				table.insert(gpu, (stat("RenderGPUFrameTime") or 0) * 1000)
				table.insert(shadows, (stat("ShadowsTriangleCount") or 0) / 1000) -- thousands of triangles drawn into shadow maps this frame
			end
			clockConn:Disconnect()
			local frames = #frame
			local counters = {}
			for _, key in { "HeartbeatTimeMs", "PhysicsStepTimeMs", "InstanceCount", "PrimitivesCount", "MovingPrimitivesCount",
				"ContactsCount", "SceneDrawcallCount", "SceneTriangleCount", "ShadowsDrawcallCount", "ShadowsTriangleCount",
				"UI2DDrawcallCount", "UI2DTriangleCount", "UI3DDrawcallCount", "UI3DTriangleCount", "DataReceiveKbps" } do
				counters[key] = stat(key)
			end
			local memory = { total = Stats:GetTotalMemoryUsageMb() }
			for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
				local okTag, mb = pcall(function() return Stats:GetMemoryUsageMbForTag(tag) end)
				if okTag and mb >= 1 then memory[tag.Name] = mb end
			end

			RunService:UnbindFromRenderStep("AsuraRdBaseline")
			cam.CameraType = Enum.CameraType.Custom
			for _, g in hidden do g.Enabled = true end
			if root then root.Anchored = wasAnchored end
			local okQ, quality = pcall(function() return settings().Rendering.QualityLevel.Name end)
			local okS, saved = pcall(function() return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name end)
			return round({ view = name, seconds = view.seconds, frames = frames, clockWrites = clockWrites, frameMs = dist(frame), renderCpuMs = dist(cpu), renderGpuMs = dist(gpu), shadowKTris = dist(shadows),
				counters = counters, memoryMb = memory, quality = if okQ then quality else "?", savedQuality = if okS then saved else "?",
				descendants = #workspace:GetDescendants() })
		end)
		_G.AsuraRdResult = if ok then Http:JSONEncode(result) else "error: " .. tostring(result)
		_G.AsuraRdBusy = false
	end)
	return "started " .. name
end

_G.AsuraRdRun = run
return run(_G.AsuraRdView)
