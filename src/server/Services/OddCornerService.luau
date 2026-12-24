--!strict
-- ModuleScript: ServerScriptService/AsurasPath/Services/OddCornerService
-- Expansion M3-04, "Odd corners: the kit and the first three". Raises the rooms (Shared/OddCorners) near players and
-- runs their puzzles.
--
-- Each puzzle prop carries a ProximityPrompt. Its Triggered event arrives on the server with its player, so no remote
-- is opened. A press counts only for a player with a loaded world session, standing within the prompt's reach (plus
-- 2 studs of slack), not within REPEAT seconds of their last press on that prop (checked before the ray), and with a
-- clear line of sight to the prop (a server raycast, so a press through a wall is refused).
-- The server owns each player's puzzle state, for the session only: it is not saved, and it starts over when the
-- player walks Kit.LeaveReset studs from the room, leaves the game, or the room is taken down. A wrong step resets it
-- quietly: no sound of its own, and no note except in the bowl store, where taking a bowl says which one is carried
-- and the wrong bowl on the stand says it does not sit right. Solving shows the room's one line to that player and
-- records the room's id as a discovery through WorldService.ReadFind (once, set-only, schema 4 unchanged, pays nothing).
-- The bell hut's chime is the project's Bell sample at each bell's pitch, starting at volume 0 and easing up to
-- Kit.Chime.Peak in small steps, so it never starts loud. Nothing here lights, glows, tweens or flickers.
-- Streaming: each room is one Atomic model under Map_Overworld, raised once a player is within Kit.Activate studs and
-- the region's terrain is written (RegionReadySeconds_<region>), and removed Kit.UnloadAfter seconds after the last
-- player leaves that range.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath")
local Overworld = require(Shared.Shared.Overworld) :: any
local Kit = require(Shared.Shared.OddCorners)
local InputMap = require(Shared.Shared.InputMap) :: any
local Assets = require(Shared.Shared.PresentationAssets) :: any
local WorldService = require(script.Parent:WaitForChild("WorldService") :: ModuleScript) :: any

local Service = {}

local SWEEP = 0.5 -- seconds between range checks
local NOTE_GUI = "OddCornerNote"
local NOTE_SECONDS = 15 -- an open note closes after this long, or once its reader walks off
local NOTE_LEAVE = 8 -- studs past the prompt's reach at which an open note closes
local SLACK = 2 -- studs the server allows past the prompt's reach
local REPEAT = 0.3 -- seconds a player must wait between two presses on the same prop
local EYE = 1.5 -- studs above the root the line-of-sight ray starts

local running = false
local generation = 0 -- each Start and Destroy moves it on, so a restarted service never runs two sweep loops
local models: { [string]: Model } = {}
local idleSince: { [string]: number } = {}
local progress: { [Player]: { [string]: Kit.State } } = {}
local lastAt: { [Player]: { [string]: number } } = {}
local notes: { [Player]: { Gui: BillboardGui, Until: number, Room: string, Part: BasePart } } = {}
local chimes: { [Sound]: number } = {} -- each sound's ring count, so an older ease stops when a new ring starts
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

local function propPart(roomId: string, name: string): BasePart?
	local m = models[roomId]
	local part = if m then m:FindFirstChild(name) else nil
	return if part and part:IsA("BasePart") then part else nil
end

local function stateOf(player: Player, roomId: string): Kit.State
	local mine = progress[player]
	return if mine and mine[roomId] then mine[roomId] else Kit.fresh()
end

local function setState(player: Player, roomId: string, state: Kit.State)
	local mine = progress[player]
	if not mine then
		mine = {}
		progress[player] = mine
	end
	mine[roomId] = state
end

local function closeNote(player: Player)
	local entry = notes[player]
	notes[player] = nil
	if entry and entry.Gui.Parent then
		entry.Gui:Destroy()
	end
end

-- A small card above the prop, in that player's PlayerGui only: the room's name and one line (the room's line on
-- solving, or a bowl's carry note and the wrong-bowl note in the bowl store).
local function showNote(player: Player, room: Kit.Room, part: BasePart, line: string)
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
	head.Text = room.Name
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
	notes[player] = { Gui = gui, Until = os.clock() + NOTE_SECONDS, Room = room.Id, Part = part }
end

-- A bell's ring: its pitch, then from silence up to the peak along a smoothstep, one step every Kit.Chime.Step seconds.
-- A new ring restarts from silence; the older ease sees the count move on and stops.
local function chime(room: Kit.Room, prop: Kit.Prop)
	local sound = room.Sound
	local on = if sound then propPart(room.Id, sound.On) else nil
	local voice = if on then on:FindFirstChildOfClass("Sound") else nil
	if not voice or not prop.Pitch then
		return
	end
	local ring = (chimes[voice] or 0) + 1
	chimes[voice] = ring
	local spec = Kit.Chime
	local steps = math.ceil(spec.Ramp / spec.Step)
	voice.Volume = 0
	voice.PlaybackSpeed = prop.Pitch
	voice.TimePosition = 0
	voice:Play()
	task.spawn(function()
		for i = 1, steps do
			task.wait(spec.Step)
			if not voice.Parent or chimes[voice] ~= ring then
				return
			end
			local t = i / steps
			voice.Volume = spec.Peak * t * t * (3 - 2 * t)
		end
	end)
end

-- True when nothing solid stands between the player's eyes and the prop (other players' characters are ignored).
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

-- One press on a room's prop. Returns "Step" (a right step, or a bowl taken), "Reset" (a wrong step; starts over
-- quietly), "Empty" (the stand with empty hands) or, on solving, ReadFind's answer ("Read" the first time, "Known"
-- after). Refusals change nothing: "NoSite", "NoProp" (unknown, or not raised), "NoSession" (the profile is loading or
-- leaving), "TooFar", "Blocked" (a wall between) or "Busy" (a repeat within REPEAT seconds).
local function onPress(player: Player, roomId: string, name: string): string
	local room = Kit.byId(roomId)
	if not room then
		return "NoSite"
	end
	local prop = Kit.prop(room, name)
	local part = if prop then propPart(roomId, name) else nil
	if not prop or not part then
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
	local key = roomId .. "/" .. name
	local now = os.clock()
	local last = stamps[key]
	if last and now - last < REPEAT then
		return "Busy"
	end
	stamps[key] = now
	if not inSight(root, part) then
		return "Blocked"
	end
	if room.Sound then
		chime(room, prop)
	end
	local state, outcome = Kit.step(room, stateOf(player, roomId), name)
	setState(player, roomId, state)
	if outcome == "Step" and prop.Carry then
		showNote(player, room, part, prop.Carry)
	elseif outcome == "Reset" and room.Puzzle.Wrong then
		showNote(player, room, part, room.Puzzle.Wrong) -- the bowl goes back; the hands are empty again
	end
	if outcome ~= "Solved" then
		return outcome
	end
	local result = WorldService.ReadFind(player.UserId, room.Id) -- publishes the discovery before the line is shown
	showNote(player, room, part, room.Line)
	return result
end

local function build(map: Instance, room: Kit.Room)
	local m = Instance.new("Model")
	m.Name = room.Id
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = frameOf(room.Site)
	local parts: { [string]: BasePart } = {}
	for _, row in room.Parts do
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
	if room.Sound then
		local on = parts[room.Sound.On]
		local id = Assets.Audio and Assets.Audio[room.Sound.Key]
		if on and id then
			local sound = Instance.new("Sound")
			sound.Name = "Chime"
			sound.SoundId = id
			sound.Looped = false
			sound.Volume = 0 -- silent until a bell is rung; each ring eases up from here
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 6
			sound.RollOffMaxDistance = Kit.Chime.Reach
			sound.Parent = on
		end
	end
	for _, prop in room.Props do
		local part = parts[prop.Name]
		if part then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "CornerPrompt"
			prompt.ActionText = prop.Action
			prompt.ObjectText = prop.Object
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = Kit.TouchDistance
			prompt.RequiresLineOfSight = true -- the prop (its parent) is not counted; the server checks again
			prompt:SetAttribute(Kit.SiteAttribute, room.Id)
			prompt:SetAttribute(Kit.PropAttribute, prop.Name)
			InputMap.applyPrompt(prompt)
			prompt.Parent = part
			local roomId, name = room.Id, prop.Name
			prompt.Triggered:Connect(function(player: Player) -- dies with the model
				onPress(player, roomId, name)
			end)
		end
	end
	m:SetAttribute(Kit.SiteAttribute, room.Id)
	m:SetAttribute("AsuraCornerParts", #room.Parts)
	m:AddTag(Kit.Tag)
	m.Parent = map
	models[room.Id] = m
end

local function noticeId(room: Kit.Room): string
	return room.Id .. "Notice"
end

local function buildNotice(map: Instance, room: Kit.Room, notice: Kit.Notice)
	local model = Instance.new("Model")
	model.Name = noticeId(room)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local frame = CFrame.new(notice.X, notice.Y, notice.Z) * CFrame.Angles(0, math.rad(notice.Yaw), 0)
	local function timber(name: string, size: Vector3, x: number, y: number, z: number, tint: string): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = frame * CFrame.new(x, y, z)
		part.Anchored = true
		part.CanTouch = false
		part.Material = Enum.Material.Wood
		part.Color = color(tint)
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end
	for _, x in { -2.15, 2.15 } do
		timber("Post", Vector3.new(0.42, 5.6, 0.5), x, 2.45, 0.18, "OldWood")
	end
	local board = timber("Board", Vector3.new(5.4, 2.25, 0.32), 0, 3.93, -0.11, "Whitewash")
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Front
	face.LightInfluence = 0.4
	face.MaxDistance = 45
	face.Parent = board
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromScale(0.08, 0.08)
	line.Size = UDim2.fromScale(0.84, 0.84)
	line.Font = Enum.Font.Garamond
	line.TextColor3 = color("Soot")
	line.TextScaled = true
	line.TextWrapped = true
	line.Text = notice.Line
	line.Parent = face
	model.Parent = map
	models[model.Name] = model
end

local function unload(id: string)
	for player, entry in notes do
		if entry.Room == id then
			closeNote(player)
		end
	end
	for _, mine in progress do
		mine[id] = nil
	end
	local m = models[id]
	models[id] = nil
	idleSince[id] = nil
	if m then
		for _, d in m:GetDescendants() do
			if d:IsA("Sound") then
				chimes[d] = nil
			end
		end
		m:Destroy() -- its prompts' connections die with it
	end
end

local function regionReady(map: Instance, region: string, id: string): boolean
	return map:GetAttribute("GroundReadySeconds_Place_" .. id) ~= nil or map:GetAttribute("RegionReadySeconds_" .. region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil
end

local function flat(root: BasePart, at: { X: number, Z: number }): number
	return math.sqrt((root.Position.X - at.X) ^ 2 + (root.Position.Z - at.Z) ^ 2)
end

local function updateSite(map: Instance, room: Kit.Room, roots: { BasePart }, notice: Kit.Notice?)
	local at = notice or room.Site
	local id = if notice then noticeId(room) else room.Id
	local near = math.huge
	for _, root in roots do
		near = math.min(near, flat(root, at))
	end
	if near <= Kit.Activate then
		idleSince[id] = nil
		if not models[id] and regionReady(map, room.Region, id) then
			if notice then
				buildNotice(map, room, notice)
			else
				build(map, room)
			end
		end
	elseif models[id] then
		idleSince[id] = idleSince[id] or os.clock()
		if os.clock() - (idleSince[id] :: number) >= Kit.UnloadAfter then
			unload(id)
		end
	end
end

local function sweep(map: Instance)
	local roots: { BasePart } = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			table.insert(roots, root)
		end
	end
	for _, room in Kit.Rooms do
		updateSite(map, room, roots)
		if room.Notice then
			updateSite(map, room, roots, room.Notice)
		end
	end
	-- A half-done puzzle starts over once its player walks off.
	for player, mine in progress do
		local root = rootOf(player)
		for id in mine do
			local room = Kit.byId(id)
			if not root or not room or flat(root, room.Site) > Kit.LeaveReset then
				mine[id] = nil
			end
		end
	end
	for player, entry in notes do
		local root = rootOf(player)
		if not entry.Part.Parent or not root or player.Parent ~= Players or os.clock() >= entry.Until
			or (root.Position - entry.Part.Position).Magnitude > Kit.TouchDistance + NOTE_LEAVE then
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
			warn("[OddCorners] Sweep failed: " .. tostring(problem))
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
	-- The Interact key beside a puzzle prop is the prompt's own key; acknowledge it quietly.
	table.insert(disconnects, WorldService.RegisterInteractable(function(_userId: number, position: Vector3): (boolean?, string?)
		for _, room in Kit.Rooms do
			for _, prop in room.Props do
				local part = propPart(room.Id, prop.Name)
				if part and (position - part.Position).Magnitude <= Kit.TouchDistance + 1 then
					return true, "Find"
				end
			end
		end
		return nil, nil
	end))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		closeNote(player)
		progress[player] = nil
		lastAt[player] = nil
	end))
	task.spawn(run, generation)
end

-- What a prop's prompt does for this player (the M3-04 Play probe and test_odd_corners drive it).
function Service.Press(player: Player, roomId: string, name: string): string
	return onPress(player, roomId, name)
end

-- A copy of this player's puzzle state in a room (session-only).
function Service.Progress(player: Player, roomId: string): Kit.State
	local state = stateOf(player, roomId)
	return { Count = state.Count, Held = state.Held }
end

-- The live room model, or nil while it is not raised.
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
	for _, room in Kit.Rooms do
		unload(room.Id)
		if room.Notice then unload(noticeId(room)) end
	end
	table.clear(progress)
	table.clear(lastAt)
	table.clear(chimes)
end

return Service
