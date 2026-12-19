--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/ActionBar
-- The keyboard and gamepad hotbar: eight forged slots (Hotbar.slot) at bottom centre. Touch keeps its live combat
-- buttons instead. Creator, 10 Dec: Parry and Block are one Guard slot (tap deflects, hold blocks), Lock leaves the
-- bar (its reticle shows it), and the two spells sit on it. Spec: docs/reference/creator-videos-2026-12-10/03_hotbar.md.
local Players = game:GetService("Players")
local Hotbar = require(script.Parent:WaitForChild("Hotbar") :: ModuleScript)
local Art = require(script.Parent:WaitForChild("HotbarArt") :: ModuleScript)
local Forge = require(script.Parent:WaitForChild("HudForge") :: ModuleScript)
local HudKit = require(script.Parent:WaitForChild("HudKit") :: ModuleScript)
local HudLayout = require(script.Parent:WaitForChild("HudLayout") :: ModuleScript)
local Spells = require(game:GetService("ReplicatedStorage"):WaitForChild("AsurasPath"):WaitForChild("Simulation"):WaitForChild("SpellSchema") :: ModuleScript)

local Bar = {}
local FLASH = 0.35
local STEP = 60 -- 52 px slot + 8 px gap
-- Kind = icon, Command = input action whose key is shown, Spell = spell slot index.
local SLOTS: { { Kind: string, Command: string, Spell: number? } } = {
	{ Kind = "Light", Command = "Light" },
	{ Kind = "Heavy", Command = "Heavy" },
	{ Kind = "Guard", Command = "Guard" },
	{ Kind = "Dash", Command = "Dash" },
	{ Kind = "WeaponArt", Command = "WeaponArt" },
	{ Kind = "Blank", Command = "SpellOne", Spell = 1 },
	{ Kind = "Blank", Command = "SpellTwo", Spell = 2 },
	{ Kind = "Heal", Command = "Heal" },
}

type Cell = { Ui: Hotbar.Slot, Command: string, Spell: number?, Until: number }
export type View = { Root: Frame, Cells: { Cell }, Count: TextLabel, Device: string }

-- SpellController binds spells through ContextActionService, so it feeds the bar directly (Bar.spells, Bar.cast).
local feed = { Slots = {} :: { string }, Cooldowns = {} :: { [string]: number }, Now = 0, Qi = 0, Cast = { 0, 0 } }

function Bar.new(gui: ScreenGui): View
	local size = HudLayout.ActionBarSize
	local root = HudKit.make("Frame", gui, {
		Name = "ActionBar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -HudLayout.ActionBarBottom),
		Size = UDim2.fromOffset(size[1], size[2]), BackgroundTransparency = 1,
	}) :: Frame
	root.Destroying:Once(HudKit.bindScale(root, HudLayout.ActionBarBase, HudLayout.ActionBarMinScale))
	local dressed = Art.ready() -- the Bell Rail art once it is uploaded; the forged bar until then
	if dressed then
		local r = Art.Rail
		HudKit.make("ImageLabel", root, { Name = "Rail", Position = UDim2.fromOffset(r.X, r.Y), Size = UDim2.fromOffset(r.W, r.H),
			BackgroundTransparency = 1, Image = Art.Ids.Rail, ZIndex = 0 })
	end
	local cells: { Cell } = {}
	for n, spec in SLOTS do
		local ui = Hotbar.slot(root, spec.Kind, "")
		ui.Root.Name, ui.Root.Position = spec.Command, UDim2.fromOffset((n - 1) * STEP, 0)
		if dressed then Hotbar.dress(ui, Art) end
		table.insert(cells, { Ui = ui, Command = spec.Command, Spell = spec.Spell, Until = 0 })
	end
	local count = Forge.text(cells[#cells].Ui.Root:FindFirstChild("Body") :: Frame, "", 13, Enum.Font.GothamBold, Forge.Color.Ivory, {
		Name = "Count", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -3), Size = UDim2.fromOffset(16, 13),
		TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.3, ZIndex = 7,
	})
	if dressed then count.Position = UDim2.new(1, -9, 1, -8) end -- inside the octagon well, off the bronze lip (agy)
	return { Root = root, Cells = cells, Count = count, Device = "" }
end

function Bar.press(view: View, command: string)
	local key = if command == "Roll" then "Dash" else command
	for _, cell in view.Cells do
		if cell.Command == key then cell.Until = os.clock() + FLASH end
	end
end

function Bar.spells(slots: { string }, cooldowns: { [string]: number }, now: number, qi: number)
	feed.Slots, feed.Cooldowns, feed.Now, feed.Qi = slots, cooldowns, now, qi
end

function Bar.cast(index: number)
	feed.Cast[index] = os.clock() + FLASH
end

-- The bar shows a key's first form only ("Shift/Q" → "Shift"); the controls card teaches both.
function Bar.keyText(label: string): string
	return string.match(label, "^[^/]+") or ""
end

function Bar.update(view: View, snapshot: any?, input: any, _locked: boolean)
	local device = tostring(input.Device)
	if device ~= view.Device then
		view.Device = device
		for _, cell in view.Cells do
			local text = Bar.keyText(input:Label(cell.Command))
			cell.Ui.Key.Text, cell.Ui.Key.Visible = text, text ~= ""
		end
	end
	local now = os.clock()
	local state = if snapshot then snapshot.State else "Idle"
	local guarding = snapshot ~= nil and (snapshot.Blocking or state == "Blocking" or state == "Blockstun" or state == "Deflecting") == true
	local flasks = tonumber(Players.LocalPlayer:GetAttribute("AsuraElixirs")) or 0
	local winded = state == "StaminaBroken"
	local countText = if flasks > 0 then tostring(flasks) else ""
	if view.Count.Text ~= countText then view.Count.Text = countText end
	for _, cell in view.Cells do
		local pressed = now < cell.Until or (cell.Command == "Guard" and guarding) or (cell.Command == "Dash" and state == "Dashing")
		local look, remaining, total = if winded then "Off" else "Ready", 0, 0
		if cell.Spell then
			local id = feed.Slots[cell.Spell]
			local s = if id then Spells.get(id) else nil
			Hotbar.icon(cell.Ui, if s then (if Art.icon(id) then id else s.Discipline) else "Blank")
			pressed = now < feed.Cast[cell.Spell]
			if not s then look = "Off"
			else
				remaining, total = math.max(0, (feed.Cooldowns[id] or 0) - feed.Now), s.Cooldown
				local short = feed.Qi < s.QiCost
				-- Winded allows no action (MoveSchema), so spells fade with the bar; out of Qi stays the dimmer "Spent".
				look = if winded then (if short then "Spent" else "Off") elseif remaining > 0 then "Cooling" elseif short then "NoQi" else "Spell"
			end
		elseif cell.Command == "Heal" then
			look = if flasks > 0 and not winded then "Ready" else "Off"
		end
		Hotbar.show(cell.Ui, look, pressed, remaining, total)
	end
end

return table.freeze(Bar)
