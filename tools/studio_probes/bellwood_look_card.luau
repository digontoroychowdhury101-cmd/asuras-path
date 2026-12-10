--!nonstrict
-- Bellwood look test card (docs/reference/creator-videos-2026-12-10/02_world_look.md, canon-world item 1).
-- A grey ball, a white ball and a neutral stone block on open meadow, seen from a fixed low camera, at a Clear 12.5 o'clock.
-- Run in the Client command bar (or MCP execute_luau, client context) of a single-client Play session, standing in Bellwood.
-- Everything is local to this client and gone when Play stops: nothing is saved and the server never sees it.
-- Then: _G.LookCard.place(), _G.LookCard.shot() holds the camera, screen_capture the frame, _G.LookCard.release().
-- Read the still with tools/look_readings.py (frame luma and saturation; block lit and shade faces).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Profiles = require(ReplicatedStorage.AsurasPath.Shared.EnvironmentProfiles)

-- Open flat Grass east of Bellwood, clear of client-only foliage dressing (Studio 10 Dec); place(spot) overrides.
local SPOT = Vector3.new(-3215, 131, -2125)
local HOUR = 12.5
local BLOCK, BALL = 6, 3.5 -- studs
local CAMERA_BACK, CAMERA_UP = 22, 3 -- a low camera, slightly upward at the block's middle

local card = {}
local folder

-- Overworld clock time t (seconds since the epoch) at HOUR on a day whose 300 s weather slot is fully Clear in Bellwood.
local function clearNoon(): number
	for day = 0, 200 do
		local t = (HOUR - Profiles.Clock.StartHour + 24) % 24 / 24 * Profiles.Clock.DayLength + day * Profiles.Clock.DayLength
		if (Profiles.weatherBlend({ Forest = 1 }, t).Clear or 0) >= 0.999 then return t end
	end
	error("no Clear Bellwood slot at this hour in 200 days")
end

local function ground(x: number, z: number): Vector3
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { Players.LocalPlayer.Character, folder }
	local hit = Workspace:Raycast(Vector3.new(x, 2000, z), Vector3.new(0, -4000, 0), params)
	assert(hit, "no ground under the spot")
	return hit.Position
end

local function part(name: string, shape: Enum.PartType, size: number, color: Color3, material: Enum.Material, cf: CFrame)
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.Color, p.Material = name, shape, Vector3.one * size, color, material
	p.Anchored, p.CanCollide, p.CastShadow, p.CFrame, p.Parent = true, false, true, cf, folder
	return p
end

-- Set the clock to a Clear HOUR (local to this client); the 1.2 s sun sweep settles in the wait.
local function noon()
	Workspace:SetAttribute("AsuraWorldEpoch", Workspace:GetServerTimeNow() - clearNoon())
	task.wait(2)
end

function card.place(spot: Vector3?)
	noon() -- the block is yawed against the noon sun
	if folder then folder:Destroy() end
	folder = Instance.new("Folder")
	folder.Name = "LookCard"
	folder.Parent = Workspace
	local feet = spot or SPOT or Players.LocalPlayer.Character:GetPivot().Position
	local base = ground(feet.X, feet.Z)
	-- Yaw the block so its sunward face sits 30 deg off the sun and its other visible face 120 deg off (in shade);
	-- the camera looks along the bisector of those two faces, so each fills about half the block's width.
	local sun = Lighting:GetSunDirection()
	local lit = math.atan2(sun.X, sun.Z) + math.rad(30)
	local view = lit + math.rad(45) -- direction from the block toward the camera
	part("Block", Enum.PartType.Block, BLOCK, Color3.fromRGB(150, 150, 150), Enum.Material.Slate,
		CFrame.new(base + Vector3.yAxis * BLOCK / 2) * CFrame.Angles(0, lit, 0))
	local across = Vector3.new(math.cos(view), 0, -math.sin(view)) -- perpendicular to the view, so the balls flank the block
	for _, spec in { { "GreyBall", Color3.fromRGB(128, 128, 128), -1 }, { "WhiteBall", Color3.fromRGB(240, 240, 240), 1 } } do
		local at = ground(base.X + across.X * spec[3] * 7, base.Z + across.Z * spec[3] * 7)
		part(spec[1], Enum.PartType.Ball, BALL, spec[2], Enum.Material.SmoothPlastic, CFrame.new(at + Vector3.yAxis * BALL / 2))
	end
	local eye = base + Vector3.new(math.sin(view), 0, math.cos(view)) * CAMERA_BACK
	card.eye = ground(eye.X, eye.Z) + Vector3.yAxis * CAMERA_UP
	card.at = base + Vector3.yAxis * BLOCK / 2
	print("[look-card] spot", base, "eye", card.eye, "sun", sun)
end

-- Back to the Clear HOUR (the clock runs 0.8 hours a minute) and hold the camera.
function card.shot(fov: number?)
	noon()
	local cf = CFrame.lookAt(card.eye, card.at)
	RunService:UnbindFromRenderStep("LookCardCam")
	-- every frame, after the game's own camera code, which otherwise takes the camera back
	RunService:BindToRenderStep("LookCardCam", Enum.RenderPriority.Last.Value + 10, function()
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov or 70
		camera.CFrame = cf
	end)
	task.wait()
	print("[look-card] clock", Lighting.ClockTime)
end

function card.release()
	RunService:UnbindFromRenderStep("LookCardCam")
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
end

function card.clear()
	card.release()
	if folder then folder:Destroy() end
	folder = nil
end

_G.LookCard = card
