--!nonstrict
-- Studio-only look trial for tools/qa/anselm_take.py: today's saved place with ShenLakeController's dark glass water and Footsteps'
-- step rings laid over it, so both can be judged before they land. Injected during Play, never saved. Workspace attribute LakeLook: true
-- turns it on; LakeLookCam: true gives the low side camera; StormEar: true tries Skarn's storm sounds. The numbers are copies: change them there first.
if not game:GetService("RunService"):IsStudio() then return end
local Shared = game:GetService("ReplicatedStorage").AsurasPath.Shared
local SfxCues, Assets = require(Shared.SfxCues), require(Shared.PresentationAssets)
local top = require(Shared.Overworld).shenLake().StillTop
local terrain = workspace.Terrain
local spot = Instance.new("Attachment")
spot.Name, spot.Parent = "LakeLookRings", terrain
local e = Instance.new("ParticleEmitter")
e.Texture, e.Rate, e.LockedToPart = Assets.Textures.Shockwave, 0, false
e.Orientation, e.EmissionDirection, e.Speed = Enum.ParticleOrientation.VelocityPerpendicular, Enum.NormalId.Top, NumberRange.new(0.01)
e.Lifetime, e.Rotation = NumberRange.new(0.8, 1.7), NumberRange.new(0, 360)
e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.4, 3.4), NumberSequenceKeypoint.new(1, 6) })
e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.55), NumberSequenceKeypoint.new(1, 1) })
e.Color, e.LightEmission, e.LightInfluence = ColorSequence.new(Color3.fromRGB(176, 192, 200)), 0.1, 1
e.Parent = spot
local gaits, rings, fighters = {}, 0, nil
local boss, look = nil, 0
-- LakeLookCam: true holds a low camera beside the two fighters, a little over the water, to see the waterline and any mirror image
game:GetService("RunService"):BindToRenderStep("LakeLookCam", Enum.RenderPriority.Last.Value, function()
	if workspace:GetAttribute("LakeLookCam") ~= true then return end
	local me = game:GetService("Players").LocalPlayer.Character
	local root = me and me.PrimaryPart
	if not (boss and boss.Parent) and os.clock() > look then
		look, boss = os.clock() + 1, nil
		for _, d in workspace:GetDescendants() do
			if d:IsA("Humanoid") and d.Parent:GetAttribute("AsuraEncounter") == "GrandmasterShen" then boss = d.Parent end
		end
	end
	local other = boss and boss.PrimaryPart
	if not root or not other then return end
	local line = (other.Position - root.Position) * Vector3.new(1, 0, 1)
	local mid = Vector3.new((root.Position.X + other.Position.X) / 2, top, (root.Position.Z + other.Position.Z) / 2)
	local side = if line.Magnitude > 0.1 then line.Unit:Cross(Vector3.yAxis) else Vector3.zAxis
	workspace.CurrentCamera.CFrame = CFrame.lookAt(mid + side * 13 + Vector3.yAxis * 2, mid + Vector3.yAxis * 1.6)
end)
-- StormEar: true plays Skarn's four storm-eye sounds from where the eye hangs (150 out, 48 up), first as the saved place plays
-- them and then as WyrmEffects.skySound does, and writes how loud each one reached the player into StormEarRows.
workspace:GetAttributeChangedSignal("StormEar"):Connect(function()
	if workspace:GetAttribute("StormEar") ~= true then return end
	local Audio = require(game:GetService("Players").LocalPlayer.PlayerScripts:FindFirstChild("SpatialAudio", true))
	local keys, rows = { "Skarn_StormGather", "Skarn_EyeDrone", "Skarn_EyeOpen", "Skarn_ThunderRoll" }, {}
	Audio.preload(keys)
	task.wait(4)
	for _, way in { "today", "new" } do
		local eye = workspace.CurrentCamera.CFrame.Position + Vector3.new(150, 48, 0)
		local playing, loud = {}, {}
		for _, key in keys do
			local s = Audio.at(key, eye, 0.6)
			if s and way == "new" then s.RollOffMinDistance, s.RollOffMaxDistance = 250, 760 end
			playing[key], loud[key] = s, if s then 0 else -1
		end
		local stop = os.clock() + 3
		while os.clock() < stop do
			for key, s in playing do if s.Parent then loud[key] = math.max(loud[key], s.PlaybackLoudness) end end
			task.wait()
		end
		for _, key in keys do table.insert(rows, string.format("%s %s %.0f", way, key, loud[key])) end
	end
	workspace:SetAttribute("StormEarRows", table.concat(rows, "; "))
end)
while true do
	local dt = task.wait()
	if workspace:GetAttribute("LakeLook") ~= true then continue end
	if not fighters then -- searched once: the world is large, and both fighters are already here
		fighters = {}
		for _, d in workspace:GetDescendants() do
			if d:IsA("Humanoid") then table.insert(fighters, d) end
		end
	end
	terrain.WaterReflectance, terrain.WaterTransparency, terrain.WaterColor = 1, 0.12, Color3.fromRGB(9, 17, 19)
	for _, h in fighters do
		local m, root = h.Parent, h.RootPart
		if not m or not root or math.abs(root.Position.Y - top) > 12 then continue end
		gaits[m] = gaits[m] or { L = {}, R = {} }
		for side, name in SfxCues.FootPart do
			local foot = m:FindFirstChild(name)
			if foot and SfxCues.footLanded(gaits[m][side], root.CFrame:PointToObjectSpace(foot.Position).Y / m:GetScale(), dt) then
				spot.WorldPosition = Vector3.new(foot.Position.X, top + 0.05, foot.Position.Z)
				e:Emit(2)
				rings += 1
				workspace:SetAttribute("LakeLookRings", rings)
			end
		end
	end
end
