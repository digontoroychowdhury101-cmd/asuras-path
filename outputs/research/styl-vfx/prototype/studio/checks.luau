-- Studio checks for the slam telegraph prototype. Sandbox place only (work/styl-vfx-sandbox.rbxl), during Play.
-- studio/run_checks.py sends this file through execute_luau as `local Checks = (function() <file> end)()` followed by
-- one call, in the data model the call belongs to: server calls in Server, client calls in Client.
-- Every call returns a string (JSON where it carries data).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Checks = {}

local function proto(): Instance
	return ReplicatedStorage:WaitForChild("StylVfxProto")
end

local function encode(value: any): string
	return HttpService:JSONEncode(value)
end

-- Server data model ----------------------------------------------------------------------------------------------

local function request(options: { [string]: any }): any
	local folder = game:GetService("ServerScriptService"):WaitForChild("StylVfxProto")
	return (folder:WaitForChild("SlamRequest") :: BindableFunction):Invoke(options)
end

function Checks.slam(options: { [string]: any }?): string
	return encode(request(options or { AtPlayer = true }))
end

-- Fires `count` slams `gap` seconds apart, each within `spread` studs of the first player. Returns their ids.
function Checks.burst(count: number, gap: number, spread: number, windup: number?): string
	local ids = {}
	local rng = Random.new(count)
	for _ = 1, count do
		local reply = request({
			AtPlayer = true,
			OffsetX = rng:NextNumber(-spread, spread),
			OffsetZ = rng:NextNumber(-spread, spread),
			Windup = windup,
		})
		table.insert(ids, reply.Id or -1)
		if gap > 0 then
			task.wait(gap)
		end
	end
	return encode(ids)
end

-- Fires `count` ColossalHammer waves `gap` seconds apart, each centred `distance` studs from the first player at a
-- different angle, so every front reaches the player distance / 26 s after its impact. Returns their ids.
function Checks.hammer(count: number, gap: number, distance: number): string
	local ids = {}
	for i = 1, count do
		local angle = (i - 1) * math.pi * 2 / count
		local reply = request({
			AtPlayer = true,
			Move = "ColossalHammer",
			OffsetX = math.cos(angle) * distance,
			OffsetZ = math.sin(angle) * distance,
		})
		table.insert(ids, reply.Id or -1)
		if gap > 0 then
			task.wait(gap)
		end
	end
	return encode(ids)
end

function Checks.cancel(id: number): string
	return encode(request({ Cancel = id }))
end

function Checks.report(): string
	return encode(request({ Report = true }))
end

-- What the server holds: no telegraph instances should ever exist here.
function Checks.serverWorld(): string
	local p = Players:GetPlayers()[1]
	local descendants = workspace:GetDescendants()
	local models = 0
	for _, d in descendants do
		if string.sub(d.Name, 1, 13) == "SlamTelegraph" then
			models += 1
		end
	end
	return encode({
		TelegraphFX = workspace:FindFirstChild("TelegraphFX") ~= nil,
		SlamModels = models,
		WorkspaceDescendants = #descendants,
		SlamHits = p and p:GetAttribute("SlamHits") or 0,
	})
end

function Checks.kill(): string
	local p = Players:GetPlayers()[1]
	local humanoid = p and p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return "no humanoid"
	end
	humanoid.Health = 0
	return "killed"
end

function Checks.teleport(x: number, y: number, z: number): string
	local p = Players:GetPlayers()[1]
	local character = p and p.Character
	if not character then
		return "no character"
	end
	pcall(function()
		p:RequestStreamAroundAsync(Vector3.new(x, y, z), 5)
	end)
	character:PivotTo(CFrame.new(x, y, z))
	return "moved"
end

-- Client data model ----------------------------------------------------------------------------------------------

local function probe(): StringValue
	return proto():WaitForChild("TelegraphProbe") :: StringValue
end

local function engineMemory(): { [string]: any }
	local Stats = game:GetService("Stats")
	local fx = workspace:FindFirstChild("TelegraphFX")
	local out: { [string]: any } = {
		FxChildren = if fx then #fx:GetChildren() else -1,
		FxDescendants = if fx then #fx:GetDescendants() else -1,
		FxFolders = 0,
		WorkspaceDescendants = #workspace:GetDescendants(),
	}
	for _, child in workspace:GetChildren() do
		if child.Name == "TelegraphFX" then
			out.FxFolders += 1
		end
	end
	pcall(function()
		out.InstanceCount = (Stats :: any).InstanceCount
	end)
	pcall(function()
		out.InstancesMb = Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Instances)
	end)
	pcall(function()
		out.LuaHeapMb = Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.LuaHeap)
	end)
	pcall(function()
		out.TotalMb = Stats:GetTotalMemoryUsageMb()
	end)
	return out
end

local function state(): { [string]: any }
	local s = HttpService:JSONDecode(probe().Value)
	s.Engine = engineMemory()
	s.Boss = workspace:FindFirstChild("SlamBoss") ~= nil
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	s.Root = if root and root:IsA("BasePart") then { root.Position.X, root.Position.Y, root.Position.Z } else nil
	return s
end

-- Asks the client script to publish with its own memory readings, then adds the engine's.
function Checks.measure(): string
	probe():SetAttribute("Measure", os.clock())
	task.wait(0.1)
	return encode(state())
end

function Checks.pin(seconds: number?): string
	probe():SetAttribute("Pin", seconds)
	task.wait(0.1)
	return "pin " .. tostring(seconds)
end

function Checks.clear(): string
	probe():SetAttribute("Clear", os.clock())
	task.wait(0.1)
	return "cleared"
end

-- Waits until no telegraph is live on this client, at most `limit` seconds, then measures.
function Checks.settle(limit: number?): string
	local deadline = os.clock() + (limit or 10)
	while os.clock() < deadline do
		if HttpService:JSONDecode(probe().Value).Stats.Live == 0 then
			break
		end
		task.wait(0.25)
	end
	return Checks.measure()
end

-- Polls for the boss leaving this client (streamed out) for at most `limit` seconds.
function Checks.watchStream(limit: number): string
	local started = os.clock()
	while os.clock() - started < limit do
		if not workspace:FindFirstChild("SlamBoss") then
			task.wait(0.2)
			local s = state()
			return encode({ Gone = true, After = os.clock() - started, Stats = s.Stats, Root = s.Root })
		end
		task.wait(0.1)
	end
	local s = state()
	return encode({ Gone = false, After = limit, Stats = s.Stats, Root = s.Root })
end

-- Stand-in for streaming when Studio does not stream the boss out: it leaves Workspace on this client only.
function Checks.hideAnchor(): string
	local boss = workspace:FindFirstChild("SlamBoss")
	if not boss then
		return "absent"
	end
	boss.Parent = proto()
	return "hidden"
end

function Checks.showAnchor(): string
	local boss = proto():FindFirstChild("SlamBoss")
	if not boss then
		return "absent"
	end
	boss.Parent = workspace
	return "restored"
end

function Checks.environment(): string
	local out: { [string]: any } = { Viewport = tostring(workspace.CurrentCamera.ViewportSize), Streaming = workspace.StreamingEnabled }
	pcall(function()
		out.Quality = tostring(settings().Rendering.QualityLevel)
	end)
	pcall(function()
		out.SignalBehavior = tostring(workspace.SignalBehavior)
	end)
	pcall(function()
		out.StreamOutBehavior = tostring(workspace.StreamOutBehavior)
	end)
	pcall(function()
		out.ModelStreaming = tostring((workspace:FindFirstChild("SlamBoss") :: Model).ModelStreamingMode)
	end)
	return encode(out)
end

-- Studio's simulated incoming replication lag (seconds); nil only reads it.
function Checks.lag(seconds: number?): string
	local ok, err = pcall(function()
		if seconds then
			settings().Network.IncomingReplicationLag = seconds
		end
	end)
	local now = "?"
	pcall(function()
		now = tostring(settings().Network.IncomingReplicationLag)
	end)
	return encode({ Ok = ok, Error = if ok then nil else tostring(err), Lag = now })
end

-- Edit data model: switches the Studio device simulator to the named preset; "default" stops simulating.
function Checks.device(name: string): string
	local svc = game:GetService("StudioDeviceSimulatorService") :: any
	if name == "default" then
		svc:StopSimulationAsync()
		task.wait(0.2)
		return encode({ Id = svc:GetDeviceAsync() })
	end
	for _, id in svc:GetDeviceListAsync() do
		local info = svc:GetDeviceInfoAsync(id)
		if info.Name == name then
			svc:SetDeviceAsync(id)
			task.wait(0.2)
			return encode({ Id = id, Width = info.Width, Height = info.Height, Scale = info.ResolutionScale })
		end
	end
	error("no device preset named " .. name)
end

-- Studio's render quality: 1 to 21, 0 for Automatic, nil only reads it.
function Checks.quality(level: number?): string
	if level then
		settings().Rendering.QualityLevel = if level == 0
			then Enum.QualityLevel.Automatic
			else (Enum.QualityLevel :: any)[string.format("Level%02d", level)]
	end
	return tostring(settings().Rendering.QualityLevel)
end

-- Client data model: waits for the character and the probe after Play starts.
function Checks.ready(): string
	local player = Players.LocalPlayer
	local character = player.Character or player.CharacterAdded:Wait()
	character:WaitForChild("HumanoidRootPart", 10)
	probe()
	return "ready"
end

-- Hides Roblox's own UI so captures carry no account names.
function Checks.stage(): string
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
	return "staged " .. tostring(workspace.CurrentCamera.ViewportSize)
end

return Checks
