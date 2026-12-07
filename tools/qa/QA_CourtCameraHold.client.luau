--!strict
-- QA only. Never ship, never save into Development.
-- In a two-player Studio test the client windows never reach the MCP, so nobody can
-- press Begin Journey and the camera stays on the title shot. Effects culled by camera
-- distance (WyrmEffects culls past 760 studs) then never draw, and warning checks fail.
-- This holds each client's camera behind its own character while it is near the court.
-- Put it in StarterPlayer.StarterPlayerScripts before Play and remove it before any save.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local COURT = Vector3.new(-6400, 1643, -8250) -- Storm Crown court; change for another arena
local RANGE = 600

RunService:BindToRenderStep("QACourtCam", Enum.RenderPriority.Last.Value + 5, function()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if root and camera and (root.Position - COURT).Magnitude < RANGE then
		camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 24, 40), root.Position)
	end
end)
