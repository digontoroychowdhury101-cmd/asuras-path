--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/InputMap
-- The one authoritative control scheme. Every binding (combat, spells, menus), every in-world
-- ProximityPrompt key, the action bar, spell badges and the controls reference read from here, so
-- a displayed key can never differ from the key that is accepted. Keys are Enum names so the map
-- stays testable outside Roblox. World prompts use Interact by default.
local InputMap = {}

export type Command =
	"Light" | "Heavy" | "WeaponArt" | "Guard" | "Roll" | "Dash" | "Sprint" | "Lock" | "Swap" | "Heal"
	| "Interact" | "Shoulder" | "Cursor" | "Jump" | "Slide" | "Aim"
	| "SpellOne" | "SpellTwo" | "Arsenal" | "Codex" | "Controls" | "Pause" | "Map"
export type Owner = "Combat" | "Spell" | "Interface"
export type Binding = {
	Command: Command,
	Owner: Owner,
	Keys: { string }, -- Enum.KeyCode names (keyboard)
	Mouse: { string }, -- Enum.UserInputType names
	Pad: { string }, -- Enum.KeyCode names (gamepad)
	Key: string, -- keyboard caption
	PadKey: string, -- gamepad caption ("—" when unbound)
	Touch: string?, -- on-screen control caption, nil when touch has no equivalent
	Help: string?, -- controls reference row; nil keeps it off the card
}

local function bind(command: Command, owner: Owner, keys: { string }, mouse: { string }, pad: { string }, key: string, padKey: string, touch: string?, help: string?): Binding
	return { Command = command, Owner = owner, Keys = keys, Mouse = mouse, Pad = pad, Key = key, PadKey = padKey, Touch = touch, Help = help }
end

-- Order is the order a newcomer needs them on the controls reference.
InputMap.Bindings = {
	bind("Light", "Combat", {}, { "MouseButton1" }, { "ButtonR1" }, "M1", "R1", "ATK", "Light attack"),
	bind("Heavy", "Combat", { "V" }, {}, { "ButtonR2" }, "V", "R2", "HVY", "Heavy attack · Deathblow"),
	bind("Guard", "Combat", { "F" }, {}, { "ButtonL1" }, "F", "L1", "GUARD", "Guard · tap on impact to deflect"),
	bind("Jump", "Combat", { "Space" }, {}, { "ButtonA" }, "Space", "A", "JUMP", "Jump · double jump"),
	bind("Dash", "Combat", { "LeftShift", "Q" }, {}, { "ButtonB" }, "Shift/Q", "B", "DASH", "Dash · stamina + brief i-frames"),
	bind("Slide", "Combat", { "C", "LeftControl" }, {}, { "ButtonL3" }, "C/Ctrl", "L3", "SLIDE", "Hold slide · + Jump: bullet jump"),
	bind("Aim", "Combat", {}, { "MouseButton2" }, { "ButtonL2" }, "RMB", "L2", "GLIDE", "Hold in air to glide (3.5 s)"),
	bind("Lock", "Combat", { "X" }, { "MouseButton3" }, { "ButtonR3" }, "X", "R3", "LOCK", "Lock on to a foe"),
	bind("Heal", "Combat", { "R" }, {}, { "ButtonStart" }, "R", "Start", "HEAL", "Drink from the gourd"),
	bind("Interact", "Combat", { "Z" }, {}, { "ButtonX" }, "Z", "X", "USE", "Interact · rest, recover, read, speak"),
	bind("WeaponArt", "Combat", { "G" }, {}, { "ButtonY" }, "G", "Y", "SKILL", "Weapon art"),
	bind("Swap", "Combat", { "K" }, {}, { "DPadRight" }, "K", "D-Right", "SWAP", "Swap weapon"),
	bind("SpellOne", "Spell", { "One" }, {}, { "DPadUp" }, "1", "D-Up", "SPELL", "Cast spell slot 1"),
	bind("SpellTwo", "Spell", { "E" }, {}, { "DPadDown" }, "E", "D-Down", "SPELL", "Cast spell slot 2"),
	bind("Arsenal", "Spell", { "B" }, {}, { "ButtonSelect" }, "B", "Select", "ARSENAL", "Open the Arsenal"),
	bind("Sprint", "Combat", { "CapsLock" }, {}, { "DPadLeft" }, "Caps", "D-Left", nil, "Toggle sprint"),
	bind("Codex", "Interface", { "J" }, {}, {}, "J", "—", "CODEX", "Open the Codex"),
	-- Every gamepad button is claimed above, so the pad and touch reach the map through the Respite menu / blossom button.
	bind("Map", "Interface", { "M" }, {}, {}, "M", "—", "MAP", "Open the world map"),
	bind("Shoulder", "Combat", { "T" }, {}, {}, "T", "—", nil, "Switch camera shoulder"),
	bind("Cursor", "Combat", { "LeftAlt" }, {}, {}, "Alt", "—", nil, "Hold to release the mouse cursor"),
	bind("Controls", "Interface", { "H" }, {}, {}, "H", "—", nil, nil),
	bind("Pause", "Interface", { "P" }, {}, {}, "P", "—", nil, nil),
}

-- Evasion uses the dash input; it has no key of its own.
local ALIASES: { [string]: Command } = { Roll = "Dash" }

local byCommand: { [string]: Binding } = {}
for _, binding in InputMap.Bindings do
	byCommand[binding.Command] = binding
end

function InputMap.get(command: string): Binding?
	return byCommand[ALIASES[command] or command]
end

-- Caption for a device; touch answers its on-screen label (or "—" when it has none).
function InputMap.label(command: string, device: string): string
	local binding = InputMap.get(command)
	if not binding then
		return "?"
	end
	if device == "Gamepad" then
		return binding.PadKey
	elseif device == "Touch" then
		return binding.Touch or "—"
	end
	return binding.Key
end

-- Lookup tables { [keyName]: Command } for one owner, built from the map.
function InputMap.lookup(owner: Owner, field: "Keys" | "Mouse" | "Pad"): { [string]: Command }
	local result: { [string]: Command } = {}
	for _, binding in InputMap.Bindings do
		if binding.Owner == owner then
			for _, name in (binding :: any)[field] :: { string } do
				result[name] = binding.Command
			end
		end
	end
	return result
end

InputMap.PromptKey = (byCommand.Interact :: Binding).Keys[1]
InputMap.PromptPad = (byCommand.Interact :: Binding).Pad[1]
InputMap.PartyPromptTag = "AsuraPartyPrompt"
InputMap.PartyPromptKey = "U"
-- Deliberately shares Sprint's D-Left; InputController makes Sprint yield while a party prompt shows.
InputMap.PartyPromptPad = "DPadLeft"
local PLAYER_PROMPT_KEY = "N"
InputMap.PlayerPromptKey = if Enum then Enum.KeyCode.N else (PLAYER_PROMPT_KEY :: any)
InputMap.BellCallKey = if Enum then Enum.KeyCode.Y else ("Y" :: any)

function InputMap.bellOptionKeys(): { Enum.KeyCode }
	return { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
end

-- InputController reapplies the binding when a prompt is shown.
local promptBindings: { [ProximityPrompt]: true | "Player" } = setmetatable({}, { __mode = "k" })

function InputMap.applyPrompt(prompt: ProximityPrompt, binding: (boolean | "Player")?)
	if binding ~= nil then
		promptBindings[prompt] = if binding then binding else nil
	end
	local override = promptBindings[prompt]
	prompt.KeyboardKeyCode = if override == "Player" then InputMap.PlayerPromptKey
		else (Enum.KeyCode :: any)[if override then InputMap.PartyPromptKey else InputMap.PromptKey]
	-- Player prompts take no pad button; party prompts take PartyPromptPad; the rest share Interact's.
	prompt.GamepadKeyCode = (Enum.KeyCode :: any)[if override == "Player" then "Unknown"
		elseif override then InputMap.PartyPromptPad else InputMap.PromptPad]
end

export type PromptView = { Enabled: boolean, Key: string, Pad: string }
export type Route = "Blocked" | "Prompt" | "Intent"

-- Who owns an Interact press. Open menus and focused text boxes own every key; otherwise the
-- newest visible prompt on this device's Interact input owns it (tap party prompts directly),
-- and only with no such prompt does the press become the server Interact intent.
function InputMap.routeInteract(device: string, prompts: { PromptView }, blocked: boolean): (Route, number?)
	if blocked then
		return "Blocked", nil
	end
	for index = #prompts, 1, -1 do
		local prompt = prompts[index]
		if prompt.Enabled and ((device == "Touch" and prompt.Key ~= InputMap.PartyPromptKey and prompt.Key ~= PLAYER_PROMPT_KEY)
			or (device == "Keyboard" and prompt.Key == InputMap.PromptKey)
			or (device == "Gamepad" and prompt.Pad == InputMap.PromptPad)) then
			return "Prompt", index
		end
	end
	return "Intent", nil
end

-- Inputs claimed by more than one command on the same device ({} when the scheme is clean).
function InputMap.conflicts(): { string }
	local found: { string } = {}
	for _, field in { "Keys", "Mouse", "Pad" } do
		local seen: { [string]: string } = {}
		for _, binding in InputMap.Bindings do
			for _, name in (binding :: any)[field] :: { string } do
				local other = seen[name]
				if other and other ~= binding.Command then
					table.insert(found, string.format("%s %s: %s / %s", field, name, other, binding.Command))
				end
				seen[name] = binding.Command
			end
		end
	end
	return found
end

-- Menu navigation for full-screen menus that park gameplay input first (the title, the appearance
-- screen). These keys only move a cursor while no command is listening, so they are not rebindable.
local MENU_STEPS: { [string]: string } = {
	Up = "Up", W = "Up", DPadUp = "Up",
	Down = "Down", S = "Down", DPadDown = "Down",
	Left = "Left", A = "Left", DPadLeft = "Left",
	Right = "Right", D = "Right", DPadRight = "Right",
	Return = "Confirm", KeypadEnter = "Confirm", Space = "Confirm", ButtonA = "Confirm",
	Escape = "Back", ButtonB = "Back",
}
function InputMap.menuStep(key: Enum.KeyCode): string?
	return MENU_STEPS[key.Name]
end

-- The keys a full-screen menu binds. The default camera and movement mark arrows and WASD as
-- processed, so menus bind these at high priority and sink them instead of reading InputBegan.
function InputMap.menuKeys(): { Enum.KeyCode }
	local keys = {}
	for name in MENU_STEPS do
		table.insert(keys, (Enum.KeyCode :: any)[name])
	end
	return keys
end

return table.freeze(InputMap)
