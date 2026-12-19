--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/GraveRobberCampService
-- Expansion M1-03. Raises the grave-robber camp (Shared/GraveRobberCamp) on the Canyon Tomb forecourt and answers
-- its ledger page. The crew itself spawns through WorldDefinitions/AIService like any other foe.
--
-- Streaming: the camp is one Atomic model under Map_Overworld, raised once a player is within Camp.Activate studs
-- of the Saltreach's box and the ground under the captain is written (SiteReady_Spawn_<captain>), and removed
-- Camp.UnloadAfter seconds after the last player leaves that range (the BiomeDressingService rule).
-- The ledger: a prompt on the page. WorldService.ReadFind decides: before the player has beaten the captain the
-- page refuses (a toast); after, it shows to that player alone and its first reading records the discovery
-- Camp.Discovery. Reading pays no Essence.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Camp = require(Shared.Shared.GraveRobberCamp)
local Config = require(Shared.Config) :: any
local InputMap = require(Shared.Shared.InputMap) :: any
local Assets = require(Shared.Shared.PresentationAssets) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any
local DialogueActions = require(script.Parent:WaitForChild("DialogueActions") :: ModuleScript)

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local PAGE_GUI = "GraveRobberLedger"
local PAGE_SECONDS = 45 -- an open page closes after this long, or once its reader walks off
local PAGE_LEAVE = 6 -- studs past ReadDistance at which an open page closes

local running = false
local model: Model? = nil
local idleSince: number? = nil
local connections: { RBXScriptConnection } = {}
local disconnectInteract: (() -> ())? = nil
local open: { [Player]: { Gui: BillboardGui, Until: number } } = {}

local function color(key: string): Color3
	local rgb = Camp.Colors[key]
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function floorY(): number
	return Camp.Frame.Y + Camp.FloorLift
end

local function placeCFrame(at: { number }, turn: { number }?): CFrame
	local x, z = Camp.toWorld(at[1], at[3])
	local frame = CFrame.new(x, floorY() + at[2], z) * CFrame.Angles(0, math.rad(Camp.Frame.Yaw), 0)
	if turn then
		frame *= CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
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

local function pagePart(): BasePart?
	local m = model
	local part = if m then m:FindFirstChild(Camp.LedgerPart) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- The page as its reader sees it: a parchment card above the crate, in that player's PlayerGui only. Its size is
-- Camp.Page's; the lines scale down to fit it but never below Camp.Page.MinBody.
local function showPage(player: Player, page: BasePart): BillboardGui?
	closePage(player)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local layout = Camp.Page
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
	title.Text = Camp.Ledger.Title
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
	body.Text = Camp.ledgerText()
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
		remote:FireClient(player, { action = "Refused", message = Camp.Refusal })
	end
end

-- The prompt's path: in reach of the page, WorldService.ReadFind decides; a locked page refuses with a toast, an
-- open one shows. Returns ReadFind's answer, or "NoPage" (the camp is not raised) or "TooFar".
local function onRead(player: Player): string
	local page, root = pagePart(), rootOf(player)
	if not page then
		return "NoPage"
	end
	if not root or (root.Position - page.Position).Magnitude > Camp.ReadDistance + 2 then
		return "TooFar"
	end
	local result = WorldService.ReadFind(player.UserId, Camp.Discovery, Camp.Flag)
	if result == "Locked" then
		refuse(player)
	elseif result == "Read" or result == "Known" then
		showPage(player, page)
	end
	return result
end

local function build(map: Instance)
	local m = Instance.new("Model")
	m.Name = Camp.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local parts: { [string]: BasePart } = {}
	for _, row in Camp.Props do
		local part = Instance.new("Part")
		part.Name = row.Name
		if row.Shape then
			part.Shape = (Enum.PartType :: any)[row.Shape]
		end
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		part.CFrame = placeCFrame(row.At, row.Turn)
		part.Anchored = true
		part.CanCollide = row.Solid == true
		part.CanTouch = false
		part.CanQuery = row.Solid == true or row.Name == Camp.LedgerPart
		part.Color = color(row.Color)
		part.Material = (Enum.Material :: any)[row.Material]
		part.Transparency = row.Transparency or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = m
		parts[row.Name] = parts[row.Name] or part
	end
	local glow = parts[Camp.Light.On]
	if glow then
		local light = Instance.new("PointLight")
		light.Range = Camp.Light.Range
		light.Brightness = Camp.Light.Brightness
		light.Color = color("LampGlow")
		light.Shadows = false
		light.Parent = glow
	end
	for _, bed in Camp.Sounds do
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
	local page = parts[Camp.LedgerPart]
	if page then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ReadLedger"
		prompt.ActionText = "Read"
		prompt.ObjectText = "Dig ledger"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Camp.ReadDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = page
		prompt.Triggered:Connect(function(player: Player) onRead(player) end) -- dies with the model
	end
	local bowl = parts[Camp.BowlPart]
	if bowl and DialogueActions then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TakeRobbedBowl"
		prompt.ActionText = "Take"
		prompt.ObjectText = "Bronze bowl"
		prompt.MaxActivationDistance = Camp.BowlDistance
		prompt.RequiresLineOfSight = false
		InputMap.applyPrompt(prompt)
		prompt.Parent = bowl
		prompt.Triggered:Connect(function(player: Player)
			local function inReach(): boolean
				return model == m and DialogueActions.near(player, bowl.Position, Camp.BowlDistance)
			end
			if not inReach() then return end
			local ok = DialogueActions.quest(player, "ledgerBowl", inReach)
			if ok then DialogueActions.refresh(player.UserId) end
		end)
	end
	m:SetAttribute("AsuraCampParts", #Camp.Props)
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
-- The diggers' idle dig (Camp.Dig): one entry per digger now digging.
type Digging = { Track: AnimationTrack, Spade: { BasePart }, Hidden: { [BasePart]: number }, Watch: RBXScriptConnection }
local digging: { [Model]: Digging } = {}
local DIGGER_SPAWNS: { [string]: boolean } = {}
for _, home in Camp.Homes do
	if home.Mob == "GraveRobberDigger" then
		DIGGER_SPAWNS[home.Spawn] = true
	end
end

local function stopDig(digger: Model)
	local state = digging[digger]
	if not state then
		return
	end
	digging[digger] = nil
	state.Watch:Disconnect()
	state.Track:Stop(0.15)
	for _, part in state.Spade do
		part:Destroy()
	end
	for part, transparency in state.Hidden do
		part.Transparency = transparency
	end
	digger:SetAttribute(Camp.Dig.Attribute, nil) -- FighterAnimations takes the digger back
end

local function spadePart(spec: any, size: Vector3, offset: CFrame, hand: BasePart): BasePart
	local part = Instance.new("Part")
	part.Name, part.Size = spec.Name, size
	part.Color, part.Material = color(spec.Color), (Enum.Material :: any)[spec.Material]
	if spec.Shape then
		part.Shape = (Enum.PartType :: any)[spec.Shape]
	end
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CFrame = hand.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = hand, part, part
	part.Parent = hand.Parent
	return part
end

local function startDig(digger: Model, humanoid: Humanoid)
	local hand = digger:FindFirstChild("RightHand")
	if not (hand and hand:IsA("BasePart")) then
		return
	end
	local dig = Camp.Dig
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = dig.Clip
	local track = animator:LoadAnimation(animation)
	-- The spade along the haft axis (RightHand space): the haft past both hands, the blade past the right one.
	local axis = Vector3.new(dig.Grip[1], dig.Grip[2], dig.Grip[3]).Unit
	local frame = CFrame.fromMatrix(Vector3.zero, axis:Cross(Vector3.xAxis).Unit, axis)
	local blade = dig.Blade
	-- A cylinder's axis is its X, so the discs turn a quarter about the haft to lie flat in the blade.
	local disc = (frame - axis * (dig.Below + blade.Length)) * CFrame.Angles(0, math.pi / 2, 0)
	local spade = {
		spadePart(dig.Haft, Vector3.new(dig.Haft.Width, dig.Above + dig.Below, dig.Haft.Width),
			frame + axis * (dig.Above - dig.Below) / 2, hand),
		spadePart(dig.Socket, Vector3.new(dig.Socket.Width, dig.Socket.Length, dig.Socket.Width),
			frame - axis * (dig.Below - dig.Socket.Length / 2), hand),
		spadePart(blade, Vector3.new(blade.Width, blade.Length, blade.Thick), frame - axis * (dig.Below + blade.Length / 2), hand),
		-- the rim is a full-width disc a hair thinner than the blade, so the blade and the tip cover all but its band
		spadePart(dig.Edge, Vector3.new(blade.Thick - 0.01, blade.Width, blade.Width), disc, hand),
		spadePart(dig.Tip, Vector3.new(blade.Thick, blade.Width - 2 * dig.Edge.Band, blade.Width - 2 * dig.Edge.Band), disc, hand),
	}
	local hidden: { [BasePart]: number } = {}
	local weapon = digger:FindFirstChild("AsuraWeapon")
	if weapon then
		for _, part in { weapon, table.unpack(weapon:GetDescendants()) } do
			if part:IsA("BasePart") then
				hidden[part] = part.Transparency
				part.Transparency = 1
			end
		end
	end
	digging[digger] = { Track = track, Spade = spade, Hidden = hidden, Watch = digger:GetAttributeChangedSignal("AsuraAIMode"):Connect(function()
		if not dig.Modes[digger:GetAttribute("AsuraAIMode")] then
			stopDig(digger) -- a fight drops the spade at once, not on the next sweep
		end
	end) }
	digger:SetAttribute(dig.Attribute, "Dig|" .. Camp.Id)
	track.Looped = true
	track:Play(0.3)
	-- Each digger starts a third of the loop from the next (by his spawn's letter), so the camp never digs in unison.
	local phase = (string.byte(tostring(digger:GetAttribute("AsuraSpawn")), -1) % 3) / 3
	task.spawn(function()
		while track.Length == 0 and digging[digger] do
			task.wait()
		end
		if digging[digger] then
			track.TimePosition = phase * track.Length
		end
	end)
end

-- Start or stop each camp digger's dig to match Camp.shouldDig.
local function dig()
	local root = Workspace:FindFirstChild(Config.Names.Root)
	local entities = root and root:FindFirstChild("Entities")
	for digger in digging do
		if digger.Parent ~= entities then
			stopDig(digger)
		end
	end
	if not entities or Camp.Dig.Clip == "" then
		return
	end
	for _, digger in entities:GetChildren() do
		if not (digger:IsA("Model") and DIGGER_SPAWNS[digger:GetAttribute("AsuraSpawn") :: any]) then
			continue
		end
		local humanoid = digger:FindFirstChildOfClass("Humanoid")
		local body = digger.PrimaryPart
		local velocity = if body then body.AssemblyLinearVelocity else Vector3.zero
		local wants = humanoid ~= nil and Camp.shouldDig(digger:GetAttribute("AsuraAIMode") :: any,
			Vector3.new(velocity.X, 0, velocity.Z).Magnitude, humanoid.Health)
		if wants and not digging[digger] then
			startDig(digger, humanoid :: Humanoid)
		elseif not wants and digging[digger] then
			stopDig(digger)
		end
	end
end

local function boxDistance(bounds: any, x: number, z: number): number
	local dx = math.max(math.abs(x - bounds.Center.X) - bounds.Size.X / 2, 0)
	local dz = math.max(math.abs(z - bounds.Center.Z) - bounds.Size.Z / 2, 0)
	return math.sqrt(dx * dx + dz * dz)
end

local function sweep(map: Instance)
	local bounds = Overworld.Regions[Camp.Region].Bounds
	local near = math.huge
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			near = math.min(near, boxDistance(bounds, root.Position.X, root.Position.Z))
		end
	end
	if near <= Camp.Activate then
		idleSince = nil
		local captain = Overworld.Minibosses[Camp.Captain].Spawn
		if not model and map:GetAttribute("SiteReady_Spawn_" .. captain) then
			build(map)
		end
	elseif model then
		idleSince = idleSince or os.clock()
		if os.clock() - (idleSince :: number) >= Camp.UnloadAfter then
			unload()
		end
	end
	dig()
	local page = pagePart()
	for player, entry in open do
		local root = rootOf(player)
		if not page or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - page.Position).Magnitude > Camp.ReadDistance + PAGE_LEAVE then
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
			warn("[GraveRobberCamp] Sweep failed: " .. tostring(problem))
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
	-- Acknowledge the Interact key quietly when a camp prompt handles it.
	disconnectInteract = WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		local page = pagePart()
		if page and (position - page.Position).Magnitude <= Camp.ReadDistance + 1 then
			return true, "Ledger"
		end
		local bowl = if model then model:FindFirstChild(Camp.BowlPart) else nil
		if bowl and bowl:IsA("BasePart") and (position - bowl.Position).Magnitude <= Camp.BowlDistance then
			return true, "Bowl"
		end
		return nil, nil
	end)
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		open[player] = nil
	end))
	task.spawn(run)
end

-- What the page's prompt does for this player (the M1-03 Play probe and test_grave_robbers drive it).
function Service.Read(player: Player): string
	return onRead(player)
end

-- The live camp model, or nil while it is not raised (the M1-03 Play probe reads it).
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
	for digger in digging do
		stopDig(digger)
	end
	unload()
end

return Service
