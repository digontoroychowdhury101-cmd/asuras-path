--!nonstrict
-- Unmapped Studio-only client half of tools/qa/TitanGaitMultiClient.server.luau. On the server's cue: holds the character
-- at a placed spot, or samples the Titan's toes every rendered frame and reports how far the planted one slides and how
-- high it stands over the terrain. The planted toe is the lower of L_Toes and R_Toes above the ground under each; a
-- frame counts when the same toe was lower in the frame before (handover frames are left out) and the body moved.
-- When tools/qa/FootPlants.luau is injected as ReplicatedStorage.QA_FootPlants (the single-client slip probe), it also
-- keeps every frame's toe positions and reports each plant's slide and sink in studs (FootPlants.summarize).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local event = RS:WaitForChild("TitanGaitQA", 120)
if not event or not Run:IsStudio() then return end

local function titan()
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and (d:GetAttribute("AsuraLookKey") == "SlumberingTitan" or d:GetAttribute("AsuraEncounter") == "SlumberingTitan")
			and d:FindFirstChildOfClass("Humanoid") then return d end
	end
	return nil
end

local function pct(list, q)
	if #list == 0 then return nil end
	table.sort(list)
	return math.round(list[math.clamp(math.ceil(q * #list), 1, #list)] * 1000) / 1000
end

local function sample(seconds)
	local model = titan()
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local toes = {}
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("Bone") and (d.Name == "L_Toes" or d.Name == "R_Toes" or d.Name == "L_Thigh") then toes[d.Name] = d end
		end
	end
	if not (root and toes.L_Toes and toes.R_Toes) then
		event:FireServer("Report", { bones = false, found = model ~= nil })
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { model }
	for _, p in Players:GetPlayers() do if p.Character then table.insert(skip, p.Character) end end
	params.FilterDescendantsInstances = skip
	local function clearance(pos)
		local hit = workspace:Raycast(pos + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
		return if hit then pos.Y - hit.Position.Y else nil
	end
	local slips, clears = {}, {}
	local frames, walking, travel = 0, 0, 0
	local swingMax = 0 -- L_Thigh's largest turn (degrees) from its rest, proof BossBones is posing the leg on this client
	-- frames where the body moved at least 1 stud a second but L_Thigh did not turn at all: a frozen leg carried along
	local moving, frozen, prevAngle = 0, 0, nil
	-- A test client still sits at the title camera (0, 6000, -24000) and BossBones rests a boss beyond 260 studs of the
	-- camera, so hold the camera beside him while sampling, as a player's camera would be; after TitleMotion's own step.
	local camera = workspace.CurrentCamera
	local savedType = camera.CameraType
	Run:BindToRenderStep("TitanGaitQACamera", Enum.RenderPriority.Last.Value + 1, function()
		camera.CameraType = Enum.CameraType.Scriptable
		local at = root.Position
		camera.CFrame = CFrame.lookAt(at + Vector3.new(0, 18, 70), at)
	end)
	local prevBody, prevToe, prevPos = nil, nil, nil
	local plantsModule = RS:FindFirstChild("QA_FootPlants")
	local FootPlants = plantsModule and require(plantsModule)
	local raw = {} -- FootPlants frames
	-- pace: how often his root's position reaches this client (it is drawn between updates only if interpolated)
	local updates, intervals, speedAtUpdate, anchoredFrames, lastPos, lastChange = 0, {}, {}, 0, root.Position, nil
	-- per moving second (perf-lag, 8 Dec 2026: dividing by the whole window counted the seconds he stood for an attack):
	-- an update within MOVING_GAP of the one before is in motion; a stall is a change after more than STALL_GAP unchanged that
	-- lands more than STALL_JUMP studs away (the server moved him while this client showed nothing)
	local MOVING_GAP, STALL_GAP, STALL_JUMP = 0.5, 0.15, 1
	local movingUpdates, movingSeconds, stalls = 0, 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < seconds do
		Run.RenderStepped:Wait()
		frames += 1
		local body = root.Position
		if root.Anchored then anchoredFrames += 1 end
		if (body - lastPos).Magnitude > 1e-4 then
			local now = os.clock()
			updates += 1
			if lastChange then
				local gap = now - lastChange
				table.insert(intervals, gap)
				if gap <= MOVING_GAP then movingUpdates += 1; movingSeconds += gap end
				if gap > STALL_GAP and ((body - lastPos) * Vector3.new(1, 0, 1)).Magnitude > STALL_JUMP then stalls += 1 end
			end
			local v = root.AssemblyLinearVelocity
			table.insert(speedAtUpdate, Vector3.new(v.X, 0, v.Z).Magnitude)
			lastChange, lastPos = now, body
		end
		if prevBody then travel += ((body - prevBody) * Vector3.new(1, 0, 1)).Magnitude end
		if toes.L_Thigh then
			local _, angle = toes.L_Thigh.Transform:ToAxisAngle()
			swingMax = math.max(swingMax, math.deg(angle))
			if prevBody and prevAngle and ((body - prevBody) * Vector3.new(1, 0, 1)).Magnitude > 1 / 60 then
				moving += 1
				if math.abs(math.deg(angle - prevAngle)) < 0.01 then frozen += 1 end
			end
			prevAngle = angle
		end
		local l, r = toes.L_Toes.TransformedWorldCFrame.Position, toes.R_Toes.TransformedWorldCFrame.Position
		local cl, cr = clearance(l), clearance(r)
		if FootPlants then
			-- airborne and the stride's pace as BossBones reads them (its own rule: anchored or |vy| > 12; speed from the velocity)
			local velocity = root.AssemblyLinearVelocity
			table.insert(raw, { t = os.clock(), bx = body.X, bz = body.Z, L = { x = l.X, y = l.Y, z = l.Z, c = cl },
				R = { x = r.X, y = r.Y, z = r.Z, c = cr },
				attack = model:GetAttribute("AsuraBossAttack") ~= nil or model:GetAttribute("AsuraKneeling") == true,
				air = root.Anchored or math.abs(velocity.Y) > 12, v = Vector3.new(velocity.X, 0, velocity.Z).Magnitude })
		end
		if cl and cr then
			local name = if cl <= cr then "L" else "R"
			local pos = if name == "L" then l else r
			if prevBody then
				local step = ((body - prevBody) * Vector3.new(1, 0, 1)).Magnitude
				if step > 0.05 and prevToe == name then
					walking += 1
					table.insert(slips, ((pos - prevPos) * Vector3.new(1, 0, 1)).Magnitude / step)
					table.insert(clears, math.min(cl, cr))
				end
			end
			prevToe, prevPos = name, pos
		else
			prevToe = nil
		end
		prevBody = body
	end
	local elapsed = os.clock() - t0
	Run:UnbindFromRenderStep("TitanGaitQACamera")
	camera.CameraType = savedType
	local plants, plantList = nil, nil
	if FootPlants then
		local list
		plants, list = FootPlants.summarize(raw)
		plantList = {}
		for i, p in list do
			if i > 40 then break end
			table.insert(plantList, { p.toe, p.frames, math.round(p.slide * 1000) / 1000, math.round(p.body * 100) / 100,
				math.round(p.sink * 1000) / 1000, math.round(p.clearMin * 1000) / 1000 })
		end
	end
	local clearMin = nil
	for _, c in clears do clearMin = if clearMin then math.min(clearMin, c) else c end
	event:FireServer("Report", {
		bones = true, frames = frames, walking = walking, fps = math.round(frames / elapsed),
		travel = math.round(travel * 10) / 10, thighSwing = math.round(swingMax * 10) / 10,
		endRoot = { root.Position.X, root.Position.Y, root.Position.Z }, endTime = workspace:GetServerTimeNow(),
		slipMedian = pct(slips, 0.5), slipP75 = pct(slips, 0.75), slipP90 = pct(slips, 0.9),
		clearP5 = pct(clears, 0.05), clearMedian = pct(clears, 0.5), clearP95 = pct(clears, 0.95),
		clearMin = clearMin and math.round(clearMin * 1000) / 1000,
		movingFrames = moving, frozenLegFrames = frozen,
		-- root position changes per second (whole window and while moving), stalls, the gaps (s), his velocity as read here
		pace = { updates = updates, updateHz = math.round(updates / elapsed * 10) / 10,
			movingHz = if movingSeconds > 0 then math.round(movingUpdates / movingSeconds * 10) / 10 else nil,
			movingSeconds = math.round(movingSeconds * 10) / 10, stalls = stalls, gapP50 = pct(intervals, 0.5),
			gapP90 = pct(intervals, 0.9), gapMax = pct(intervals, 1), speedAtUpdateP50 = pct(speedAtUpdate, 0.5),
			speedAtUpdateP90 = pct(speedAtUpdate, 0.9), anchoredFrames = anchoredFrames },
		plants = plants, plantList = plantList, -- per plant: toe, frames, slide, body travel, sink, lowest clearance (studs)
		distance = math.round((root.Position - (player.Character and player.Character:GetPivot().Position or root.Position)).Magnitude),
	})
end

event.OnClientEvent:Connect(function(op, arg)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if op == "Hold" then
		if character and root then
			character:PivotTo(arg)
			root.Anchored = true
		end
	elseif op == "Release" then
		if root then root.Anchored = false end
	elseif op == "Sample" then
		task.spawn(sample, arg)
	elseif op == "Fps" then
		task.spawn(function()
			local n, t0 = 0, os.clock()
			while os.clock() - t0 < 2 do Run.RenderStepped:Wait(); n += 1 end
			event:FireServer("Fps", math.round(n / (os.clock() - t0)))
		end)
	end
end)
local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
