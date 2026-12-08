--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/StairDeserterPostService
-- Expansion M1-05. Raises the stair deserters' toll box at the Pass Foot guard post (Shared/StairDeserterPost) on
-- the Ashen Stair and answers its toll-book note. Quartermaster Seln and the two deserters spawn through
-- WorldDefinitions/AIService like any other foe.
--
-- Streaming: the post is one Atomic model under Map_Overworld, raised once a player is within Post.Activate studs
-- of the Ashen Stair's box and the ground under the quartermaster is written (SiteReady_Spawn_<captain>), and
-- removed Post.UnloadAfter seconds after the last player leaves that range.
-- Seating: each prop (or rigid assembly via Anchor) seats on the written terrain surface via downward
-- workspace:Raycast with RaycastParams, falling back to Overworld.heightAt + Post.FloorLift.
-- The toll book: a prompt on the open toll box. WorldService.ReadFind decides: before the player has beaten the
-- quartermaster the book refuses (a toast); after, it shows to that player alone and records Post.Discovery once.
-- Reading pays no Essence. The distance check is on the server.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Post = require(Shared.Shared.StairDeserterPost)
local InputMap = require(Shared.Shared.InputMap) :: any
local Assets = require(Shared.Shared.PresentationAssets) :: any

export type WorldApi = {
	ReadFind: (userId: number, id: string, after: string?) -> string,
	RegisterInteractable: (handler: (userId: number, position: Vector3) -> (boolean?, string?)) -> () -> (),
}

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local PAGE_GUI = "StairTollLedger"
local PAGE_SECONDS = 45 -- an open page closes after this long, or once its reader walks off
local PAGE_LEAVE = 6 -- studs past ReadDistance at which an open note closes

local running = false
local model: Model? = nil
local idleSince: number? = nil
local connections: { RBXScriptConnection } = {}
local disconnectInteract: (() -> ())? = nil
local worldApi: WorldApi = nil :: any
local open: { [Player]: { Gui: BillboardGui, Until: number } } = {}

local function color(key: string): Color3
	local rgb = Post.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Sample the written terrain surface at (x, z) with a downward RaycastParams raycast, falling back to heightAt + FloorLift.
local function surfaceY(x: number, z: number, rayParams: RaycastParams?): number
	local fallback = Overworld.heightAt(x, z) + Post.FloorLift
	if rayParams then
		local ok, hit = pcall(function()
			return Workspace:Raycast(Vector3.new(x, fallback + 12, z), Vector3.new(0, -32, 0), rayParams)
		end)
		if ok and hit then
			return hit.Position.Y
		end
	end
	return fallback
end

local function placeCFrame(row: Post.Prop, rayParams: RaycastParams?, cache: { [string]: number }): CFrame
	local ax, az = row.At[1], row.At[3]
	local anchor = row.Anchor
	local gx, gz = if anchor then anchor[1] else ax, if anchor then anchor[2] else az
	local key = string.format("%.2f,%.2f", gx, gz)
	local floor = cache[key]
	if floor == nil then
		local wx, wz = Post.toWorld(gx, gz)
		floor = surfaceY(wx, wz, rayParams)
		cache[key] = floor
	end
	local x, z = Post.toWorld(ax, az)
	local frame = CFrame.new(x, floor + row.At[2], z) * CFrame.Angles(0, math.rad(Post.Frame.Yaw), 0)
	if row.Turn then
		frame *= CFrame.Angles(math.rad(row.Turn[1]), math.rad(row.Turn[2]), math.rad(row.Turn[3]))
	end
	return frame
end

local function closePage(player: Player)
	local entry = open[player]
	open[player] = nil
	if entry and entry.Gui.Parent then
		entry.Gui:Destroy()
	end
end

local function ledgerPart(): BasePart?
	local m = model
	local part = if m then m:FindFirstChild(Post.LedgerPart) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- The toll book as its reader sees it: a parchment card above the open toll box, in that player's PlayerGui only.
local function showPage(player: Player, page: BasePart): BillboardGui?
	closePage(player)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local layout = Post.Page
	local gui = Instance.new("BillboardGui")
	gui.Name = PAGE_GUI
	gui.Adornee = page
	gui.Size = UDim2.fromOffset(layout.Width, layout.Height)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	-- Roblox culls by the camera's distance, and the camera trails the reader by its boom (about 11 studs, 16 when
	-- locked), so a short MaxDistance hid the note from a reader at the prompt's edge. The sweep closes it instead.
	gui.MaxDistance = math.huge
	gui.ResetOnSpawn = false
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = color("Parchment")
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
	title.Text = Post.Ledger.Title
	title.Parent = card
	local body = Instance.new("TextLabel")
	body.Name = "Lines"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, layout.TitleHeight + layout.Gap)
	body.Size = UDim2.new(1, 0, 1, -(layout.TitleHeight + layout.Gap))
	body.Font = Enum.Font.Garamond
	body.TextSize = layout.Body
	body.TextScaled = true
	body.RichText = false
	body.TextColor3 = Color3.fromRGB(58, 44, 32)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = Post.ledgerText()
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = layout.MinBody
	limit.MaxTextSize = layout.Body
	limit.Parent = body
	body.Parent = card
	gui.Parent = playerGui
	open[player] = { Gui = gui, Until = os.clock() + PAGE_SECONDS }
	return gui
end

local remote: RemoteEvent? = nil
local function refuse(player: Player)
	local net = Shared:FindFirstChild("Net")
	remote = remote or (if net then net:FindFirstChild("DialogueIntent") :: RemoteEvent? else nil)
	if remote then
		remote:FireClient(player, { action = "Refused", message = Post.Refusal })
	end
end

-- The prompt's path: in reach of the note, WorldService.ReadFind decides; a locked note refuses with a toast, an
-- open one shows. Returns ReadFind's answer, or "NoPage" (the post is not raised) or "TooFar".
local function onRead(player: Player): string
	local page, root = ledgerPart(), rootOf(player)
	if not page then
		return "NoPage"
	end
	if not root or (root.Position - page.Position).Magnitude > Post.ReadDistance + 2 then
		return "TooFar"
	end
	local result = worldApi.ReadFind(player.UserId, Post.Discovery, Post.Flag)
	if result == "Locked" then
		refuse(player)
	elseif result == "Read" or result == "Known" then
		showPage(player, page)
	end
	return result
end

local function makeGroundParams(): RaycastParams?
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if terrain then { terrain } else {}
	params.IgnoreWater = true
	return if terrain then params else nil
end

local function build(map: Instance)
	local m = Instance.new("Model")
	m.Name = Post.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local rayParams = makeGroundParams()
	local floors: { [string]: number } = {}
	local parts: { [string]: BasePart } = {}
	for _, row in Post.Props do
		local part = Instance.new("Part")
		part.Name = row.Name
		if row.Shape then
			part.Shape = (Enum.PartType :: any)[row.Shape]
		end
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		part.CFrame = placeCFrame(row, rayParams, floors)
		part.Anchored = true
		part.CanCollide = row.Solid == true
		part.CanTouch = false
		part.CanQuery = row.Solid == true or row.Name == Post.LedgerPart
		part.Color = color(row.Color)
		part.Material = (Enum.Material :: any)[row.Material]
		part.Transparency = row.Transparency or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		parts[row.Name] = parts[row.Name] or part
	end
	local glow = parts[Post.Light.On]
	if glow then
		local light = Instance.new("PointLight")
		light.Range = Post.Light.Range
		light.Brightness = Post.Light.Brightness
		light.Color = color("LampGlow")
		light.Shadows = false
		light.Parent = glow
	end
	for _, bed in Post.Sounds do
		local on = parts[bed.On]
		local id = Assets.Audio and Assets.Audio[bed.Key]
		if on and id then
			local sound = Instance.new("Sound")
			sound.Name = bed.Name
			sound.SoundId = id
			sound.Looped = true
			sound.Volume = bed.Volume
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 6
			sound.RollOffMaxDistance = bed.Reach
			sound.Parent = on
			sound.Playing = true
		end
	end
	local page = parts[Post.LedgerPart]
	if page then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ReadTollLedger"
		prompt.ActionText = "Read"
		prompt.ObjectText = Post.PromptText
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Post.ReadDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = page
		prompt.Triggered:Connect(function(player: Player) onRead(player) end) -- dies with the model
	end
	m:SetAttribute("AsuraPostParts", #Post.Props)
	m.Parent = map
	model = m
end

local function unload()
	for player in open do
		closePage(player)
	end
	local m = model
	model = nil
	if m then
		m:Destroy() -- its prompt's connection dies with it
	end
end

-- Studs from (x, z) to the region's box in XZ (0 inside it).
local function boxDistance(bounds: any, x: number, z: number): number
	local dx = math.max(math.abs(x - bounds.Center.X) - bounds.Size.X / 2, 0)
	local dz = math.max(math.abs(z - bounds.Center.Z) - bounds.Size.Z / 2, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function sweep(map: Instance)
	local bounds = Overworld.Regions[Post.Region].Bounds
	local near = math.huge
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			near = math.min(near, boxDistance(bounds, root.Position.X, root.Position.Z))
		end
	end
	if near <= Post.Activate then
		idleSince = nil
		local captain = Overworld.Minibosses[Post.Captain].Spawn
		if not model and map:GetAttribute("SiteReady_Spawn_" .. captain) then
			build(map)
		end
	elseif model then
		idleSince = idleSince or os.clock()
		if os.clock() - (idleSince :: number) >= Post.UnloadAfter then
			unload()
		end
	end
	local page = ledgerPart()
	for player, entry in open do
		local root = rootOf(player)
		if not page or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - page.Position).Magnitude > Post.ReadDistance + PAGE_LEAVE then
			closePage(player)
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
			warn("[StairDeserterPost] Sweep failed: " .. tostring(problem))
		end
		task.wait(SWEEP)
	end
end

-- Started by WorldService.Start() (so Bootstrap stays untouched). Accepts WorldService's API table to avoid circular require.
function Service.Start(api: WorldApi?)
	if not Overworld.Active or running then
		return
	end
	worldApi = api or (require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any)
	running = true
	-- The Interact key beside the note is the prompt's own key; acknowledge it quietly.
	disconnectInteract = worldApi.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		local page = ledgerPart()
		if page and (position - page.Position).Magnitude <= Post.ReadDistance + 1 then
			return true, "TollLedger"
		end
		return nil, nil
	end)
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		open[player] = nil
	end))
	task.spawn(run)
end

-- What the toll book's prompt does for this player (the M1-05 Play probe and test_stair_deserters drive it).
function Service.Read(player: Player): string
	return onRead(player)
end

-- The live post model, or nil while it is not raised (the M1-05 Play probe reads it).
function Service.Model(): Model?
	return model
end

function Service.Destroy()
	running = false
	if disconnectInteract then
		disconnectInteract()
		disconnectInteract = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	unload()
end

return Service
