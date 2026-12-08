--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026, queue 5e-2): what Roblox's avatar joint upgrade costs per character. In this Studio,
-- every R15 joint (player and NPC) is an AnimationConstraint, not a Motor6D. A Motor6D rig is one rigid assembly; with
-- constraint joints, each limb may be its own body for the solver to step. Unmapped; never saved. Server only:
-- inject it as a Script, ServerScriptService.QA_JointCost, during Play (in memory only, like PerfQA). The MCP runs in
-- its own VM, so the steps go through its BindableFunction "Call":
--   Call:Invoke("census")         every Humanoid model in the workspace: joint and constraint classes, parts, unanchored
--                                 and colliding parts, grouped by model name, plus the physics stats now;
--   Call:Invoke("ab", n, seconds) starts the A/B (default 16 rigs, 8 s a window) and returns at once. It builds an
--                                 anchored pad far above the map and samples three windows: the pad alone, then n script-free
--                                 clones of one enemy rig as they are (constraint joints), then n clones with every
--                                 AnimationConstraint rebuilt as a Motor6D and the upgrade's BallSocketConstraints removed.
--                                 Each window starts SETTLE s after its rigs are placed. The clones are destroyed after their window;
--   Call:Invoke("read")           the A/B result once done (or its state): per-window mean and p95 of PhysicsStepTimeMs,
--                                 primitives, moving primitives and contacts, and the per-rig deltas against the pad alone.
-- Clones lose every script, CollectionService tag and model attribute, so no game system registers them as enemies.
-- Idle rigs only: an animated fighter may cost more. Studio Play Solo shares one process with the client, so read
-- the deltas, not the absolute times. Evidence type: Studio single-client diagnostic.
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Http = game:GetService("HttpService")

if not Run:IsStudio() then return "refused: not Studio" end

local PAD_Y = 4000 -- studs: far above every landmark, so nothing else touches the rigs
local SPACING = 12
local SETTLE = 2 -- seconds after placing before a window samples

local function stat(key)
	local ok, value = pcall(function() return (Stats :: any)[key] end)
	return if ok and type(value) == "number" then value else nil
end

local function physicsNow()
	return { physMs = stat("PhysicsStepTimeMs"), primitives = stat("PrimitivesCount"), moving = stat("MovingPrimitivesCount"),
		contacts = stat("ContactsCount"), physFps = workspace:GetRealPhysicsFPS() }
end

local function isPlayerCharacter(model)
	return Players:GetPlayerFromCharacter(model) ~= nil
end

-- One rig's joints and parts.
local function anatomy(model)
	local a = { parts = 0, unanchored = 0, colliding = 0, attachments = 0, classes = {} }
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			a.parts += 1
			if not d.Anchored then a.unanchored += 1 end
			if d.CanCollide then a.colliding += 1 end
		elseif d:IsA("Attachment") then
			a.attachments += 1
		elseif d:IsA("JointInstance") or d:IsA("Constraint") then
			a.classes[d.ClassName] = (a.classes[d.ClassName] or 0) + 1
		end
	end
	return a
end

local function humanoidModels()
	local list = {}
	for _, h in workspace:GetDescendants() do
		if h:IsA("Humanoid") and h.Parent and h.Parent:IsA("Model") and h.Parent.Parent ~= nil then
			table.insert(list, h.Parent)
		end
	end
	return list
end

local function census()
	local groups = {}
	local count = 0
	for _, model in humanoidModels() do
		count += 1
		local key = (if isPlayerCharacter(model) then "player:" else "npc:") .. model.Name
		local a = anatomy(model)
		local g = groups[key]
		if not g then
			g = { n = 0, parts = a.parts, unanchored = a.unanchored, colliding = a.colliding, attachments = a.attachments, classes = a.classes }
			groups[key] = g
		end
		g.n += 1
	end
	return { characters = count, groups = groups, physics = physicsNow() }
end

-- The enemy rig the A/B clones: the first NPC whose joints are AnimationConstraints (or the first NPC).
local function sourceRig()
	local fallback
	for _, model in humanoidModels() do
		if not isPlayerCharacter(model) and model:FindFirstChild("HumanoidRootPart") then
			fallback = fallback or model
			if model:FindFirstChildWhichIsA("AnimationConstraint", true) then return model end
		end
	end
	return fallback
end

local function strip(clone)
	for _, d in clone:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		else
			for _, tag in CollectionService:GetTags(d) do CollectionService:RemoveTag(d, tag) end
		end
	end
	for _, tag in CollectionService:GetTags(clone) do CollectionService:RemoveTag(clone, tag) end
	for name in clone:GetAttributes() do clone:SetAttribute(name, nil) end
end

-- Rebuild each AnimationConstraint as the Motor6D it replaced and drop the upgrade's BallSocketConstraints.
local function toMotors(clone)
	local rebuilt, dropped = 0, 0
	for _, c in clone:GetDescendants() do
		if c:IsA("AnimationConstraint") then
			local a0, a1 = c.Attachment0, c.Attachment1
			if a0 and a1 and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				local m = Instance.new("Motor6D")
				m.Name = c.Name
				m.Part0, m.Part1 = a0.Parent, a1.Parent
				m.C0, m.C1 = a0.CFrame, a1.CFrame
				m.Parent = a1.Parent
				rebuilt += 1
			end
			c:Destroy()
		elseif c:IsA("BallSocketConstraint") then
			c:Destroy()
			dropped += 1
		end
	end
	return rebuilt, dropped
end

local function sample(seconds)
	local rows = {}
	local conn = Run.Heartbeat:Connect(function() table.insert(rows, physicsNow()) end)
	task.wait(seconds)
	conn:Disconnect()
	local function summary(key)
		local values = {}
		for _, r in rows do if r[key] then table.insert(values, r[key]) end end
		table.sort(values)
		if #values == 0 then return nil end
		local sum = 0
		for _, v in values do sum += v end
		return { mean = math.round(sum / #values * 1000) / 1000, p95 = values[math.max(1, math.ceil(#values * 0.95))], n = #values }
	end
	return { physMs = summary("physMs"), primitives = summary("primitives"), moving = summary("moving"), contacts = summary("contacts") }
end

local job = { state = "idle" }

local function place(source, n, folder, motors)
	local info = { rebuilt = 0, dropped = 0 }
	local wasArchivable = source.Archivable
	source.Archivable = true
	local side = math.ceil(math.sqrt(n))
	for i = 0, n - 1 do
		local clone = source:Clone()
		strip(clone)
		-- An idle enemy's root may be anchored by AIService; a clone must simulate, or the window measures nothing.
		for _, d in clone:GetDescendants() do
			if d:IsA("BasePart") and d.Anchored then
				d.Anchored = false
				info.unanchored = (info.unanchored or 0) + 1
			end
		end
		if motors then
			local r, d = toMotors(clone)
			info.rebuilt += r
			info.dropped += d
		end
		local x, z = (i % side) * SPACING, math.floor(i / side) * SPACING
		clone:PivotTo(CFrame.new(x - side * SPACING / 2, PAD_Y + 6, z - side * SPACING / 2))
		clone.Parent = folder
	end
	source.Archivable = wasArchivable
	info.anatomy = anatomy(folder:GetChildren()[1])
	return info
end

local function ab(n, seconds)
	n = math.clamp(math.floor(tonumber(n) or 16), 1, 64)
	seconds = math.clamp(tonumber(seconds) or 8, 2, 30)
	local source = sourceRig()
	if not source then
		job = { state = "failed", why = "no NPC rig in the workspace" }
		return
	end
	job = { state = "running", source = source.Name, n = n, seconds = seconds, windows = {} }
	local folder = Instance.new("Folder")
	folder.Name = "QA_JointCost"
	local pad = Instance.new("Part")
	pad.Name = "Pad"
	pad.Anchored = true
	pad.Size = Vector3.new(n * SPACING + 40, 4, n * SPACING + 40)
	pad.CFrame = CFrame.new(0, PAD_Y, 0)
	pad.Parent = folder
	folder.Parent = workspace
	local ok, err = pcall(function()
		task.wait(SETTLE)
		job.windows.pad = sample(seconds)
		for _, variant in { { "constraints", false }, { "motors", true } } do
			local rigs = Instance.new("Folder")
			rigs.Name = variant[1]
			rigs.Parent = folder
			local info = place(source, n, rigs, variant[2])
			task.wait(SETTLE)
			local w = sample(seconds)
			w.place = info
			job.windows[variant[1]] = w
			rigs:Destroy()
			task.wait(1)
		end
	end)
	folder:Destroy()
	if not ok then
		job.state, job.why = "failed", tostring(err)
		return
	end
	local function perRig(key, field)
		local base, w = job.windows.pad[field], job.windows[key][field]
		if not base or not w then return nil end
		return math.round((w.mean - base.mean) / n * 10000) / 10000
	end
	job.perRig = {}
	for _, key in { "constraints", "motors" } do
		job.perRig[key] = { physMs = perRig(key, "physMs"), primitives = perRig(key, "primitives"), moving = perRig(key, "moving"),
			contacts = perRig(key, "contacts") }
	end
	job.state = "done"
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, a, b)
	if op == "census" then return Http:JSONEncode(census()) end
	if op == "ab" then
		if job.state == "running" then return "already running" end
		task.spawn(ab, a, b)
		return "started"
	end
	if op == "read" then return Http:JSONEncode(job) end
	return "unknown op"
end
call.Parent = script
return "ready"
