--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/FindService
-- Raises the finds (Shared/FindSites, lines in NarrativeCatalog.Finds) near players and answers their prompts. The first
-- is the Chapter watcher's slate on the south shoulder lookout over the ossuary court (ROUTE_STUDY 7.1).
--
-- Reading a find shows its title and line to the reader and records its id as a discovery through WorldService.ReadFind
-- (saved once, set-only, schema 4 unchanged, pays nothing). No remote: the prompt's Triggered event arrives on the server
-- with its player. Nothing here lights, glows, tweens or plays a sound.
-- Streaming: each site is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs and the
-- region's terrain is written (RegionReadySeconds_<region>), and removed Kit.UnloadAfter seconds after the last player
-- leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Catalog = require(Shared.Shared.NarrativeCatalog) :: any
local Kit = require(Shared.Shared.FindSites)
local InputMap = require(Shared.Shared.InputMap) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local NOTE_GUI = "FindNote"
local NOTE_SECONDS = 15 -- an open card closes after this long, or once its reader walks off
local NOTE_LEAVE = 6 -- studs past the prompt's reach at which an open card closes
local SLACK = 2 -- studs the server allows past the prompt's reach

local running = false
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local notes: { [Player]: { Gui: BillboardGui, Until: number, Site: string } } = {}
local disconnects: { () -> () } = {}
local connections: { RBXScriptConnection } = {}

local function color(key: string): Color3
	local rgb = Kit.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function propPart(site: Kit.Site): BasePart?
	local m = models[site.Id]
	local part = if m then m:FindFirstChild(site.Prop) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function closeNote(player: Player)
	local entry = notes[player]
	notes[player] = nil
	if entry and entry.Gui.Parent then
		entry.Gui:Destroy()
	end
end

-- A small card above the find, in that player's PlayerGui only: a title and one line (the easter eggs' card).
local function showNote(player: Player, site: Kit.Site, part: BasePart, title: string, line: string)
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
	-- locked), so a short MaxDistance hid the card from a reader at the prompt's edge. The sweep closes it instead.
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
	head.Text = title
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
	body.Text = line
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = layout.MinBody
	limit.MaxTextSize = layout.Body
	limit.Parent = body
	body.Parent = card
	gui.Parent = playerGui
	notes[player] = { Gui = gui, Until = os.clock() + NOTE_SECONDS, Site = site.Id }
end

-- A find's prompt. Returns ReadFind's answer ("Read" the first time, "Known" after, "NoSession" while the profile loads),
-- or "NoSite", "NoProp" (not raised) or "TooFar", which show and save nothing.
local function onRead(player: Player, id: string): string
	local site, find = Kit.byId(id), Catalog.Finds[id]
	if not site or not find then
		return "NoSite"
	end
	local part, root = propPart(site), rootOf(player)
	if not part then
		return "NoProp"
	end
	if not root or (root.Position - part.Position).Magnitude > Kit.TouchDistance + SLACK then
		return "TooFar"
	end
	showNote(player, site, part, find.Title, find.Line)
	return WorldService.ReadFind(player.UserId, id)
end

local loaded: { [string]: Instance | false } = {}
-- An uploaded find model (InsertService:LoadAsset, server only), cached; nil and a warning if it will not load.
local function loadModel(assetId: string): Instance?
	local hit = loaded[assetId]
	if hit == nil then
		local ok, res = pcall(function()
			return (game:GetService("InsertService") :: any):LoadAsset(tonumber(string.match(assetId, "%d+")) :: number)
		end)
		if not ok then warn(string.format("[FindService] model %s not loaded: %s", assetId, tostring(res))) end
		hit = if ok and res then res else false
		loaded[assetId] = hit
	end
	return if hit then hit :: Instance else nil
end

local function build(map: Instance, site: Kit.Site)
	local find = Catalog.Finds[site.Id]
	local m = Instance.new("Model")
	m.Name = site.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = CFrame.new(site.X, site.Floor, site.Z) * CFrame.Angles(0, math.rad(site.Yaw), 0)
	local parts: { [string]: BasePart } = {}
	for _, row in site.Parts do
		local part = Instance.new("Part")
		part.Name = row.Name
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		local base = if row.On and parts[row.On] then parts[row.On].CFrame else frame
		local cf = base * CFrame.new(row.At[1], row.At[2], row.At[3])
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
		parts[row.Name] = parts[row.Name] or part
	end
	local prop = parts[site.Prop]
	if prop and find then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "FindPrompt"
		prompt.ActionText = "Read"
		prompt.ObjectText = find.Object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Kit.TouchDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = prop
		local id = site.Id
		prompt.Triggered:Connect(function(player: Player) -- dies with the model
			onRead(player, id)
		end)
	end
	local id = Kit.Models[site.Id]
	local split = if type(id) == "table" then id else nil
	local asset = if type(id) == "string" then loadModel(id) else nil
	local root = asset and asset:GetChildren()[1]
	local function shellOf(r: Instance): PVInstance
		local shell = r:Clone() :: PVInstance
		for _, d in shell:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false end
		end
		if shell:IsA("BasePart") then shell.Anchored, shell.CanCollide, shell.CanTouch, shell.CanQuery = true, false, false, false end
		return shell
	end
	if split then -- a GLB split for the upload limit: every part or none, each bounding-box centre on its Center
		local shells: { PVInstance } = {}
		for _, entry in split do
			local a = loadModel(entry.Id)
			local r = a and a:GetChildren()[1]
			if not (r and (r:IsA("Model") or r:IsA("BasePart"))) then
				for _, s in shells do s:Destroy() end
				shells = {}
				break
			end
			local shell = shellOf(r :: Instance)
			local box = if shell:IsA("BasePart") then shell.Position else (shell :: Model):GetBoundingBox().Position
			local c = entry.Center
			shell:PivotTo(frame * CFrame.new(c[1], c[2], c[3]) * CFrame.new(-box) * shell:GetPivot())
			table.insert(shells, shell)
		end
		if #shells > 0 then
			for _, part in m:GetChildren() do if part:IsA("BasePart") then part.Transparency = 1 end end
			for _, s in shells do s.Parent = m end
		end
	elseif root and (root:IsA("Model") or root:IsA("BasePart")) then
		local shell = shellOf(root)
		if shell:IsA("BasePart") then
			shell.Anchored, shell.CanCollide, shell.CanTouch, shell.CanQuery = true, false, false, false
			shell.CFrame = frame * CFrame.new(0, shell.Size.Y / 2, 0)
		else
			(shell :: Model):PivotTo(frame)
		end
		for _, part in m:GetChildren() do if part:IsA("BasePart") then part.Transparency = 1 end end -- all rows, repeats too
		shell.Parent = m
	end
	m:SetAttribute(Kit.SiteAttribute, site.Id)
	m:AddTag(Kit.Tag)
	m.Parent = map
	models[site.Id] = m
end

local function unload(id: string)
	for player, entry in notes do
		if entry.Site == id then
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
	for _, site in Kit.Sites do
		local near = math.huge
		for _, root in roots do
			near = math.min(near, math.sqrt((root.Position.X - site.X) ^ 2 + (root.Position.Z - site.Z) ^ 2))
		end
		local id = site.Id
		if near <= Kit.Activate then
			idleSince[id] = nil
			if not models[id] and regionReady(map, site.Region, site.Id) then
				build(map, site)
			end
		elseif models[id] then
			idleSince[id] = idleSince[id] or os.clock()
			if os.clock() - (idleSince[id] :: number) >= Kit.UnloadAfter then
				unload(id)
			end
		end
	end
	for player, entry in notes do
		local site = Kit.byId(entry.Site)
		local part = if site then propPart(site) else nil
		local root = rootOf(player)
		if not part or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - part.Position).Magnitude > Kit.TouchDistance + NOTE_LEAVE then
			closeNote(player)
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
			warn("[Finds] Sweep failed: " .. tostring(problem))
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
	-- The Interact key beside a find is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		for _, site in Kit.Sites do
			local part = propPart(site)
			if part and (position - part.Position).Magnitude <= Kit.TouchDistance + 1 then
				return true, "Find"
			end
		end
		return nil, nil
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		notes[player] = nil
	end))
	task.spawn(run)
end

-- What a find's prompt does for this player (Play probes drive it).
function Service.Read(player: Player, id: string): string
	return onRead(player, id)
end

-- The live site model, or nil while it is not raised.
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
	for player in notes do
		closeNote(player)
	end
	for _, site in Kit.Sites do
		unload(site.Id)
	end
end

return Service
