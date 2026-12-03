--!strict
-- LocalScript: StarterPlayer/StarterPlayerScripts/Lift
-- Expansion M2-04, the Lift (Services/LiftService, Shared/LiftRules). Local presentation only; the server decides.
-- 1. A fallen friend's Lift prompt: this client keeps a Lift prompt only when the fallen player is in this player's
--    party and is not this player, and disables it otherwise (as HiddenWalls does with its prompts). The server still
--    checks the party, the range and the hold time before it lifts anyone.
-- 2. This player's own down state: while AsuraDownEnds is set, a small card shows the seconds left and a button to
--    return to the altar (Net.LiftRemote). The text changes once a second; nothing fades, moves or flashes.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Root = ReplicatedStorage:WaitForChild("AsurasPath")
local Rules = require(Root:WaitForChild("Shared"):WaitForChild("LiftRules") :: ModuleScript)

local player = Players.LocalPlayer
local DOWN_ATTRIBUTE = "AsuraDownEnds"
local INK = Color3.fromRGB(35, 30, 26)
local PAPER = Color3.fromRGB(220, 207, 179)

-- 1. Prompts ------------------------------------------------------------------------------------

local function party(): string?
	local id = player:GetAttribute("PartyId")
	return if type(id) == "string" and id ~= "" then id else nil
end

local function applyPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local mine = party()
	prompt.Enabled = mine ~= nil and prompt:GetAttribute("AsuraLiftParty") == mine
		and prompt:GetAttribute("AsuraLiftFor") ~= player.UserId
end

local function applyAll()
	for _, prompt in CollectionService:GetTagged(Rules.PromptTag) do
		applyPrompt(prompt)
	end
end

CollectionService:GetInstanceAddedSignal(Rules.PromptTag):Connect(applyPrompt)
player:GetAttributeChangedSignal("PartyId"):Connect(applyAll)
applyAll()

-- 2. The fallen player's card ---------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LiftCard"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.Enabled = false

local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 1)
card.Position = UDim2.new(0.5, 0, 0.74, 0)
card.Size = UDim2.fromOffset(340, 118)
card.BackgroundColor3 = INK
card.BackgroundTransparency = 0.15
card.BorderSizePixel = 0
card.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = card

local function label(name: string, text: string, y: number, size: number): TextLabel
	local line = Instance.new("TextLabel")
	line.Name = name
	line.BackgroundTransparency = 1
	line.Position = UDim2.new(0, 14, 0, y)
	line.Size = UDim2.new(1, -28, 0, size + 6)
	line.Font = Enum.Font.Garamond
	line.TextSize = size
	line.TextColor3 = PAPER
	line.TextXAlignment = Enum.TextXAlignment.Center
	line.Text = text
	line.Parent = card
	return line
end
label("Title", "Fallen", 8, 24)
local status = label("Status", "", 38, 20)

local button = Instance.new("TextButton")
button.Name = "GiveUp"
button.AnchorPoint = Vector2.new(0.5, 0)
button.Position = UDim2.new(0.5, 0, 0, 72)
button.Size = UDim2.fromOffset(220, 34)
button.BackgroundColor3 = PAPER
button.BorderSizePixel = 0
button.AutoButtonColor = true
button.Font = Enum.Font.Garamond
button.TextSize = 20
button.TextColor3 = INK
button.Text = "Return to the altar"
button.Selectable = true
button.Parent = card
local buttonCorner = Instance.new("UICorner")
buttonCorner.CornerRadius = UDim.new(0, 4)
buttonCorner.Parent = button

gui.Parent = player:WaitForChild("PlayerGui")

local net = Root:WaitForChild("Net")
local remote = net:WaitForChild("LiftRemote", 30) :: RemoteEvent?
button.Visible = remote ~= nil
button.Activated:Connect(function()
	if remote and gui.Enabled then
		remote:FireServer({ action = "GiveUp" })
	end
end)

local shown = 0 -- changes each time the card opens, so an old countdown stops
local function secondsLeft(): number?
	local ends = player:GetAttribute(DOWN_ATTRIBUTE)
	if type(ends) ~= "number" then
		return nil
	end
	return math.max(0, math.ceil(ends - Workspace:GetServerTimeNow()))
end

local function refresh()
	shown += 1
	local this = shown
	local left = secondsLeft()
	gui.Enabled = left ~= nil
	if not left then
		if GuiService.SelectedObject == button then
			GuiService.SelectedObject = nil
		end
		return
	end
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = button
	end
	task.spawn(function()
		while shown == this do
			local now = secondsLeft()
			if now == nil then
				break
			end
			status.Text = string.format("A friend can lift you. %d s left.", now)
			task.wait(1)
		end
	end)
end

player:GetAttributeChangedSignal(DOWN_ATTRIBUTE):Connect(refresh)
refresh()
