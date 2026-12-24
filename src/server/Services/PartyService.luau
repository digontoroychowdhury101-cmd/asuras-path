--!strict
-- Parties are session-only. The server checks that a joiner is a Roblox friend of a current member.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local BellCallRules = require(Shared.Shared.BellCallRules)
local Budget = require(Shared.Shared.IntentProtocol)
local InputMap = require(Shared.Shared.InputMap)
local Rules = require(Shared.Shared.PartyRules)

local ALTAR_TAG = "AsuraAltar"
local JOIN_HINTS = "PartyJoinHints"
local ALTAR_RADIUS = 12
local FRIENDSHIP_TTL = 60
local MAX_PARTY_ID_LENGTH = 64
local GUID_PATTERN = "^" .. string.rep("%x", 8) .. string.rep("%-" .. string.rep("%x", 4), 3)
	.. "%-" .. string.rep("%x", 12) .. "$"
local JOIN_DATA_ATTEMPTS = 5
local FIELDS: { [string]: { [string]: boolean } } = {
	create = { action = true, partyId = true },
	join = { action = true, partyId = true, altarKey = true },
	leave = { action = true, partyId = true },
	remove = { action = true, partyId = true, targetUserId = true },
	call = { action = true, call = true, position = true },
}

type Altar = { key: number, tagged: Instance, part: BasePart, prompts: { ProximityPrompt } }
type Friendship = { isFriend: boolean, expiresAt: number }
type Hints = { [Altar]: Rules.Party }
type Watcher = { friendships: { [number]: Friendship }, hints: Hints, pending: Hints }
local parties: Rules.Store = {}
local budgets: { [Player]: Budget.Bucket } = {}
local bellBudgets: { [number]: BellCallRules.Bucket } = {}
local bellRemote: RemoteEvent? = nil
local altars: { [Instance]: Altar } = {}
local connections: { RBXScriptConnection } = {}
local watching: { [Player]: Watcher } = {}
local joining: { [Player]: boolean } = {}
local refreshing: { [Player]: boolean } = {}
local running = false
local nextAltarKey = 0
local hintRevision = 0
local Service = {}

function Service.PartyIdOf(userId: number): string?
	local party = Rules.findMemberParty(parties, userId)
	return if party then party.id else nil
end

local function altarPart(tagged: Instance): BasePart?
	if tagged:IsA("BasePart") then
		return tagged
	end
	if tagged:IsA("Model") then
		return tagged.PrimaryPart
	end
	return nil
end

local function nearPart(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return root ~= nil and root:IsA("BasePart") and part:IsDescendantOf(workspace)
		and (root.Position - part.Position).Magnitude <= ALTAR_RADIUS
end

local function nearAltar(player: Player): boolean
	if not running or not watching[player] then
		return false
	end
	for _, tagged in CollectionService:GetTagged(ALTAR_TAG) do
		local part = altarPart(tagged)
		if part and nearPart(player, part) then
			return true
		end
	end
	return false
end

local function nearParty(player: Player, party: Rules.Party, altar: Altar): boolean
	local leader = Players:GetPlayerByUserId(party.leaderId)
	return leader ~= nil and watching[leader] ~= nil and altars[altar.tagged] == altar
		and CollectionService:HasTag(altar.tagged, ALTAR_TAG)
		and nearPart(leader, altar.part) and nearPart(player, altar.part)
end

local function validPartyId(value: unknown): boolean
	return type(value) == "string" and #value >= 1 and #value <= MAX_PARTY_ID_LENGTH
		and string.match(value, GUID_PATTERN) ~= nil
end

local function takeBudget(player: Player, now: number): boolean
	local bucket = budgets[player] or { tokens = 4, time = now }
	budgets[player] = bucket
	return Budget.Take(bucket, now, 1, 2, 4)
end

local function setAttributes(player: Player, party: Rules.Party?)
	player:SetAttribute("PartyId", if party then party.id else "")
	player:SetAttribute("PartyLeader", if party then tostring(party.leaderId) else "")
	player:SetAttribute("PartyMembers", if party then table.concat(party.members, ",") else "")
end

local function partyChanged()
	hintRevision += 1
	local hasParties = next(parties) ~= nil
	for player, watcher in watching do
		local party = Rules.findMemberParty(parties, player.UserId)
		setAttributes(player, party)
		if (party or not hasParties) and next(watcher.hints) then
			table.clear(watcher.hints)
			player:SetAttribute(JOIN_HINTS, "")
		end
	end
end

local function canSeekParty(player: Player): boolean
	return running and watching[player] ~= nil and Rules.findMemberParty(parties, player.UserId) == nil
end

local function isFriendWith(player: Player, memberId: number): boolean
	local watcher = watching[player]
	local member = Players:GetPlayerByUserId(memberId)
	local memberWatcher = if member then watching[member] else nil
	if not watcher or not member or not memberWatcher then
		return false
	end
	local cached = watcher.friendships[memberId]
	if cached and os.clock() < cached.expiresAt then
		return cached.isFriend
	end
	local ok, isFriend = pcall(member.IsFriendsWithAsync, member, player.UserId)
	if not ok or watching[player] ~= watcher or watching[member] ~= memberWatcher then
		return false
	end
	watcher.friendships[memberId] = { isFriend = isFriend, expiresAt = os.clock() + FRIENDSHIP_TTL }
	return isFriend
end

local function hasFriendInParty(player: Player, party: Rules.Party, members: { number }, revision: number?): boolean
	for _, memberId in members do
		local isFriend = isFriendWith(player, memberId)
		if not watching[player] or parties[party.id] ~= party or (revision and revision ~= hintRevision) then
			return false
		end
		if isFriend and table.find(party.members, memberId) then
			return true
		end
	end
	return false
end

local function refreshJoinHints(player: Player, watcher: Watcher)
	if not canSeekParty(player) or next(parties) == nil then
		return
	end
	local revision = hintRevision
	local selected = watcher.pending
	for _, altar in altars do
		if nearPart(player, altar.part) then
			for partyId, party in parties do
				local current = selected[altar]
				if (not current or partyId < current.id) and #party.members < Rules.MAX_PARTY_SIZE
					and nearParty(player, party, altar) then
					local isFriend = hasFriendInParty(player, party, party.members, revision)
					if revision ~= hintRevision or watching[player] ~= watcher then
						return
					end
					if isFriend then
						selected[altar] = party
					end
				end
			end
		end
	end
	for altar, party in selected do
		if not nearParty(player, party, altar) then
			selected[altar] = nil
		end
	end
	local previous = watcher.hints
	local changed = false
	for altar, party in selected do
		if previous[altar] ~= party then
			changed = true
			break
		end
	end
	if not changed then
		for altar in previous do
			if not selected[altar] then
				changed = true
				break
			end
		end
	end
	if not changed then
		return
	end
	local hints: { [string]: string } = {}
	for altar, party in selected do
		hints[tostring(altar.key)] = party.id
	end
	local encoded = if next(hints) then HttpService:JSONEncode(hints) else ""
	player:SetAttribute(JOIN_HINTS, encoded)
	watcher.hints, watcher.pending = selected, previous
end

local function joinParty(player: Player, partyId: string, altar: Altar?)
	local party = parties[partyId]
	if not party or #party.members >= Rules.MAX_PARTY_SIZE or joining[player] or not canSeekParty(player)
		or (altar and not nearParty(player, party, altar)) then
		return
	end
	joining[player] = true
	local isFriend = hasFriendInParty(player, party, table.clone(party.members), nil)
	joining[player] = nil
	-- Friendship yields, so a party can end, fill up, or move before the join commits.
	if parties[partyId] ~= party or not canSeekParty(player) or (altar and not nearParty(player, party, altar)) then
		return
	end
	local userId = player.UserId
	local result = Rules.join(parties, partyId, userId, function(requestedPartyId, requestedUserId)
		return isFriend and requestedPartyId == partyId and requestedUserId == userId
	end)
	if result.ok then
		partyChanged()
	end
end

function Service.CreateAtAltar(player: Player, partyId: string): boolean
	if not validPartyId(partyId) or not nearAltar(player) or parties[partyId]
		or Rules.findMemberParty(parties, player.UserId) then
		return false
	end
	parties[partyId] = assert(Rules.create(partyId, player.UserId, os.clock()).party)
	partyChanged()
	return true
end

local function livingPosition(player: Player): Vector3?
	local character = player.Character
	if character and character:IsDescendantOf(workspace) then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and player:GetAttribute("AsuraDowned") ~= true and root and root:IsA("BasePart") then
			return root.Position
		end
	end
	return nil
end

function Service.SendBellCall(player: Player, call: unknown, position: unknown): boolean
	local remote = bellRemote
	if not running or not watching[player] or not remote
		or not BellCallRules.validate(call, position, if position ~= nil then livingPosition(player) else nil) then
		return false
	end
	local userId = player.UserId
	local now = os.clock()
	local bucket = bellBudgets[userId] or BellCallRules.newBucket(now)
	bellBudgets[userId] = bucket
	if not BellCallRules.take(bucket, now) then
		return false
	end
	local message = { call = call, from = userId, position = position }
	remote:FireClient(player, message)
	local party = Rules.findMemberParty(parties, userId)
	if party then
		for _, memberId in party.members do
			if memberId ~= userId then
				local member = Players:GetPlayerByUserId(memberId)
				if member and watching[member] then
					remote:FireClient(member, message)
				end
			end
		end
	end
	return true
end

local function handle(player: Player, payload: any)
	if not running or not watching[player] or type(payload) ~= "table" or type(payload.action) ~= "string" then
		return
	end
	local action = payload.action
	local fields = FIELDS[action]
	if not fields or not takeBudget(player, os.clock()) then
		return
	end
	local expected = if action == "join" or action == "remove" then 3 else 2
	local count = 0
	for key in payload do
		if not fields[key] then
			return
		end
		count += 1
	end
	if action == "call" then
		Service.SendBellCall(player, payload.call, payload.position)
		return
	end
	if count ~= expected or not validPartyId(payload.partyId) then
		return
	end
	local partyId = payload.partyId
	if action == "create" then
		Service.CreateAtAltar(player, partyId)
	elseif action == "join" then
		if type(payload.altarKey) ~= "number" then
			return
		end
		for _, altar in altars do
			if altar.key == payload.altarKey then
				joinParty(player, partyId, altar)
				return
			end
		end
	elseif action == "leave" and Rules.leave(parties, partyId, player.UserId).ok then
		partyChanged()
	elseif action == "remove" then
		local target = payload.targetUserId
		if type(target) == "number" and target > 0 and target < math.huge and target % 1 == 0
			and Rules.remove(parties, partyId, player.UserId, target).ok then
			partyChanged()
		end
	end
end

local function parseLaunchData(value: string): string?
	if validPartyId(value) then
		return value
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(value)
	end)
	if ok and type(data) == "table" and validPartyId(data.partyId) then
		return data.partyId
	end
	return nil
end

local function addPlayer(player: Player)
	if watching[player] then
		return
	end
	watching[player] = { friendships = {}, hints = {}, pending = {} }
	setAttributes(player, nil)
	player:SetAttribute(JOIN_HINTS, "")
	task.spawn(function()
		for attempt = 1, JOIN_DATA_ATTEMPTS do
			if not canSeekParty(player) then
				return
			end
			local ok, launchData = pcall(function()
				return player:GetJoinData().LaunchData
			end)
			if ok then
				if type(launchData) == "string" and launchData ~= "" then
					local partyId = parseLaunchData(launchData)
					if partyId then
						joinParty(player, partyId, nil)
					end
				end
				return
			end
			if attempt < JOIN_DATA_ATTEMPTS then
				task.wait(1)
			end
		end
	end)
end

local function makePrompt(altar: Altar, action: string, actionText: string, offset: number): ProximityPrompt
	local attachment = Instance.new("Attachment")
	attachment.Name = action .. "Attachment"
	-- Separate Invite and Leave so the camera can choose between them when both are enabled.
	attachment.Position = Vector3.new(offset, 0, 0)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = action
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = ALTAR_RADIUS
	prompt.RequiresLineOfSight = false
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Enabled = false
	prompt:SetAttribute("PartyAltarKey", altar.key)
	CollectionService:AddTag(prompt, InputMap.PartyPromptTag)
	InputMap.applyPrompt(prompt, true)
	prompt.Parent = attachment
	attachment.Parent = altar.part
	return prompt
end

local function addAltar(tagged: Instance)
	local part = altarPart(tagged)
	if not part or altars[tagged] then
		return
	end
	nextAltarKey += 1
	local altar: Altar = { key = nextAltarKey, tagged = tagged, part = part, prompts = {} }
	altar.prompts = {
		makePrompt(altar, "PartyInvite", "Invite", -4),
		makePrompt(altar, "PartyJoin", "Join party", -4),
		makePrompt(altar, "PartyLeave", "Leave party", 4),
	}
	altars[tagged] = altar
	hintRevision += 1
end

local function removeAltar(tagged: Instance)
	local altar = altars[tagged]
	if altar then
		altars[tagged] = nil
		hintRevision += 1
		for _, prompt in altar.prompts do
			local attachment = prompt.Parent
			if attachment then
				attachment:Destroy()
			end
		end
	end
end

function Service.Start(owner: Script)
	assert(not running, "PartyService already started")
	local remote = Shared.Net:FindFirstChild("PartyRemote")
	assert(remote and remote:IsA("RemoteEvent"), "PartyRemote is missing")
	local calls = Shared.Net:FindFirstChild("BellCallRemote")
	assert(calls and calls:IsA("RemoteEvent"), "BellCallRemote is missing")
	if owner.Parent == nil then
		return
	end
	running = true
	bellRemote = calls
	table.insert(connections, CollectionService:GetInstanceAddedSignal(ALTAR_TAG):Connect(addAltar))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(ALTAR_TAG):Connect(removeAltar))
	table.insert(connections, remote.OnServerEvent:Connect(handle))
	table.insert(connections, Players.PlayerAdded:Connect(addPlayer))
	table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
		watching[player] = nil
		budgets[player] = nil
		bellBudgets[player.UserId] = nil
		joining[player] = nil
		refreshing[player] = nil
		for _, watcher in watching do
			watcher.friendships[player.UserId] = nil
		end
		setAttributes(player, nil)
		player:SetAttribute(JOIN_HINTS, "")
		if Rules.findMemberParty(parties, player.UserId) then
			Rules.removeOnDisconnect(parties, player.UserId)
			partyChanged()
		end
	end))
	table.insert(connections, owner.Destroying:Connect(function()
		running = false
		bellRemote = nil
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for tagged in altars do
			removeAltar(tagged)
		end
		table.clear(parties)
		partyChanged()
		table.clear(watching)
		table.clear(budgets)
		table.clear(bellBudgets)
		table.clear(joining)
		table.clear(refreshing)
	end))
	for _, tagged in CollectionService:GetTagged(ALTAR_TAG) do
		addAltar(tagged)
	end
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end
	task.spawn(function()
		while running do
			task.wait(1)
			for player, watcher in watching do
				if next(parties) and not refreshing[player] and canSeekParty(player) then
					refreshing[player] = true
					task.defer(function()
						local ok, err = pcall(refreshJoinHints, player, watcher)
						refreshing[player] = nil
						table.clear(watcher.pending)
						if not ok then
							warn("[Asura] Party join hints failed: " .. tostring(err))
						end
					end)
				end
			end
		end
	end)
end

return Service
