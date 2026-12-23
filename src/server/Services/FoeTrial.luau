--!strict
-- ServerScriptService/AsurasPath/Services/FoeTrial (ModuleScript)
-- Studio only: fight a foe as it was and as its Tactics list makes it, back to back. In a Play session, type in chat:
--     /monk old    /monk new    /monk two    (two new ones)    /monk    (the one you did not just fight)
--     /monk window 0.15    the same fight again with a 0.15 s deflect window (his name shows it)    /monk window    the game's own
--     /monk blind    Monk A, then Monk B, then A: the game's own window and 0.15 s, in an order nobody is told    /monk reveal    which was which
-- A wider window never helps against a red attack, and a second press waits longer for its own (CombatRules.tryDeflect).
-- They rise 16 studs ahead of you, your health is filled, and the last ones go, as they do when you die. They pay nothing. Films set the
-- Workspace attribute AsuraFoeTrial to what follows /monk during Play instead of typing. Refused outside Studio, here
-- and again in AIService.SpawnTrial, so no player can reach it.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TextChatService = game:GetService("TextChatService")
local AI = require(script.Parent.AIService)
local Characters = require(script.Parent.CharacterService)
local BASE_WINDOW = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.CombatSettings).Posture.DeflectWindow

local MOB = "CorruptWanderingMonk"
local AHEAD, APART = 16, 3
local SHORTEST, LONGEST = 0.05, 0.3 -- seconds a deflect window may be tried at
local FoeTrial = {}
local standing: { number } = {}
local last = "new"
local window = BASE_WINDOW
local sealed: { number }? = nil -- the windows of Monk A and Monk B while the order is hidden
local letter = 1
local raising = 0 -- the newest request; a Monk still being built for an older one is taken away

-- "old", "new" or "two" from what was typed; nothing typed swaps old and new.
function FoeTrial.choice(text: string, before: string): string?
	local word = string.match(string.lower(text), "^/monk%s*(%a*)%s*$")
	if word == "" then return if before == "old" then "new" else "old" end
	return if word == "old" or word == "new" or word == "two" then word else nil
end

-- The deflect window asked for, in seconds; "/monk window" alone is the game's own.
function FoeTrial.window(text: string): number?
	local asked = string.match(string.lower(text), "^/monk%s+window%s*([%d%.]*)%s*$")
	if asked == "" then return BASE_WINDOW end
	local seconds = tonumber(asked)
	return if seconds and seconds >= SHORTEST and seconds <= LONGEST then seconds else nil
end

local function dismiss()
	for _, foe in standing do Characters.DespawnEnemy(foe) end
	table.clear(standing)
	raising += 1
	Workspace:SetAttribute("AsuraTrialWindow", nil)
end

-- `label` is his name while the window is hidden, or once it is told.
function FoeTrial.raise(player: Player, choice: string, label: string?)
	local character = player.Character
	local id = if character then Characters.GetEntityByModel(character) else nil
	local entity = if id then Characters.GetEntity(id) else nil
	if not id or not entity then return end
	dismiss()
	last = choice
	local mine = raising
	Characters.RestoreFighter(id)
	local tried = if window == BASE_WINDOW then nil else window
	entity.Fighter.DeflectScale = if tried then tried / BASE_WINDOW else nil
	Workspace:SetAttribute("AsuraTrialWindow", tried) -- the gold ring opens with it (EnemyPlate)
	local at = entity.Root.Position
	local look = entity.Root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character :: Instance }
	for _, side in if choice == "two" then { -APART, APART } else { 0 } do
		local spot = at + ahead * AHEAD + ahead:Cross(Vector3.yAxis) * side
		local ground = Workspace:Raycast(spot + Vector3.yAxis * 12, Vector3.yAxis * -40, params)
		if ground then spot = ground.Position + Vector3.yAxis * 3 end
		local foe = AI.SpawnTrial(MOB, CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)), choice ~= "old",
			label or (if choice == "old" then "Old Monk" else "New Monk") .. (if tried then string.format(" %.2f s", tried) else ""))
		if foe and mine ~= raising then
			Characters.DespawnEnemy(foe)
			return
		end
		if foe then table.insert(standing, foe) end
	end
end

function FoeTrial.Start()
	if not RunService:IsStudio() then return end
	local function said(player: Player, text: string)
		local hidden = string.match(string.lower(text), "^/monk%s+(%a+)%s*$")
		if hidden == "blind" then
			if sealed then letter = 3 - letter else sealed, letter = (if math.random() < 0.5 then { BASE_WINDOW, 0.15 } else { 0.15, BASE_WINDOW }), 1 end
			window = (sealed :: { number })[letter]
			return FoeTrial.raise(player, last, if letter == 1 then "Monk A" else "Monk B")
		elseif hidden == "reveal" and sealed then
			local name = string.format("Monk %s %.2f s", if letter == 1 then "A" else "B", window)
			sealed = nil
			return FoeTrial.raise(player, last, name)
		end
		local wanted = FoeTrial.window(text)
		if wanted then window = wanted end
		local choice = if wanted then last else FoeTrial.choice(text, last)
		if choice then FoeTrial.raise(player, choice) end
	end
	-- A death ends the round: the new body has the game's own window, so he would be a different fight.
	local function reborn(player: Player)
		player.CharacterAdded:Connect(dismiss)
	end
	Players.PlayerAdded:Connect(reborn)
	for _, player in Players:GetPlayers() do reborn(player) end
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local command = Instance.new("TextChatCommand")
		command.Name = "AsuraFoeTrial"
		command.PrimaryAlias = "/monk"
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then said(player, text) end
		end)
		command.Parent = TextChatService
	else
		local function hear(player: Player)
			player.Chatted:Connect(function(text: string) said(player, text) end)
		end
		Players.PlayerAdded:Connect(hear)
		for _, player in Players:GetPlayers() do hear(player) end
	end
	Workspace:GetAttributeChangedSignal("AsuraFoeTrial"):Connect(function()
		local wanted, player = Workspace:GetAttribute("AsuraFoeTrial"), Players:GetPlayers()[1]
		if type(wanted) == "string" and wanted ~= "" and player then said(player, "/monk " .. wanted) end
	end)
end

return table.freeze(FoeTrial)
