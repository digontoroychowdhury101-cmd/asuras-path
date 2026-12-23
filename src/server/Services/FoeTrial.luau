--!strict
-- ServerScriptService/AsurasPath/Services/FoeTrial (ModuleScript)
-- Studio only: fight a foe as it was and as its Tactics list makes it, back to back. In a Play session, type in chat:
--     /monk old    /monk new    /monk two    (two new ones)    /monk    (the one you did not just fight)
-- They rise 16 studs ahead of you, your health is filled, and the last ones go. They pay nothing. Films set the
-- Workspace attribute AsuraFoeTrial to "old", "new" or "two" during Play instead of typing. Refused outside Studio, here
-- and again in AIService.SpawnTrial, so no player can reach it.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TextChatService = game:GetService("TextChatService")
local AI = require(script.Parent.AIService)
local Characters = require(script.Parent.CharacterService)

local MOB = "CorruptWanderingMonk"
local AHEAD, APART = 16, 3
local FoeTrial = {}
local standing: { number } = {}
local last = "new"
local raising = 0 -- the newest request; a Monk still being built for an older one is taken away

-- "old", "new" or "two" from what was typed; nothing typed swaps old and new.
function FoeTrial.choice(text: string, before: string): string?
	local word = string.match(string.lower(text), "^/monk%s*(%a*)%s*$")
	if word == "" then return if before == "old" then "new" else "old" end
	return if word == "old" or word == "new" or word == "two" then word else nil
end

function FoeTrial.raise(player: Player, choice: string)
	local character = player.Character
	local id = if character then Characters.GetEntityByModel(character) else nil
	local entity = if id then Characters.GetEntity(id) else nil
	if not id or not entity then return end
	for _, foe in standing do Characters.DespawnEnemy(foe) end
	table.clear(standing)
	last = choice
	raising += 1
	local mine = raising
	Characters.RestoreFighter(id)
	local at = entity.Root.Position
	local look = entity.Root.CFrame.LookVector
	local ahead = Vector3.new(look.X, 0, look.Z).Unit
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character :: Instance }
	for _, side in if choice == "two" then { -APART, APART } else { 0 } do
		local spot = at + ahead * AHEAD + ahead:Cross(Vector3.yAxis) * side
		local ground = Workspace:Raycast(spot + Vector3.yAxis * 12, Vector3.yAxis * -40, params)
		if ground then spot = ground.Position + Vector3.yAxis * 3 end
		local foe = AI.SpawnTrial(MOB, CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)), choice ~= "old", if choice == "old" then "Old Monk" else "New Monk")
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
		local choice = FoeTrial.choice(text, last)
		if choice then FoeTrial.raise(player, choice) end
	end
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
