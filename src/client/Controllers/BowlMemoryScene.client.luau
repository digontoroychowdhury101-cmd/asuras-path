--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Bowls = require(Shared:WaitForChild("BowlMemories") :: ModuleScript)
local Kit = require(Shared:WaitForChild("BowlMemoryScenes") :: ModuleScript)
local Overworld = require(Shared:WaitForChild("Overworld") :: ModuleScript)
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local BUBBLE_WIDTH, BUBBLE_HEIGHT = 210, 52
local HEAD_OFFSET = 1.15
local tones: { [string]: Color3 } = {
	Cloth = Color3.fromRGB(180, 199, 190),
	Trim = Color3.fromRGB(126, 156, 148),
	Skin = Color3.fromRGB(226, 222, 200),
	Keepsake = Color3.fromRGB(221, 201, 158),
}

type Playback = {
	Character: Model,
	BowlModel: Instance,
	Prop: BasePart,
	Scene: Kit.Scene,
	Model: Model,
	Parts: { Part },
	Head: Part,
	Bubble: BillboardGui,
	Text: TextLabel,
	Started: number,
}
local active: Playback? = nil
local pending: { Id: string, Until: number }? = nil
local seen: { [string]: boolean } = {}

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { Workspace.Terrain }
ground.IgnoreWater = true

local function rootOf(character: Model?): BasePart?
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function placement(site: Bowls.Site, prop: BasePart): CFrame?
	-- Local -Z faces the road. Use the shoulder to either side, behind the prompt.
	for _, side in { 1, -1 } do
		local x, z = Bowls.toWorld(site, side * Kit.Side, Kit.Behind)
		local hit = Workspace:Raycast(Vector3.new(x, site.Floor + 8, z), Vector3.new(0, -20, 0), ground)
		if hit and hit.Normal.Y >= 0.8 then
			local at, normal = hit.Position, hit.Normal
			local toward = Vector3.new(prop.Position.X - at.X, 0, prop.Position.Z - at.Z)
			local alongGround = toward - normal * toward:Dot(normal)
			return CFrame.lookAt(at, at + alongGround, normal)
		end
	end
	return nil
end

local function buildFigure(scene: Kit.Scene, frame: CFrame): (Model, { Part }, Part)
	local model = Instance.new("Model")
	model.Name = "BowlMemoryFigure"
	local parts: { Part } = {}
	local head: Part? = nil
	for _, row in scene.Parts do
		local part = Instance.new("Part")
		part.Name = row.Name
		part.Shape = (Enum.PartType :: any)[row.Shape]
		part.Size = Vector3.new(row.Size[1], row.Size[2], row.Size[3])
		part.CFrame = frame * CFrame.new(row.At[1], row.At[2], row.At[3]) * CFrame.Angles(math.rad(row.Tilt), 0, 0)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Color = tones[row.Tone]
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Transparency = Kit.Transparency
		part.Parent = model
		table.insert(parts, part)
		if row.Name == "Head" then head = part end
	end
	return model, parts, assert(head)
end

local function buildBubble(head: Part): (BillboardGui, TextLabel)
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "BowlMemoryBubble"
	bubble.Adornee = head
	bubble.Size = UDim2.fromOffset(BUBBLE_WIDTH, BUBBLE_HEIGHT)
	bubble.StudsOffset = Vector3.new(0, HEAD_OFFSET, 0)
	bubble.AlwaysOnTop = true
	bubble.LightInfluence = 0
	bubble.Enabled = false
	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.Size = UDim2.fromScale(1, 1)
	line.BackgroundColor3 = Color3.fromRGB(32, 40, 37)
	line.BackgroundTransparency = 0.08
	line.BorderSizePixel = 0
	line.TextColor3 = Color3.fromRGB(245, 239, 220)
	line.Font = Enum.Font.Garamond
	line.TextSize = 19
	line.TextWrapped = true
	line.Parent = bubble
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = line
	return bubble, line
end

local function placeBubble(play: Playback)
	local lift = HEAD_OFFSET
	local note = playerGui:FindFirstChild("BowlMemoryNote")
	local camera = Workspace.CurrentCamera
	if camera and note and note:IsA("BillboardGui") and note.Adornee == play.Prop and note.Enabled then
		local up = camera.CFrame.UpVector
		local at = play.Head.Position + up * lift
		local speech = camera:WorldToViewportPoint(at)
		local card = camera:WorldToViewportPoint(play.Prop.Position + up * note.StudsOffset.Y)
		local halfWidth = (BUBBLE_WIDTH + note.Size.X.Offset) / 2 + 6
		local halfHeight = (BUBBLE_HEIGHT + note.Size.Y.Offset) / 2 + 6
		if speech.Z > 0 and card.Z > 0 and math.abs(speech.X - card.X) < halfWidth and math.abs(speech.Y - card.Y) < halfHeight then
			-- The note has a fixed pixel size. Lift the bubble by the overlap at its current depth.
			local higher = camera:WorldToViewportPoint(at + up)
			local pixelsPerStud = speech.Y - higher.Y
			if pixelsPerStud > 0 then lift += (speech.Y - card.Y + halfHeight) / pixelsPerStud end
		end
	end
	play.Bubble.StudsOffset = Vector3.new(0, lift, 0)
end

local function stop()
	local play = active
	active = nil
	if play then
		play.Bubble:Destroy()
		play.Model:Destroy()
	end
end

local function listen()
	local id = player:GetAttribute(Kit.Attribute)
	if type(id) == "string" and Kit.ById[id] and not seen[id] then
		pending = { Id = id, Until = os.clock() + Kit.PlacementWait }
	else
		pending = nil
	end
end

local function start(id: string, now: number)
	local scene, bowl = Kit.ById[id], Bowls.byId(id)
	local character = player.Character
	local root = rootOf(character)
	local map = Workspace:FindFirstChild(Overworld.Root)
	local bowlModel = if map then map:FindFirstChild(id) else nil
	local prop = if bowlModel then bowlModel:FindFirstChild(Bowls.Prop) else nil
	if not (bowl and bowlModel and character and root and prop and prop:IsA("BasePart")) then return end
	if (root.Position - prop.Position).Magnitude >= Kit.Leave then
		pending = nil
		return
	end
	local frame = placement(bowl.Site, prop)
	if not frame then return end

	local model, parts, head = buildFigure(scene, frame)
	local bubble, text = buildBubble(head)
	active = { Character = character, BowlModel = bowlModel, Prop = prop, Scene = scene, Model = model,
		Parts = parts, Head = head, Bubble = bubble, Text = text, Started = now }
	seen[id] = true
	pending = nil
	model.Parent = Workspace
	bubble.Parent = playerGui
end

local function step()
	if not active and not pending then return end
	local now = os.clock()
	local play = active
	if play then
		local root = rootOf(player.Character)
		local map = Workspace:FindFirstChild(Overworld.Root)
		local line, fade = Kit.at(play.Scene, now - play.Started)
		if not root or player.Character ~= play.Character or not map or play.BowlModel.Parent ~= map
			or play.Prop.Parent ~= play.BowlModel or play.Bubble.Parent ~= playerGui or playerGui.Parent ~= player
			or (root.Position - play.Prop.Position).Magnitude >= Kit.Leave or fade >= 1 then
			stop()
		else
			play.Bubble.Enabled = line ~= nil
			if line then
				if play.Text.Text ~= line then play.Text.Text = line end
				placeBubble(play)
			elseif fade > 0 then
				for _, part in play.Parts do part.Transparency = Kit.Transparency + (1 - Kit.Transparency) * fade end
			end
		end
	end
	local request = pending
	if request then
		if now >= request.Until then
			pending = nil
		elseif not active then
			start(request.Id, now)
		end
	end
end

local connections = {
	player:GetAttributeChangedSignal(Kit.Attribute):Connect(listen),
	RunService.Heartbeat:Connect(step),
	player.CharacterRemoving:Connect(function()
		pending = nil
		stop()
	end),
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local play = active
		if play and Kit.skips(input.UserInputType.Name, os.clock() - play.Started) then stop() end
	end),
}
script.Destroying:Connect(function()
	for _, connection in connections do connection:Disconnect() end
	stop()
end)
listen()
