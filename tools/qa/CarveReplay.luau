--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026, queue 5e-2): times each terrain write of OverworldService.carveInteriors, to test
-- whether 5e-1's t 38-41 server steps (64 to 104 ms) are the carve. Offline count (BiomeDressing.carveBoxes): the Amber
-- Cave is 189 boxes (96 Air cuts, at most 84 voxels each) and the under-crossing grotto 2 (at most 918 voxels), one box a
-- frame, so the whole carve spans about 3.2 s at 60 Hz, close to the cluster's 2.8 s.
-- Unmapped; never saved. Server only: inject it as a Script, ServerScriptService.QA_CarveReplay, during Play (in memory
-- only). Steps through its BindableFunction "Call":
--   Call:Invoke("plan")    the boxes per carved interior (count, Air cuts, voxels), from the game's own BiomeDressing;
--   Call:Invoke("replay")  starts the replay and returns at once: once Map_Overworld reads AllReadySeconds, it writes the
--                          same boxes, in the same order, one a frame, as carveInteriors does, timing each FillBlock and the
--                          Heartbeat step and physics step of its frame;
--   Call:Invoke("read")    the result: per interior the slowest FillBlock, the mean, and every frame over 33 ms.
-- The same boxes in the same order leave the same terrain (a tube, then the Air cut inside it), so the replay changes nothing
-- a player sees, and the Play session's terrain is never saved. Evidence type: Studio single-client diagnostic.
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")

if not Run:IsStudio() then return "refused: not Studio" end

local SLOW_MS = 33 -- a frame over two 60 Hz frames is listed

local Biome = require(RS:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("BiomeDressing")) :: any

local function physMs()
	local ok, value = pcall(function() return (Stats :: any).PhysicsStepTimeMs end)
	return if ok and type(value) == "number" then value else nil
end

local function interiors()
	local list = {}
	for regionId, specs in Biome.Interiors do
		for _, spec in specs do
			if spec.Carve then table.insert(list, { region = regionId, spec = spec }) end
		end
	end
	table.sort(list, function(a, b) return a.spec.Id < b.spec.Id end)
	return list
end

local function plan()
	local out = {}
	for _, item in interiors() do
		local boxes = Biome.carveBoxes(item.spec)
		local air, voxels, biggest = 0, 0, 0
		for _, b in boxes do
			local v = math.ceil(b.Size[1] / 4) * math.ceil(b.Size[2] / 4) * math.ceil(b.Size[3] / 4)
			voxels += v
			biggest = math.max(biggest, v)
			if b.Material == "Air" then air += 1 end
		end
		table.insert(out, { id = item.spec.Id, region = item.region, through = item.spec.Through, boxes = #boxes, air = air,
			voxels = voxels, biggest = biggest })
	end
	return out
end

local job = { state = "idle" }

local function replay()
	job = { state = "waiting for AllReadySeconds", interiors = {} }
	local map = workspace:WaitForChild("Map_Overworld", 120)
	local deadline = os.clock() + 600
	while not (map and map:GetAttribute("AllReadySeconds")) and os.clock() < deadline do task.wait(0.5) end
	if not (map and map:GetAttribute("AllReadySeconds")) then
		job.state = "failed: the overworld never read AllReadySeconds"
		return
	end
	job.state = "running"
	local frame = { at = os.clock() }
	local conn = Run.Heartbeat:Connect(function()
		local t = os.clock()
		frame.stepMs = (t - frame.at) * 1000
		frame.at = t
	end)
	local ok, err = pcall(function()
		for _, item in interiors() do
			local rows = {}
			for i, b in Biome.carveBoxes(item.spec) do
				local cf = CFrame.new(b.Center[1], b.Center[2], b.Center[3]) * CFrame.Angles(0, math.rad(b.Yaw), 0)
				local size = Vector3.new(b.Size[1], b.Size[2], b.Size[3])
				local t0 = os.clock()
				workspace.Terrain:FillBlock(cf, size, (Enum.Material :: any)[b.Material])
				local fillMs = (os.clock() - t0) * 1000
				task.wait()
				table.insert(rows, { i = i, material = b.Material, fillMs = math.round(fillMs * 100) / 100,
					stepMs = math.round((frame.stepMs or 0) * 10) / 10, physMs = physMs() })
			end
			local worst, sum, slow = 0, 0, {}
			for _, r in rows do
				worst = math.max(worst, r.fillMs)
				sum += r.fillMs
				if r.stepMs > SLOW_MS then table.insert(slow, r) end
			end
			table.insert(job.interiors, { id = item.spec.Id, boxes = #rows, worstFillMs = worst,
				meanFillMs = if #rows > 0 then math.round(sum / #rows * 100) / 100 else nil, totalFillMs = math.round(sum * 10) / 10,
				slowFrames = slow })
		end
	end)
	conn:Disconnect()
	job.state = if ok then "done" else "failed: " .. tostring(err)
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op)
	if op == "plan" then return Http:JSONEncode(plan()) end
	if op == "replay" then
		if job.state == "running" or job.state:sub(1, 7) == "waiting" then return "already running" end
		task.spawn(replay)
		return "started"
	end
	if op == "read" then return Http:JSONEncode(job) end
	return "unknown op"
end
call.Parent = script
return "ready"
