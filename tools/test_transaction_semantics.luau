--!nonstrict
-- ProfileStore.Transaction against a fake DataStore: lost-reply retries, refusals, the busy lock, the byte
-- budget and transactions in sequence.
-- Run from the project root: work/bin/luau/luau tools/test_transaction_semantics.luau
local Store = require("../src/server/ProfileStore")
local Profiles = require("../src/shared/ProfileSchema")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local BUSY = "Profile is busy"
local OVER_BUDGET = "Profile byte budget exceeded; archival required"

local data: { [string]: any } = {}
local fault = { calls = 0, lose = 0, pause = false, errorOnCancel = false }
local backoffs: { number } = {}
local db = { UpdateAsync = function(_self: any, key: string, transform: (any) -> any): any
	fault.calls += 1
	if fault.pause then
		fault.pause = false
		coroutine.yield()
	end
	local updated = transform(Store.Copy(data[key]))
	if updated ~= nil then
		data[key] = Store.Copy(updated)
	elseif fault.errorOnCancel then
		error("Request failed after cancellation")
	end
	if fault.lose > 0 then
		fault.lose -= 1
		error("Reply lost after the write committed")
	end
	return Store.Copy(updated)
end }

local function reset()
	fault.calls, fault.lose, fault.pause, fault.errorOnCancel = 0, 0, false, false
	table.clear(backoffs)
end

-- Attempts and lease as PersistenceService builds the live engine; each backoff is recorded, not slept.
local function player(owner: string, id: number, qi: number, onWait: (() -> ())?): any
	local now = 1000
	local store = Store.new(db, Profiles, {
		owner = owner, now = function() return math.floor(now) end, attempts = 4, leaseSeconds = 180,
		wait = function(seconds: number)
			now += seconds
			table.insert(backoffs, seconds)
			if onWait then onWait() end
		end,
	})
	assert(store:Load(id))
	assert(store:Transaction(id, function(p) p.qiEssence = qi end))
	reset()
	return store
end

local function stored(id: number): any
	return data["Player_" .. id]
end

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not same(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end
	return true
end

-- Deducts first and refuses after, so a refusal must also discard the deduction.
local function debit(amount: number, runs: { n: number }?): (any) -> ()
	return function(p)
		if runs then runs.n += 1 end
		p.qiEssence -= amount
		assert(p.qiEssence >= 0, "Not enough Essence")
	end
end

-- 1. A reply lost after the write committed: the retry finds its own lastOperation and writes nothing new.
for lost = 1, 3 do
	local id = 10 + lost
	local store = player("lost-" .. lost, id, 1000)
	local revision = stored(id).revision
	local runs = { n = 0 }
	fault.lose = lost
	local ok, err = store:Transaction(id, debit(250, runs))
	local label = string.format("%d lost repl%s: ", lost, if lost == 1 then "y" else "ies")
	check(label .. "the retried transaction succeeds", ok and err == nil)
	check(label .. "Qi is debited once", stored(id).profile.qiEssence == 750 and stored(id).profile.souls.essence == 750)
	check(label .. "one revision is written", stored(id).revision == revision + 1)
	check(label .. "the retries skip the transaction function", runs.n == 1 and fault.calls == lost + 1)
	check(label .. "each lost reply costs one backoff", #backoffs == lost)
	check(label .. "the cache holds the single debit", store:Get(id).qiEssence == 750)
end
do
	local store = player("lost-all", 14, 1000)
	local runs = { n = 0 }
	fault.lose = 4
	local ok = store:Transaction(14, debit(250, runs))
	check("every reply lost: the caller is told the transaction failed", not ok)
	check("every reply lost: the debit still landed once", stored(14).profile.qiEssence == 750 and runs.n == 1)
	reset()
	local again = store:Transaction(14, debit(250))
	check("every reply lost: the next transaction builds on the stored balance", again and stored(14).profile.qiEssence == 500
		and store:Get(14).qiEssence == 500)
end

-- 2. A refusal inside the transaction function cancels on the first attempt, whether the service
-- answers a cancelled write with nil or with an error.
for _, errorOnCancel in { false, true } do
	local id = if errorOnCancel then 21 else 20
	local store = player("refusal-" .. id, id, 100)
	local before = Store.Copy(stored(id))
	local cached = store:Get(id)
	local runs = { n = 0 }
	fault.errorOnCancel = errorOnCancel
	local ok, err = store:Transaction(id, debit(250, runs))
	local label = if errorOnCancel then "refusal, cancel answered with an error: " else "refusal: "
	check(label .. "returns the transaction's own message", not ok and err == "Not enough Essence")
	check(label .. "no retry and no backoff", fault.calls == 1 and runs.n == 1 and #backoffs == 0)
	check(label .. "the stored record is unchanged", same(stored(id), before))
	check(label .. "the cache is unchanged", same(store:Get(id), cached))
end

-- 3. Competing transactions wait for the active write, up to the busy deadline.
do
	local waits = 0
	local store = player("nested", 30, 1000, function() waits += 1 end)
	local revision = stored(30).revision
	local nestedOk, nestedErr, nestedWaits, callsDuring
	local ok = store:Transaction(30, function(p)
		local callsBefore = fault.calls
		local waitsBefore = waits
		nestedOk, nestedErr = store:Transaction(30, debit(1))
		nestedWaits = waits - waitsBefore
		callsDuring = callsBefore == 1 and fault.calls == 1
		p.qiEssence -= 10
	end)
	check("a nested transaction is refused as busy at once", nestedOk == false and nestedErr == BUSY and nestedWaits == 0)
	check("the nested transaction never waits", nestedWaits == 0)
	check("the nested call never reached the DataStore", callsDuring and fault.calls == 1)
	check("the outer transaction applies once", ok == true and stored(30).profile.qiEssence == 990
		and stored(30).revision == revision + 1 and store:Get(30).qiEssence == 990)
	check("after the refused nested call the profile is not wedged: a later write applies", store:Transaction(30, debit(1)) == true
		and stored(30).profile.qiEssence == 989)
end
do
	local store = player("in-flight", 31, 1000, coroutine.yield)
	local revision = stored(31).revision
	fault.pause = true
	local first = coroutine.create(function() return store:Transaction(31, debit(100)) end)
	local second = coroutine.create(function()
		return store:Transaction(31, function(p)
			assert(p.qiEssence == 900, "Second write ran before the first")
			p.qiEssence -= 30
		end)
	end)
	assert(coroutine.resume(first))
	check("the first transaction is suspended inside UpdateAsync", coroutine.status(first) == "suspended")
	assert(coroutine.resume(second))
	assert(coroutine.resume(second))
	check("the second transaction checks the lock after each wake", coroutine.status(second) == "suspended" and fault.calls == 1)
	local firstResumed, firstOk = coroutine.resume(first)
	local secondResumed, secondOk = coroutine.resume(second)
	check("both concurrent transactions succeed in order", firstResumed and firstOk and secondResumed and secondOk)
	check("both writes reach the store and cache once", fault.calls == 2 and stored(31).revision == revision + 2
		and stored(31).profile.qiEssence == 870 and store:Get(31).qiEssence == 870)
end
do
	local store = player("timeout", 32, 1000)
	fault.pause = true
	local first = coroutine.create(function() return store:Transaction(32, debit(100)) end)
	assert(coroutine.resume(first))
	local released, releaseErr = store:Release(32)
	check("release still reports busy immediately for the unload retry loop", not released and releaseErr == BUSY and #backoffs == 0)
	local ok, err = store:Transaction(32, debit(30))
	check("the waiting transaction returns the exact busy error at its deadline",
		not ok and err == BUSY and #backoffs * 0.05 >= 10 and #backoffs * 0.05 < 10.1)
	check("the timed-out transaction never reached the DataStore", fault.calls == 1)
	local resumed, firstOk = coroutine.resume(first)
	check("the in-flight transaction still applies once", resumed and firstOk and stored(32).profile.qiEssence == 900)
	check("a later transaction can acquire the lock", store:Transaction(32, debit(30)) and stored(32).profile.qiEssence == 870)
end

-- 4. The byte budget. Receipt ids of 200 characters, the longest the ledger accepts, grow the record fast.
do
	local store = player("budget", 40, 1000)
	local function receipts(first: number, last: number): (any) -> ()
		return function(p)
			for n = first, last do
				p.receipts[string.rep("r", 192) .. string.format("%08d", n)] = 1
			end
		end
	end
	local fits = store:Transaction(40, receipts(1, 2000))
	local count = 0
	for _ in stored(40).profile.receipts do count += 1 end
	check("a large record inside the budget is written", fits and count == 2000)
	reset()
	local before = Store.Copy(stored(40))
	local cached = store:Get(40)
	local ok, err = store:Transaction(40, receipts(2001, 3000))
	-- A record over the budget fails the same way on every attempt, so it is refused at once, without backoff.
	check("a record pushed over the budget is refused with the store's message", not ok and err == OVER_BUDGET)
	check("an over-budget record is refused without retrying", #backoffs == 0)
	check("the over-budget record is never written", same(stored(40), before))
	check("the cache keeps the last written record", same(store:Get(40), cached))
	-- A change the schema rejects is refused the same way, with the schema's reason.
	reset()
	local invalidOk, invalidErr = store:Transaction(40, function(p) p.elo = -1 end)
	check("a record the schema rejects is refused with its reason and no backoff",
		not invalidOk and invalidErr == "Invalid elo rating" and #backoffs == 0)
	check("the rejected record is never written", same(stored(40), before))
end

-- 5. Transactions in sequence each apply once: every call carries its own operation id, so the
-- lost-reply guard never mistakes the next transaction for a retry of the last.
do
	local store = player("sequence", 50, 1000)
	local revision = stored(50).revision
	local first, second = { n = 0 }, { n = 0 }
	local ok1 = store:Transaction(50, debit(100, first))
	local op1 = stored(50).lastOperation
	local ok2 = store:Transaction(50, debit(40, second))
	local op2 = stored(50).lastOperation
	check("two transactions in sequence both succeed", ok1 and ok2)
	check("each transaction function runs once", first.n == 1 and second.n == 1)
	check("both debits land exactly once", stored(50).profile.qiEssence == 860 and store:Get(50).qiEssence == 860)
	check("each transaction writes one revision", stored(50).revision == revision + 2)
	check("each transaction carries its own operation id", type(op1) == "string" and type(op2) == "string" and op1 ~= op2)
end
do
	local store = player("sequence-retry", 51, 1000)
	fault.lose = 1
	local ok1 = store:Transaction(51, debit(100))
	local ok2 = store:Transaction(51, debit(40))
	check("the transaction after a retried one still applies", ok1 and ok2 and stored(51).profile.qiEssence == 860)
end

do
	local store = player("miniboss", 60, 1000)
	local before = stored(60)
	local elixirs = before.profile.souls.inventory.elixirs
	fault.lose = 1
	local ok, err, claimed = store:RecordMinibossDefeat(60, "TestWarden", 100, true)
	local after = stored(60)
	local souls = after.profile.souls
	check("a miniboss reward survives a lost reply in a single revision", ok and err == nil and claimed
		and fault.calls == 2 and after.revision == before.revision + 1)
	check("that revision holds the flag, Essence, and gourd charge", souls.world.minibosses.TestWarden
		and souls.essence == 1100 and souls.inventory.elixirs.max == elixirs.max + 1
		and souls.inventory.elixirs.charges == elixirs.charges + 1)
end

do
	local id, discovery = 61, "BowlMemoryRen"
	local store = player("paid-discovery", id, 1000)
	local revision = stored(id).revision
	fault.lose = 1
	local ok, err, recorded = store:RecordDiscovery(id, discovery, 60)
	local saved = stored(id)
	check("a paid discovery survives a lost reply in one revision", ok and err == nil and recorded
		and fault.calls == 2 and saved.revision == revision + 1)
	check("the discovery set and both Essence views land together", saved.profile.souls.world.discoveries[discovery]
		and saved.profile.souls.essence == 1060 and saved.profile.qiEssence == 1060
		and saved.profile.inventory.LoreEntries[discovery] == nil)
	local repeatOk, _, repeated = store:RecordDiscovery(id, discovery, 60)
	check("the persisted discovery prevents another award", repeatOk and not repeated and store:Souls(id).essence == 1060)
end
do
	local id, discovery = 62, "BowlMemoryYun"
	local store = player("discovery-at-essence-limit", id, 9007199254740991 - 30)
	local before = stored(id)
	local ok, _, recorded = store:RecordDiscovery(id, discovery, 60)
	check("a bowl remains unread if the full reward would exceed the balance limit", not ok and not recorded
		and stored(id) == before and not store:Souls(id).world.discoveries[discovery])
end

print(string.format("transaction semantics: %d passed, %d failed", passed, failed))
if failed > 0 then error("transaction semantics failed") end
