--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/EasterEggService
-- Expansion M3-02, "Five easter eggs from the lore's props". Raises the five eggs and their roadside notices
-- (Shared/EasterEggs) near players, and answers their prompts.
--
-- Touching an egg shows its one line to the toucher and records the egg's id as a discovery through
-- WorldService.ReadFind (saved once, set-only, schema 4 unchanged, pays nothing). Reading a notice shows its line and
-- saves nothing. Neither path opens a remote: each prompt's Triggered event arrives on the server with its player.
-- The flat bell rings for everyone near it: its Sound starts at volume 0 and eases up to Kit.Bell.Peak in small steps,
-- so it never starts loud. Nothing here lights, glows, tweens or flickers.
-- Streaming: each site is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs and
-- the region's terrain is written (RegionReadySeconds_<region>), and removed Kit.UnloadAfter seconds after the last
-- player leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Kit = require(Shared.Shared.EasterEggs)
local InputMap = require(Shared.Shared.InputMap) :: any
local Assets = require(Shared.Shared.PresentationAssets) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local NOTE_GUI = "EasterEggNote"
local NOTE_SECONDS = 15 -- an open note closes after this long, or once its reader walks off
local NOTE_LEAVE = 6 -- studs past the prompt's reach at which an open note closes
local SLACK = 2 -- studs the server allows past the prompt's reach

local running = false
local sites = Kit.sites()
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local rungAt: { [string]: number } = {}
local notes: { [Player]: { Gui: BillboardGui, Until: number, Site: string } } = {}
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

local function siteById(id: string): Kit.SiteEntry?
	for _, site in sites do
		if site.Id == id then
			return site
		end
	end
	return nil
end

local function propPart(site: Kit.SiteEntry): BasePart?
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

-- A small card above the prop, in that player's PlayerGui only: a title and one line.
local function showNote(player: Player, site: Kit.SiteEntry, part: BasePart, title: string, line: string)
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

-- The flat bell's ring: from silence up to the peak along a smoothstep, one step every Kit.Bell.Step seconds.
local function ease(sound: Sound)
	local spec = Kit.Bell
	local steps = math.ceil(spec.Ramp / spec.Step)
	sound.Volume = 0
	sound.TimePosition = 0
	sound:Play()
	task.spawn(function()
		for i = 1, steps do
			task.wait(spec.Step)
			if not sound.Parent then
				return
			end
			local t = i / steps
			sound.Volume = spec.Peak * t * t * (3 - 2 * t)
		end
	end)
end

local function ring(site: Kit.SiteEntry, part: BasePart)
	local sound = part:FindFirstChildOfClass("Sound")
	if not sound then
		return
	end
	local now = os.clock()
	local last = rungAt[site.Id]
	if last and now - last < Kit.Bell.Cooldown then
		return -- one ring at a time
	end
	rungAt[site.Id] = now
	ease(sound)
end

-- A site's prop within reach of the player, or why not.
local function reach(player: Player, id: string): (Kit.SiteEntry?, BasePart?, string?)
	local site = siteById(id)
	if not site then
		return nil, nil, "NoSite"
	end
	local part, root = propPart(site), rootOf(player)
	if not part then
		return nil, nil, "NoProp"
	end
	if not root or (root.Position - part.Position).Magnitude > Kit.TouchDistance + SLACK then
		return nil, nil, "TooFar"
	end
	return site, part, nil
end

-- An egg's prompt. Returns ReadFind's answer ("Read" the first time, "Known" after, "NoSession" while the profile
-- loads), or "NoSite", "NoProp" (not raised) or "TooFar", which show and save nothing.
local function onTouch(player: Player, id: string): string
	local site, part, problem = reach(player, id)
	if not site or not part then
		return problem :: string
	end
	local egg = site.Egg
	if site.Kind ~= "Egg" then
		return "NoSite"
	end
	showNote(player, site, part, egg.Name, egg.Line)
	if egg.Sound then
		ring(site, part)
	end
	return WorldService.ReadFind(player.UserId, egg.Id)
end

-- A notice's prompt: "Read" shows its line; nothing is saved.
local function onRead(player: Player, eggId: string): string
	local egg = Kit.byId(eggId)
	if not egg then
		return "NoSite"
	end
	local site, part, problem = reach(player, Kit.clueId(egg))
	if not site or not part then
		return problem :: string
	end
	showNote(player, site, part, egg.Clue.Title, egg.Clue.Line)
	return "Read"
end

local function build(map: Instance, site: Kit.SiteEntry)
	local m = Instance.new("Model")
	m.Name = site.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = frameOf(site.Site)
	local parts: { [string]: BasePart } = {}
	for _, row in site.Parts do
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
		parts[row.Name] = parts[row.Name] or part
	end
	local egg = site.Egg
	local prop = parts[site.Prop]
	if site.Kind == "Egg" and egg.Sound then
		local on = parts[egg.Sound.On]
		local id = Assets.Audio and Assets.Audio[egg.Sound.Key]
		if on and id then
			local sound = Instance.new("Sound")
			sound.Name = "FlatRing"
			sound.SoundId = id
			sound.Looped = false
			sound.Volume = 0 -- silent until struck; each ring eases up from here
			sound.PlaybackSpeed = Kit.Bell.Pitch
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 6
			sound.RollOffMaxDistance = Kit.Bell.Reach
			sound.Parent = on
		end
	end
	if prop then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EggPrompt"
		prompt.ActionText = if site.Kind == "Egg" then egg.Action else "Read"
		prompt.ObjectText = if site.Kind == "Egg" then egg.Object else egg.Clue.Object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Kit.TouchDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = prop
		local eggId, isEgg = egg.Id, site.Kind == "Egg"
		prompt.Triggered:Connect(function(player: Player) -- dies with the model
			if isEgg then
				onTouch(player, eggId)
			else
				onRead(player, eggId)
			end
		end)
	end
	m:SetAttribute(Kit.SiteAttribute, site.Id)
	m:SetAttribute("AsuraEggParts", #site.Parts)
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
	for _, site in sites do
		local at = site.Site
		local near = math.huge
		for _, root in roots do
			near = math.min(near, math.sqrt((root.Position.X - at.X) ^ 2 + (root.Position.Z - at.Z) ^ 2))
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
		local site = siteById(entry.Site)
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
			warn("[EasterEggs] Sweep failed: " .. tostring(problem))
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
	-- The Interact key beside an egg or a notice is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		for _, site in sites do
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

-- What an egg's prompt does for this player (the M3-02 Play probe and test_easter_eggs drive it).
function Service.Touch(player: Player, id: string): string
	return onTouch(player, id)
end

-- What a notice's prompt does for this player (by the egg's id).
function Service.Read(player: Player, eggId: string): string
	return onRead(player, eggId)
end

-- The live site model (an egg's id, or Kit.clueId(egg) for its notice), or nil while it is not raised.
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
	for _, site in sites do
		unload(site.Id)
	end
	table.clear(rungAt)
end

return Service
