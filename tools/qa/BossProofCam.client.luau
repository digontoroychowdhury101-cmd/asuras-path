--!nonstrict
-- Studio-only camera and log for tools/qa/boss_proof_take.py. Workspace attribute ProofCam: "sky" looks up over the court from the
-- player's head; anything else leaves the game's own camera. ProofFrames: every frame over 80 ms since it was last set to "", with the
-- boss's attack at that moment. ProofSky: the hour, stars and cloud the player's sky has. Never saved.
if not game:GetService("RunService"):IsStudio() then return end
local Run, Lighting = game:GetService("RunService"), game:GetService("Lighting")
Run:BindToRenderStep("ProofCam", Enum.RenderPriority.Last.Value, function()
	if workspace:GetAttribute("ProofCam") ~= "sky" then return end
	local me = game:GetService("Players").LocalPlayer.Character
	local root = me and me.PrimaryPart
	if root then workspace.CurrentCamera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 3, 12), root.Position + Vector3.new(0, 20, -28)) end
end)
Run.RenderStepped:Connect(function(dt)
	if dt < 0.08 then return end
	local move = ""
	for _, m in game:GetService("CollectionService"):GetTagged("ProofBoss") do move = tostring(m:GetAttribute("AsuraTelegraph") or m:GetAttribute("AsuraBossAttack")) end
	workspace:SetAttribute("ProofFrames", string.sub(tostring(workspace:GetAttribute("ProofFrames") or "") .. string.format("%.1f s: %d ms %s; ", os.clock() % 1000, dt * 1000, move), -3000))
end)
while true do
	local sky, clouds = Lighting:FindFirstChildOfClass("Sky"), workspace.Terrain:FindFirstChildOfClass("Clouds")
	workspace:SetAttribute("ProofSky", string.format("hour %.2f, stars %d, cloud %.2f", Lighting.ClockTime, if sky then sky.StarCount else -1, if clouds then clouds.Cover else -1))
	task.wait(0.5)
end
