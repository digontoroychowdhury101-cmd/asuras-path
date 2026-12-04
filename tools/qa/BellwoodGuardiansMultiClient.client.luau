--!nonstrict
-- Bellwood guardians and footings, Play check, client half (temporary, in memory only; never saved). Reports what this
-- client has of the two colossal guardians (front) and the 17 side and rear footings (LandmarkLayout) at the station the
-- server holds it on. See BellwoodGuardiansMultiClient.server.luau.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local event = RS:WaitForChild("GuardianQA", 120)
if not event then return end
local player = Players.LocalPlayer

local function report()
	local out = { guardians = {}, footings = 0, footingMeshParts = 0, emptyMeshes = 0, missingSurface = 0 }
	local map = workspace:FindFirstChild("Map_Overworld")
	local landmark = map and map:FindFirstChild("Landmark_Bellwood", true)
	if not landmark then out.landmark = false return out end
	for _, d in landmark:GetDescendants() do
		if d:IsA("Model") then
			local guardian = string.match(d.Name, "^Bellwood_ColossalGuardian(%a+)$")
			local footing = string.sub(d.Name, 1, 16) == "Bellwood_Footing"
			if guardian or footing then
				local meshes = 0
				for _, m in d:GetDescendants() do
					if m:IsA("MeshPart") then
						meshes += 1
						if m.MeshId == "" then out.emptyMeshes += 1 end
						if not m:FindFirstChildOfClass("SurfaceAppearance") then out.missingSurface += 1 end
					end
				end
				if guardian then
					local cf, size = d:GetBoundingBox()
					out.guardians[guardian] = string.format("meshes %d, height %.1f, bottom %.1f", meshes, size.Y, cf.Y - size.Y / 2)
				else
					out.footings += 1
					out.footingMeshParts += meshes
				end
			end
		end
	end
	return out
end

event.OnClientEvent:Connect(function(op, station)
	if op ~= "Report" then return end
	local ok, data = pcall(report)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	event:FireServer("Report", { station = station, ok = ok, data = data, at = hrp and string.format("%.0f,%.0f,%.0f", hrp.Position.X, hrp.Position.Y, hrp.Position.Z) })
end)
repeat task.wait(0.5) until player.Character and player.Character:FindFirstChild("HumanoidRootPart")
event:FireServer("Ready")
