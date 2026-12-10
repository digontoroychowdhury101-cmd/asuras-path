--!nonstrict
-- Unmapped Studio-only client half of tools/qa/WuCourtMultiClient.server.luau (queue item 24b). Insert it as a LocalScript in
-- StarterPlayerScripts during Play (never saved), with the RemoteEvent "WuCourtQA" in ReplicatedStorage.
-- On the server's cue it holds the character beside the boss, or reports flat values: whether the boss model is present, the
-- animation track(s) it is playing now (names and TimePosition), the distance, the skin template, and the tracks seen at each
-- attack start since the last report. Observes only; functional checks, no timing, so it works with two real clients.
-- Optional camera hold (ReplicatedStorage attribute WuCourtQA_Camera, read live): "Wu" is a close-up of Sovereign Wu in her court,
-- "Bull" a close-up of the Iron Bull (the Horned Bulwark, look key IronBull, fought in the Twin Sentinels' court; start the server
-- half with ReplicatedStorage attribute WuCourtQA_Boss = "TwinSentinels"). The hold follows tools/qa/QA_CourtCameraHold.client.luau:
-- the title shot never ends in a test window nobody can press Begin Journey in, so the camera is set each render step.
-- The title screen still covers the view: run tools/qa/pass_title.py after launch to click through it as a player does
-- (a LocalScript cannot send VirtualInputManager input: "lacking capability RobloxScript", 11 Dec).
if not game:GetService("RunService"):IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")

local event = RS:WaitForChild("WuCourtQA", 120)
if not event then return end

local LOOKS = { Wu = "SovereignWu", Bull = "IronBull" }
local REPORT_LOOK = if RS:GetAttribute("WuCourtQA_Boss") == "TwinSentinels" then "IronBull" else "SovereignWu"
local RANGE = 700 -- the camera hold applies only within this distance of the character

local function findBoss(look)
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("AsuraLookKey") == look and d:FindFirstChildOfClass("Humanoid") then return d end
	end
	return nil
end

-- Track names come from the actor's AsuraBossAnimation_<name> attributes (the id -> name map BullClipProbe also uses).
local function trackList(model)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then return "no_animator" end
	local names = {}
	for k, v in model:GetAttributes() do
		if string.sub(k, 1, 19) == "AsuraBossAnimation_" and type(v) == "string" then names[v] = string.sub(k, 20) end
	end
	local out = {}
	for _, t in animator:GetPlayingAnimationTracks() do
		table.insert(out, string.format("%s@%.3f", names[t.Animation.AnimationId] or t.Animation.AnimationId, t.TimePosition))
	end
	return if #out > 0 then table.concat(out, ",") else "none"
end

-- Tracks at each attack start the client sees (the telegraph attribute replicates), kept until the next report.
local attackLog, watched = {}, {}
local function watch()
	local model = findBoss(REPORT_LOOK)
	if not model or watched[model] then return end
	watched[model] = true
	model:GetAttributeChangedSignal("AsuraTelegraph"):Connect(function()
		local raw = model:GetAttribute("AsuraTelegraph")
		local f = if type(raw) == "string" then string.split(raw, "|") else nil
		if not f or not f[2] or #attackLog >= 40 then return end
		table.insert(attackLog, string.format("%s[%s]", f[2], trackList(model)))
		task.delay(0.3, function() if #attackLog < 40 then table.insert(attackLog, string.format("%s+0.3s[%s]", f[2], trackList(model))) end end)
	end)
end
task.spawn(function()
	while player.Parent do
		watch()
		task.wait(1)
	end
end)

Run:BindToRenderStep("WuCourtQACam", Enum.RenderPriority.Last.Value + 5, function()
	local mode = RS:GetAttribute("WuCourtQA_Camera")
	local look = LOOKS[mode]
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not look or not camera or not root then return end
	local model = findBoss(look)
	if not model then return end
	local pivot = model:GetPivot().Position
	if (pivot - root.Position).Magnitude > RANGE then return end
	local box, size = model:GetBoundingBox() -- includes AsuraBossSkin: P2's robe is far wider than the humanoid's scale says
	local h = math.max(size.Y, 4)
	local away = Vector3.new(root.Position.X - pivot.X, 0, root.Position.Z - pivot.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else Vector3.zAxis
	-- Close-up: the whole figure from her chest height, back past the robe's reach. A ray keeps a wall out of the shot.
	local focus = box.Position
	local at = focus + away * math.max(1.6 * h, size.X, size.Z) + Vector3.new(0, 0.15 * h, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model, character }
	local hit = workspace:Raycast(focus, at - focus, params)
	if hit then at = hit.Position + (focus - hit.Position).Unit * 0.5 end
	camera.CFrame = CFrame.lookAt(at, focus)
end)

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
	elseif op == "Report" then
		local model = findBoss(REPORT_LOOK)
		local skin = model and model:FindFirstChild("AsuraBossSkin")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		local shown, bones = 0, 0
		if skin then
			for _, d in skin:GetDescendants() do
				if d:IsA("MeshPart") and d.Transparency < 1 then shown += 1 elseif d:IsA("Bone") then bones += 1 end
			end
		end
		local count = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("Model") and d:GetAttribute("AsuraLookKey") == REPORT_LOOK then count += 1 end
		end
		event:FireServer("Report", {
			look = REPORT_LOOK,
			boss_present = model ~= nil,
			boss_models = count,
			distance = if model and root then string.format("%.1f", (model:GetPivot().Position - root.Position).Magnitude) else "n/a",
			phase = model and model:GetAttribute("AsuraBossPhase") or "nil",
			health = if humanoid then string.format("%.0f/%.0f", humanoid.Health, humanoid.MaxHealth) else "n/a",
			skin_status = model and model:GetAttribute("AsuraSkinStatus") or "nil",
			skin_template = skin and skin:GetAttribute("Template") or "none",
			skin_meshparts_shown = shown,
			skin_bones = bones,
			animation_playing_attr = model and model:GetAttribute("AsuraAnimationPlaying") or "nil",
			tracks_now = trackList(model),
			attack_tracks = if #attackLog > 0 then table.concat(attackLog, ";") else "none",
			camera_mode = RS:GetAttribute("WuCourtQA_Camera") or "none",
		})
		table.clear(attackLog)
	end
end)
local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
