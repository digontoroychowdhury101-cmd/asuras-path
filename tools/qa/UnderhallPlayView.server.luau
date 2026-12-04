--!nonstrict
-- Titan Underhall shell: Play-session view for QA (Studio only; nothing is saved or published).
-- Server half of tools/qa/underhall_play_view.py, injected as a Script by `inject`. Usage and the shot list are in that
-- driver's docstring. Steps: wait for the server and for terrain written over the hall, carve the hall volume (the cut
-- from scratchpad carve_underhall.luau), place the shell rows, wait for the client's Ready (title and prologue passed),
-- then move the player into the hall, anchored and KO-protected, streaming on the hall.
-- Outputs (ReplicatedStorage attributes): UnderhallStatus (text), UnderhallOrigin (Vector3), UnderhallReady (bool),
-- UnderhallShot (set by the driver), UnderhallShotLive (set when the client confirms a shot is on screen).
-- Early-returns outside Studio.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ORIGIN = CFrame.new(-3950, 152, -3500) -- hall origin (Roblox); every row is relative to it
local O = ORIGIN.Position
local STAND = Vector3.new(0, 4, -100) -- relative: south half of the nave, floor top is relative Y 0
-- Shell rows (Roblox, relative to ORIGIN): {piece, x, y, z, 9 rotation values row-major, {foot offset}}.
-- The driver rewrites the marker below from outputs/.../titan-underhall/shell_layout.json at inject time.
local ROWS = {} -- @@UNDERHALL_ROWS@@

local remote = ReplicatedStorage:FindFirstChild("UnderhallPlayView")
if remote then remote:Destroy() end
remote = Instance.new("RemoteEvent")
remote.Name = "UnderhallPlayView"
remote.Parent = ReplicatedStorage

local function status(text: string)
	ReplicatedStorage:SetAttribute("UnderhallStatus", text)
	print("[UnderhallPlayView] " .. text)
end

ReplicatedStorage:SetAttribute("UnderhallOrigin", O)
ReplicatedStorage:SetAttribute("UnderhallReady", false)
ReplicatedStorage:SetAttribute("UnderhallShot", "")
ReplicatedStorage:SetAttribute("UnderhallShotLive", "")

local readyBy: { [number]: boolean } = {}
remote.OnServerEvent:Connect(function(player: Player, op: string, name: any)
	if op == "Ready" then
		readyBy[player.UserId] = true
	elseif op == "Live" then
		ReplicatedStorage:SetAttribute("UnderhallShotLive", tostring(name))
	end
end)

local function untilTrue(check: () -> boolean, seconds: number): boolean
	local deadline = os.clock() + seconds
	repeat
		if check() then return true end
		task.wait(0.25)
	until os.clock() > deadline
	return false
end

local function service(name: string): any
	local module = ServerScriptService:FindFirstChild(name, true)
	assert(module and module:IsA("ModuleScript"), "missing module " .. name)
	return require(module)
end

-- Terrain surface under (x, z), or nil while the overworld has not written it yet.
local function surfaceAt(x: number, z: number): number?
	local hit = Workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1800, 0))
	if hit and hit.Instance == Workspace.Terrain then
		return hit.Position.Y
	end
	return nil
end

-- Play-only cut (nothing persists): the hall volume, the oculus shaft, then the slate floor.
local function carve()
	local T = Workspace.Terrain
	T:FillBlock(CFrame.new(O + Vector3.new(0, 36, 0)), Vector3.new(268, 72, 256), Enum.Material.Air)
	local oc = O + Vector3.new(-8, 0, 72) -- oculus: Blender (8, 72) maps to Roblox local (-8, 72)
	T:FillCylinder(CFrame.new(oc.X, 230, oc.Z), 120, 24, Enum.Material.Air)
	T:FillBlock(CFrame.new(O + Vector3.new(0, -2, 0)), Vector3.new(268, 4, 256), Enum.Material.Slate)
end

local function placeShell()
	local Kit = service("VesperholdKit")
	local folder = Workspace:FindFirstChild("UnderhallPreview") or Instance.new("Folder")
	folder.Name = "UnderhallPreview"
	folder:ClearAllChildren()
	folder.Parent = Workspace
	local placed, fails, pending = 0, {}, #ROWS
	local t0 = os.clock()
	for idx, r in ROWS do
		task.spawn(function()
			local frame = ORIGIN * CFrame.new(r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13])
				* CFrame.new(r[14][1], r[14][2], r[14][3])
			local okPlace, model = pcall(Kit.place, r[1], frame, Vector3.one, { Group = "Underhall" })
			if okPlace and model then
				model.Name = string.format("%02d_%s", idx, r[1])
				model.Parent = folder
				placed += 1
			else
				table.insert(fails, r[1] .. ":" .. tostring(model))
			end
			pending -= 1
		end)
	end
	assert(untilTrue(function() return pending == 0 end, 300), "shell placement did not finish")
	status(string.format("placed %d/%d shell rows in %.0fs; fails: %s", placed, #ROWS, os.clock() - t0, table.concat(fails, "; ")))
end

local function enterHall()
	local player = Players:GetPlayers()[1]
	assert(player, "no player in the session")
	status("waiting for the client to pass the title (Ready)")
	assert(untilTrue(function() return readyBy[player.UserId] == true end, 1200), "client never reported Ready")
	local C = service("CharacterService")
	assert(untilTrue(function() return C.GetEntity(player.UserId) ~= nil end, 120), "no character entity")
	local stand = ORIGIN * CFrame.new(STAND)
	-- Stream the hall for the player before the move, then move (Teleport asks for a stream too when the jump is long).
	task.spawn(function() pcall(player.RequestStreamAroundAsync, player, stand.Position, 30) end)
	C.Teleport(player.UserId, CFrame.lookAt(stand.Position, stand.Position + Vector3.new(0, 0, 1)))
	local entity = C.GetEntity(player.UserId)
	assert(entity, "character lost during the hall move")
	entity.Root.Anchored = true
	entity.Fighter.KOProtected = true
	ReplicatedStorage:SetAttribute("UnderhallReady", true)
	status("in the hall: player anchored and KO-protected; shots ready")
end

local ok, err = xpcall(function()
	status("waiting for the server to be ready")
	assert(untilTrue(function() return Workspace:GetAttribute("AsuraReady") == true end, 900), "server never reported ready")
	status("waiting for terrain over the hall")
	local surface: number? = nil
	assert(untilTrue(function()
		surface = surfaceAt(O.X, O.Z)
		return surface ~= nil
	end, 900), "no terrain over the hall after 15 min")
	status(string.format("terrain hit at Y %.1f; carving the hall", surface :: number))
	carve()
	local floor = Workspace:Raycast(O + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0))
	status(string.format("carved; floor after carve at Y %.1f; placing %d rows", if floor then floor.Position.Y else -1, #ROWS))
	placeShell()
	enterHall()
end, debug.traceback)

if not ok then
	status("error: " .. tostring(err))
end
