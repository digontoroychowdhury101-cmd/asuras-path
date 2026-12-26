--!nonstrict
-- Studio QA, Play only (tools/qa/lake_light_take.py): hands the running EnvironmentController the unsaved one, so Workspace.AsuraLakeLook
-- works in today's place, and holds the camera. Workspace attributes: QA_Cam (a name of CAMS, or dx,dy,dz of a cave view; "" = the
-- player's), QA_Bare hides the fighters and the screen, QA_Faces = a folder under rbxasset://textures/asuras/look, QA_Sky lifts the camera out of the world.
local Players, Run, Lighting = game:GetService("Players"), game:GetService("RunService"), game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local controllers = Players.LocalPlayer.PlayerScripts:FindFirstChild("Controllers", true)
local Look = require(Shared:WaitForChild("LakeLook"))
local live, new = require(controllers.EnvironmentController), require(controllers:WaitForChild("QA_LakeEnvironment"))
live.Update = new.Update
local lake = require(Shared.Overworld).shenLake()
local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
local gate = Vector3.new(lake.Gate.Inside.X, lake.StillTop, lake.Gate.Inside.Z)
local feet = Look.lanterns()
local boss
local function him()
	if not (boss and boss.Parent) then
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and m:GetAttribute("AsuraEncounter") == "GrandmasterShen" and m.PrimaryPart then boss = m end
		end
	end
	return boss
end
local away = (gate - mid).Unit
local CAMS = {
	fight = function() return CFrame.lookAt(gate - away * 6 + Vector3.yAxis * 7, mid + Vector3.yAxis * 5) end,
	low = function() return CFrame.lookAt(mid + away * 30 + Vector3.yAxis * 1.6, feet[3].Position + Vector3.yAxis * 12) end,
	lantern = function() return CFrame.lookAt(feet[2].Position:Lerp(mid, 0.35) + Vector3.yAxis * 7, feet[2].Position + Vector3.yAxis * 11) end,
	vault = function() return CFrame.lookAt(mid + away * 40 + Vector3.yAxis * 6, mid - away * 120 + Vector3.yAxis * 110) end,
	wide = function() return CFrame.lookAt(gate + away * 60 + Vector3.yAxis * 45, mid) end,
	metal = function()
		local m = him()
		local root = m and m.PrimaryPart
		if not root then return nil end
		return CFrame.lookAt(root.Position + root.CFrame.LookVector * 9 + root.CFrame.RightVector * 4 + Vector3.yAxis * 2, root.Position + Vector3.yAxis)
	end,
}
local hidden, guis = false, {}
local function bare(on)
	if on == hidden then return end
	hidden = on
	if on then
		him() -- he may stand in the middle of the lake already
		for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled then g.Enabled = false; table.insert(guis, g) end
		end
	else
		for _, g in guis do g.Enabled = true end
		table.clear(guis)
	end
end
Run:BindToRenderStep("QA_LakeCam", Enum.RenderPriority.Last.Value + 1, function()
	local cam, name = workspace.CurrentCamera, workspace:GetAttribute("QA_Cam")
	bare(workspace:GetAttribute("QA_Bare") == true)
	if hidden then
		for _, m in { Players.LocalPlayer.Character, boss } do
			for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 end end
		end
	end
	if not name or name == "" then return end
	local x, y, z = string.match(name, "^(%-?%d),(%-?%d),(%-?%d)$")
	if x then
		local dir = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
		local from = if workspace:GetAttribute("QA_Sky") then mid + Vector3.yAxis * 60000 else mid + Vector3.yAxis * 6
		cam.FieldOfView = 90
		cam.CFrame = CFrame.lookAlong(from, dir, if dir.Y ~= 0 then Vector3.zAxis else Vector3.yAxis)
	else
		local at = CAMS[name]()
		cam.FieldOfView = 70
		if at then cam.CFrame = at end
	end
end)
workspace:GetAttributeChangedSignal("QA_Faces"):Connect(function()
	local folder, faces = workspace:GetAttribute("QA_Faces"), {}
	for _, side in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do faces[side] = `rbxasset://textures/asuras/look/{folder}/{side}.png` end
	Look.Faces = if folder then faces else nil
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky and folder and Look.on() then for side, id in faces do sky["Skybox" .. side] = id end end
end)
him()
workspace:SetAttribute("QA_LakeClient", true)
