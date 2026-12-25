--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/EncounterHandoffController
-- Client half of the boss-entry contract (BossHandoff, #16). An entry, metamorphosis or oath cue
-- that carries a `shot` frames the boss for exactly that long while the server holds this player
-- locked and protected; combat input is closed for the shot (the guard is released so client and
-- server agree). Any key, button or the Skip pill ends the shot here and sends the Skip intent, so
-- the server ends the lock at the same moment. Reset, leaving, victory and death restore the
-- follow camera and input immediately. The Twin Sentinels' entry frames both fighters and plays their
-- entrance clips and move sounds through TwinsPresentation (M4-05). Skarn's arrival (SkarnScene) is long, and players run into it
-- with keys down, so only the Skip pill and its own key end it; so it is with Anselm's long change (AnselmScene), which he breaks into
-- in the middle of a combo. Every other shot is unchanged.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local InputMap = require(Shared.Shared.InputMap)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local TwinsPresentation = require(script.Parent:WaitForChild("TwinsPresentation") :: ModuleScript) :: any
local SkarnScene = require(script.Parent:WaitForChild("SkarnScene") :: ModuleScript) :: any
local AnselmScene = require(script.Parent:WaitForChild("AnselmScene") :: ModuleScript) :: any

local Controller = {}
Controller.__index = Controller
local SHOTS = { BossIntro = true, BossPhase = true, BossEnrage = true }
local ENDS = { BossReset = true, BossDefeated = true }

function Controller.new(state: any, camera: any, input: any, ui: any, send: (string) -> ()): any
	local self = setmetatable({ State = state, Camera = camera, Input = input, Ui = ui, Send = send, Active = false,
		Blocked = false, Links = {}, PreviousCommand = input.OnCommand }, Controller)
	-- The Skip pill has its own layer, so the HUD can step aside for the shot (O-04 stills: it stayed up over the entrance).
	local layer = Instance.new("ScreenGui")
	layer.Name, layer.ResetOnSpawn, layer.IgnoreGuiInset, layer.DisplayOrder = "AsuraHandoff", false, ui.Gui.IgnoreGuiInset, ui.Gui.DisplayOrder + 1
	layer.Parent = ui.Gui.Parent
	self.Layer = layer
	local pill = UiKit.button(layer, "Skip ›", "Ghost", function() self:Skip() end)
	pill.Name, pill.AnchorPoint, pill.Position, pill.Size, pill.Visible = "HandoffSkip", Vector2.new(1, 1), UDim2.new(1, -24, 1, -24), UDim2.fromOffset(150, 34), false
	self.Pill = pill
	self.Twins = if type(TwinsPresentation) == "table" then TwinsPresentation.new(state) else nil
	input.OnCommand = function(command: string)
		if self.Active and command ~= "Cursor" and (not self.Scene or command == "Interact") then self:Skip() end
		if self.PreviousCommand then self.PreviousCommand(command) end
	end
	table.insert(self.Links, state:OnCue(function(cue: any) self:OnCue(cue) end))
	return self
end

function Controller.Involved(self: any, data: any): boolean
	local own = self.State.LocalId
	if type(data.participants) == "table" and table.find(data.participants, own) then return true end
	return data.boss ~= nil and Players.LocalPlayer:GetAttribute("AsuraEncounter") == data.boss
end

function Controller.OnCue(self: any, cue: any)
	local data = cue.Data or {}
	if SHOTS[cue.Kind] and type(data.shot) == "number" and self:Involved(data) then
		self.Camera:BossShot(cue.Source, data.shot)
		local pair = self.Twins and if cue.Kind == "BossIntro" then self.Twins:begin(cue) elseif cue.Kind == "BossEnrage" then self.Twins:pair(cue) else nil
		if pair and self.Camera.BossShotState then self.Camera.BossShotState.With, self.Camera.BossShotState.Oath = pair, data.oath ~= nil end
		if self.Scene then self.Scene:finish(true) end
		local staged = if data.arrival then SkarnScene elseif data.scene then AnselmScene else nil
		self.Scene = if staged then staged.begin(cue, self.State, self.Layer, self.Ui) else nil
		self.Changes = data.scene ~= nil
		if staged and not self.Scene then -- his body or his clip is not here: no eleven seconds of nothing
			self.Camera:EndBossShot()
			self.Send("Skip")
			staged.toll()
			if type(data.participants) == "table" and #data.participants > 1 then self:Waits() end
			return
		end
		if self.Scene and self.Camera.BossShotState then
			self.Camera.BossShotState.Scene = self.Scene
			if self.Changes then self.Camera.BossShotState.Duration = data.shot - math.max(0, self.Scene:time()) end -- a late cue ends with the server's hold, not after it
		end
		self.Company = type(data.participants) == "table" and #data.participants > 1
		self.Active = true
		if not self.Blocked then self.Blocked = true; self.Input:SetMenu(true, "Handoff") end
		self.Pill.Text = "Skip ›  " .. self:Key()
		self.Pill.Visible = true
		self.Ui.Gui.Enabled = false
		if cue.Data.oath then self:Words(self.Layer) end
	elseif self.Active and (ENDS[cue.Kind] or (cue.Kind == "BossParticipantLeft" and cue.Source == self.State.LocalId)) then
		self:Finish(true)
	end
	if self.Twins then self.Twins:cue(cue) end
end

-- The oath's words stand at the foot of its scene on a shade that rises out of nothing; grass and light alone swallowed them (film 730).
local function shadeOn(layer: Instance): Frame
	local shade = Instance.new("Frame")
	shade.Name, shade.AnchorPoint, shade.Position, shade.Size, shade.ZIndex = "OathShade", Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.42), 0
	shade.BackgroundColor3, shade.BorderSizePixel = Color3.new(0, 0, 0), 0
	local rise = Instance.new("UIGradient")
	rise.Rotation, rise.Transparency = 90, NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.45), NumberSequenceKeypoint.new(1, 0.2) })
	rise.Parent, shade.Parent = shade, layer
	return shade
end

-- An oath's words (ShowBanner) are drawn over their scene: the HUD they live in is off while it runs.
function Controller.Words(self: any, gui: Instance)
	for _, word in { self.Ui.Banner, self.Ui.BannerSub } do word.Parent = gui end
	local scene = gui == self.Layer
	if scene and not self.Shade then self.Shade = shadeOn(gui) end
	if self.Shade then self.Shade.Visible = scene end
end

function Controller.Key(self: any): string
	local key = self.Input:Label("Interact")
	return if key ~= "" then "[" .. key .. "]" else "[" .. InputMap.label("Interact", "Touch") .. "]"
end

-- The server holds him, unhurt, until all have seen or skipped it.
function Controller.Waits(self: any)
	if self.Ui.ShowToast then self.Ui:ShowToast(if self.Changes then "He waits until your companions are ready." else "He stirs when your companions are ready.") end
end

function Controller.Skip(self: any)
	if not self.Active then return end
	self.Send("Skip")
	if self.Scene and self.Company then self:Waits() end
	self:Finish(true)
	if self.Twins then self.Twins:ready() end
end

-- Restores the follow camera and combat input; `cut` ends the shot now.
function Controller.Finish(self: any, cut: boolean)
	if cut then self.Camera:EndBossShot() end
	if self.Scene then self.Scene:finish(cut); self.Scene = nil end
	self.Active = false
	self.Pill.Visible = false
	self.Ui.Gui.Enabled = true
	self:Words(self.Ui.Gui)
	if self.Ui.EndOath then self.Ui:EndOath(cut) end
	if self.Blocked then
		self.Blocked = false
		self.Input:SetMenu(false, "Handoff")
	end
end

function Controller.Update(self: any)
	if not self.Active then
		SkarnScene.warm(self.State)
		if self.Ui.ScoreHeld then self.Ui:ReleaseScore() end -- the scene is over, was skipped or never began
		if self.Ui.FormOwed then self.Ui:ShowForm(self.Ui.FormOwed) end
		return
	end
	if self.Scene and self.Camera.BossShotState and not self.Scene:update(function() self.Ui:ReleaseScore() end) then self:Skip(); return end
	local own = self.State:Own()
	local dead = own and own.Snapshot and own.Snapshot.State == "KO"
	if dead or self.Camera.BossShotState == nil then
		self:Finish(dead == true)
		if self.Twins then if dead then self.Twins:clear() else self.Twins:ready() end end
	elseif self.Twins then
		self.Twins:update()
	end
end

function Controller.Destroy(self: any)
	if self.Active then self:Finish(true) end
	self.Input.OnCommand = self.PreviousCommand
	for _, unlink in self.Links do unlink() end
	self.Layer:Destroy()
	if self.Twins then self.Twins:destroy() end
end

return Controller
