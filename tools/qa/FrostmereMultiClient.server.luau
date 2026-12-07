--!nonstrict
-- win-134 Frostmere two-player Play check (temporary, in memory only; never saved). Two real local clients via
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). The players hold the Ice Dragon lake and the Ruined Observatory
-- at once, then swap, so each client reads both sites while the other client keeps the far site built.
-- Inject this as a Script, FrostmereMultiClient.client.luau as a LocalScript and a RemoteEvent "FrostmereQA" in
-- ReplicatedStorage; remove all three before PreSaveAssetCheck.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("FrostmereQA", 15)
local Characters = require(game:GetService("ServerScriptService").AsurasPath:FindFirstChild("CharacterService", true))

local HOLD = 60 -- single client: both sites finished building inside 60 s
local FIRST_HOLD = 150 -- a cold two-client start: after 60 s the first round had 2 of 11 dragon and 9 of 25 observatory pieces
local S = {
	dragon = Vector3.new(-4213, 575, -5540), -- above the skull's snout on the FrozenLake pad (Y 540)
	observatory = Vector3.new(-4230, 735, -7410), -- the ring centre on the FrostObservatory pad (Y 707)
}
local ROUNDS = { { "dragon", "observatory" }, { "observatory", "dragon" } }

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data end
end)

local function untilTrue(fn, seconds, label)
	local deadline = os.clock() + seconds
	repeat if fn() then return end task.wait(0.25) until os.clock() > deadline
	error("Timed out: " .. label)
end

local result = { kind = "win-134 Frostmere two-player Play: two local clients, server-held stations, client reports", hold = HOLD, rounds = {} }
local ok, err = xpcall(function()
	untilTrue(function() return #Players:GetPlayers() == 2 end, 240, "two players")
	local p = Players:GetPlayers()
	table.sort(p, function(a, b) return a.UserId < b.UserId end)
	untilTrue(function() return p[1].Character and p[2].Character and p[1].Character:FindFirstChild("HumanoidRootPart") and p[2].Character:FindFirstChild("HumanoidRootPart") end, 240, "both characters")
	untilTrue(function() return ready[p[1].UserId] and ready[p[2].UserId] end, 240, "both client harnesses")
	for _, pr in ROUNDS do
		-- The overworld guard returns a body over unwritten ground to an altar; it skips an entity marked Respawning.
		for i = 1, 2 do
			p[i].Character.HumanoidRootPart.Anchored = true
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = true end
			p[i].Character:PivotTo(CFrame.new(S[pr[i]]))
		end
		task.wait(if pr == ROUNDS[1] then FIRST_HOLD else HOLD)
		for i = 1, 2 do
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = false end
		end
		table.clear(reports)
		for i = 1, 2 do event:FireClient(p[i], "Report", pr[i]) end
		untilTrue(function() return reports[p[1].UserId] and reports[p[2].UserId] end, 60, "reports " .. pr[1] .. "/" .. pr[2])
		table.insert(result.rounds, { stations = pr, client1 = reports[p[1].UserId], client2 = reports[p[2].UserId] })
	end
	-- Pass: on every report the client sees the whole site, every MeshPart with its SurfaceAppearance.
	local want = { dragon = 11, observatory = 25 }
	local fails = {}
	for _, round in result.rounds do
		for _, rep in { round.client1, round.client2 } do
			local d = rep.data or {}
			if not rep.ok or d.models ~= want[rep.station] or d.meshParts == 0 or d.surfaceAppearances ~= d.meshParts then
				table.insert(fails, rep.station .. " " .. Http:JSONEncode(d))
			end
		end
	end
	result.fails = fails
	result.verdict = if #fails == 0 then "PASS" else "FAIL"
end, debug.traceback)
result.passed = ok
result.error = if ok then nil else err
local encoded = Http:JSONEncode(result)
_G.FrostmereQAResult = encoded
print("[FrostmereQA] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
