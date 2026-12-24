--!nonstrict
-- Client, during Play, after EnemyCost.server.luau "stand": holds the camera, waits EC_Settle, reads EC_Seconds of frames.
-- cpu and gpu are Roblox's own render times, which a frame cap does not hide. Returns one JSON line.
local RS, Stats, UIS = game:GetService("RunService"), game:GetService("Stats"), game:GetService("UserInputService")
local cam = workspace.CurrentCamera
for _, g in game:GetService("Players").LocalPlayer.PlayerGui:GetChildren() do
	if g:IsA("ScreenGui") then g.Enabled = false end
end
local pose = CFrame.lookAt(workspace:GetAttribute("QA_CostEye"), workspace:GetAttribute("QA_CostTarget"))
RS:BindToRenderStep("QA_EnemyCost", Enum.RenderPriority.Last.Value + 50, function()
	cam.CameraType, cam.FieldOfView, cam.CFrame = Enum.CameraType.Scriptable, 70, pose
end)
-- A reading counts only when every foe is in the picture (24 Dec: the camera stood inside a pillar for a whole run).
local function inView()
	local foes, seen, skip = game:GetService("CollectionService"):GetTagged("QA_CostFoe"), 0, RaycastParams.new()
	skip.FilterDescendantsInstances = { game:GetService("Players").LocalPlayer.Character, table.unpack(foes) }
	for _, m in foes do
		local at = m:GetPivot().Position
		local _, on = cam:WorldToViewportPoint(at)
		if on and not workspace:Raycast(cam.CFrame.Position, at - cam.CFrame.Position, skip) then seen += 1 end
	end
	return seen
end
local lost = 0
local away = UIS.WindowFocusReleased:Connect(function() lost += 1 end)
task.wait(_G.EC_Settle or 8)
local before = inView()
local KEYS = { "SceneDrawcallCount", "ShadowsDrawcallCount", "SceneTriangleCount", "ShadowsTriangleCount" }
local rows, sums, t0 = { frame = {}, cpu = {}, gpu = {}, beat = {} }, {}, os.clock()
while os.clock() - t0 < (_G.EC_Seconds or 20) do
	table.insert(rows.frame, RS.RenderStepped:Wait() * 1000)
	table.insert(rows.cpu, Stats.RenderCPUFrameTime * 1000)
	table.insert(rows.gpu, Stats.RenderGPUFrameTime * 1000)
	table.insert(rows.beat, Stats.HeartbeatTimeMs)
	for _, k in KEYS do sums[k] = (sums[k] or 0) + (Stats :: any)[k] end
end
away:Disconnect()
local n, out = #rows.frame, {}
local function r(v) return math.round(v * 100) / 100 end
for name, list in rows do
	local total = 0
	for _, v in list do total += v end
	table.sort(list)
	out[name] = { mean = r(total / n), p99 = r(list[math.ceil(n * 0.99)]), max = r(list[n]) }
end
for k, v in sums do out[k] = math.round(v / n) end
out.frames, out.focusLost, out.inView = n, lost, math.min(before, inView())
out.quality = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name
pcall(function() out.editor = settings().Rendering.QualityLevel.Name end)
out.clock = r(game:GetService("Lighting").ClockTime)
out.memory = math.round(Stats:GetTotalMemoryUsageMb())
out.textures = math.round(Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsTexture))
out.meshes = math.round(Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.GraphicsMeshParts))
return game:GetService("HttpService"):JSONEncode(out)
