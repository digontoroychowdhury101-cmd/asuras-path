--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/BowlMemoryService
-- Expansion M5-03, "Bowl Memories: three cracked bowls" (template T1). Raises the three bowls (Shared/BowlMemories) near
-- players and answers their prompts. Started by the BowlMemories Script once the server is ready.
--
-- Touching a bowl shows its one line to the reader. The first reading saves the discovery and pays 60 Essence
-- together through WorldService.ReadPaidFind. The prompt's Triggered event supplies the player on the server.
-- A touch counts only for a player with
-- a loaded world session, standing within the prompt's reach (plus 2 studs of slack), not within REPEAT seconds of
-- their last touch on that bowl (checked before the ray), and with a clear line of sight to it (a server raycast).
-- Nothing here sounds, lights, glows, tweens or flickers.
-- Streaming: each bowl is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs and
-- the region's terrain is written (RegionReadySeconds_<region>), and removed Kit.UnloadAfter seconds after the last
-- player leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Kit = require(Shared.Shared.BowlMemories)
local Scenes = require(Shared.Shared.BowlMemoryScenes)
local InputMap = require(Shared.Shared.InputMap) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local NOTE_GUI = "BowlMemoryNote"
local NOTE_SECONDS = 15 -- an open note closes after this long, or once its reader walks off
local NOTE_LEAVE = 6 -- studs past the prompt's reach at which an open note closes
local SLACK = 2 -- studs the server allows past the prompt's reach
local REPEAT = 0.3 -- seconds a player must wait between two touches on the same bowl
local EYE = 1.5 -- studs above the root the line-of-sight ray starts

local running = false
local generation = 0 -- each Start and Destroy moves it on, so a restarted service never runs two sweep loops
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local lastAt: { [Player]: { [string]: number } } = {}
local notes: { [Player]: { Gui: BillboardGui, Until: number, Bowl: string } } = {}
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

local function bowlPart(id: string): BasePart?
	local m = models[id]
	local part = if m then m:FindFirstChild(Kit.Prop) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function closeNote(player: Player)
	local entry = notes[player]
	notes[player] = nil
	if entry and entry.Gui.Parent then
		entry.Gui:Destroy()
	end
end

-- A small card above the bowl, in that player's PlayerGui only: a title and one line.
local function showNote(player: Player, bowl: Kit.Bowl, part: BasePart)
	closeNote(player)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local layout = Kit.Page
	local gui = Instance.new("BillboardGui")
	gui.Name = NOTE_GUI
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(layout.Width, layout.Height)
	gui.StudsOffset = Vector3.new(0, 2.5, 0)
	gui.AlwaysOnTop = true
	-- Roblox culls by the camera's distance, and the camera trails the reader by its boom (about 11 studs, 16 when
	-- locked), so a short MaxDistance hid the note from a reader at the prompt's edge. The sweep closes it instead.
	gui.MaxDistance = math.huge
	gui.ResetOnSpawn = false
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(214, 201, 168)
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, layout.Pad), UDim.new(0, layout.Pad)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, layout.Pad), UDim.new(0, layout.Pad)
	pad.Parent = card
	local head = Instance.new("TextLabel")
	head.Name = "Title"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, layout.TitleHeight)
	head.Font = Enum.Font.Garamond
	head.TextSize = layout.TitleSize
	head.TextColor3 = Color3.fromRGB(46, 34, 24)
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.Text = bowl.Name
	head.Parent = card
	local body = Instance.new("TextLabel")
	body.Name = "Line"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, layout.TitleHeight + layout.Gap)
	body.Size = UDim2.new(1, 0, 1, -(layout.TitleHeight + layout.Gap))
	body.Font = Enum.Font.Garamond
	body.TextSize = layout.Body
	body.TextScaled = true
	body.TextColor3 = Color3.fromRGB(58, 44, 32)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = bowl.Line
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = layout.MinBody
	limit.MaxTextSize = layout.Body
	limit.Parent = body
	body.Parent = card
	gui.Parent = playerGui
	notes[player] = { Gui = gui, Until = os.clock() + NOTE_SECONDS, Bowl = bowl.Id }
end

-- True when nothing solid stands between the player's eyes and the bowl (other players' characters are ignored).
local function inSight(root: BasePart, part: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	local from = root.Position + Vector3.new(0, EYE, 0)
	local hit = Workspace:Raycast(from, part.Position - from, params)
	return hit == nil or hit.Instance == part
end

-- A bowl's prompt. Returns ReadPaidFind's answer ("Read" the first time, "Known" after), or a refusal that shows and saves
-- nothing: "NoSite" (unknown id), "NoProp" (not raised), "NoSession" (the profile is loading or leaving), "TooFar",
-- "Busy" (a repeat within REPEAT seconds) or "Blocked" (something solid between).
local function onTouch(player: Player, id: string): string
	local bowl = Kit.byId(id)
	if not bowl then
		return "NoSite"
	end
	local part = bowlPart(id)
	if not part then
		return "NoProp"
	end
	local session = WorldService.GetSession(player.UserId)
	if not session or session.Leaving then
		return "NoSession"
	end
	local root = rootOf(player)
	if not root or (root.Position - part.Position).Magnitude > Kit.TouchDistance + SLACK then
		return "TooFar"
	end
	local stamps = lastAt[player]
	if not stamps then
		stamps = {}
		lastAt[player] = stamps
	end
	local now = os.clock()
	local last = stamps[id]
	if last and now - last < REPEAT then
		return "Busy"
	end
	stamps[id] = now
	if not inSight(root, part) then
		return "Blocked"
	end
	local result = WorldService.ReadPaidFind(player.UserId, bowl.Id, Kit.Essence)
	showNote(player, bowl, part)
	if result == "Read" then player:SetAttribute(Scenes.Attribute, bowl.Id) end -- M5-08: this client plays the memory once
	return result
end

local function build(map: Instance, bowl: Kit.Bowl)
	local m = Instance.new("Model")
	m.Name = bowl.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = frameOf(bowl.Site)
	local prop: BasePart? = nil
	for _, row in bowl.Parts do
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
		if row.Role == "Prop" then
			prop = part
		end
	end
	if prop then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BowlPrompt"
		prompt.ActionText = Kit.Action
		prompt.ObjectText = Kit.Object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Kit.TouchDistance
		prompt.RequiresLineOfSight = false -- the server casts its own ray
		InputMap.applyPrompt(prompt)
		prompt.Parent = prop
		local id = bowl.Id
		prompt.Triggered:Connect(function(player: Player) -- dies with the model
			onTouch(player, id)
		end)
	end
	m:SetAttribute(Kit.SiteAttribute, bowl.Id)
	m:SetAttribute("AsuraBowlParts", #bowl.Parts)
	m:AddTag(Kit.Tag)
	m.Parent = map
	models[bowl.Id] = m
end

local function unload(id: string)
	for player, entry in notes do
		if entry.Bowl == id then
			closeNote(player)
		end
	end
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
	for _, bowl in Kit.Bowls do
		local at = bowl.Site
		local near = math.huge
		for _, root in roots do
			near = math.min(near, math.sqrt((root.Position.X - at.X) ^ 2 + (root.Position.Z - at.Z) ^ 2))
		end
		local id = bowl.Id
		if near <= Kit.Activate then
			idleSince[id] = nil
			if not models[id] and regionReady(map, bowl.Region, bowl.Id) then
				build(map, bowl)
			end
		elseif models[id] then
			idleSince[id] = idleSince[id] or os.clock()
			if os.clock() - (idleSince[id] :: number) >= Kit.UnloadAfter then
				unload(id)
			end
		end
	end
	for player, entry in notes do
		local part = bowlPart(entry.Bowl)
		local root = rootOf(player)
		if not part or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - part.Position).Magnitude > Kit.TouchDistance + NOTE_LEAVE then
			closeNote(player)
		end
	end
end

local function run(gen: number)
	local map = Workspace:WaitForChild(Overworld.Root, 60)
	if not map then
		return
	end
	while running and gen == generation do
		local ok, problem = pcall(sweep, map)
		if not ok then
			warn("[BowlMemories] Sweep failed: " .. tostring(problem))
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
	generation += 1
	-- The Interact key beside a bowl is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		for _, bowl in Kit.Bowls do
			local part = bowlPart(bowl.Id)
			if part and (position - part.Position).Magnitude <= Kit.TouchDistance + 1 then
				return true, "Find"
			end
		end
		return nil, nil
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		closeNote(player)
		lastAt[player] = nil
	end))
	task.spawn(run, generation)
end

-- What a bowl's prompt does for this player (the M5-03 Play probe and test_bowl_memories drive it).
function Service.Touch(player: Player, id: string): string
	return onTouch(player, id)
end

-- The live bowl model, or nil while it is not raised.
function Service.Model(id: string): Model?
	return models[id]
end

function Service.Destroy()
	running = false
	generation += 1
	for _, disconnect in disconnects do
		disconnect()
	end
	table.clear(disconnects)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for player in notes do
		closeNote(player)
	end
	for _, bowl in Kit.Bowls do
		unload(bowl.Id)
	end
	table.clear(lastAt)
end

return Service
