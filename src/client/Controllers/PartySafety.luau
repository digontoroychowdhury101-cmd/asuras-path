--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local InputMap = require(Shared.Shared.InputMap)
local DUEL_ATTRIBUTE = "AsuraDuel"

type CharacterView = {
	model: Model,
	root: BasePart?,
	prompt: ProximityPrompt?,
	hidden: boolean,
	changed: { [Instance]: number | boolean },
	connections: { RBXScriptConnection },
}
type PlayerView = { character: CharacterView?, connections: { RBXScriptConnection } }

local PartySafety = {}

local function hide(view: CharacterView, instance: Instance)
	if view.changed[instance] ~= nil then
		return
	end
	if instance:IsA("BasePart") or instance:IsA("Decal") then
		if instance.LocalTransparencyModifier ~= 1 then
			view.changed[instance] = instance.LocalTransparencyModifier
			instance.LocalTransparencyModifier = 1
		end
	elseif instance:IsA("BillboardGui") or instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam") then
		view.changed[instance] = instance.Enabled
		instance.Enabled = false
	end
end

local function restore(view: CharacterView, instance: Instance)
	local previous = view.changed[instance]
	if previous == nil then
		return
	end
	view.changed[instance] = nil
	if type(previous) == "number" and (instance:IsA("BasePart") or instance:IsA("Decal")) then
		if instance.LocalTransparencyModifier == 1 then
			instance.LocalTransparencyModifier = previous
		end
	elseif type(previous) == "boolean"
		and (instance:IsA("BillboardGui") or instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam")) then
		instance.Enabled = previous
	end
end

local function disconnect(connections: { RBXScriptConnection })
	for _, connection in connections do
		connection:Disconnect()
	end
end

local function clearCharacter(playerView: PlayerView)
	local view = playerView.character
	if not view then
		return
	end
	playerView.character = nil
	disconnect(view.connections)
	if view.prompt then
		view.prompt:Destroy()
	end
	for instance in view.changed do
		restore(view, instance)
	end
end

function PartySafety.Start(owner: LocalScript)
	local remote = Shared.Net:WaitForChild("PartyRemote", 10)
	local player = Players.LocalPlayer
	if not remote or not remote:IsA("RemoteEvent") or owner.Parent == nil then
		return
	end
	local views: { [Player]: PlayerView } = {}
	local hiddenUsers: { [number]: boolean } = {}
	local members: { [number]: boolean } = {}
	local partyId = ""
	local leader = false
	local connections: { RBXScriptConnection } = {}
	local localCharacter: Model? = nil
	local localDuelConnection: RBXScriptConnection? = nil

	local function refresh(other: Player, view: CharacterView)
		local member = members[other.UserId] == true
		local markedHidden = hiddenUsers[other.UserId] == true
		local ownDuel = if localCharacter then localCharacter:GetAttribute(DUEL_ATTRIBUTE) else nil
		local sameDuel = type(ownDuel) == "string" and view.model:GetAttribute(DUEL_ATTRIBUTE) == ownDuel
		local hidden = not member and markedHidden and not sameDuel
		if hidden ~= view.hidden then
			view.hidden = hidden
			if hidden then
				for _, instance in view.model:GetDescendants() do
					hide(view, instance)
				end
			else
				for instance in view.changed do
					restore(view, instance)
				end
			end
		end
		local prompt = view.prompt
		if prompt then
			prompt.ActionText = if member then (if leader then "Remove from party" else "")
				elseif markedHidden then "Show again" else "Walk on"
			prompt.Enabled = not member or leader
		end
	end

	local function refreshAll()
		for other, view in views do
			if view.character then
				refresh(other, view.character)
			end
		end
	end

	local function watchLocalCharacter(character: Model?)
		if localDuelConnection then
			localDuelConnection:Disconnect()
			localDuelConnection = nil
		end
		localCharacter = character
		if character then
			localDuelConnection = character:GetAttributeChangedSignal(DUEL_ATTRIBUTE):Connect(refreshAll)
		end
		refreshAll()
	end

	local function addCharacter(other: Player, playerView: PlayerView, character: Model)
		if playerView.character and playerView.character.model == character then
			return
		end
		clearCharacter(playerView)
		local view: CharacterView = {
			model = character, root = nil, prompt = nil, hidden = false, changed = {}, connections = {},
		}
		playerView.character = view

		local function updateRoot()
			local root = character:FindFirstChild("HumanoidRootPart")
			local part = if root and root:IsA("BasePart") then root else nil
			if view.root == part then
				return
			end
			if view.prompt then
				view.prompt:Destroy()
				view.prompt = nil
			end
			view.root = part
			if not part then
				return
			end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "PartySafetyPrompt"
			prompt.HoldDuration = 0.8
			prompt.MaxActivationDistance = 12
			prompt.RequiresLineOfSight = false
			prompt.ObjectText = other.DisplayName
			InputMap.applyPrompt(prompt, "Player")
			prompt.Triggered:Connect(function(who: Player)
				if who ~= player or playerView.character ~= view or view.prompt ~= prompt then
					return
				end
				if members[other.UserId] then
					if leader then
						remote:FireServer({ action = "remove", partyId = partyId, targetUserId = other.UserId })
					end
				else
					hiddenUsers[other.UserId] = if hiddenUsers[other.UserId] then nil else true
					refresh(other, view)
				end
			end)
			view.prompt = prompt
			refresh(other, view)
			prompt.Parent = part
		end

		table.insert(view.connections, character.DescendantAdded:Connect(function(instance)
			if view.hidden then
				hide(view, instance)
			end
			if instance.Name == "HumanoidRootPart" and instance.Parent == character then
				updateRoot()
			end
		end))
		table.insert(view.connections, character.DescendantRemoving:Connect(function(instance)
			restore(view, instance)
			if instance == view.root then
				task.defer(function()
					if playerView.character == view then
						updateRoot()
					end
				end)
			end
		end))
		table.insert(view.connections, character:GetAttributeChangedSignal(DUEL_ATTRIBUTE):Connect(function()
			if playerView.character == view then
				refresh(other, view)
			end
		end))
		refresh(other, view)
		updateRoot()
	end

	local function addPlayer(other: Player)
		if other == player or views[other] then
			return
		end
		local view: PlayerView = { character = nil, connections = {} }
		views[other] = view
		table.insert(view.connections, other.CharacterAdded:Connect(function(character)
			addCharacter(other, view, character)
		end))
		table.insert(view.connections, other.CharacterRemoving:Connect(function(character)
			if view.character and view.character.model == character then
				clearCharacter(view)
			end
		end))
		local character = other.Character
		if character then
			addCharacter(other, view, character)
		end
	end

	local function removePlayer(other: Player)
		hiddenUsers[other.UserId] = nil
		local view = views[other]
		if view then
			views[other] = nil
			disconnect(view.connections)
			clearCharacter(view)
		end
	end

	local function readParty()
		local id = player:GetAttribute("PartyId")
		local roster = player:GetAttribute("PartyMembers")
		partyId = if type(id) == "string" then id else ""
		leader = partyId ~= "" and player:GetAttribute("PartyLeader") == tostring(player.UserId)
		table.clear(members)
		if partyId ~= "" and type(roster) == "string" then
			for _, entry in string.split(roster, ",") do
				local userId = tonumber(entry)
				if userId then
					members[userId] = true
				end
			end
		end
		refreshAll()
	end

	for _, name in { "PartyId", "PartyLeader", "PartyMembers" } do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(readParty))
	end
	table.insert(connections, player.CharacterAdded:Connect(watchLocalCharacter))
	table.insert(connections, player.CharacterRemoving:Connect(function(character)
		if localCharacter == character then
			watchLocalCharacter(nil)
		end
	end))
	table.insert(connections, Players.PlayerAdded:Connect(addPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(removePlayer))
	table.insert(connections, owner.Destroying:Connect(function()
		disconnect(connections)
		for other in views do
			removePlayer(other)
		end
		watchLocalCharacter(nil)
	end))
	readParty()
	watchLocalCharacter(player.Character)
	for _, other in Players:GetPlayers() do
		addPlayer(other)
	end
	local ok, err = pcall(function()
		require(script.Parent.BellCalls).Start(owner)
	end)
	if not ok then
		warn("[Asura] Bell calls startup failed: " .. tostring(err))
	end
	local tagOk, tagError = pcall(function()
		local controller = script.Parent.PartyScaleTag
		if controller then
			require(controller).Start(owner)
		end
	end)
	if not tagOk then
		warn("[Asura] Party scale tag startup failed: " .. tostring(tagError))
	end
end

return PartySafety
