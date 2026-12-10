--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/LedgerPanel
-- Replaces the server's GraveRobberLedger BillboardGui locally with a centred ScreenGui page.
-- Reads text from GraveRobberCamp.Ledger; the server BillboardGui stays as a fallback and
-- drives close-on-walk-away via PlayerGui.ChildRemoved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Forge = require((script.Parent :: Instance):WaitForChild("HudForge") :: ModuleScript)
local Visibility = require((script.Parent :: Instance):WaitForChild("HudVisibility") :: ModuleScript) :: any
local Camp = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("GraveRobberCamp") :: ModuleScript) :: any

local C = Forge.Color
local BILLBOARD_NAME = "GraveRobberLedger"
local PANEL_NAME = "AsuraLedger"
local COLUMN_WIDTH = 560
local WASH_WIDTH = 980
local FADE_SECONDS = 0.25

local LedgerPanel = {}

-- Watches PlayerGui for GraveRobberLedger and displays the page while it is present.
-- Returns an idempotent stop function that disconnects all listeners and closes any open panel.
function LedgerPanel.start(): () -> ()
	local player = Players.LocalPlayer
	assert(player, "LedgerPanel requires LocalPlayer")
	local playerGui = player:WaitForChild("PlayerGui")

	local activeBillboard: BillboardGui? = nil
	local activeGui: ScreenGui? = nil
	local activeTween: Tween? = nil
	local inputConn: RBXScriptConnection? = nil
	local resizeConn: RBXScriptConnection? = nil
	local stopped = false

	local function closePanel()
		if activeTween then
			activeTween:Cancel()
			activeTween = nil
		end
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
		if resizeConn then
			resizeConn:Disconnect()
			resizeConn = nil
		end
		if activeGui then
			activeGui:Destroy()
			activeGui = nil
		end
		Visibility.setReading(false)
	end

	local function openPanel(billboard: BillboardGui)
		billboard.Enabled = false
		closePanel()
		activeBillboard = billboard

		local gui = Forge.make("ScreenGui", playerGui, {
			Name = PANEL_NAME,
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			DisplayOrder = 9, -- under the HUD (10), so the death screen is never covered
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		}) :: ScreenGui
		activeGui = gui
		Visibility.setReading(true) -- enemy plates, the target bar, hints and prompts give way to the page

		local root = Forge.make("CanvasGroup", gui, {
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			GroupTransparency = 1,
		}) :: CanvasGroup

		local wash = Forge.wash(root, "Wash", UDim2.fromScale(0.5, 0.5), UDim2.new(0, WASH_WIDTH, 1, 0), 0.78)
		wash.AnchorPoint = Vector2.new(0.5, 0.5)

		local column = Forge.make("Frame", root, {
			Name = "Column",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(COLUMN_WIDTH, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 2,
		}) :: Frame
		local scale = Forge.make("UIScale", column, {}) :: UIScale
		Forge.make("UIListLayout", column, {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		})

		Forge.text(column, "Found at the camp", 15, Forge.BodyFont, C.Muted, {
			Name = "Kicker",
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Left,
		})

		Forge.text(column, Forge.tracked(Camp.Ledger.Title), 30, Forge.TitleFont, C.Ivory, {
			Name = "Title",
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
		})

		local rule = Forge.hairline(column, "Rule", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 1), C.Bronze, "right")
		rule.LayoutOrder = 3

		local entries = Forge.make("Frame", column, {
			Name = "Entries",
			LayoutOrder = 4,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}) :: Frame
		Forge.make("UIPadding", entries, {
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 8),
		})
		Forge.make("UIListLayout", entries, {
			FillDirection = Enum.FillDirection.Vertical,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		})

		for index, line in Camp.Ledger.Lines do
			Forge.text(entries, line, 20, Forge.TitleFont, C.Ivory, {
				Name = "Row" .. tostring(index),
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
			})
		end

		Forge.text(column, "Walk away to put it down", 14, Forge.BodyFont, C.Muted, {
			Name = "Footer",
			LayoutOrder = 5,
			Size = UDim2.new(1, 0, 0, 18),
			TextXAlignment = Enum.TextXAlignment.Right,
		})

		local function fit()
			local h = gui.AbsoluteSize.Y
			local f = math.clamp(h / 900, 0.62, 1.4)
			scale.Scale = f
			wash.Size = UDim2.new(0, math.round(WASH_WIDTH * f), 1, 0)
		end
		fit()
		resizeConn = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

		inputConn = UserInputService.InputBegan:Connect(function(input: InputObject)
			if input.KeyCode == Enum.KeyCode.Escape then -- pad B is Dash; on a pad, walking away puts the page down
				closePanel()
			end
		end)

		local tween = TweenService:Create(
			root,
			TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ GroupTransparency = 0 }
		)
		activeTween = tween
		tween:Play()
	end

	local addedConn = playerGui.ChildAdded:Connect(function(child: Instance)
		if stopped then
			return
		end
		if child.Name == BILLBOARD_NAME and child:IsA("BillboardGui") then
			openPanel(child :: BillboardGui)
		end
	end)

	local removedConn = playerGui.ChildRemoved:Connect(function(child: Instance)
		if child == activeBillboard then
			activeBillboard = nil
			closePanel()
		end
	end)

	local existing = playerGui:FindFirstChild(BILLBOARD_NAME)
	if existing and existing:IsA("BillboardGui") then
		openPanel(existing :: BillboardGui)
	end

	return function()
		if stopped then
			return
		end
		stopped = true
		addedConn:Disconnect()
		removedConn:Disconnect()
		activeBillboard = nil
		closePanel()
	end
end

return table.freeze(LedgerPanel)
