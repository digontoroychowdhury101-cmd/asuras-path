--!nonstrict
-- Studio-only client half of tools/qa/HitFeelCapture.server.luau (Combat Systems, 10 Dec 2026). Holds a fixed side camera
-- on the player and the dummy, hides the player list and the player's own name (the account name), and logs every
-- whoosh this client starts (stock light/heavy whoosh or the swipe cuts) at server time, sent on the server's "Report".
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
if not Run:IsStudio() then return end
local player = Players.LocalPlayer
local remote = RS:WaitForChild("HitFeelQA", 900)
if not remote then return end
local scripts = player:WaitForChild("PlayerScripts")
local module = scripts:FindFirstChild("SpatialAudio", true)
for _ = 1, 600 do -- the controllers load after this script starts
	if module then break end
	task.wait(0.1)
	module = scripts:FindFirstChild("SpatialAudio", true)
end
local audio = require(module)
local keys = {}
for _, key in { "GithubWhooshLight", "GithubWhooshHeavy", "SwipeLight", "SwipeHeavy", "SwipeArt" } do
	local id = audio.id(key)
	if id ~= "" then keys[id] = key end
end
local whooshes = {}
workspace.DescendantAdded:Connect(function(d)
	if not d:IsA("Sound") then return end
	local at = workspace:GetServerTimeNow()
	task.defer(function() -- the id may be set after the Sound is parented
		if d.Parent and d.Parent.Name == "AsuraAudioSource" then
			table.insert(whooshes, { key = keys[d.SoundId] or d.SoundId, at = at, playing = d.IsPlaying })
		end
	end)
end)
remote.OnClientEvent:Connect(function() remote:FireServer(whooshes) end)
repeat task.wait(0.5) until RS:GetAttribute("HitFeelQA_Status") == "ready"
pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
local camera = workspace.CurrentCamera
Run:BindToRenderStep("HitFeelQACamera", Enum.RenderPriority.Last.Value + 1, function()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	if not root then return end
	camera.CameraType = Enum.CameraType.Scriptable
	-- side on, 13.5 studs out at FOV 50, chest height: each 5-stud fighter is about 0.4 of the frame height (orchestrator 11 Dec: 12 to 15 out, a third or more)
	camera.FieldOfView = 50
	local gui = player:FindFirstChildOfClass("PlayerGui") -- the title screen covers the view until Begin Journey
	-- The opening flow's screens stay, so Begin Journey can still be clicked (tools/qa/OpeningFlow.luau) and the take is not under title lighting.
	local flow = { AsuraTitle = true, AsuraCreation = true, AsuraPrologue = true }
	if gui then for _, g in gui:GetChildren() do if g:IsA("ScreenGui") and not flow[g.Name] then g.Enabled = false end end end
	local dummy = workspace:FindFirstChild("QA_HitFeelDummy", true)
	local other = dummy and dummy:FindFirstChild("HumanoidRootPart")
	if not other then return end
	local mid = (root.Position + other.Position) / 2 + Vector3.new(0, 0.5, 0)
	local across = (other.Position - root.Position) * Vector3.new(1, 0, 1)
	local side = if across.Magnitude > 0.1 then across.Unit:Cross(Vector3.yAxis) else Vector3.xAxis
	-- The sun's side lights them from the front (11 Dec: a low sun behind left two silhouettes); a wall in the way
	-- sends the camera to the other side, or in front of the wall.
	if side:Dot(game:GetService("Lighting"):GetSunDirection()) < 0 then side = -side end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Instance, dummy :: Instance }
	local reach = 13.5
	for _, s in { side, -side } do
		local hit = workspace:Raycast(mid, (s * 11 + Vector3.new(0, 1.5, 0)).Unit * 13.5, params)
		if not hit then side, reach = s, 13.5; break end
		if hit.Distance - 0.5 > reach or reach == 13.5 then side, reach = s, math.max(3, hit.Distance - 0.5) end
	end
	camera.CFrame = CFrame.lookAt(mid + (side * 11 + Vector3.new(0, 1.5, 0)).Unit * reach, mid)
end)
