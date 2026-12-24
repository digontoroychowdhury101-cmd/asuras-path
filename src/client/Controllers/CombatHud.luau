--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/CombatHud
-- Owns the fight-readability layer: the keybind ActionBar, overhead EnemyBars with attack
-- warnings, CombatCallouts (damage numbers, PARRY / BLOCKED pops, guard emblem) and the top
-- TargetPlate for whoever you are fighting. HudVisibility hides it for the prologue, death and
-- dialogue (and hides world prompts with it); the focused foe's overhead plate drops to its warning.
local Workspace = game:GetService("Workspace")
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local ActionBar = require(script.Parent:WaitForChild("ActionBar") :: ModuleScript)
local EnemyBars = require(script.Parent:WaitForChild("EnemyBars") :: ModuleScript)
local EdgeMarks = require(script.Parent:WaitForChild("EdgeMarks") :: ModuleScript)
local Callouts = require(script.Parent:WaitForChild("CombatCallouts") :: ModuleScript)
local TargetPlate = require(script.Parent:WaitForChild("TargetPlate") :: ModuleScript)
local Visibility = require(script.Parent:WaitForChild("HudVisibility") :: ModuleScript)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath").Shared
local BossRules = require(Shared.BossEncounterRules)
local TutorialRules = require(Shared.TutorialRules)

local Controller = {}
Controller.__index = Controller

-- Customization ------------------------------------------------------------------------------
local FOCUS_SECONDS = 8 -- how long the target plate follows the last foe you traded blows with
local FOCUS_RANGE = 80 -- same reach as the lock itself; beyond it the plate is about a foe no longer in the fight
local taught: { [string]: number } = {} -- boss counters warned this session (hint on the first few)

export type CombatHud = typeof(setmetatable({} :: {
	State: any, Camera: any, Input: any, Ui: any, Bar: ActionBar.View, Bars: EnemyBars.View, Edge: EdgeMarks.View, Callouts: Callouts.View,
	Target: TargetPlate.View, FocusId: number, FocusUntil: number, Disconnects: { () -> () }, PreviousCommand: any,
}, Controller))

function Controller.new(state: any, camera: any, input: any, ui: any): CombatHud
	local gui = ui.Gui :: ScreenGui
	local self = setmetatable({
		State = state, Camera = camera, Input = input, Ui = ui,
		Bar = ActionBar.new(gui), Bars = EnemyBars.new(gui, state), Edge = EdgeMarks.new(gui, state), Callouts = Callouts.new(gui, state), Target = TargetPlate.new(gui),
		FocusId = 0, FocusUntil = 0, Disconnects = {}, PreviousCommand = input.OnCommand,
	}, Controller)
	self.Target.Root.Destroying:Once(HudKit.bindScale(self.Target.Root, 0.9))
	table.insert(self.Disconnects, state:OnEvent(function(event)
		local foe = Callouts.event(self.Callouts, event)
		if foe and foe ~= 0 then self.FocusId, self.FocusUntil = foe, os.clock() + FOCUS_SECONDS end
	end))
	table.insert(self.Disconnects, state:OnCue(function(cue)
		local entity = if cue.Kind == "Telegraph" then state:Get(cue.Source) else nil
		if entity then
			EnemyBars.cue(self.Bars, entity, cue.Data)
			EdgeMarks.cue(self.Edge, entity, cue.Data)
		end
		local data = cue.Data
		local mine = entity ~= nil and ui.BossId ~= nil and entity.Model:GetAttribute("AsuraEncounter") == ui.BossId
		if mine and type(data.counter) == "string" and type(data.impact) == "number" and Visibility.of(ui).Combat then
			local red = not Workspace:GetAttribute("AsuraRedWord") or BossRules.perilous(data.kind) -- the switch is off until its film
			if not red and (tonumber(data.pulse) or 1) > 1 then return end -- one lesson for the whole string
			-- The calm ground under Skarn's breath can only be reached from near: everyone farther off is told the answer that holds for them.
			local own, order = state:Own(), data.counter
			if data.safe and own and own.Root and Vector3.new(own.Root.Position.X - data.x, 0, own.Root.Position.Z - data.z).Magnitude > data.safe + 30 then order = "Air Glide" end
			local count = (taught[order] or 0) + 1
			taught[order] = count
			if not red and count > BossRules.CounterHintCount and not BossRules.Kept[data.move] then return end
			local keys = BossRules.CounterKeys[order]
			local hint = if keys and count <= BossRules.CounterHintCount then TutorialRules.text(keys, function(c: string) return input:Hint(c) end) else nil
			Callouts.warn(self.Callouts, BossRules.CounterCall[order] or order, (data.last or data.impact) - Workspace:GetServerTimeNow(), hint, cue.Source, not red)
		elseif cue.Kind == "BossHazardCancel" then Callouts.release(self.Callouts, cue.Source) end
	end))
	local previous = self.PreviousCommand
	input.OnCommand = function(command: string)
		if previous then previous(command) end
		ActionBar.press(self.Bar, command)
	end
	return self
end

function Controller.Update(self: CombatHud, dt: number)
	local ui = self.Ui
	local layers = Visibility.apply(ui)
	local hidden = not layers.Combat
	local snapshot = self.State:OwnSnapshot()
	local locked = self.Camera:LockedEntity()
	-- Press animations still advance while the bar is hidden.
	ActionBar.update(self.Bar, snapshot, self.Input, locked ~= nil)
	local barVisible = not hidden and self.Bar.Device ~= "Touch"
	if self.Bar.Root.Visible ~= barVisible then self.Bar.Root.Visible = barVisible end
	local focus = locked
	if not focus and os.clock() < self.FocusUntil then focus = self.State:Get(self.FocusId) end
	if focus and not focus.HeldHP and not self.State:IsAlive(focus) then focus = nil end -- a killed foe's bar stays until the blade has gone in
	-- The last foe's plate ends with the fight: not across the player's own death, and not across a respawn or Travel to somewhere else.
	local own = self.State:Own()
	local ownDown = snapshot ~= nil and snapshot.State == "KO"
	if ownDown or (focus and focus ~= locked and own and own.Root and focus.Root and (focus.Root.Position - own.Root.Position).Magnitude > FOCUS_RANGE) then
		self.FocusUntil = 0
		if focus ~= locked then focus = nil end
	end
	local bossShown = ui.BossFrame ~= nil and ui.BossFrame.Visible
	local plated = not hidden and not bossShown and focus ~= nil and not focus.Boss
	if hidden then
		if next(self.Bars.Plates) ~= nil then EnemyBars.destroy(self.Bars) end
		EdgeMarks.clear(self.Edge)
	else
		EnemyBars.step(self.Bars, dt, locked, if plated then focus else nil)
		EdgeMarks.step(self.Edge)
	end
	Callouts.step(self.Callouts, dt, snapshot, hidden)
	TargetPlate.update(self.Target, focus, dt, not plated)
end

function Controller.Destroy(self: CombatHud)
	for _, disconnect in self.Disconnects do disconnect() end
	table.clear(self.Disconnects)
	self.Input.OnCommand = self.PreviousCommand
	EnemyBars.destroy(self.Bars)
	EdgeMarks.destroy(self.Edge)
	Visibility.restore()
	self.Bar.Root:Destroy()
	self.Callouts.Text:Destroy()
	self.Callouts.Guard:Destroy()
	self.Target.Root:Destroy()
end

return Controller
