--!strict
-- ServerScriptService/AsurasPath/Services/FoeTrial (ModuleScript)
-- Studio only: fight the Oath-Bound Monk wherever you stand. In a Play session, type in chat:
--     /monk    /monk two    (two of them)
--     /monk flow    and your own rhythm changes: a beat between cuts, a guard that turns, heavies that shove
--     /monk window 0.15    the same fight again with a 0.15 s deflect window (his name shows it)    /monk window    the game's own
--     /monk blind    Monk A, then Monk B, then A: the game's own window and 0.15 s, in an order nobody is told    /monk reveal    which was which
-- A wider window never helps against a red attack, and a second press waits longer for its own (CombatRules.tryDeflect).
-- They rise 14 studs ahead of you and stand for two seconds, your health and flask are filled, and the last ones go, as they do when
-- you die. When either of you falls, a line says how to fight again. They pay nothing. Films set the
-- Workspace attribute AsuraFoeTrial to what follows /monk during Play instead of typing. Refused outside Studio, here
-- and again in AIService.SpawnTrial, so no player can reach it.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TextChatService = game:GetService("TextChatService")
local Debris = game:GetService("Debris")
local AI = require(script.Parent.AIService)
local Characters = require(script.Parent.CharacterService)
local World = require(script.Parent.WorldService)
local BASE_WINDOW = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.CombatSettings).Posture.DeflectWindow

local MOB = "CorruptWanderingMonk"
local AHEAD, APART = 14, 3
local AGAIN = "Type /monk to fight again"
local NEXT = "Type /monk blind for the other one, /monk reveal to see which was which"
local LINE = 12 -- seconds
local SHORTEST, LONGEST = 0.05, 0.3 -- seconds a deflect window may be tried at
local FoeTrial = {}
local standing: { number } = {}
local fallen = 0 -- of those standing
local fighting: Player? = nil
local last = "one"
local window = BASE_WINDOW
local sealed: { number }? = nil -- the windows of Monk A and Monk B while the order is hidden
local letter = 1
local raising = 0 -- the newest request; a Monk still being built for an older one is taken away

-- "one", "two" or "flow" from what was typed; nothing typed is one.
function FoeTrial.choice(text: string): string?
	local word = string.match(string.lower(text), "^/monk%s*(%a*)%s*$")
	return if word == "" or word == "one" then "one" elseif word == "two" or word == "flow" then word else nil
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
	fallen = 0
	raising += 1
	Workspace:SetAttribute("AsuraTrialWindow", nil)
end

-- One line on the player's screen, or none.
local function line(player: Player, text: string?)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local old = if gui then gui:FindFirstChild("MonkTrialLine") else nil
	if old then old:Destroy() end
	if not gui or not text then return end
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.ResetOnSpawn, screen.DisplayOrder = "MonkTrialLine", false, 50
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.3), UDim2.fromOffset(620, 44)
	label.BackgroundColor3, label.BackgroundTransparency, label.BorderSizePixel = Color3.new(), 0.45, 0
	label.Font, label.TextSize, label.TextColor3, label.Text = Enum.Font.Garamond, 28, Color3.fromRGB(240, 232, 214), text
	label.Parent = screen
	screen.Parent = gui
	Debris:AddItem(screen, LINE)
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
	if fighting then line(fighting, nil) end
	fighting = player
	line(player, nil)
	Characters.RestoreFighter(id)
	World.RefillElixirs(player.UserId)
	Characters.SetFlow(id, choice == "flow")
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
		local foe = AI.SpawnTrial(MOB, CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)),
			label or (if choice == "flow" then "Monk, flow" else "Monk") .. (if tried then string.format(" %.2f s", tried) else ""))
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
		if wanted then window, sealed = wanted, nil end -- asked for by hand, nothing is hidden any more
		local choice = if wanted then last else FoeTrial.choice(text)
		if choice then -- while the order is hidden his name keeps its letter
			FoeTrial.raise(player, choice, if sealed and not wanted then (if letter == 1 then "Monk A" else "Monk B") else nil)
		end
	end
	-- A death ends the round: the new body has the game's own window, so he would be a different fight.
	local function reborn(player: Player)
		player.CharacterAdded:Connect(function()
			if #standing > 0 and player == fighting then line(player, if sealed then NEXT else AGAIN) end
			dismiss()
		end)
	end
	Characters.Subscribe(function(event: any)
		if event.Kind ~= "KO" or not table.find(standing, event.Target) then return end
		fallen += 1
		if fallen >= #standing and fighting then line(fighting, if sealed then NEXT else AGAIN) end
	end)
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
