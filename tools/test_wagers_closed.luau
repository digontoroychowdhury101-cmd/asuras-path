--!nonstrict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")
local Rules = require("../src/shared/ArenaRules")
local Budget = require("../src/infrastructure/IntentProtocol")
local Store = require("../src/server/ProfileStore")
local Schema = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name, ok)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function signal()
	local connection = { Connected = false }
	function connection:Disconnect() self.Connected = false end
	local listener
	return {
		Connect = function(_, fn)
			listener = fn
			connection.Connected = true
			return connection
		end,
		Fire = function(_, ...)
			if connection.Connected then listener(...) end
		end,
	}
end

local saved = {}
local db = { UpdateAsync = function(_, key, update)
	local value = update(Store.Copy(saved[key]))
	if value ~= nil then saved[key] = Store.Copy(value) end
	return Store.Copy(value)
end }
local engine = Store.new(db, Schema, {
	owner = "wagers-test", now = function() return 1000 end, wait = task.wait, attempts = 2, leaseSeconds = 180,
})
local userId = 7
local spectator = { UserId = userId, Parent = true }
local players = { PlayerRemoving = signal() }
function players:GetPlayers() return if spectator.Parent then { spectator } else {} end
function players:GetPlayerByUserId(id) return if spectator.Parent and id == userId then spectator else nil end
local packets = {}
local remote = { OnServerEvent = signal() }
function remote:FireClient(_, packet) table.insert(packets, packet) end

local records = { rejoin = { state = "Active" } }
local ledger = {}
function ledger:Create(id) records[id] = { state = "Active" }; return true end
function ledger:Finish(id, result) records[id] = { state = "Resolved", results = result }; return true end
function ledger:Read(id) return true, records[id] end
local services = {
	Players = players,
	ReplicatedStorage = { AsurasPath = {
		Shared = { ArenaRules = Rules, IntentProtocol = Budget },
		Net = { WaitForChild = function(_, name) assert(name == "WagerIntent"); return remote end },
	} },
}
local openPanel
local siblings = {
	PersistenceService = {
		Get = function(id) return engine:Get(id) end,
		Transaction = function(id, update) return engine:Transaction(id, update) end,
	},
	CharacterService = { GetActor = function() return { Fighter = { State = "Idle" }, Root = {} } end },
	WagerLedger = ledger,
	WagerWorld = {
		near = function() return true end,
		make = function(callback)
			openPanel = callback
			return { Destroy = function() end }, { Disconnect = function() end }
		end,
	},
}
local path = "src/server/Services/WagerService.luau"
local wagers = luau.load(fs.readFile(path), { debugName = path, environment = {
	game = { JobId = "wagers-test", GetService = function(_, name) return assert(services[name]) end },
	script = { Parent = siblings },
	workspace = { GetServerTimeNow = function() return 0 end },
	require = function(module) return module end,
	task = task,
} })()

local function profile() return engine:Get(userId) end
local function seed(match, fighter, amount)
	local balance = profile().qiEssence
	assert(engine:Transaction(userId, function(p)
		p.qiEssence -= amount
		p.arenaWagers[match] = { Fighter = fighter, Amount = amount, State = "Pending" }
	end))
	return balance
end
local function refunded(match, fighter, amount, balance)
	local p = profile()
	local record = p.arenaWagers[match]
	return p.qiEssence == balance and record and record.State == "Settled"
		and record.Fighter == fighter and record.Amount == amount
end
local function closedPanel(packet)
	return packet and packet.action == "Panel" and packet.message == "Wagers are closed."
end

assert(engine:Load(userId))
assert(engine:Transaction(userId, function(p)
	p.qiEssence = 1000
	p.arenaWagers.prior = { Fighter = 9, Amount = 500, State = "Settled" }
end))
local arena = {}
wagers.Start(arena)
wagers.Begin("refused", 8, 9, "Ash", "Jade", 12, "Ring_SanctuaryPromenade")
local bank = profile().qiEssence
remote.OnServerEvent:Fire(spectator, { action = "Wager", match = "refused", fighter = 8, amount = 100 })
check("a valid wager is refused without taking Essence or creating a record", closedPanel(packets[#packets])
	and profile().qiEssence == bank and profile().arenaWagers.refused == nil)

local before = #packets
remote.OnServerEvent:Fire(spectator, { action = "Refresh" })
local panel = packets[#packets]
check("Refresh answers with the closed message", #packets == before + 1 and closedPanel(panel))
check("Refresh still lists the duel with staking closed", panel and panel.matches[1] and panel.matches[1].id == "refused"
	and panel.matches[1].open == false)
openPanel(spectator)
check("opening the balcony panel reports closure", closedPanel(packets[#packets]))

wagers.Begin("ended", 8, 9, "Ash", "Jade", 12, "Ring_SanctuaryPromenade")
bank = seed("ended", 8, 100)
arena.SpectatorResult("ended", 8, false)
task.wait(0)
check("a winning Pending bet refunds exactly its stake at match end", refunded("ended", 8, 100, bank))
local notice = packets[#packets]
check("the settlement packet identifies the full refund", notice and notice.action == "Settlement" and notice.refund == true
	and notice.payout == 100)

bank = seed("rejoin", 9, 250)
seed("missing", 8, 50)
spectator.Parent = false
assert(engine:Release(userId))
spectator.Parent = true
assert(engine:Load(userId))
wagers.Recover(userId)
check("Recover refunds Pending bets with active or missing ledger entries", refunded("rejoin", 9, 250, bank)
	and refunded("missing", 8, 50, bank))
wagers.Recover(userId)
check("repeat recovery preserves the balance and the already Settled record", refunded("prior", 9, 500, bank))

arena.SpectatorResult("refused", nil, true)
task.wait(0)
bank = seed("shutdown", 9, 500)
wagers.Close()
check("shutdown refunds the full stake even with no tracked duel", refunded("shutdown", 9, 500, bank))
assert(engine:Release(userId))
assert(engine:Load(userId))
check("refunds and the original Settled record survive a reload", refunded("ended", 8, 100, bank)
	and refunded("rejoin", 9, 250, bank) and refunded("missing", 8, 50, bank) and refunded("shutdown", 9, 500, bank)
	and refunded("prior", 9, 500, bank))
wagers.Destroy()

print(string.format("wagers closed: %d passed, %d failed", passed, failed))
if failed > 0 then error("closed wagers regression failed") end
