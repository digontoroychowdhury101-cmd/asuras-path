--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/ObjectiveController
-- HUD objective tracker: a top-right "next step" card plus a WaypointMarker, both derived from
-- replicated player attributes via the pure Shared.Objectives resolver.
-- Presentation only — it never sends intents.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Objectives = require(ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Shared"):WaitForChild("Objectives") :: ModuleScript)
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local FrameArt = require(script.Parent:WaitForChild("FrameArt") :: ModuleScript)
local WaypointMarker = require(script.Parent:WaitForChild("WaypointMarker") :: ModuleScript)
local Visibility = require(script.Parent:WaitForChild("HudVisibility") :: ModuleScript)
local WorldState = require(script.Parent:WaitForChild("WorldStateController") :: ModuleScript)
local RouteGuide = require(ReplicatedStorage.AsurasPath.Shared.RouteGuide)
local Overworld = require(ReplicatedStorage.AsurasPath.Shared.Overworld) :: any
local RouteGates = require(ReplicatedStorage.AsurasPath.Shared.RouteGates)
local Progress = require(ReplicatedStorage.AsurasPath.Shared.ProgressionRules)
local TutorialRules = require(ReplicatedStorage.AsurasPath.Shared.TutorialRules)
local Narrative = require(ReplicatedStorage.AsurasPath.Shared.NarrativeCatalog)
local LakeRules = require(ReplicatedStorage.AsurasPath.Shared.ShenLakeRules)
local Quest = require(ReplicatedStorage.AsurasPath.Shared.QuestRules)
local RegionGates = require(ReplicatedStorage.AsurasPath.Shared.RegionGates)

local P = HudKit.Palette
local REFRESH = 0.2

local Controller = {}
Controller.__index = Controller

export type ObjectiveController = typeof(setmetatable({} :: {
	Player: Player,
	Ui: any,
	Panel: Frame,
	Header: TextLabel,
	Title: TextLabel,
	Detail: TextLabel,
	Distance: TextLabel,
	Marker: WaypointMarker.WaypointMarker,
	Current: Objectives.Objective?,
	Rested: boolean,
	BossFelled: boolean,
	PendingRegion: string?,
	Elapsed: number,
	Frame: ImageLabel?, -- the bronze frame (FrameArt); nil until its art is approved
	Framed: boolean,
	Meters: number?, -- the distance Distance.Text last showed
	Cleanup: { () -> () },
}, Controller))

function Controller.new(state: WorldState.WorldState, ui: any): ObjectiveController
	local player = Players.LocalPlayer
	local panel = HudKit.panel(ui.Gui, "ObjectiveTracker", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 64), Size = UDim2.fromOffset(360, 98),
		BackgroundTransparency = 0.15, Visible = false,
	})
	HudKit.make("UIPadding", panel, { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 8) })
	local header = HudKit.label(panel, "Objective", 14, HudKit.BodyFont, P.Gold, { Size = UDim2.new(1, -68, 0, 18), TextXAlignment = Enum.TextXAlignment.Left })
	local distance = HudKit.label(panel, "", 14, HudKit.BodyFont, P.Ivory, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(68, 18), TextXAlignment = Enum.TextXAlignment.Right })
	local title = HudKit.label(panel, "", 22, HudKit.TitleFont, P.Ivory, { Position = UDim2.fromOffset(0, 21), Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true })
	HudKit.make("UITextSizeConstraint", title, { MaxTextSize = 22, MinTextSize = 14 })
	local detail = HudKit.label(panel, "", 16, HudKit.BodyFont, P.Muted, {
		Position = UDim2.fromOffset(0, 47), Size = UDim2.new(1, 0, 0, 42), TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextScaled = true, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	HudKit.make("UITextSizeConstraint", detail, { MaxTextSize = 16, MinTextSize = 14 })
	local frame: ImageLabel? = nil
	if FrameArt.ready() then -- the padding above moves children in, so the frame's corner is set back by it
		local t = FrameArt.Tracker
		frame = FrameArt.image(panel, "Frame", FrameArt.Ids.Tracker, UDim2.fromOffset(t.X - 14, t.Y - 8), t.W, t.H, 0)
		frame.Visible = false
	end

	local self = setmetatable({
		Player = player, Ui = ui, Panel = panel, Header = header, Title = title, Detail = detail, Distance = distance,
		Frame = frame, Framed = false,
		Marker = WaypointMarker.new(ui.Gui), Current = nil, Rested = false, BossFelled = false, PendingRegion = nil,
		Elapsed = REFRESH, Cleanup = {},
	}, Controller)
	table.insert(self.Cleanup, HudKit.bindScale(panel, 0.8))
	local regionConnection = player:GetAttributeChangedSignal("AsuraRegion"):Connect(function()
		self.PendingRegion = nil
	end)
	table.insert(self.Cleanup, function()
		regionConnection:Disconnect()
	end)
	table.insert(self.Cleanup, state:OnCue(function(cue: WorldState.Cue)
		-- Resting, or leaving the Sanctuary, ends the first-rest step.
		if cue.Source == state.LocalId and (cue.Kind == "AltarRest" or cue.Kind == "PortalTransit" or cue.Kind == "AltarTravel") then
			self.Rested = true
			-- AsuraRegion lags a teleport; trust the cue's destination until it catches up.
			local destination = Objectives.regionOf(tostring(cue.Data.to or ""))
			if cue.Kind ~= "AltarRest" and destination then
				self.PendingRegion = destination
			end
		elseif cue.Kind == "BossDefeated" and cue.Data.boss == "GrandmasterShen" then
			self.BossFelled = true
		end
		self.Elapsed = REFRESH
	end))
	return self
end

function Controller.Facts(self: ObjectiveController): Objectives.Facts
	local player = self.Player
	local region = player:GetAttribute("AsuraRegion")
	local stain = player:GetAttribute("AsuraBloodstain")
	local bosses = Objectives.parseAltars(player:GetAttribute("AsuraBosses"))
	local lakeState = if player:GetAttribute("AsuraLakeKey") then workspace:GetAttribute(LakeRules.StateAttribute) else nil -- he rises only for who lifted his relic
	local opening = player:GetAttribute("AsuraOpening")
	local training = player:GetAttribute("AsuraTutorial")
	local tier = tonumber(player:GetAttribute("AsuraReinforce")) or 0
	local story = Objectives.parseAltars(player:GetAttribute("AsuraStory"))
	local forge: any = nil
	if tier < Progress.MaxTier then
		local cost, material, need = Progress.upgradeCost(tier)
		forge = { Tier = tier, Cost = cost, Material = Narrative.Trades[material].Name, Need = need, Have = tonumber(player:GetAttribute("AsuraOre")) or 0 }
	end
	return {
		Opening = if type(opening) == "string" then Objectives.parseAltars(opening) else nil,
		Training = type(training) == "string" and TutorialRules.current(TutorialRules.parse(training)) ~= nil,
		Essence = (tonumber(player:GetAttribute("AsuraEssence")) or 0) + (tonumber(player:GetAttribute("AsuraUnbanked")) or 0),
		Forge = forge,
		-- Level bands: the tracker names Shen once level plus forge tier reaches his (the timer refreshes both).
		Power = RegionGates.power(tonumber(player:GetAttribute("AsuraLevel")), tier),
		Bosses = bosses,
		Region = self.PendingRegion or (if type(region) == "string" then region else nil),
		Altars = Objectives.parseAltars(player:GetAttribute("AsuraAltars")),
		Bloodstain = if typeof(stain) == "Vector3" then stain else nil,
		StainRegion = if typeof(stain) == "Vector3" then RouteGuide.regionOf(stain) else nil,
		InBoss = self.Ui.BossEntity ~= nil,
		InColosseum = type(player:GetAttribute("AsuraColosseum")) == "string",
		BossFelled = self.BossFelled or bosses.GrandmasterShen == true,
		ShenLakeActive = type(lakeState) == "string" and lakeState ~= "Dormant",
		Rested = self.Rested,
		Story = story,
		Errand = { Stage = Quest.stage(story), Bell = Quest.Bell },
		Ledger = { Stage = Quest.Ledger.stage(story) },
	}
end

function Controller.Show(self: ObjectiveController, objective: Objectives.Objective?)
	local previous = self.Current
	self.Current = objective
	self.Panel.Visible = objective ~= nil
	if not objective then
		return
	end
	self.Title.Text = objective.Title
	self.Detail.Text = objective.Detail
	if previous and previous.Key ~= objective.Key then
		self.Header.Text = "New objective"
		if self.Framed then -- no plain panel to darken: the title warms to gold and settles
			self.Title.TextColor3 = P.Gold
			TweenService:Create(self.Title, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { TextColor3 = P.Ivory }):Play()
		else
			self.Panel.BackgroundTransparency = 0
			TweenService:Create(self.Panel, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { BackgroundTransparency = 0.15 }):Play()
		end
		HudKit.cue(HudKit.Sounds.Objective, 0.5, 1.2)
		task.delay(3, function()
			if self.Panel.Parent and self.Current == objective then
				self.Header.Text = "Objective"
			end
		end)
	end
end

-- The bronze frame stands in for the plain panel and its line; touch keeps the plain one.
function Controller.Dress(self: ObjectiveController, framed: boolean)
	local frame = self.Frame
	if not frame then return end
	if self.Ui.TouchHud ~= true then -- asked each frame: DeviceLayout puts back the place it first saw on every resize
		local top = if framed then FrameArt.PanelTop else 64
		if self.Panel.Position.Y.Offset ~= top then self.Panel.Position = UDim2.new(1, -20, 0, top) end
	end
	if framed == self.Framed then return end
	self.Framed = framed
	frame.Visible = framed
	self.Panel.BackgroundTransparency = if framed then 1 else 0.15
	local line = self.Panel:FindFirstChildOfClass("UIStroke")
	if line then line.Enabled = not framed end
end

function Controller.Update(self: ObjectiveController, dt: number)
	self:Dress(FrameArt.on() and self.Ui.TouchHud ~= true)
	local guidance = Visibility.of(self.Ui).Guidance
	-- Compared with the live property, not a cached value: Show also writes it.
	local shown = self.Current ~= nil and guidance
	if self.Panel.Visible ~= shown then self.Panel.Visible = shown end
	self.Elapsed += dt
	if self.Elapsed < REFRESH then
		return
	end
	self.Elapsed = 0
	local facts = self:Facts()
	local objective = Objectives.resolve(facts)
	if Objectives.changed(self.Current, objective) then
		self:Show(objective)
	end
	-- The bell's prompt belongs to the errand: once this Emissary has lifted the iron it is hidden for them alone
	-- (QuestRules honours the lift at Offer and Seek). Set every refresh, since streaming rebuilds the prompt.
	local narrative = workspace:FindFirstChild("JadeCataclysm")
	local bell = narrative and narrative:FindFirstChild("QuestBell")
	local prompt = bell and bell:FindFirstChild("NarrativePrompt", true)
	if prompt and prompt:IsA("ProximityPrompt") then
		local errand = facts.Errand
		prompt.Enabled = errand ~= nil and (errand.Stage == "Offer" or errand.Stage == "Seek")
	end
	local character = self.Player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local goal = if objective then self.Marker:Locate(objective.Target) else nil
	-- a far arena lies off the map: every mark would point 6,000 studs back at the world
	if root and Overworld.awayAt(root.Position.X, root.Position.Y, root.Position.Z) then goal = nil end
	-- Staged route (#28): the next doorway or portal on the walked route, with the walked distance.
	local stage = if goal and root then RouteGuide.next(root.Position, goal, RouteGates.decode(self.Player:GetAttribute("AsuraOpenGates"))) else nil
	if stage then goal = if stage.Kind == "Portal" then self.Marker:Locate({ Kind = "Portal" }) else stage.Position end
	-- The minimap draws the same walked route (follow-up 14); the northern gate is the placed portal.
	local route: any = nil
	if stage and guidance then
		local points = stage.Route.Points
		if stage.Route.Exit == "Northern gate" then points = if goal then { goal } else {} end
		route = { Points = points, Names = stage.Route.Names, Exit = stage.Route.Exit, Stain = objective ~= nil and objective.Key == "Bloodstain" }
	end
	self.Ui.Route = route
	local meters = self.Marker:Point(goal, if root then root.Position else nil, not guidance, stage and stage.Label, stage and stage.Remaining)
	if meters ~= self.Meters then
		self.Distance.Text = if meters then string.format("%dm", meters) else ""
		self.Meters = meters
	end
end

function Controller.Destroy(self: ObjectiveController)
	for _, cleanup in self.Cleanup do
		cleanup()
	end
	self.Marker:Destroy()
	self.Panel:Destroy()
end

return Controller
