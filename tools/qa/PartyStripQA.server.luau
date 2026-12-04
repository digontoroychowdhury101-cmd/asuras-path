--!nonstrict
-- Unmapped Studio-only harness for the party strip (src/client/Controllers/PartyStrip.luau) with TWO real local
-- clients. Evidence type: observational Studio diagnostic. It changes no rule and writes no profile data.
-- Studio test players are not friends, so PartyService's join rule cannot form a party between them. This harness
-- writes the three attributes PartyService would write (PartyService.luau setAttributes: PartyId, PartyLeader,
-- PartyMembers) on both players. Everything the client reads after that is real: attribute replication and the
-- WorldState health of the other player's fighter.
-- Launch (in memory only, never saved): inject this Script, PartyStripQA.client.luau as a LocalScript and a
-- RemoteEvent "PartyQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("PartyQA", 15)
if not event then return end

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = reports[p.UserId] or {}; reports[p.UserId][data.round] = data end
end)

local result = { kind = "Observational Studio diagnostic: party strip, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[PartyQA] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[PartyQA] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 2 end, 900), "both players joined")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId > b.UserId end)
	local A, B = list[1], list[2] -- A (the higher id) leads
	local spawnedOk = untilTrue(function()
		return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) ~= nil and C.GetEntity(B.UserId) ~= nil
	end, 300)
	check(spawnedOk, "both players joined, both fighters exist, both clients booted", { A = A.UserId, B = B.UserId })
	assert(spawnedOk, "players did not spawn")

	-- Round 0: no party. Round 1: a party of two, full health. Round 2: B at 30 %. Round 3: B at 0. Round 4: disbanded.
	local function ask(round, seconds)
		for _, p in { A, B } do event:FireClient(p, "Report", round) end
		return untilTrue(function()
			return reports[A.UserId] and reports[A.UserId][round] and reports[B.UserId] and reports[B.UserId][round]
		end, seconds or 20)
	end
	local function party(on)
		for _, p in { A, B } do
			p:SetAttribute("PartyId", if on then "qa-strip" else "")
			p:SetAttribute("PartyLeader", if on then tostring(A.UserId) else "")
			p:SetAttribute("PartyMembers", if on then tostring(A.UserId) .. "," .. tostring(B.UserId) else "")
		end
	end
	local function row(r) return r and r.rows and r.rows[1] end

	party(false)
	task.wait(1)
	assert(ask(0), "round 0 reports")
	for _, p in { A, B } do
		local r = reports[p.UserId][0]
		check(r.found and r.rootVisible == false, "client " .. p.UserId .. " hides the strip with no party", r)
	end

	party(true)
	task.wait(1.5)
	assert(ask(1), "round 1 reports")
	for _, p in { A, B } do
		local r, other = reports[p.UserId][1], if p == A then B else A
		local first = row(r)
		check(r.rootVisible == true and first ~= nil and first.visible and first.name == other.DisplayName,
			"client " .. p.UserId .. " shows one row naming the other player", { row = first, want = other.DisplayName })
		check(r.rows[2] == nil or r.rows[2].visible == false, "client " .. p.UserId .. " shows no second row in a party of two", r.rows[2])
		local wantStatus = if other == A then "leader" else ""
		check(first ~= nil and first.status == wantStatus, "client " .. p.UserId .. " tags the leader only", { status = first and first.status, want = wantStatus })
		check(first ~= nil and first.fill >= 0.95, "client " .. p.UserId .. " shows the other at full health", { fill = first and first.fill })
		info("client " .. p.UserId .. " placement", { strip = r.strip, vitals = r.vitals, layerVisible = r.layerVisible })
	end

	local fb = C.GetEntity(B.UserId).Fighter
	fb.ActiveHP = fb.MaxHP * 0.3
	task.wait(1.5)
	assert(ask(2), "round 2 reports")
	local seenByA = row(reports[A.UserId][2])
	check(seenByA ~= nil and math.abs(seenByA.fill - 0.3) <= 0.06, "client " .. A.UserId .. " sees the other's health fall to 30 %", { fill = seenByA and seenByA.fill })
	check(row(reports[B.UserId][2]) ~= nil and row(reports[B.UserId][2]).fill >= 0.95, "client " .. B.UserId .. " still sees the leader at full health",
		{ fill = row(reports[B.UserId][2]) and row(reports[B.UserId][2]).fill })

	fb.ActiveHP = 0
	task.wait(1.5)
	assert(ask(3), "round 3 reports")
	local fallen = row(reports[A.UserId][3])
	check(fallen ~= nil and fallen.status == "FALLEN" and fallen.fill == 0, "client " .. A.UserId .. " reads FALLEN over an empty trough", fallen)

	party(false)
	task.wait(1)
	assert(ask(4), "round 4 reports")
	for _, p in { A, B } do
		check(reports[p.UserId][4].rootVisible == false, "client " .. p.UserId .. " hides the strip when the party ends", reports[p.UserId][4])
	end
end, debug.traceback)

result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[PartyQA] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[PartyQA RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
