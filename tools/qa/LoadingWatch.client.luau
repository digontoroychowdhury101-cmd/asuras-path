--!nonstrict
-- Studio QA, Play only (tools/qa/loading_take.py injects it as early as it can). Stamps, in the server's clock, when the player stands, when the
-- menu can be pressed, when he presses it and when he first moves; then runs him 60 s along the road and watches the ground ahead of him.
--   Call:Invoke("run", { altar, altar, ... })   the road he takes, as soon as no screen is up and he is within 200 studs of its first altar
--   Call:Invoke("gate")                          he has been set onto the lobby gate: walk into it
--   Call:Invoke("read")                          everything so far, as JSON
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local Overworld = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("Overworld"))
local plr = Players.LocalPlayer
local gui = plr:WaitForChild("PlayerGui")
local LENGTH, AHEAD = 60, { 32, 64, 128, 256, 512 }
local SCREENS = { "AsurasPathLoading", "AsuraTitle", "AsuraCreation", "AsuraPrologue" }
local events, out = {}, { events = events, waits = {}, missing = {}, frames = 0, slowest = 0 }
local function say(what) table.insert(events, { workspace:GetServerTimeNow(), what }) end
say("watching")

local function body()
	local c = plr.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
end
local params = RaycastParams.new()
params.IgnoreWater = false
local function solid(at, drop)
	params.FilterDescendantsInstances = { plr.Character }
	return workspace:Raycast(at, Vector3.new(0, -drop, 0), params) ~= nil
end
local function busy() -- a screen that takes the keys from him
	for _, name in SCREENS do
		local g = gui:FindFirstChild(name)
		if g and g.Enabled then return true end
	end
	return false
end

-- The road: the terrain's own road points between the altars, as { x, z, y, studs from the start }.
local road, want
local function lay(names)
	road = {}
	for i = 2, #names do
		for _, r in Overworld.terrainData().Roads do
			local back = r.A == names[i] and r.B == names[i - 1]
			if back or (r.A == names[i - 1] and r.B == names[i]) then
				for k = 1, #r.Points do
					local p, last = r.Points[if back then #r.Points + 1 - k else k], road[#road]
					table.insert(road, { p[1], p[2], p[3], if last then last[4] + math.sqrt((p[1] - last[1]) ^ 2 + (p[2] - last[2]) ^ 2) else 0 })
				end
			end
		end
	end
end
local function along(s)
	for k = 2, #road do
		local a, b = road[k - 1], road[k]
		if b[4] >= s and b[4] > a[4] then
			local t = (s - a[4]) / (b[4] - a[4])
			return Vector3.new(a[1] + (b[1] - a[1]) * t, a[3] + (b[3] - a[3]) * t, a[2] + (b[2] - a[2]) * t)
		end
	end
	return Vector3.new(road[#road][1], road[#road][3], road[#road][2])
end

local stood, pressable, prologue, free, last, began, at, look, probe, wait = false, false, false, false, nil, nil, 0, nil, 0, nil
RunService:BindToRenderStep("QA_LoadingWatch", Enum.RenderPriority.Last.Value, function(dt)
	local root, humanoid = body()
	local now = workspace:GetServerTimeNow()
	local title = gui:FindFirstChild("AsuraTitle")
	local button = title and title.Enabled and title:FindFirstChild("Begin Journey", true)
	if button and not pressable and button.Visible and button.TextTransparency <= 0.05 then
		pressable = true
		say("menu")
		button.Activated:Once(function() say("pressed") end)
	end
	prologue = prologue or gui:FindFirstChild("AsuraPrologue") ~= nil -- the last of the screens, for newcomer and returning player alike
	if not free and prologue and not busy() then free = true; say("no screen") end
	if not root or not humanoid then return end
	if last and (root.Position - last).Magnitude > 128 then
		say(string.format("moved %d studs", (root.Position - last).Magnitude))
		stood = false
	end
	last = root.Position
	if not stood and not plr.GameplayPaused and solid(root.Position, 24) then
		stood = true
		say(string.format("stands at %d, %d", root.Position.X, root.Position.Z))
	end
	if not want or not free or out.done then return end
	if not began then
		if (root.Position - along(0)).Magnitude > 200 then
			if want == "gate" then humanoid:Move(root.CFrame.LookVector, false) end -- set onto the lobby gate: a step makes it feel him
			return
		elseif not stood then return end
		for s = 0, 200, 4 do if (along(s) - root.Position).Magnitude < (along(at) - root.Position).Magnitude then at = s end end
		began = { now, root.Position }
	end
	-- One frame of the run: toward the road 24 studs ahead, by his own legs, the camera behind him.
	while at < road[#road][4] and (along(at) - root.Position).Magnitude < 24 do at += 2 end
	local to = (along(at) - root.Position) * Vector3.new(1, 0, 1)
	to = if to.Magnitude > 0.1 then to.Unit else root.CFrame.LookVector
	look = if look then look:Lerp(to, math.min(1, dt * 3)).Unit else to
	humanoid:Move(to, false)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.yAxis * 7 - look * 15, root.Position + Vector3.yAxis * 3 + look * 20)
	if not out.first and (root.Position - began[2]).Magnitude > 1.5 then out.first = now; say("first steps") end
	out.frames += 1
	out.slowest = math.max(out.slowest, dt)
	-- Standing still while he wants to run is a wait, and it has a cause.
	local pace = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	local held = plr.GameplayPaused or root.Anchored or humanoid.WalkSpeed < 1
	if held or pace < 4 then
		local cause = if plr.GameplayPaused then "pause screen" elseif held then "held still" elseif not solid(root.Position + look * 8 + Vector3.yAxis * 30, 120) then "no ground" else "in his way"
		wait = wait or { now, 0, cause }
		wait[2], wait[3] = now - wait[1], if wait[3] == "in his way" then cause else wait[3]
		if cause == "in his way" and now - wait[1] > 0.8 then humanoid.Jump = true end
	elseif wait then
		table.insert(out.waits, { wait[1] - began[1], wait[2], wait[3] })
		wait = nil
	end
	probe += dt
	if probe >= 0.25 then
		probe = 0
		for _, d in AHEAD do
			local p = along(at + d)
			local cell = out.missing[tostring(d)] or { 0, 0 }
			cell[1] += 1
			if not solid(p + Vector3.yAxis * 60, 200) then cell[2] += 1 end
			out.missing[tostring(d)] = cell
		end
	end
	if now - began[1] >= LENGTH then
		if wait then table.insert(out.waits, { wait[1] - began[1], wait[2], wait[3] }) end
		out.done, out.studs, out.ran = true, at, now - began[1]
		say("run over")
		humanoid:Move(Vector3.zero)
	end
end)

local call = Instance.new("BindableFunction")
call.Name = "Call"
call.OnInvoke = function(op, names)
	if op == "gate" then want = "gate"; return "steps in" end
	if op == "run" then lay(names); want = "road"; return string.format("%d studs of road", road[#road][4]) end
	return game:GetService("HttpService"):JSONEncode(out)
end
call.Parent = script
