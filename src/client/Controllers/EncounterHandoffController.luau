--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/EncounterHandoffController
-- Client half of the boss-entry contract (BossHandoff, #16). An entry, metamorphosis or oath cue
-- that carries a `shot` frames the boss for exactly that long while the server holds this player
-- locked and protected; combat input is closed for the shot (the guard is released so client and
-- server agree). Any key, button or the Skip pill ends the shot here and sends the Skip intent, so
-- the server ends the lock at the same moment. Reset, leaving, victory and death restore the
-- follow camera and input immediately. The Twin Sentinels' entry frames both fighters and plays their
-- entrance clips and move sounds through TwinsPresentation (M4-05); every other boss is unchanged.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath")
local InputMap = require(Shared.Shared.InputMap)
local UiKit = require(script.Parent:WaitForChild("UiKit") :: ModuleScript)
local TwinsPresentation = require(script.Parent:WaitForChild("TwinsPresentation") :: ModuleScript) :: any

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
		if self.Active and command ~= "Cursor" then self:Skip() end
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
		if pair and self.Camera.BossShotState then self.Camera.BossShotState.With = pair end
		self.Active = true
		if not self.Blocked then self.Blocked = true; self.Input:SetMenu(true, "Handoff") end
		self.Pill.Text = "Skip ›  " .. self:Key()
		self.Pill.Visible = true
		self.Ui.Gui.Enabled = false
	elseif self.Active and (ENDS[cue.Kind] or (cue.Kind == "BossParticipantLeft" and cue.Source == self.State.LocalId)) then
		self:Finish(true)
	end
	if self.Twins then self.Twins:cue(cue) end
end

function Controller.Key(self: any): string
	local key = self.Input:Label("Interact")
	return if key ~= "" then "[" .. key .. "]" else "[" .. InputMap.label("Interact", "Touch") .. "]"
end

function Controller.Skip(self: any)
	if not self.Active then return end
	self.Send("Skip")
	self:Finish(true)
	if self.Twins then self.Twins:ready() end
end

-- Restores the follow camera and combat input; `cut` ends the shot now.
function Controller.Finish(self: any, cut: boolean)
	if cut then self.Camera:EndBossShot() end
	self.Active = false
	self.Pill.Visible = false
	self.Ui.Gui.Enabled = true
	if self.Blocked then
		self.Blocked = false
		self.Input:SetMenu(false, "Handoff")
	end
end

function Controller.Update(self: any)
	if not self.Active then return end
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
