--!nonstrict
-- Bellwood v21 tree, two-player Play check, client half (temporary, in memory only). Reports what this client has of the tree
-- at the station the server placed it on, and five seconds of frame times looking at the temple. See the server half.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local event = RS:WaitForChild("BellwoodQA", 120)
if not event then return end
local player = Players.LocalPlayer
local KIT = "Bellwood_ColossalTemple"
local LABELS = { "__Roots", "__CrownShoots", "__Crown", "__BarkTwigs" }

local function treeReport()
	local out = { tree = 0, empty = 0, grip = false, meshParts = 0 }
	local map = workspace:FindFirstChild("Map_Overworld")
	local landmark = map and map:FindFirstChild("Landmark_Bellwood", true)
	local pack = landmark and landmark:FindFirstChild(KIT)
	local kit = pack and pack:FindFirstChild(KIT)
	out.grip = pack ~= nil and pack:FindFirstChild("Bellwood_RootGrip") ~= nil
	if not kit then return out end
	for _, d in kit:GetChildren() do
		if d:IsA("MeshPart") then
			out.meshParts += 1
			for _, label in LABELS do
				if string.find(d.Name, label, 1, true) then
					out.tree += 1
					local sa = d:FindFirstChildOfClass("SurfaceAppearance")
					-- a game script may not read SurfaceAppearance maps, so only their presence is checked here
					if d.MeshId == "" or not sa then out.empty += 1 end
					break
				end
			end
		end
	end
	return out
end

event.OnClientEvent:Connect(function(op, station, foot)
	if op ~= "Report" then return end
	local ok, err = pcall(function()
		local camera = workspace.CurrentCamera
		if station == "temple" then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(foot * Vector3.new(0, 45, 580), foot * Vector3.new(0, 320, -85))
		end
		task.wait(2)
		local samples, elapsed = {}, 0
		while elapsed < 5 do
			local dt = run.RenderStepped:Wait()
			elapsed += dt
			table.insert(samples, dt * 1000)
		end
		table.sort(samples)
		local report = treeReport()
		report.station = station
		report.avgFps = math.round(#samples / elapsed * 10) / 10
		report.p95Ms = math.round(samples[math.ceil(#samples * .95)])
		camera.CameraType = Enum.CameraType.Custom
		event:FireServer("Report", report)
	end)
	if not ok then event:FireServer("Report", { station = station, error = tostring(err) }) end
end)
event:FireServer("Ready")
