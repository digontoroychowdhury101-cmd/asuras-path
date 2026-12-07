--!nonstrict
-- win-134 Frostmere two-player Play check, client half (temporary, in memory only). Reports which Ice Dragon or
-- Observatory pieces this client has, and whether each MeshPart carries its SurfaceAppearance. See
-- FrostmereMultiClient.server.luau.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local event = RS:WaitForChild("FrostmereQA", 120)
if not event then return end
local player = Players.LocalPlayer

local function at() return player.Character and player.Character:FindFirstChild("HumanoidRootPart") and player.Character.HumanoidRootPart.Position end

local function site(prefix, radius)
	local here = at()
	local models, meshParts, finished, names = 0, 0, 0, {}
	local dressing = workspace:FindFirstChild("Map_Overworld") and workspace.Map_Overworld:FindFirstChild("BiomeDressing")
	if not dressing then return { models = 0, meshParts = 0, surfaceAppearances = 0, names = {}, note = "no BiomeDressing folder" } end
	for _, d in dressing:GetDescendants() do
		if d:IsA("Model") and string.sub(d.Name, 1, #prefix) == prefix and (d:GetPivot().Position - here).Magnitude < radius then
			models += 1
			table.insert(names, d.Name)
			for _, m in d:GetDescendants() do
				if m:IsA("MeshPart") then
					meshParts += 1
					if m:FindFirstChildOfClass("SurfaceAppearance") then finished += 1 end
				end
			end
		end
	end
	table.sort(names)
	return { models = models, meshParts = meshParts, surfaceAppearances = finished, names = names }
end

local checks = {
	dragon = function() return site("Dragon_", 500) end,
	observatory = function() return site("Obs_", 400) end,
}

event.OnClientEvent:Connect(function(op, station)
	if op ~= "Report" then return end
	local ok, data = pcall(checks[station])
	local here = at()
	event:FireServer("Report", { station = station, ok = ok, data = data, at = here and string.format("%.0f,%.0f,%.0f", here.X, here.Y, here.Z) })
end)
repeat task.wait(0.5) until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
event:FireServer("Ready")
