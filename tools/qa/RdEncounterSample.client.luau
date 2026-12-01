--!nonstrict
-- Studio QA, client, during Play. Run with execute_luau before starting RdEncounterLoop on the server.
-- Samples client instances, memory and workspace VFX at each encounter phase. Read the JSON in
-- _G.AsuraRdSampleResult when _G.AsuraRdSampleBusy clears, including after the 900-second timeout.
-- Evidence type: seeded Studio diagnostic; the fight is the live AI and VFX.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() or not RunService:IsClient() then return end

local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
local PHASE = "AsuraRdLoopPhase"
local MEMORY_TAGS = { Instances = true, LuaHeap = true, GraphicsParticles = true, PhysicsParts = true, Sounds = true }

assert(not _G.AsuraRdSampleBusy, "an encounter sampler is already running")
_G.AsuraRdSampleBusy, _G.AsuraRdSampleResult = true, nil

local function readStat(read: () -> number)
	local ok, value = pcall(read)
	if ok and type(value) == "number" and math.abs(value) < math.huge then return value end
	return nil
end

local function snapshot(tags)
	local descendants = workspace:GetDescendants()
	local counts = { ParticleEmitter = 0, Trail = 0, Beam = 0, Attachment = 0, Sound = 0 }
	local strikeArcs = workspace:FindFirstChild("AsuraStrikeArcs")
	local strikeArcCarriers = 0
	for _, instance in descendants do
		local class = instance.ClassName
		if counts[class] ~= nil then counts[class] += 1 end
		if strikeArcs and instance.Parent == strikeArcs and instance.Name == "StrikeArc" then
			strikeArcCarriers += 1
		end
	end
	local memory = {}
	for _, tag in tags do
		memory[tag.Name] = readStat(function() return Stats:GetMemoryUsageMbForTag(tag) end)
	end
	return {
		workspaceDescendants = #descendants,
		instanceCount = readStat(function() return Stats.InstanceCount end),
		totalMemoryMb = readStat(function() return Stats:GetTotalMemoryUsageMb() end),
		memoryMbByTag = memory,
		workspaceVfxCounts = counts,
		strikeArcCarriers = strikeArcCarriers,
	}
end

task.spawn(function()
	task.wait()
	local result = { order = {}, samples = {} }
	local connection
	local ok, problem = pcall(function()
		local tags = {}
		for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
			if MEMORY_TAGS[tag.Name] then table.insert(tags, tag) end
		end

		local function samplePhase(changed)
			local phase = workspace:GetAttribute(PHASE)
			if result.reason or type(phase) ~= "string" or phase == "" then return end
			local sampled, data = pcall(snapshot, tags)
			if not sampled then
				result.reason, result.error = "error", tostring(data)
				return
			end
			local previous = table.find(result.order, phase)
			if previous then table.remove(result.order, previous) end
			table.insert(result.order, phase)
			result.samples[phase] = data
			-- A done value already present at startup may belong to the previous run.
			if changed and phase == "done" then result.reason = "done" end
		end

		connection = workspace:GetAttributeChangedSignal(PHASE):Connect(function() samplePhase(true) end)
		samplePhase(false)
		local deadline = os.clock() + 900
		while not result.reason and os.clock() < deadline do task.wait(0.25) end
	end)
	if connection then connection:Disconnect() end
	if not ok then result.reason, result.error = "error", tostring(problem) end
	result.reason = result.reason or "timeout"
	local encoded, payload = pcall(Http.JSONEncode, Http, result)
	_G.AsuraRdSampleResult = if encoded then payload else '{"error":"could not encode encounter samples"}'
	_G.AsuraRdSampleBusy = false
end)

return "started S3 encounter sampler"
