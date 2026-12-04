-- P-01. Paste into a temporary server Script in ServerScriptService during solo Studio Play.
-- When Stage is "wager", run the block below in the CLIENT Command Bar. The server
-- ships both requests through the bridge so each reply is captured before the next request.
--[=[
local rs = game:GetService("ReplicatedStorage")
local bridge = rs:WaitForChild("ProbeWagerRelay", 10)
assert(bridge, "Wait for the wager stage")
local wager = rs.AsurasPath.Net.WagerIntent
local awaiting
local replies = wager.OnClientEvent:Connect(function(packet)
	if packet.action == "Settlement" then
		bridge:FireServer("refund", packet)
	elseif packet.action == "Panel" and awaiting then
		local step = awaiting
		awaiting = nil
		bridge:FireServer(step, packet)
	end
end)
local requests = bridge.OnClientEvent:Connect(function(step, intent)
	awaiting = step
	wager:FireServer(intent)
end)
local function disconnect()
	replies:Disconnect()
	requests:Disconnect()
end
local timeout = task.delay(130, disconnect)
bridge.AncestryChanged:Connect(function(_, parent)
	if parent then return end
	if coroutine.status(timeout) == "suspended" then task.cancel(timeout) end
	disconnect()
end)
bridge:FireServer("ready")
]=]

local out = {}
local function log(message)
	table.insert(out, message)
	script:SetAttribute("Log", table.concat(out, "\n"))
end

local function stage(name)
	script:SetAttribute("Stage", name)
	log("STAGE " .. name)
end

local function waitFor(read, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = read()
		if value then return value end
		task.wait(0.1)
	until os.clock() >= deadline
	return nil
end

local function sameProfile(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for key, value in a do
		if key ~= "lastSaveTime" and not sameProfile(value, b[key]) then return false end
	end
	for key in b do
		if key ~= "lastSaveTime" and a[key] == nil then return false end
	end
	return true
end

local player, Persistence, originalGet, originalTransaction, profileBefore, Wagers, matchId
local bridge, relayConnection, restorePlayer
script:SetAttribute("Done", nil)
local ok, problem = pcall(function()
	stage("setup")
	local Players = game:GetService("Players")
	local rs = game:GetService("ReplicatedStorage")
	local services = game:GetService("ServerScriptService").AsurasPath.Services
	assert(game:GetService("RunService"):IsStudio(), "run in Studio Play")
	Persistence = require(services.PersistenceService)
	assert(Persistence.IsMock, "Studio must use in-memory profiles")
	local Store = require(services.ProfileStore)
	local Schema = require(rs.AsurasPath.ProfileSchema)
	local shared = rs.AsurasPath.Shared
	local Overworld = require(shared.Overworld)
	local Rules = require(shared.ArenaRules)
	local World = require(shared.WorldDefinitions)
	local Characters = require(services.CharacterService)
	local WagerWorld = require(services.WagerWorld)
	Wagers = require(services.WagerService)
	assert(Rules.WagersEnabled == false, "ArenaRules.WagersEnabled must be false")
	assert(waitFor(function()
		local map = workspace:FindFirstChild(Overworld.Root)
		return map and map:GetAttribute("AllReadySeconds") ~= nil and workspace:FindFirstChild("SpectatorBalcony")
	end, 180), "overworld or balcony is not ready")
	player = assert(waitFor(function()
		local roster = Players:GetPlayers()
		local first = roster[1]
		return if #roster == 1 and first:GetAttribute("AsuraEssence") ~= nil then first else nil
	end, 45), "run with one ready player")
	local id = player.UserId
	local entity = assert(waitFor(function()
		local e = Characters.GetEntity(id)
		return if e and e.Fighter.State == "Idle" and not e.Duel and not Characters.IsSettling(id) then e else nil
	end, 15), "player must be idle and outside a duel")
	local get, transaction = Persistence.Get, Persistence.Transaction
	assert(not rs:FindFirstChild("ProbeWagerRelay"), "another wager probe is running")

	local ready, expecting, replies = false, nil, {}
	bridge = Instance.new("RemoteEvent")
	bridge.Name = "ProbeWagerRelay"
	relayConnection = bridge.OnServerEvent:Connect(function(sender, step, packet)
		if sender ~= player then return end
		if step == "ready" then
			ready = true
		elseif type(step) == "string" and step == expecting and type(packet) == "table" and replies[step] == nil then
			replies[step] = packet
		end
	end)
	bridge.Parent = rs

	stage("wager")
	log("Run the client Command Bar block at the top of the probe within 120 s.")
	assert(waitFor(function()
		assert(player.Parent and #Players:GetPlayers() == 1, "solo player left or roster changed")
		return ready
	end, 120), "client bridge was not started")
	assert(Characters.GetEntity(id) == entity and entity.Fighter.State == "Idle" and not entity.Duel
		and not Characters.IsSettling(id), "player is no longer ready for the wager")
	profileBefore = assert(get(id), "player profile is unavailable")

	local memory = {}
	local engine = Store.new({ UpdateAsync = function(_, key, update)
		local value = update(Store.Copy(memory[key]))
		if value ~= nil then memory[key] = Store.Copy(value) end
		return Store.Copy(value)
	end }, Schema, { owner = "p_01", now = os.time, wait = task.wait, attempts = 1, leaseSeconds = 180 })
	assert(engine:Load(id))
	assert(engine:Transaction(id, function(profile) profile.qiEssence = 1000 end))
	local bank = engine:Get(id).qiEssence
	local fighterId = if id == 8 then 9 else 8
	local opponentId = if fighterId == 8 and id ~= 9 then 9 else 10
	local stake = 100
	originalGet, originalTransaction = get, transaction
	-- WagerService calls these wrappers rather than reading Persistence.Engine.
	Persistence.Get = function(userId)
		if userId == id then return engine:Get(id) end
		return get(userId)
	end
	Persistence.Transaction = function(userId, update)
		if userId == id then return engine:Transaction(id, update) end
		return transaction(userId, update)
	end

	local root, fighter = entity.Root, entity.Fighter
	local pivot, anchored, protected = entity.Model:GetPivot(), root.Anchored, fighter.KOProtected
	local linear, angular = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	restorePlayer = function()
		fighter.KOProtected = protected
		if root.Parent and entity.Model.Parent then
			entity.Model:PivotTo(pivot)
			root.Anchored = anchored
			root.AssemblyLinearVelocity = linear
			root.AssemblyAngularVelocity = angular
		end
	end
	local c = World.Sanctuary.Promenade
	root.Anchored = true
	fighter.KOProtected = true
	entity.Model:PivotTo(CFrame.new(c.X + 30, c.Y + 16, c.Z))
	assert(WagerWorld.near(root.Position), "player is outside wager range")

	matchId = "ProbeWagersClosed_" .. game:GetService("HttpService"):GenerateGUID(false)
	Wagers.Begin(matchId, fighterId, opponentId, "Ash", "Jade", workspace:GetServerTimeNow() + 160, "Ring_SanctuaryPromenade")

	local function reply(step)
		return assert(waitFor(function()
			assert(player.Parent and #Players:GetPlayers() == 1, "solo player left or roster changed")
			return replies[step]
		end, 5), "no client reply for " .. step)
	end
	local function panel(step, intent)
		expecting = step
		bridge:FireClient(player, step, intent)
		local packet = reply(step)
		assert(packet.action == "Panel" and packet.message == "Wagers are closed.",
			"expected exact closure text, got " .. tostring(packet.message))
		assert(packet.qi == bank, "the panel did not read the test balance")
		return packet
	end

	panel("wager", { action = "Wager", match = matchId, fighter = fighterId, amount = stake })
	local afterWager = engine:Get(id)
	assert(afterWager.qiEssence == bank and afterWager.arenaWagers[matchId] == nil, "refused wager changed the trial profile")
	log("PASS exact refusal, same Qi, no wager record")

	stage("refresh")
	local refreshed = panel("refresh", { action = "Refresh" })
	local listed = false
	for _, match in refreshed.matches do
		if match.id == matchId then listed = match.open == false end
	end
	assert(listed, "refresh must list the trial duel with staking closed")
	log("PASS refresh lists the closed duel with the same message")

	stage("refund")
	assert(engine:Transaction(id, function(profile)
		profile.qiEssence -= stake
		profile.arenaWagers[matchId] = { Fighter = fighterId, Amount = stake, State = "Pending" }
	end))
	assert(engine:Get(id).qiEssence == bank - stake, "test stake was not debited")
	expecting = "refund"
	Wagers.Resolve(matchId, fighterId, false)
	local settled = engine:Get(id)
	local bet = settled.arenaWagers[matchId]
	assert(settled.qiEssence == bank and bet and bet.State == "Settled" and bet.Fighter == fighterId and bet.Amount == stake,
		"Pending stake was not fully refunded and settled")
	matchId = nil
	local notice = reply("refund")
	assert(notice.action == "Settlement" and notice.refund == true and notice.payout == stake, "wrong refund packet")
	log("PASS winning Pending wager returned exactly its stake")
end)

local failures = {}
if not ok then table.insert(failures, tostring(problem)) end
local function cleanup(name, action)
	local restored, err = pcall(action)
	if not restored then table.insert(failures, name .. ": " .. tostring(err)) end
end

stage("restore")
cleanup("player", function() if restorePlayer then restorePlayer() end end)
cleanup("match", function() if matchId then Wagers.Resolve(matchId, nil, true) end end)
cleanup("profile routes", function()
	if originalGet then Persistence.Get, Persistence.Transaction = originalGet, originalTransaction end
end)
cleanup("relay connection", function() if relayConnection then relayConnection:Disconnect() end end)
cleanup("relay", function() if bridge then bridge:Destroy() end end)
cleanup("profile snapshot", function()
	if profileBefore and player.Parent then
		assert(sameProfile(profileBefore, Persistence.Get(player.UserId)), "player profile changed")
	end
end)

stage("done")
local result = if #failures == 0 then "PASS" else "FAIL: " .. table.concat(failures, " | ")
log(result)
script:SetAttribute("Done", result)
