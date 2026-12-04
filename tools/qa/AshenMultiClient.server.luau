--!nonstrict
-- win-134 Ashen climb two-player Play check (temporary, in memory only; never saved). Two real local clients via
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). The players hold two Ashen stations at once, then swap, and the
-- chasm is visited twice by each client, so both clients read the chasm pieces, anchors and rocks, both Ashen Stair crows
-- and Deng's bowl in one run. Modelled on LandmarkMultiClient (the v229 run, where client 1 reached the chasm first).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("AshenQA", 15)
local Characters = require(game:GetService("ServerScriptService").AsurasPath:FindFirstChild("CharacterService", true))

local HOLD = 90 -- v229: the chasm's 35 pieces take about 50 s to plan and build once a player is near
local S = {
	chasm = Vector3.new(-7060, 1460, -7640),
	rope = Vector3.new(-7850.2, 880, -6157.4), -- CrowRopeStair, on the Rock Steps road
	roll = Vector3.new(-7915.7, 405, -4688.2), -- CrowRollStair, at the Stair's foot
	deng = Vector3.new(-7551.2, 1017, -6562.6), -- BowlMemoryDeng, on the stair road
}
-- Run 1 (chasm both ways): the first six rounds. Run 2 (crows and bowl, after the region is ready): WAIT_READY.
local WAIT_READY = true
local ROUNDS = if WAIT_READY
	then { { "rope", "deng" }, { "deng", "rope" }, { "roll", "chasm" }, { "chasm", "roll" } }
	else { { "chasm", "roll" }, { "roll", "chasm" }, { "rope", "deng" }, { "deng", "rope" }, { "chasm", "deng" }, { "rope", "chasm" } }
if WAIT_READY then HOLD = 45 end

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

local result = { kind = "win-134 Ashen climb two-player Play: two local clients, server-held stations, client reports", hold = HOLD, rounds = {} }
local ok, err = xpcall(function()
	untilTrue(function() return #Players:GetPlayers() == 2 end, 240, "two players")
	local p = Players:GetPlayers()
	table.sort(p, function(a, b) return a.UserId < b.UserId end)
	untilTrue(function() return p[1].Character and p[2].Character and p[1].Character:FindFirstChild("HumanoidRootPart") and p[2].Character:FindFirstChild("HumanoidRootPart") end, 240, "both characters")
	untilTrue(function() return ready[p[1].UserId] and ready[p[2].UserId] end, 240, "both client harnesses")
	-- Run 2: the crows and Deng's bowl rise only once RegionReadySeconds_MountainAscent is set (run 1 saw it about 9.5 min
	-- in), so with ASHEN_WAIT_READY the first round holds both players in the region until it is.
	local map = workspace:WaitForChild("Map_Overworld", 120)
	for r, pr in ROUNDS do
		-- The overworld guard returns a body over unwritten ground to an altar; it skips an entity marked Respawning.
		for i = 1, 2 do
			p[i].Character.HumanoidRootPart.Anchored = true
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = true end
			p[i].Character:PivotTo(CFrame.new(S[pr[i]]))
		end
		if r == 1 and WAIT_READY then
			local t0 = os.clock()
			pcall(untilTrue, function()
				return map:GetAttribute("RegionReadySeconds_MountainAscent") ~= nil or map:GetAttribute("AllReadySeconds") ~= nil
			end, 900, "MountainAscent ready")
			result.readyWaited = os.clock() - t0
			result.mountainReadySeconds = map:GetAttribute("RegionReadySeconds_MountainAscent")
		end
		task.wait(HOLD)
		for i = 1, 2 do
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = false end
		end
		table.clear(reports)
		for i = 1, 2 do event:FireClient(p[i], "Report", pr[i]) end
		untilTrue(function() return reports[p[1].UserId] and reports[p[2].UserId] end, 60, "reports " .. pr[1] .. "/" .. pr[2])
		local built = {}
		for i = 1, 2 do
			local at, n = p[i].Character.HumanoidRootPart.Position, 0
			for _, d in workspace:GetDescendants() do
				if d:GetAttribute("BiomePiece") and (d:IsA("Model") or d:IsA("BasePart")) then
					local pos = if d:IsA("Model") then d:GetPivot().Position else d.Position
					if (pos - at).Magnitude < 500 then n += 1 end
				end
			end
			built[i] = n
		end
		table.insert(result.rounds, { stations = pr, client1 = reports[p[1].UserId], client2 = reports[p[2].UserId], serverPiecesNear = built })
	end
end, debug.traceback)
result.passed = ok
result.error = if ok then nil else err
local encoded = Http:JSONEncode(result)
_G.AshenQAResult = encoded
print("[AshenQA] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
