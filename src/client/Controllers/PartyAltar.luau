--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local DEPENDENCY_TIMEOUT = 10
local JOIN_HINTS = "PartyJoinHints"
local INVITE = "PartyInvite"
local JOIN = "PartyJoin"
local LEAVE = "PartyLeave"
local PartyAltar = {}

local function attribute(player: Player, name: string): string
	local value = player:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

function PartyAltar.Start(owner: LocalScript)
	local root = ReplicatedStorage:WaitForChild("AsurasPath", DEPENDENCY_TIMEOUT)
	local net = root and root:WaitForChild("Net", DEPENDENCY_TIMEOUT)
	local remote = net and net:WaitForChild("PartyRemote", DEPENDENCY_TIMEOUT)
	local shared = root and root:WaitForChild("Shared", DEPENDENCY_TIMEOUT)
	local rulesModule = shared and shared:WaitForChild("PartyRules", DEPENDENCY_TIMEOUT)
	local inputMapModule = shared and shared:WaitForChild("InputMap", DEPENDENCY_TIMEOUT)
	if not remote or not remote:IsA("RemoteEvent") or not rulesModule or not rulesModule:IsA("ModuleScript")
		or not inputMapModule or not inputMapModule:IsA("ModuleScript") then
		warn("[Asura] Party altar dependencies did not replicate")
		return
	end
	local rules = require(rulesModule)
	local InputMap = require(inputMapModule)
	if owner.Parent == nil then
		return
	end
	task.defer(function()
		local ok, err = pcall(function()
			require(script.Parent.PartySafety).Start(owner)
		end)
		if not ok then
			warn("[Asura] Party safety startup failed: " .. tostring(err))
		end
	end)
	local player = Players.LocalPlayer
	local prompts: { [ProximityPrompt]: boolean } = {}
	local connections: { RBXScriptConnection } = {}
	local alive = true
	local opening = false
	local hints: { [string]: string } = {}

	local function readHints()
		local encoded = attribute(player, JOIN_HINTS)
		if encoded == "" then
			hints = {}
			return
		end
		local ok, data = pcall(function()
			return HttpService:JSONDecode(encoded)
		end)
		hints = if ok and type(data) == "table" then data else {}
	end

	local function partyAtPrompt(prompt: ProximityPrompt): (string?, number?)
		local altarKey = prompt:GetAttribute("PartyAltarKey")
		if type(altarKey) == "number" then
			return hints[tostring(altarKey)], altarKey
		end
		return nil, nil
	end

	local function refreshPrompt(prompt: ProximityPrompt)
		local inParty = attribute(player, "PartyId") ~= ""
		local canJoin = not inParty and partyAtPrompt(prompt) ~= nil
		local members = attribute(player, "PartyMembers")
		local memberCount = if members == "" then 0 else #string.split(members, ",")
		if prompt.Name == JOIN then
			prompt.Enabled = canJoin
		elseif prompt.Name == LEAVE then
			prompt.Enabled = inParty
		else
			prompt.Enabled = not canJoin and memberCount < rules.MAX_PARTY_SIZE
		end
	end

	local function addPrompt(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			InputMap.applyPrompt(instance, true)
			prompts[instance] = true
			refreshPrompt(instance)
		end
	end

	local function openInvite()
		local partyId = attribute(player, "PartyId")
		if partyId == "" then
			partyId = HttpService:GenerateGUID(false)
			remote:FireServer({ action = "create", partyId = partyId })
			local deadline = os.clock() + 3
			while alive and attribute(player, "PartyId") == "" and os.clock() < deadline do
				task.wait(0.05)
			end
		end
		if not alive or attribute(player, "PartyId") ~= partyId then
			return
		end
		local ok, allowed = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and allowed and alive and attribute(player, "PartyId") == partyId then
			local options = Instance.new("ExperienceInviteOptions")
			options.LaunchData = partyId
			pcall(function()
				SocialService:PromptGameInvite(player, options)
			end)
			options:Destroy()
		end
	end

	table.insert(connections, ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, who: Player)
		if who ~= player or not prompts[prompt] or not prompt.Enabled then
			return
		end
		if prompt.Name == INVITE and not opening then
			opening = true
			openInvite()
			opening = false
		elseif prompt.Name == JOIN then
			local partyId, altarKey = partyAtPrompt(prompt)
			if partyId and altarKey then
				remote:FireServer({ action = "join", partyId = partyId, altarKey = altarKey })
			end
		elseif prompt.Name == LEAVE then
			remote:FireServer({ action = "leave", partyId = attribute(player, "PartyId") })
		end
	end))
	table.insert(connections, CollectionService:GetInstanceAddedSignal(InputMap.PartyPromptTag):Connect(addPrompt))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(InputMap.PartyPromptTag):Connect(function(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			prompts[instance] = nil
		end
	end))
	for _, name in { "PartyId", "PartyMembers", JOIN_HINTS } do
		table.insert(connections, player:GetAttributeChangedSignal(name):Connect(function()
			if name == JOIN_HINTS then
				readHints()
			end
			for prompt in prompts do
				refreshPrompt(prompt)
			end
		end))
	end
	table.insert(connections, owner.Destroying:Connect(function()
		alive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		for prompt in prompts do
			prompt.Enabled = false
		end
		table.clear(prompts)
	end))
	readHints()
	for _, prompt in CollectionService:GetTagged(InputMap.PartyPromptTag) do
		addPrompt(prompt)
	end
end

return PartyAltar
