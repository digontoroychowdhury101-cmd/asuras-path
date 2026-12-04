--!nonstrict
-- Unmapped Studio-only client half of tools/qa/BossScaleMultiClient.server.luau. On the server's cue: holds the character
-- at a placed spot, or reports what this client sees of Shen (Humanoid health caps, the "Sized for N" party tag).
local BOSS = game:GetService("ReplicatedStorage"):GetAttribute("BossScaleQA_Boss") or "GrandmasterShen" -- the boss under test
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local event = RS:WaitForChild("BossScaleQA", 120)
if not event or not game:GetService("RunService"):IsStudio() then return end

local function shen()
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and (d:GetAttribute("AsuraLookKey") == BOSS or d:GetAttribute("AsuraEncounter") == BOSS) and d:FindFirstChildOfClass("Humanoid") then return d end
	end
	return nil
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
	elseif op == "Leave" then
		game:GetService("StudioTestService"):LeaveTest()
	elseif op == "Report" then
		local model = shen()
		local shenRoot = model and model:FindFirstChild("HumanoidRootPart")
		local count = 0
		for _, d in workspace:GetDescendants() do
			if d:IsA("Model") and (d:GetAttribute("AsuraLookKey") == BOSS or d:GetAttribute("AsuraEncounter") == BOSS) then count += 1 end
		end
		local h = model and model:FindFirstChildOfClass("Humanoid")
		local gui = model and model:FindFirstChild("PartyScaleTag")
		local label = gui and gui:FindFirstChildOfClass("TextLabel")
		-- the skin this client sees (BossSkin parents it under the actor as AsuraBossSkin) and how many of its meshes show
		local skin = model and model:FindFirstChild("AsuraBossSkin")
		local skinShown = 0
		if skin then
			for _, d in skin:GetDescendants() do
				if d:IsA("MeshPart") and d.Transparency < 1 then skinShown += 1 end
			end
		end
		local anyTag = false
		for _, d in workspace:GetDescendants() do
			if d.Name == "PartyScaleTag" and d:IsA("BillboardGui") then anyTag = true break end
		end
		event:FireServer("Report", {
			found = model ~= nil, health = h and h.Health, maxHealth = h and h.MaxHealth,
			tag = label and label.Text, tagTransparency = label and label.TextTransparency,
			tagRunning = label ~= nil or anyTag or player:GetAttribute("AsuraClientReady") == true,
			distance = (model and root) and (model:GetPivot().Position - root.Position).Magnitude or nil,
			shenRoot = shenRoot and { math.round(shenRoot.Position.X), math.round(shenRoot.Position.Y), math.round(shenRoot.Position.Z) },
			me = root and { math.round(root.Position.X), math.round(root.Position.Y), math.round(root.Position.Z) },
			shenModels = count,
			skinStatus = model and model:GetAttribute("AsuraSkinStatus"), skinTemplate = skin and skin:GetAttribute("Template"),
			skinShown = skinShown, body = model and model:GetAttribute("AsuraBody"),
		})
	end
end)
local deadline = os.clock() + 180
repeat task.wait(0.2) until player:GetAttribute("AsuraClientReady") or os.clock() > deadline
event:FireServer("Ready")
