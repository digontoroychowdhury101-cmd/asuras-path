-- The camera of the engine run's stills (tools/qa/engine_run.py): while workspace.EngineLens names a place the picture is taken from there, then the game has its own back.
-- Places by Cloud GPU (evidence/cloud-gpu/LIGHT_STILLS.md): near = 16 studs from him, past the player's side; temple = from the ring's middle; hall = from the temple down to the lake.
if not game:GetService("RunService"):IsStudio() then return end
while not workspace:GetAttribute("AsuraReady") do task.wait(0.2) end
local lake = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.Overworld).shenLake()
local mid = Vector3.new(lake.Arena.Center.X, lake.StillTop, lake.Arena.Center.Z)
local relic, flat = Vector3.new(lake.Relic.X, lake.Relic.Y, lake.Relic.Z), Vector3.new(1, 0, 1)
local onward = ((mid - relic) * flat).Unit
local facing = CFrame.fromEulerAnglesYXZ(math.rad(4), math.atan2(mid.X - relic.X, mid.Z - relic.Z), 0)
local places = {
	temple = CFrame.new(mid + Vector3.yAxis * 4.4 + facing:VectorToWorldSpace(Vector3.new(1.8, 0, 10.5))) * facing,
	hall = CFrame.lookAt(relic + onward * 74 + Vector3.yAxis * 11.5, mid),
}
local function near(): CFrame?
	local boss, me = game:GetService("CollectionService"):GetTagged("EngineBoss")[1], game:GetService("Players").LocalPlayer.Character
	if not boss or not me or not boss.PrimaryPart or not me.PrimaryPart then return nil end
	local him = boss.PrimaryPart.Position
	local eye = him + CFrame.Angles(0, math.rad(35), 0):VectorToWorldSpace(((me.PrimaryPart.Position - him) * flat).Unit) * 16
	return CFrame.lookAt(Vector3.new(eye.X, lake.StillTop + 5.5, eye.Z), Vector3.new(him.X, lake.StillTop + 5, him.Z))
end
game:GetService("RunService"):BindToRenderStep("EngineLens", Enum.RenderPriority.Last.Value + 2, function()
	local name, camera = workspace:GetAttribute("EngineLens"), workspace.CurrentCamera
	local at = if name == "near" then near() else places[name or ""]
	if at then camera.CFrame, camera.FieldOfView = at, 70 end
end)
