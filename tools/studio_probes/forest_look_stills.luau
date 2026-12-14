--!nonstrict
-- forest-look stills (12 Dec 2026): fixed cameras along the start road (Gateway Glade -> Bell Terrace) at a Clear 12.5 o'clock,
-- so before and after frames match. Client context of a single-client Play, after Begin Journey and the terrain build
-- (Perf TerrainDone == TerrainTotal). Local to this client; nothing is saved.
-- _G.ForestStills.go(i) moves the character just behind camera i, sets the clock, holds the camera and hides the HUD;
-- then screen_capture; _G.ForestStills.release() gives the camera and HUD back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Overworld = require(ReplicatedStorage.AsurasPath.Shared.Overworld)
local Profiles = require(ReplicatedStorage.AsurasPath.Shared.EnvironmentProfiles)

local GLADE, TERRACE = Vector2.new(-2200, -1400), Vector2.new(-3000, -2000)
-- Distance along the glade -> terrace line: 30 = leaving the spawn, 180 = edge of the wood, 340 = under the canopy.
local SHOTS = { 30, 180, 340 }
local HOUR, EYE, AHEAD, LIFT = 12.5, 5.5, 60, 14
local stills = _G.ForestStills or { hidden = {} } -- keep the hidden HUD list across separate execute_luau runs

local function clearHour(): number
	for day = 0, 200 do
		local t = (HOUR - Profiles.Clock.StartHour + 24) % 24 / 24 * Profiles.Clock.DayLength + day * Profiles.Clock.DayLength
		if (Profiles.weatherBlend({ Forest = 1 }, t).Clear or 0) >= 0.999 then return t end
	end
	error("no Clear Bellwood slot at this hour in 200 days")
end

-- The point d studs along the line, slid sideways onto the road centre (highest road weight within 80 studs).
local function onRoad(d: number): (Vector2, Vector2)
	local dir = (TERRACE - GLADE).Unit
	local side = Vector2.new(-dir.Y, dir.X)
	local base, best, weight = GLADE + dir * d, GLADE + dir * d, -1
	for s = -80, 80, 4 do
		local p = base + side * s
		local _, road = Overworld.sampleAt(p.X, p.Y)
		if road > weight then best, weight = p, road end
	end
	return best, dir
end

local function ground(p: Vector2): Vector3
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { Players.LocalPlayer.Character }
	local hit = Workspace:Raycast(Vector3.new(p.X, 2000, p.Y), Vector3.new(0, -4000, 0), params)
	return if hit then hit.Position else Vector3.new(p.X, Overworld.heightAt(p.X, p.Y), p.Y)
end

function stills.go(i: number)
	local at, dir = onRoad(SHOTS[i])
	Players.LocalPlayer.Character:PivotTo(CFrame.new(ground(at - dir * 6) + Vector3.yAxis * 4)) -- behind the camera, out of frame
	Workspace:SetAttribute("AsuraWorldEpoch", Workspace:GetServerTimeNow() - clearHour())
	task.wait(8) -- streaming around the new spot, the weather sample and the sun sweep
	local eye = ground(at) + Vector3.yAxis * EYE
	local look = ground(at + dir * AHEAD) + Vector3.yAxis * LIFT
	for _, gui in Players.LocalPlayer.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(stills.hidden, gui)
		end
	end
	RunService:UnbindFromRenderStep("ForestStillsCam")
	-- every frame, after the game's own camera code, which otherwise takes the camera back
	RunService:BindToRenderStep("ForestStillsCam", Enum.RenderPriority.Last.Value + 10, function()
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 70
		camera.CFrame = CFrame.lookAt(eye, look)
	end)
	return string.format("shot %d at (%.0f, %.0f) eye Y %.1f", i, at.X, at.Y, eye.Y)
end

function stills.release()
	RunService:UnbindFromRenderStep("ForestStillsCam")
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	for _, gui in stills.hidden do gui.Enabled = true end
	table.clear(stills.hidden)
end

_G.ForestStills = stills
return stills
