--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/HearthScene
-- Expansion M5-02, "A hearth scene: Lin and Gao after the first sovereign". The server decides when it plays: once a
-- session holds a sovereign's defeat flag and stands near Lin or Gao, WorldService saves the scene's discovery and sets
-- the player attribute Kit.Attribute to Kit.Id. This client then plays the fixed lines (Shared/HearthScene) in speech
-- bubbles over the two speakers' heads, one line at a time. The bubbles live in this player's PlayerGui, so nobody
-- else sees them. They appear and hold steady; nothing fades, moves or flashes. Any key, button, click or tap skips the
-- scene after a short grace. Input the game has already handled counts too: on a phone most taps land on the touch
-- controls, and skipping on those is what "any tap" means. Walking far from both speakers ends it. The start waits
-- while the title screen is up, and a bubble whose head streams out is hung on a marker at the speaker's spot.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared")
local Kit = require(Shared:WaitForChild("HearthScene") :: ModuleScript)
local player = Players.LocalPlayer

-- The scene's timeline. show(speaker, text) puts a line in that speaker's bubble and takes the other's down; clear()
-- takes every bubble down; say(line) logs. start, step, skip and stop take the clock in seconds.
local function newScene(show: (string, string) -> (), clear: () -> (), say: (string) -> ())
	local scene = {}
	local playing, startedAt, current = false, 0, 0

	local function finish(reason: string)
		playing = false
		current = 0
		clear()
		if player then player:SetAttribute(Kit.PlayingAttribute, false) end
		say(Kit.LogTag .. " " .. reason)
	end

	function scene.playing(): boolean
		return playing
	end

	function scene.since(now: number): number
		return now - startedAt
	end

	function scene.start(now: number)
		if playing then
			return
		end
		playing, startedAt, current = true, now, 0
		if player then player:SetAttribute(Kit.PlayingAttribute, true) end
		say(Kit.LogTag .. " played " .. Kit.Name)
	end

	function scene.step(now: number)
		if not playing then
			return
		end
		local index = Kit.lineAt(now - startedAt)
		if index == current then
			return
		end
		if index == -1 then
			finish("done")
			return
		end
		current = index
		if index == 0 then
			clear()
		else
			local line = Kit.Lines[index]
			show(line.Speaker, line.Text)
		end
	end

	function scene.skip(_now: number)
		if playing then
			finish("skipped")
		end
	end

	function scene.stop(reason: string, _now: number)
		if playing then
			finish(reason)
		end
	end

	return scene
end

-- Wiring.
local playerGui = player:WaitForChild("PlayerGui")
local bubbles: { [string]: BillboardGui } = {}
local markers: { [string]: Attachment } = {}

-- The speaker's head: Lin's figure stands in JadeCataclysm, Gao's rig is tagged AsuraNPC in his loggia.
local function headOf(npc: string): BasePart?
	local world = Workspace:FindFirstChild("JadeCataclysm")
	local model: Instance? = if world then world:FindFirstChild(npc) else nil
	if not model then
		for _, tagged in CollectionService:GetTagged("AsuraNPC") do
			if tagged:IsA("Model") and tagged:GetAttribute("AsuraNPC") == npc then
				model = tagged
				break
			end
		end
	end
	local head = if model then model:FindFirstChild("Head") else nil
	return if head and head:IsA("BasePart") then head else nil
end

-- Where a bubble hangs: the head, or a local marker at the catalog's spot when the figure is not streamed in.
local function anchorOf(who: Kit.Speaker): Instance
	local head = headOf(who.Npc)
	if head then
		return head
	end
	local marker = markers[who.Npc]
	if not marker then
		marker = Instance.new("Attachment")
		marker.Name = "HearthScene_" .. who.Npc
		marker.Parent = Workspace.Terrain
		marker.WorldPosition = Vector3.new(who.X, who.Y + 2.5, who.Z)
		markers[who.Npc] = marker
	end
	return marker :: Attachment
end

local function label(parent: Instance, name: string, order: number, size: number, font: Enum.Font, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.LayoutOrder = order
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 0, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.TextWrapped = true
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Font = font
	text.TextSize = size
	text.TextColor3 = color
	text.Parent = parent
	return text
end

-- One bubble per speaker, made on first use. Its bottom sits just above the speaker's name tag at any distance.
local function bubble(key: string): BillboardGui
	local made = bubbles[key]
	if made then
		return made
	end
	local who = Kit.Speakers[key]
	local gui = Instance.new("BillboardGui")
	gui.Name = "HearthBubble_" .. key
	gui.Size = UDim2.fromOffset(320, 200)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.AlwaysOnTop = true -- Gao's bubble reads from the bonfire through the loggia's posts
	gui.LightInfluence = 0
	gui.MaxDistance = Kit.Leave
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Adornee = anchorOf(who)
	local frame = Instance.new("Frame")
	frame.Name = "Bubble"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 0.5, -26)
	frame.Size = UDim2.fromOffset(300, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundColor3 = Color3.fromRGB(28, 24, 21)
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 10)
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	padding.Parent = frame
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 3)
	list.Parent = frame
	label(frame, "Speaker", 1, 14, Enum.Font.Antique, Color3.fromRGB(224, 202, 153)).Text = who.Label
	label(frame, "Line", 2, 18, Enum.Font.Merriweather, Color3.fromRGB(238, 230, 216))
	gui.Parent = playerGui
	bubbles[key] = gui
	return gui
end

local function show(speaker: string, text: string)
	for key in Kit.Speakers do
		local gui = bubble(key)
		if key == speaker then
			((gui:FindFirstChild("Bubble") :: Frame):FindFirstChild("Line") :: TextLabel).Text = text
		end
		gui.Enabled = key == speaker
	end
end

local function clear()
	for _, gui in bubbles do
		gui.Enabled = false
	end
end

local scene = newScene(show, clear, print)

-- Once the scene is over, nothing of it stays.
local function settle()
	if scene.playing() then
		return
	end
	for key, gui in bubbles do
		gui:Destroy()
		bubbles[key] = nil
	end
	for _, marker in markers do
		marker:Destroy()
	end
	table.clear(markers)
end

-- A head that streamed out (or a marker that stands where the head has since streamed in): hang the bubble again.
local function reanchor()
	for key, gui in bubbles do
		local at = gui.Adornee
		if not at or not at:IsDescendantOf(Workspace) or at:IsA("Attachment") then
			local wanted = anchorOf(Kit.Speakers[key])
			if wanted ~= at then
				gui.Adornee = wanted
			end
		end
	end
end

-- The server's word arrives as soon as the scene is due; it starts once the title screen (PlayerGui.AsuraTitle) is
-- gone, so the click that closes the title cannot skip it.
local pending = false
local function listen()
	if player:GetAttribute(Kit.Attribute) == Kit.Id then
		pending = true
	end
end
player:GetAttributeChangedSignal(Kit.Attribute):Connect(listen)
listen()

UserInputService.InputBegan:Connect(function(input: InputObject)
	if scene.playing() and Kit.skips(input.UserInputType.Name, scene.since(os.clock())) then
		scene.skip(os.clock())
		settle()
	end
end)

local function farFromBoth(at: Vector3): boolean
	for _, who in Kit.Speakers do
		if (at - Vector3.new(who.X, who.Y, who.Z)).Magnitude <= Kit.Leave then
			return false
		end
	end
	return true
end

local nextStep = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextStep then
		return
	end
	nextStep = now + 0.1
	if pending and not scene.playing() and not playerGui:FindFirstChild("AsuraTitle") then
		pending = false
		scene.start(now)
	end
	if not scene.playing() then
		return
	end
	reanchor()
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") and farFromBoth(root.Position) then
		scene.stop("left", now)
	else
		scene.step(now)
	end
	settle()
end)
