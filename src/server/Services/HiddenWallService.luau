--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/HiddenWallService
-- Expansion M3-01, "Walls that remember". Raises the three sealed stores (Shared/HiddenWalls), counts each
-- player's hits on their cracked seals, opens a store for the player who lands the third hit, and answers the
-- find inside it.
--
-- Hits: no new remote. The service listens to CharacterService's combat events; a melee swing that touches no foe
-- ends its active window with a Whiff event, which carries the blade's tip. A whiff counts as a hit on a seal only
-- when the server's own view of the swinger passes Kit.Hit (in front of the seal, close, facing it, the tip at the
-- face) and the player's last counted hit on that wall is at least Kit.Hit.MinGap seconds old. Combat rules are
-- untouched: the listener only reads events.
-- Opening: the third hit records the wall's id as a discovery through WorldService.ReadFind (saved once, set-only,
-- schema 4 unchanged, no Essence). The opened state is per player and is that saved flag: the server keeps every
-- seal solid for everyone, and the HiddenWalls LocalScript hides the seal (and shows the rubble and the find's
-- prompt) on the clients of players whose AsuraDiscoveries holds the id. The character is simulated by its own
-- client, so it walks through a seal hidden there. A rejoin publishes the saved discoveries again, so the wall
-- stays open.
-- Notices: a row's optional Clue (M3-07) is a roadside notice raised and removed with its wall, in its own untagged model.
-- Anyone may read its line through the same note; it saves nothing.
-- Streaming: each wall is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs
-- and the region's terrain is written (RegionReadySeconds_<region>), and removed Kit.UnloadAfter seconds after the
-- last player leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Kit = require(Shared.Shared.HiddenWalls)
local InputMap = require(Shared.Shared.InputMap) :: any
local Assets = require(Shared.Shared.PresentationAssets) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any
local Characters = require(script.Parent:WaitForChild("CharacterService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local NOTE_GUI = "HiddenWallNote"
local NOTE_SECONDS = 40 -- an open note closes after this long, or once its reader walks off
local NOTE_LEAVE = 6 -- studs past ReadDistance at which an open note closes

type Count = { N: number, At: number }

local running = false
local generation = 0
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local counts: { [number]: { [string]: Count } } = {}
local clues: { [string]: Model } = {} -- a row's roadside notice (M3-07), by wall id
local notes: { [Player]: { Gui: BillboardGui, Until: number, Wall: string, Part: BasePart } } = {}
local disconnects: { () -> () } = {}
local connections: { RBXScriptConnection } = {}

local function color(key: string): Color3
	local rgb = Kit.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function frameOf(wall: Kit.Wall): CFrame
	return CFrame.new(wall.X, wall.Floor, wall.Z) * CFrame.Angles(0, math.rad(wall.Yaw), 0)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function propPart(wall: Kit.Wall): BasePart?
	local m = models[wall.Id]
	local part = if m then m:FindFirstChild(wall.Prop.Part) else nil
	return if part and part:IsA("BasePart") then part else nil
end

-- The player's saved flag: true once this wall has opened for them (this visit or an earlier one).
local function isOpen(userId: number, id: string): boolean
	local s = WorldService.GetSession(userId)
	return s ~= nil and s.Discoveries ~= nil and s.Discoveries[id] == true
end

local function closeNote(player: Player)
	local entry = notes[player]
	notes[player] = nil
	if entry and entry.Gui.Parent then
		entry.Gui:Destroy()
	end
end

-- The find as its reader sees it: a card above the prop, in that player's PlayerGui only.
local function showNote(player: Player, wall: Kit.Wall, part: BasePart, heading: string?, text: string?): BillboardGui?
	closeNote(player)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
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
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0, layout.TitleHeight)
	title.Font = Enum.Font.Garamond
	title.TextSize = layout.TitleSize
	title.TextColor3 = Color3.fromRGB(46, 34, 24)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = heading or wall.Prop.Title
	title.Parent = card
	local body = Instance.new("TextLabel")
	body.Name = "Lines"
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
	body.Text = text or Kit.textOf(wall)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = layout.MinBody
	limit.MaxTextSize = layout.Body
	limit.Parent = body
	body.Parent = card
	gui.Parent = playerGui
	notes[player] = { Gui = gui, Until = os.clock() + NOTE_SECONDS, Wall = wall.Id, Part = part }
	return gui
end

-- The prompt's path. "Read" shows the note; "NoWall", "NoProp" (not raised), "TooFar" or "Closed" (the wall has
-- not opened for this player) show nothing.
local function onRead(player: Player, id: string): string
	local wall = Kit.byId(id)
	if not wall then
		return "NoWall"
	end
	local part, root = propPart(wall), rootOf(player)
	if not part then
		return "NoProp"
	end
	if not root or (root.Position - part.Position).Magnitude > Kit.ReadDistance + 2 then
		return "TooFar"
	end
	if not isOpen(player.UserId, id) then
		return "Closed"
	end
	showNote(player, wall, part)
	return "Read"
end

-- The notice's prompt: "Read" shows its line in the same note. Anyone may read it, and nothing is saved.
local function onReadClue(player: Player, id: string): string
	local wall = Kit.byId(id)
	if not wall or not wall.Clue then
		return "NoWall"
	end
	local m = clues[id]
	local board = if m then m:FindFirstChild("Board") else nil
	if not board or not board:IsA("BasePart") then
		return "NoProp"
	end
	local root = rootOf(player)
	if not root or (root.Position - board.Position).Magnitude > Kit.ReadDistance + 2 then
		return "TooFar"
	end
	showNote(player, wall, board, wall.Clue.Title, wall.Clue.Line)
	return "Read"
end

-- One whiff against one wall's seal: "Counted", "Opened", or why it did not count.
local function hitWall(player: Player, wall: Kit.Wall, root: BasePart, point: Vector3?): string
	local userId = player.UserId
	if isOpen(userId, wall.Id) then
		return "Open"
	end
	local frame = frameOf(wall)
	if frame:VectorToObjectSpace(root.CFrame.LookVector).Z < Kit.Hit.Facing then
		return "Facing"
	end
	-- Depth only: a long blade swung square at the crack can end a stud or more to the side of it.
	if not point or frame:PointToObjectSpace(point).Z < Kit.Front - Kit.Hit.Short then
		return "Short"
	end
	local mine = counts[userId]
	if not mine then
		mine = {}
		counts[userId] = mine
	end
	local now = os.clock()
	local count = mine[wall.Id]
	if count and now - count.At < Kit.Hit.MinGap then
		return "TooSoon"
	end
	count = { N = (if count then count.N else 0) + 1, At = now }
	mine[wall.Id] = count
	if count.N < Kit.HitsToOpen then
		return "Counted"
	end
	local result = WorldService.ReadFind(userId, wall.Id)
	if result == "Read" or result == "Known" then
		mine[wall.Id] = nil
		return "Opened"
	end
	return result -- "NoSession": the count stays, so the next hit tries again
end

-- CharacterService event listener (the only hit path).
local function onEvent(event: any, point: Vector3?): string
	if event.Kind ~= "Whiff" then
		return "Ignored"
	end
	local e = Characters.GetEntity(event.Source)
	local player = if e and e.Kind == "Player" then e.Player else nil
	local root = if e then e.Root else nil
	if not player or not root then
		return "NotPlayer"
	end
	for _, wall in Kit.Walls do
		local m = models[wall.Id]
		if m and m.Parent then
			local at = frameOf(wall):PointToObjectSpace(root.Position)
			if math.abs(at.X) <= Kit.SealHalf + Kit.Hit.Side and at.Z <= Kit.Front and at.Z >= Kit.Front - Kit.Hit.Reach
				and at.Y >= Kit.Hit.Low and at.Y <= Kit.Hit.High then
				return hitWall(player, wall, root, point)
			end
		end
	end
	return "NoWall"
end

-- Kit rows as anchored parts in a frame; the first part of each name is returned by name.
local function addParts(m: Model, frame: CFrame, wall: Kit.Wall, rows: { Kit.Part }): { [string]: BasePart }
	local parts: { [string]: BasePart } = {}
	for _, row in rows do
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
		local colorKey, material = Kit.look(wall, row)
		part.Color = color(colorKey)
		part.Material = (Enum.Material :: any)[material]
		part.Transparency = if row.Role == "Rubble" then 1 else 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part:SetAttribute(Kit.RoleAttribute, row.Role)
		part.Parent = m
		parts[row.Name] = parts[row.Name] or part
	end
	return parts
end

-- A row's roadside notice: its own untagged model (the walls' client leaves its prompt alone), raised and removed with
-- the wall.
local function buildClue(map: Instance, wall: Kit.Wall)
	local clue = wall.Clue
	if not clue then
		return
	end
	local m = Instance.new("Model")
	m.Name = wall.Id .. "Clue"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local parts = addParts(m, CFrame.new(clue.X, clue.Floor, clue.Z) * CFrame.Angles(0, math.rad(clue.Yaw), 0), wall, Kit.Notice)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ReadClue"
	prompt.ActionText = "Read"
	prompt.ObjectText = clue.Object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Kit.ReadDistance
	prompt.RequiresLineOfSight = false
	InputMap.applyPrompt(prompt)
	prompt.Parent = parts.Board
	local wallId = wall.Id
	prompt.Triggered:Connect(function(player: Player) onReadClue(player, wallId) end) -- dies with the model
	m.Parent = map
	clues[wall.Id] = m
end

local function build(map: Instance, wall: Kit.Wall)
	local m = Instance.new("Model")
	m.Name = wall.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local rows = Kit.partsOf(wall)
	local parts = addParts(m, frameOf(wall), wall, rows)
	local glow = parts[wall.Light.On]
	if glow then
		local light = Instance.new("PointLight")
		light.Range = wall.Light.Range
		light.Brightness = wall.Light.Brightness
		light.Color = color("Wax")
		light.Shadows = true -- stays inside the closed room
		light.Parent = glow
	end
	local bed = wall.Sound
	local on = parts[bed.On]
	local id = Assets.Audio and Assets.Audio[bed.Key]
	if on and id then
		local sound = Instance.new("Sound")
		sound.Name = bed.Name
		sound.SoundId = id
		sound.Looped = true
		sound.Volume = bed.Volume
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 4
		sound.RollOffMaxDistance = bed.Reach
		sound.Parent = on
		sound.Playing = true
	end
	local prop = parts[wall.Prop.Part]
	if prop then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ReadFind"
		prompt.ActionText = "Read"
		prompt.ObjectText = wall.Prop.Object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Kit.ReadDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = prop
		local wallId = wall.Id
		prompt.Triggered:Connect(function(player: Player) onRead(player, wallId) end) -- dies with the model
	end
	m:SetAttribute(Kit.WallAttribute, wall.Id)
	m:SetAttribute("AsuraWallParts", #rows)
	m:AddTag(Kit.Tag)
	m.Parent = map
	models[wall.Id] = m
	buildClue(map, wall)
end

local function unload(id: string)
	for player, entry in notes do
		if entry.Wall == id then
			closeNote(player)
		end
	end
	local m = models[id]
	models[id] = nil
	idleSince[id] = nil
	if m then
		m:Destroy() -- its prompt's connection dies with it
	end
	local clue = clues[id]
	clues[id] = nil
	if clue then
		clue:Destroy()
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
	for _, wall in Kit.Walls do
		local near = math.huge
		for _, root in roots do
			near = math.min(near, math.sqrt((root.Position.X - wall.X) ^ 2 + (root.Position.Z - wall.Z) ^ 2))
		end
		local id = wall.Id
		if near <= Kit.Activate then
			idleSince[id] = nil
			if not models[id] and regionReady(map, wall.Region, wall.Id) then
				build(map, wall)
			end
		elseif models[id] then
			idleSince[id] = idleSince[id] or os.clock()
			if os.clock() - (idleSince[id] :: number) >= Kit.UnloadAfter then
				unload(id)
			end
		end
	end
	for player, entry in notes do
		local part = if entry.Part.Parent then entry.Part else nil
		local root = rootOf(player)
		if not part or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - part.Position).Magnitude > Kit.ReadDistance + NOTE_LEAVE then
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
			warn("[HiddenWalls] Sweep failed: " .. tostring(problem))
		end
		task.wait(SWEEP)
	end
end

-- Start after WorldService.Start() and CharacterService.Start(). Inactive overworld: does nothing.
function Service.Start()
	if not Overworld.Active or running then
		return
	end
	running = true
	generation += 1
	table.insert(disconnects, Characters.Subscribe(function(event: any, point: Vector3?)
		onEvent(event, point)
	end))
	-- The Interact key beside an opened find is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(userId: number, position: Vector3): (boolean?, string?)
		for _, wall in Kit.Walls do
			local part = propPart(wall)
			if part and (position - part.Position).Magnitude <= Kit.ReadDistance + 1 and isOpen(userId, wall.Id) then
				return true, "Find"
			end
			local clue = clues[wall.Id]
			local board = if clue then clue:FindFirstChild("Board") else nil
			if board and board:IsA("BasePart") and (position - board.Position).Magnitude <= Kit.ReadDistance + 1 then
				return true, "Notice"
			end
		end
		return nil, nil
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		notes[player] = nil
		counts[player.UserId] = nil
	end))
	task.spawn(run, generation)
end

-- What the find's prompt does for this player (the M3-01 Play probe and test_walls_that_remember drive it).
function Service.Read(player: Player, id: string): string
	return onRead(player, id)
end

-- What a wall's roadside notice prompt does for this player (the M3-07 probe and suite drive it).
function Service.ReadClue(player: Player, id: string): string
	return onReadClue(player, id)
end

-- The live roadside notice of a wall, or nil (no Clue, or the wall is not raised).
function Service.Clue(id: string): Model?
	return clues[id]
end

-- Counted hits this visit on a wall that has not opened for the player yet.
function Service.Hits(userId: number, id: string): number
	local mine = counts[userId]
	local count = if mine then mine[id] else nil
	return if count then count.N else 0
end

-- True once the wall has opened for the player (the saved flag).
function Service.IsOpen(userId: number, id: string): boolean
	return isOpen(userId, id)
end

-- The live wall model, or nil while it is not raised.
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
	for _, wall in Kit.Walls do
		unload(wall.Id)
	end
	table.clear(counts)
end

return Service
