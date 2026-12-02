--!strict
-- ModuleScript: StarterPlayer/StarterPlayerScripts/AsurasPath/Controllers/HudVisibility
-- One rule for which HUD layers may show. Every layer asks this each frame instead of keeping its
-- own hidden flag, so leaving the prologue, death screen or a dialogue restores exactly what the
-- current situation allows and no stale label survives a transition.
local ProximityPromptService = game:GetService("ProximityPromptService")

local Visibility = {}

export type Flags = { Death: boolean, Prologue: boolean, Dialogue: boolean, Altar: boolean, Boss: boolean, Touch: boolean? }
export type Layers = {
	Combat: boolean, -- action bar, enemy plates, target plate, callouts, lock-on
	Vitals: boolean, -- health / stamina / Qi plate and loadout
	Boss: boolean, -- boss bar and duo strip
	Decor: boolean, -- compass, minimap, screen petals
	Guidance: boolean, -- objective, controls pill/card, Codex button, spell cluster
	Pointer: boolean, -- guidance buttons for mouse/controller only (touch reaches them through Respite)
	Prompts: boolean, -- in-world ProximityPrompts
	Notices: boolean, -- toasts and banners
}

-- Pure decision table (tested in tools/test_hud_layout.luau).
function Visibility.resolve(flags: Flags): Layers
	local cinematic = flags.Death or flags.Prologue
	local talking = flags.Dialogue
	return {
		Combat = not cinematic and not talking,
		Vitals = not cinematic and not talking,
		Boss = flags.Boss and not cinematic and not talking,
		Decor = not cinematic and not talking,
		Guidance = not cinematic and not talking and not flags.Altar,
		Pointer = not cinematic and not talking and not flags.Altar and flags.Touch ~= true,
		Prompts = not cinematic and not talking and not flags.Altar, -- menus own the interact key
		Notices = not flags.Death,
	}
end

-- The six inputs, in Flags order, read without building a table.
local function read(ui: any): (boolean, boolean, boolean, boolean, boolean, boolean)
	return ui.DeathShown == true,
		ui.PrologueActive == true or ui.EndingActive == true or ui.TitleActive == true or ui.CreationOpen == true, -- the crossing, the title and the creation screen are cinematic too
		ui.DialogueOpen == true,
		ui.Altar ~= nil and ui.Altar.Visible == true,
		ui.BossEntity ~= nil,
		ui.TouchHud == true
end

function Visibility.flags(ui: any): Flags
	local death, prologue, dialogue, altar, boss, touch = read(ui)
	return { Death = death, Prologue = prologue, Dialogue = dialogue, Altar = altar, Boss = boss, Touch = touch }
end

-- Several controllers ask every frame. The answer is rebuilt only when one of the six inputs changes,
-- and it is frozen because every caller shares it.
local lastUi: any = nil
local lastInputs = -1
local lastLayers: Layers? = nil
function Visibility.of(ui: any): Layers
	local death, prologue, dialogue, altar, boss, touch = read(ui)
	local inputs = (if death then 1 else 0) + (if prologue then 2 else 0) + (if dialogue then 4 else 0)
		+ (if altar then 8 else 0) + (if boss then 16 else 0) + (if touch then 32 else 0)
	local layers = lastLayers
	if layers == nil or ui ~= lastUi or inputs ~= lastInputs then
		local fresh = Visibility.resolve({ Death = death, Prologue = prologue, Dialogue = dialogue, Altar = altar, Boss = boss, Touch = touch })
		table.freeze(fresh :: any)
		lastUi, lastInputs, lastLayers = ui, inputs, fresh
		return fresh
	end
	return layers
end

-- Small HUD pieces without their own update (e.g. the Codex button) register a layer once.
local registered: { [GuiObject]: string } = setmetatable({}, { __mode = "k" }) :: any
function Visibility.register(object: GuiObject, layer: string)
	registered[object] = layer
end

-- Prompts are a local client setting: hiding them never disables the server-side interaction.
local promptsShown = true
function Visibility.apply(ui: any): Layers
	local layers = Visibility.of(ui)
	if layers.Prompts ~= promptsShown then
		promptsShown = layers.Prompts
		ProximityPromptService.Enabled = layers.Prompts
	end
	for object, layer in registered do
		local shown = (layers :: any)[layer] == true
		if object.Visible ~= shown then object.Visible = shown end
	end
	return layers
end

function Visibility.restore()
	promptsShown = true
	ProximityPromptService.Enabled = true
	table.clear(registered)
	lastUi, lastLayers = nil, nil
end

return table.freeze(Visibility)
