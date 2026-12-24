--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/WitnessBirdService
-- Expansion M3-03, "Witness birds". Raises the six crows' posts (Shared/WitnessBirds) near players and decides what
-- each player has heard.
--
-- The server holds only the post: a footing, a timber post with its perch, and the Listen prompt. The crow, its idle
-- motion, its caw and its line live on each listener's client (Controllers/WitnessBirds.client).
-- A Listen counts only when the player stands within the prompt's reach (checked here, on the server). Each heard half
-- is remembered for the player's session and told to their client through the HeardAttribute ("<crow id>#<count>").
-- Once both halves of a story are heard, the story's id is saved as a discovery through WorldService.ReadFind (once,
-- set-only, schema 4 unchanged, pays nothing). No remote is opened: the prompt's Triggered event arrives with its player.
-- Streaming: each post is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs and the
-- region's terrain is written, and removed Kit.UnloadAfter seconds after the last player leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Kit = require(Shared.Shared.WitnessBirds)
local InputMap = require(Shared.Shared.InputMap) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local SLACK = 2 -- studs the server allows past the prompt's reach
local GAP = 0.5 -- seconds a player must wait between two Listens at the same crow

local running = false
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local heard: { [Player]: { [string]: boolean } } = {}
local counts: { [Player]: number } = {}
local lastAt: { [Player]: { [string]: number } } = {}
local disconnects: { () -> () } = {}
local connections: { RBXScriptConnection } = {}

local function color(key: string): Color3
	local rgb = Kit.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function frameOf(at: Kit.Site): CFrame
	return CFrame.new(at.X, at.Floor, at.Z) * CFrame.Angles(0, math.rad(at.Yaw), 0)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function postPart(id: string): BasePart?
	local m = models[id]
	local part = if m then m:FindFirstChild(Kit.Prop) else nil
	return if part and part:IsA("BasePart") then part else nil
end

-- A Listen at a crow's post. Returns "Half" (this half is heard; its story still wants the other), ReadFind's answer
-- once both halves are heard ("Read" the first time, "Known" after, "NoSession" while the profile loads), or
-- "NoSite", "NoPost" (not raised), "TooFar" or "Busy" (a repeat within GAP seconds), which hear and save nothing.
local function onListen(player: Player, id: string): string
	local crow = Kit.byId(id)
	if not crow then
		return "NoSite"
	end
	local part, root = postPart(id), rootOf(player)
	if not part then
		return "NoPost"
	end
	if not root or (root.Position - part.Position).Magnitude > Kit.ListenDistance + SLACK then
		return "TooFar"
	end
	local stamps = lastAt[player]
	if not stamps then
		stamps = {}
		lastAt[player] = stamps
	end
	local now = os.clock()
	local last = stamps[id]
	if last and now - last < GAP then
		return "Busy"
	end
	stamps[id] = now
	local mine = heard[player]
	if not mine then
		mine = {}
		heard[player] = mine
	end
	mine[id] = true
	local partner = Kit.partner(crow)
	local story = Kit.story(crow.Story)
	local result = "Half"
	if story and partner and mine[partner.Id] then
		result = WorldService.ReadFind(player.UserId, story.Id) -- publishes the discovery before the line is shown
	end
	counts[player] = (counts[player] or 0) + 1
	player:SetAttribute(Kit.HeardAttribute, id .. "#" .. counts[player])
	return result
end

local function build(map: Instance, crow: Kit.Crow)
	local m = Instance.new("Model")
	m.Name = crow.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = frameOf(crow.Site)
	local prop: BasePart? = nil
	for _, row in Kit.postRows(crow) do
		local part = Instance.new("Part")
		part.Name = row.Name
		if row.Shape then
			part.Shape = (Enum.PartType :: any)[row.Shape]
		end
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		local cf = frame * CFrame.new(row.At[1], row.At[2], row.At[3])
		if row.Turn then
			cf *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
		end
		part.CFrame = cf
		part.Anchored = true
		part.CanCollide = row.Solid == true
		part.CanTouch = false
		part.CanQuery = row.Solid == true or row.Role == "Prop"
		part.Color = color(row.Color)
		part.Material = (Enum.Material :: any)[row.Material]
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part:SetAttribute(Kit.RoleAttribute, row.Role)
		part.Parent = m
		if row.Name == Kit.Prop then
			prop = part
		end
	end
	if prop then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CrowPrompt"
		prompt.ActionText = "Listen"
		prompt.ObjectText = "Crow"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Kit.ListenDistance
		prompt.RequiresLineOfSight = true -- the Post (its parent) is not counted; perch, cap, cord and the client crow are not queryable
		prompt:SetAttribute(Kit.SiteAttribute, crow.Id)
		InputMap.applyPrompt(prompt)
		prompt.Parent = prop
		local id = crow.Id
		prompt.Triggered:Connect(function(player: Player) -- dies with the model
			onListen(player, id)
		end)
	end
	m:SetAttribute(Kit.SiteAttribute, crow.Id)
	m:AddTag(Kit.Tag)
	m.Parent = map
	models[crow.Id] = m
end

local function unload(id: string)
	local m = models[id]
	models[id] = nil
	idleSince[id] = nil
	if m then
		m:Destroy() -- its prompt's connection dies with it
	end
end

local function regionReady(map: Instance, region: string, id: string): boolean
	return map:GetAttribute("GroundReadySeconds_Place_" .. id) ~= nil or map:GetAttribute("RegionReadySeconds_" .. region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil
end

local function sweep(map: Instance)
	local roots: { BasePart } = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			table.insert(roots, root)
		end
	end
	for _, crow in Kit.Crows do
		local at = crow.Site
		local near = math.huge
		for _, root in roots do
			near = math.min(near, math.sqrt((root.Position.X - at.X) ^ 2 + (root.Position.Z - at.Z) ^ 2))
		end
		local id = crow.Id
		if near <= Kit.Activate then
			idleSince[id] = nil
			if not models[id] and regionReady(map, crow.Region, crow.Id) then
				build(map, crow)
			end
		elseif models[id] then
			idleSince[id] = idleSince[id] or os.clock()
			if os.clock() - (idleSince[id] :: number) >= Kit.UnloadAfter then
				unload(id)
			end
		end
	end
end

local function run()
	local map = Workspace:WaitForChild(Overworld.Root, 60)
	if not map then
		return
	end
	while running do
		local ok, problem = pcall(sweep, map)
		if not ok then
			warn("[WitnessBirds] Sweep failed: " .. tostring(problem))
		end
		task.wait(SWEEP)
	end
end

-- Start after WorldService.Start(). Inactive overworld: does nothing.
function Service.Start()
	if not Overworld.Active or running then
		return
	end
	running = true
	-- The Interact key beside a post is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		for _, crow in Kit.Crows do
			local part = postPart(crow.Id)
			if part and (position - part.Position).Magnitude <= Kit.ListenDistance + 1 then
				return true, "Find"
			end
		end
		return nil, nil
	end))
	-- Halves are remembered for the session only; the saved story flags stay in the profile.
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		heard[player] = nil
		counts[player] = nil
		lastAt[player] = nil
	end))
	task.spawn(run)
end

-- What a crow's Listen prompt does for this player (the M3-03 Play probe and test_witness_birds drive it).
function Service.Listen(player: Player, id: string): string
	return onListen(player, id)
end

-- Whether this player has heard this crow's half in this session.
function Service.Heard(player: Player, id: string): boolean
	local mine = heard[player]
	return mine ~= nil and mine[id] == true
end

-- The live post model for a crow, or nil while it is not raised.
function Service.Model(id: string): Model?
	return models[id]
end

function Service.Destroy()
	running = false
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, crow in Kit.Crows do
		unload(crow.Id)
	end
	table.clear(heard)
	table.clear(counts)
	table.clear(lastAt)
end

return Service
