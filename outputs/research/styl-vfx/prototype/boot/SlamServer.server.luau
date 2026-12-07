--!strict
-- Script: ServerScriptService/StylVfxProto/SlamServer (sandbox only)
-- Hosts the slam director with real remotes, a stand-in boss to anchor cues, and the SlamRequest function the Studio
-- checks call from the Server data model. AutoSlam (a Workspace attribute) slams on the first player every 2.6 s.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Proto = ReplicatedStorage:WaitForChild("StylVfxProto")
local Telegraph = require(Proto:WaitForChild("Shared"):WaitForChild("SlamTelegraph")) :: any
local Director = require(script.Parent:WaitForChild("SlamDirector")) :: any

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local cueRemote = Instance.new("RemoteEvent")
cueRemote.Name = "SlamCue"
cueRemote.Parent = remotes
local cancelRemote = Instance.new("RemoteEvent")
cancelRemote.Name = "SlamCancel"
cancelRemote.Parent = remotes
remotes.Parent = Proto

Players.RespawnTime = 2

-- An atomic model streams in and out as one piece, so the client's anchor watch sees it leave.
local boss = Instance.new("Model")
boss.Name = "SlamBoss"
boss.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
local body = Instance.new("Part")
body.Name = "Body"
body.Anchored = true
body.Size = Vector3.new(9, 16, 7)
body.CFrame = CFrame.new(0, 8, -46)
body.Material = Enum.Material.Slate
body.Color = Color3.fromRGB(96, 92, 88)
body.Parent = boss
local fist = Instance.new("Part")
fist.Name = "Fist"
fist.Anchored = true
fist.Size = Vector3.new(5, 5, 5)
fist.CFrame = CFrame.new(0, 9, -39)
fist.Material = Enum.Material.Slate
fist.Color = Color3.fromRGB(80, 76, 72)
fist.Parent = boss
boss.PrimaryPart = body
boss.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function groundY(x: number, z: number): number
	local exclude: { Instance } = { boss }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local fxFolder = workspace:FindFirstChild("TelegraphFX")
	if fxFolder then
		table.insert(exclude, fxFolder)
	end
	rayParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), rayParams)
	return if hit then hit.Position.Y else 0
end

local director = Director.new({
	Telegraph = Telegraph,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	send = function(packet: any)
		cueRemote:FireAllClients(packet)
	end,
	sendCancel = function(id: number)
		cancelRemote:FireAllClients(id)
	end,
	after = function(seconds: number, run: () -> ())
		return task.delay(seconds, run)
	end,
	cancelAfter = function(handle: any)
		task.cancel(handle)
	end,
	targets = function()
		local list = {}
		for _, p in Players:GetPlayers() do
			local character = p.Character
			local rootPart = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if rootPart and rootPart:IsA("BasePart") and humanoid and humanoid.Health > 0 then
				local pos = rootPart.Position
				table.insert(list, { Who = p, X = pos.X, Y = pos.Y, Z = pos.Z })
			end
		end
		return list
	end,
	onHit = function(p: any)
		p:SetAttribute("SlamHits", (p:GetAttribute("SlamHits") or 0) + 1)
	end,
})

local function firstRoot(): BasePart?
	local p = Players:GetPlayers()[1]
	local character = p and p.Character
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil
end

local function slam(options: { [string]: any }): { [string]: any }
	local x, z = options.X, options.Z
	if options.AtPlayer then
		local part = firstRoot()
		if not part then
			return { Error = "no character" }
		end
		x = part.Position.X + (options.OffsetX or 0)
		z = part.Position.Z + (options.OffsetZ or 0)
	end
	x = if type(x) == "number" then x else 0
	z = if type(z) == "number" then z else -18
	-- Move = "ColossalHammer" plays the reference shockwave; any field given overrides the chosen move's.
	local base = if options.Move == "ColossalHammer" then Telegraph.ColossalHammer else Telegraph.GroundSlam
	local spec = {
		WindupFrames = options.Windup or base.WindupFrames,
		ActiveFrames = options.Active or base.ActiveFrames,
		RecoveryFrames = options.Recovery or base.RecoveryFrames,
		Radius = options.Radius or base.Radius,
		Speed = options.Speed or base.Speed,
		Height = options.Height or base.Height,
	}
	local packet, why = director:slam(x, groundY(x, z), z, spec, options.Element, if options.Anchor == false then nil else boss)
	if not packet then
		return { Error = why }
	end
	return { Id = packet.Id, Start = packet.Start, X = x, Y = packet.Y, Z = z }
end

local request = Instance.new("BindableFunction")
request.Name = "SlamRequest"
request.OnInvoke = function(options: any): any
	local o = if type(options) == "table" then options else {}
	if o.Cancel then
		return { Cancelled = director:cancel(o.Cancel) }
	end
	if o.Report then
		return { Records = director:records(), Counts = director.Counts, Pending = director:pending() }
	end
	return slam(o)
end
request.Parent = script.Parent

task.spawn(function()
	while true do
		task.wait(2.6)
		if workspace:GetAttribute("AutoSlam") == true and firstRoot() then
			slam({ AtPlayer = true, OffsetX = 4, OffsetZ = -3 })
		end
	end
end)
