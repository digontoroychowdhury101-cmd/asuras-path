--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local IntentProtocol = require("../src/infrastructure/IntentProtocol")
local PartyRules = require("../src/shared/PartyRules")

local A, B, C, D = 1001, 1002, 1003, 1004
local partyId = "01234567-89ab-cdef-0123-456789abcdef"
local Vector3, Instance = roblox.Vector3, roblox.Instance
local BellCallRules = luau.load(fs.readFile("src/shared/BellCallRules.luau"))()
local InputMap = luau.load(fs.readFile("src/shared/InputMap.luau"), { environment = { Enum = roblox.Enum } })()
local source = fs.readFile("src/server/Services/PartyService.luau")

local passed, failed = 0, 0
local function check(name: string, condition: boolean)
	if condition then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function signal(): any
	local event = {}
	function event:Connect(listener)
		self.fire = listener
		return { Disconnect = function() self.fire = nil end }
	end
	return event
end

local function fixture(): any
	local world = Instance.new("Folder")
	local altar = Instance.new("Part", world)
	altar.Position = Vector3.new(0, 0, 0)
	local request = { IsA = function(_, class) return class == "RemoteEvent" end, OnServerEvent = signal() }
	local sent = {}
	local bell = {
		IsA = request.IsA,
		FireClient = function(_, recipient, message) table.insert(sent, { recipient = recipient, message = message }) end,
	}
	local remotes = { PartyRemote = request, BellCallRemote = bell }
	local now = 100
	local rosterWrites = 0
	local function player(userId: number): any
		local character = Instance.new("Model", world)
		local root = Instance.new("Part", character)
		root.Name, root.Position = "HumanoidRootPart", Vector3.new(0, 0, 0)
		local humanoid = Instance.new("Humanoid", character)
		humanoid.Health = 100
		local attributes = {}
		return {
			UserId = userId, Character = character,
			GetJoinData = function() return {} end,
			IsFriendsWithAsync = function() return true end,
			SetAttribute = function(_, name, value)
				if name == "PartyMembers" then
					rosterWrites += 1
				end
				attributes[name] = value
			end,
			GetAttribute = function(_, name) return attributes[name] end,
		}
	end
	local a, b, c, d = player(A), player(B), player(C), player(D)
	local byId = { [A] = a, [B] = b, [C] = c, [D] = d }
	local players = {
		PlayerAdded = signal(), PlayerRemoving = signal(),
		GetPlayers = function() return { a, b, c, d } end,
		GetPlayerByUserId = function(_, userId) return byId[userId] end,
	}
	local services = {
		Players = players, HttpService = {},
		CollectionService = {
			GetTagged = function() return { altar } end,
			HasTag = function(_, instance, tag) return instance == altar and tag == "AsuraAltar" end,
			AddTag = function() end,
			GetInstanceAddedSignal = function() return signal() end,
			GetInstanceRemovedSignal = function() return signal() end,
		},
		ReplicatedStorage = { AsurasPath = {
			Net = { FindFirstChild = function(_, name) return remotes[name] end },
			Shared = { BellCallRules = BellCallRules, IntentProtocol = IntentProtocol, InputMap = InputMap, PartyRules = PartyRules },
		} },
	}
	local service = luau.load(source, { environment = {
		game = { GetService = function(_, name) return services[name] end },
		require = function(module) return module end,
		os = { clock = function() return now end }, task = task,
		workspace = world, Instance = Instance, Enum = roblox.Enum, Vector3 = Vector3,
	} })()
	local destroying = signal()
	service.Start({ Parent = true, Destroying = destroying })
	local altarKey = assert(altar:FindFirstChild("PartyJoin", true)):GetAttribute("PartyAltarKey")
	return {
		service = service, a = a, b = b, c = c, d = d, sent = sent,
		setTime = function(value) now = value end,
		rosterWrites = function() return rosterWrites end,
		request = function(caller, payload) request.OnServerEvent.fire(caller, payload) end,
		formParty = function()
			assert(service.CreateAtAltar(a, partyId), "create fixture party")
			for _, member in { b, c } do
				request.OnServerEvent.fire(member, { action = "join", partyId = partyId, altarKey = altarKey })
				assert(member:GetAttribute("PartyId") == partyId, "join fixture party")
			end
		end,
		rejoin = function(leaving)
			players.PlayerRemoving.fire(leaving)
			local returning = player(leaving.UserId)
			byId[leaving.UserId] = returning
			players.PlayerAdded.fire(returning)
			return returning
		end,
		destroy = function() destroying.fire() end,
	}
end

local function reaches(f: any, recipients: { any }, call: string, caller: any, position: any?): boolean
	if #f.sent ~= #recipients then
		return false
	end
	local expected = table.clone(recipients)
	for _, delivery in f.sent do
		local index = table.find(expected, delivery.recipient)
		if not index or delivery.message.call ~= call or delivery.message.from ~= caller.UserId
			or delivery.message.position ~= position then
			return false
		end
		table.remove(expected, index)
	end
	return true
end

local fanout = fixture()
fanout.formParty()
check("SendBellCall reaches the caller and every party member once, without the stranger",
	fanout.service.SendBellCall(fanout.b, "Danger", nil) and reaches(fanout, { fanout.a, fanout.b, fanout.c }, "Danger", fanout.b))
table.clear(fanout.sent)
local edge = Vector3.new(36, 48, 0)
fanout.request(fanout.a, { action = "call", call = "LookHere", position = edge })
check("call request sends an in-range ping to exactly the caller and party", reaches(fanout, { fanout.a, fanout.b, fanout.c }, "LookHere", fanout.a, edge))
table.clear(fanout.sent)
fanout.request(fanout.d, { action = "call", call = "Rest" })
check("solo caller hears only their own bell", reaches(fanout, { fanout.d }, "Rest", fanout.d))
fanout.destroy()

local budget = fixture()
for index = 1, 3 do
	budget.request(budget.a, { action = "call", call = "Rest" })
	check("bell bucket allows burst call " .. index, #budget.sent == index)
end
budget.request(budget.a, { action = "call", call = "Rest" })
check("bell bucket blocks the fourth immediate call", #budget.sent == 3)
budget.request(budget.b, { action = "call", call = "Rest" })
check("a second caller has a separate bucket", #budget.sent == 4 and budget.sent[4].recipient == budget.b)
budget.setTime(101.99)
budget.request(budget.a, { action = "call", call = "Rest" })
check("bell bucket stays empty before two seconds", #budget.sent == 4)
budget.setTime(102)
budget.request(budget.a, { action = "call", call = "Rest" })
check("bell bucket refills a call at two seconds", #budget.sent == 5 and budget.sent[5].recipient == budget.a)
budget.request(budget.a, { action = "call", call = "Rest" })
check("bell bucket refills exactly one call in two seconds", #budget.sent == 5)
local returning = budget.rejoin(budget.a)
budget.request(returning, { action = "call", call = "Rest" })
check("player leave clears the exhausted bell bucket for the same user ID", #budget.sent == 6 and budget.sent[6].recipient == returning)
budget.destroy()

local calls = fixture()
for index, case in {
	{ "extra keys", { action = "call", call = "Rest", partyId = partyId } },
	{ "non-string call", { action = "call", call = 7 } },
	{ "missing call", { action = "call" } },
	{ "unknown call", { action = "call", call = "Help" } },
	{ "wrong position type", { action = "call", call = "LookHere", position = { X = 0, Y = 0, Z = 0 } } },
	{ "missing LookHere position", { action = "call", call = "LookHere" } },
	{ "NaN position", { action = "call", call = "LookHere", position = Vector3.new(0 / 0, 0, 0) } },
	{ "infinite position", { action = "call", call = "LookHere", position = Vector3.new(0, math.huge, 0) } },
	{ "negative infinite position", { action = "call", call = "LookHere", position = Vector3.new(0, 0, -math.huge) } },
	{ "position beyond 60 studs", { action = "call", call = "LookHere", position = Vector3.new(0, 0, 60.01) } },
	{ "position on a non-LookHere call", { action = "call", call = "Danger", position = edge } },
} do
	calls.setTime(100 + index * 10)
	table.clear(calls.sent)
	calls.request(calls.a, case[2])
	check("call handler rejects " .. case[1], #calls.sent == 0)
	calls.request(calls.a, { action = "call", call = "Rest" })
	check("valid call follows the " .. case[1] .. " rejection", reaches(calls, { calls.a }, "Rest", calls.a))
end
calls.destroy()

local general = fixture()
general.formParty()
for _, payload in {
	{ action = "call", call = "Rest", extra = true }, { action = "call", call = "Help" },
	{ action = "call", call = false }, { action = "call", call = "LookHere", position = Vector3.new(0, 0, 61) },
} do
	general.request(general.a, payload)
end
check("invalid call requests send no bells", #general.sent == 0)
local removal = { action = "remove", partyId = partyId, targetUserId = B }
general.request(general.a, removal)
check("invalid calls exhaust the same general budget used by remove", general.b:GetAttribute("PartyId") == partyId)
general.setTime(100.5)
general.request(general.a, removal)
check("remove succeeds once the general budget refills", general.b:GetAttribute("PartyId") == "")
general.destroy()

for _, case in {
	{ "non-leader", "b", { action = "remove", partyId = partyId, targetUserId = C } },
	{ "non-member caller", "d", { action = "remove", partyId = partyId, targetUserId = C } },
	{ "non-member target", "a", { action = "remove", partyId = partyId, targetUserId = D } },
	{ "self removal", "a", { action = "remove", partyId = partyId, targetUserId = A } },
	{ "missing target field", "a", { action = "remove", partyId = partyId } },
	{ "extra field", "a", { action = "remove", partyId = partyId, targetUserId = B, extra = true } },
	{ "non-numeric target", "a", { action = "remove", partyId = partyId, targetUserId = tostring(B) } },
} do
	local rejected = fixture()
	rejected.formParty()
	local writes = rejected.rosterWrites()
	rejected.request(rejected[case[2]], case[3])
	check("remove handler rejects " .. case[1] .. " without changing the roster", rejected.rosterWrites() == writes
		and rejected.a:GetAttribute("PartyMembers") == "1001,1002,1003" and rejected.d:GetAttribute("PartyId") == "")
	rejected.destroy()
end

local remove = fixture()
remove.formParty()
remove.request(remove.a, removal)
check("valid remove keeps the other two players in the party", remove.a:GetAttribute("PartyId") == partyId
	and remove.a:GetAttribute("PartyMembers") == "1001,1003" and remove.b:GetAttribute("PartyId") == ""
	and remove.c:GetAttribute("PartyMembers") == "1001,1003")
remove.request(remove.a, { action = "remove", partyId = partyId, targetUserId = C })
check("removing from a two-person party clears both players' party state", remove.a:GetAttribute("PartyId") == ""
	and remove.a:GetAttribute("PartyLeader") == "" and remove.a:GetAttribute("PartyMembers") == ""
	and remove.c:GetAttribute("PartyId") == "")
check("the ended party ID can be created again", remove.service.CreateAtAltar(remove.a, partyId))
remove.destroy()

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	process.exit(1)
end
