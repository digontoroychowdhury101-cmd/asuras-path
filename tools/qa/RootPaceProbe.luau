--!nonstrict
-- Studio QA (lag pass, 8 Dec 2026, queue 5e-2; the 19:11 boss brief): how a server-owned root reaches a client. The
-- Titan's probe counted root position changes over its whole window (1.2 to 2.2 Hz) while he stood through attack
-- legs; this one lines the two sides up in server time, so a stall is a stretch where the server moved him and the
-- client's copy did not. Unmapped; never saved. One file, two roles:
--   Server: inject it as a Script, ServerScriptService.QA_RootPace, during Play (in memory only). Through its
--     BindableFunction "Call":
--       Call:Invoke("start", name, seconds, drive)  picks the target (a model named `name`; else the nearest boss,
--                                   AsuraBoss set; else the nearest NPC Humanoid to the first player), tags it with the
--                                   attribute QA_RootPace, and records its root every Heartbeat for `seconds` (default 20).
--                                   With drive = true it walks the target with Humanoid:MoveTo between two points 30 studs
--                                   either side of where it stood, turning every 3 s, so it moves for the whole window;
--       Call:Invoke("read")         target, StreamingEnabled, the target's ModelStreamingMode, its root's network owner,
--                                   the distance to the first player and the track as "t,x,z,y,yaw;" rows (server time, ms; yaw in degrees).
--   Client: run it with execute_luau (datamodel Client) with _G.RootPace_Step = "arm" (samples the tagged root every
--     RenderStepped for _G.RootPace_Seconds, default 20) or "read" (the samples as "t,x,z,v,y,yaw;" rows: server time ms,
--     position, the root's horizontal AssemblyLinearVelocity; "out" while the root is missing).
-- Offline, a frame is a stall frame when the server track moved over STALL_STUDS in the last 0.15 s and the client
-- position has not changed for 0.15 s. Evidence type: Studio single-client diagnostic.
local Run = game:GetService("RunService")
local Players = game:GetService("Players")

if not Run:IsStudio() then return "refused: not Studio" end

local function rootOf(model)
	return model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
end
local function heading(root)
	return string.format("%.2f,%.1f;", root.Position.Y, math.deg(math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)))
end

if Run:IsClient() then
	local step = _G.RootPace_Step
	if step == "arm" then
		local seconds = tonumber(_G.RootPace_Seconds) or 20
		local rows = {}
		_G.RootPace_Rows = rows
		_G.RootPace_Done = false
		task.spawn(function()
			local t0 = os.clock()
			local target
			while os.clock() - t0 < seconds do
				Run.RenderStepped:Wait()
				if not (target and target.Parent) then
					target = nil
					for _, m in workspace:GetDescendants() do
						if m:IsA("Model") and m:GetAttribute("QA_RootPace") == true then target = m break end
					end
				end
				local root = rootOf(target)
				local t = math.round(workspace:GetServerTimeNow() * 1000)
				if root then
					local p, v = root.Position, root.AssemblyLinearVelocity
					table.insert(rows, string.format("%d,%.2f,%.2f,%.1f,", t, p.X, p.Z, Vector3.new(v.X, 0, v.Z).Magnitude) .. heading(root))
				else
					table.insert(rows, string.format("%d,out;", t))
				end
			end
			_G.RootPace_Done = true
		end)
		return "armed"
	elseif step == "read" then
		return string.format("done=%s rows=%d\n", tostring(_G.RootPace_Done == true), #(_G.RootPace_Rows or {}))
			.. table.concat(_G.RootPace_Rows or {})
	end
	return "set _G.RootPace_Step to arm or read"
end

local job = { state = "idle" }

local function pickTarget(name)
	local player = Players:GetPlayers()[1]
	local eye = player and player.Character and rootOf(player.Character)
	local named, boss, npc, bossD, npcD = nil, nil, nil, math.huge, math.huge
	for _, h in workspace:GetDescendants() do
		if h:IsA("Humanoid") and h.Parent and h.Parent:IsA("Model") and not Players:GetPlayerFromCharacter(h.Parent) then
			local m = h.Parent
			local root = rootOf(m)
			if root then
				if name and m.Name == name then named = m end
				local d = if eye then (root.Position - eye.Position).Magnitude else 0
				if m:GetAttribute("AsuraBoss") ~= nil and d < bossD then boss, bossD = m, d end
				if d < npcD then npc, npcD = m, d end
			end
		end
	end
	return named or boss or npc
end

local function start(name, seconds, drive)
	seconds = math.clamp(tonumber(seconds) or 20, 2, 120)
	local target = pickTarget(name)
	if not target then
		job = { state = "failed", why = "no NPC Humanoid in the workspace" }
		return
	end
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("QA_RootPace") ~= nil then m:SetAttribute("QA_RootPace", nil) end
	end
	target:SetAttribute("QA_RootPace", true)
	local root = rootOf(target)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	job = { state = "running", target = target:GetFullName(), boss = target:GetAttribute("AsuraBoss"), seconds = seconds,
		drive = drive == true, rows = {} }
	local origin = root.Position
	local t0 = os.clock()
	local side, turned = 1, -math.huge
	while os.clock() - t0 < seconds and root.Parent do
		if drive and humanoid and os.clock() - turned >= 3 then
			humanoid:MoveTo(origin + Vector3.new(30 * side, 0, 0))
			side, turned = -side, os.clock()
		end
		local p = root.Position
		table.insert(job.rows, string.format("%d,%.2f,%.2f,", math.round(workspace:GetServerTimeNow() * 1000), p.X, p.Z) .. heading(root))
		Run.Heartbeat:Wait()
	end
	local player = Players:GetPlayers()[1]
	local eye = player and player.Character and rootOf(player.Character)
	local okOwner, owner = pcall(root.GetNetworkOwner, root)
	job.streaming = workspace.StreamingEnabled
	job.modelStreamingMode = tostring(target.ModelStreamingMode)
	job.owner = if okOwner then (if owner then owner.Name else "server") else "n/a"
	job.distance = if eye then math.round((root.Position - eye.Position).Magnitude) else nil
	job.state = "done"
end

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, a, b, c)
	if op == "start" then
		if job.state == "running" then return "already running" end
		task.spawn(start, a, b, c)
		return "started"
	end
	if op == "read" then
		local head = string.format("state=%s target=%s boss=%s drive=%s streaming=%s mode=%s owner=%s distance=%s rows=%d\n",
			tostring(job.state), tostring(job.target), tostring(job.boss), tostring(job.drive), tostring(job.streaming),
			tostring(job.modelStreamingMode), tostring(job.owner), tostring(job.distance), #(job.rows or {}))
		return head .. table.concat(job.rows or {})
	end
	return "unknown op"
end
call.Parent = script
return "ready"
