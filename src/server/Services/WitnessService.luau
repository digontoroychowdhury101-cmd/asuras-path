--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").AsurasPath
local Rules = require(Shared.Shared.WitnessRules)
local Catalog = require(Shared.Shared.NarrativeCatalog)
local AI = require(script.Parent.AIService)
local Actions = require(script.Parent.DialogueActions)
local Characters = require(script.Parent.CharacterService)
local Party = require(script.Parent.PartyService)
local Persistence = require(script.Parent.PersistenceService)
local World = require(script.Parent.WorldService)

local remote = Shared.Net:WaitForChild("DialogueIntent") :: RemoteEvent
local BUSY_RETRIES = 3 -- ProfileStore.Transaction itself waits up to 10 s for a busy profile
type Kind = "Lore" | "Step"

local stepNames: { [string]: string } = {
	accept = "Lady Lin's errand",
	lift = "Iron from the tongueless bell",
	show = "Show the iron to Master Gao",
	close = "Return to Lady Lin",
}
local disconnectShared: (() -> ())? = nil
local removing: RBXScriptConnection? = nil
local seen: { [number]: { [string]: boolean } } = {}
local Service = {}

local function livingPosition(player: Player): Vector3?
	local character = player.Character
	local entity = Characters.GetEntity(player.UserId)
	if not character or not entity or entity.Player ~= player or entity.Model ~= character
		or not character:IsDescendantOf(workspace) or entity.Humanoid.Health <= 0
		or entity.Fighter.State == "KO" or entity.Respawning then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function isLeaving(player: Player): boolean
	local session = World.GetSession(player.UserId)
	return player.Parent ~= Players or (session ~= nil and session.Leaving == true)
end

local function snapshot(player: Player, partyId: string?): Rules.Member
	local userId = player.UserId
	local position = livingPosition(player)
	return {
		userId = userId, position = position, partyId = partyId,
		alive = position ~= nil, inDuel = Characters.IsInDuel(userId),
		leaving = isLeaving(player), hunted = AI.IsHunting(userId),
	}
end

function Service.GetWitnesses(reader: Player): { number }
	local partyId = Party.PartyIdOf(reader.UserId)
	local position = livingPosition(reader)
	if not partyId or not position or isLeaving(reader) then return {} end
	local members: { Rules.Member } = {}
	for _, player in Players:GetPlayers() do
		if Party.PartyIdOf(player.UserId) == partyId and (player == reader or not World.IsInBossFight(player.UserId)) then
			table.insert(members, snapshot(player, partyId))
		end
	end
	return Rules.witnesses(reader.UserId, position, members)
end

local function writeWitness(reader: Player, witness: Player, partyId: string, kind: Kind, id: string, name: string)
	local userId = witness.UserId
	local entries = seen[userId] or {}
	seen[userId] = entries
	local key = kind .. ":" .. id
	if entries[key] then return end
	-- Reserve before the action yields. A refused write can retry on a later shared event.
	entries[key] = true

	local function valid(): boolean
		if seen[userId] ~= entries or isLeaving(reader) or Party.PartyIdOf(reader.UserId) ~= partyId
			or World.IsInBossFight(userId) then
			return false
		end
		local position = livingPosition(reader)
		return position ~= nil and Rules.canWitness(reader.UserId, position, partyId, snapshot(witness, Party.PartyIdOf(userId)))
	end

	local action = if kind == "Lore" then Actions.lore else Actions.quest
	local written = false
	-- Different shares can reach the same profile while its save is still in flight.
	for attempt = 1, BUSY_RETRIES do
		if kind == "Lore" then
			local profile = Persistence.Get(userId)
			if profile and profile.inventory.LoreEntries[id] then return end
		end
		local success, ok, reason = pcall(action, witness, id, valid)
		if success and ok then
			written = true
			break
		end
		if not success or reason ~= "Profile is busy" or attempt == BUSY_RETRIES then break end
		task.wait(0.25)
		if not valid() then break end
	end
	if not written then
		entries[key] = nil
		return
	end
	if seen[userId] ~= entries or isLeaving(witness) then return end

	Actions.refresh(userId)
	remote:FireClient(witness, {
		action = "Result", title = "WITNESSED",
		message = "Witnessed with " .. reader.DisplayName .. ": " .. name,
	})
end

local function share(reader: Player, kind: Kind, id: string)
	local partyId = Party.PartyIdOf(reader.UserId)
	if not partyId then return end
	local lore = if kind == "Lore" then Catalog.Lore[id] else nil
	local name = if kind == "Lore" then (lore and lore.Title) else stepNames[id]
	if not name then return end

	local subscription = disconnectShared
	for _, userId in Service.GetWitnesses(reader) do
		if disconnectShared ~= subscription then return end
		local witness = Players:GetPlayerByUserId(userId)
		if witness then
			pcall(writeWitness, reader, witness, partyId, kind, id, name)
		end
	end
end

function Service.Start()
	if disconnectShared then return end
	removing = Players.PlayerRemoving:Connect(function(player: Player)
		seen[player.UserId] = nil
	end)
	disconnectShared = Actions.OnShared(function(reader: Player, kind: Kind, id: string)
		task.spawn(pcall, share, reader, kind, id)
	end)
end

function Service.Destroy()
	if disconnectShared then disconnectShared(); disconnectShared = nil end
	if removing then removing:Disconnect(); removing = nil end
	table.clear(seen)
end

return table.freeze(Service)
