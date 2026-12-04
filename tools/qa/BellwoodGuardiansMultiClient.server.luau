--!nonstrict
-- Bellwood guardians and footings, Play check (temporary, in memory only; never saved). Run with one player (Play) or two
-- (StudioTestService:ExecuteMultiplayerTestAsync(2, {})). Stations are in the temple pack's foot frame (as the v21 tree
-- check): front, 220 studs before the guardians (LandmarkLayout Z about 200), and rear, about 170 behind the rear
-- footings (Z -312 to -354). With two players they hold opposite stations and then swap; with one, front then rear.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("GuardianQA", 15)
local Characters = require(game:GetService("ServerScriptService").AsurasPath:FindFirstChild("CharacterService", true))
local HOLD = 40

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

local result = { kind = "Bellwood guardians and footings Play", rounds = {} }
local ok, err = xpcall(function()
	local hasArgs, args = pcall(function() return STS:GetTestArgs() end)
	local want = if hasArgs and args ~= nil then 2 else 1 -- plain Play has no test arguments
	untilTrue(function() return #Players:GetPlayers() >= want end, 240, "players")
	local p = Players:GetPlayers()
	table.sort(p, function(a, b) return a.UserId < b.UserId end)
	untilTrue(function()
		for _, pl in p do if not (pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") and ready[pl.UserId]) then return false end end
		return true
	end, 240, "characters and client harnesses")
	-- With two clients the background blockout (AsuraBlockoutBuilt) can take over six minutes, so wait for the pack itself.
	local map, pack
	untilTrue(function()
		map = workspace:FindFirstChild("Map_Overworld")
		local landmark = map and map:FindFirstChild("Landmark_Bellwood", true)
		pack = landmark and landmark:FindFirstChild("Bellwood_ColossalTemple")
		return pack ~= nil
	end, 900, "Bellwood temple pack")
	result.blockoutBuilt = map:GetAttribute("AsuraBlockoutBuilt") == true
	result.bellwoodStoodAt = workspace.DistributedGameTime
	local foot = pack:GetPivot() * CFrame.new(0, -394, 0)
	local S = { front = foot * Vector3.new(0, 115, 420), rear = foot * Vector3.new(0, 150, -520) }
	local plan = if #p == 2 then { { "front", "rear" }, { "rear", "front" } } else { { "front" }, { "rear" } }
	for _, pr in plan do
		for i, pl in p do
			pl.Character.HumanoidRootPart.Anchored = true
			local e = Characters.GetEntity(pl.UserId)
			if e then e.Respawning = true end
			pl.Character:PivotTo(CFrame.new(S[pr[i]]))
		end
		task.wait(HOLD)
		for _, pl in p do
			local e = Characters.GetEntity(pl.UserId)
			if e then e.Respawning = false end
		end
		table.clear(reports)
		for i, pl in p do event:FireClient(pl, "Report", pr[i]) end
		untilTrue(function()
			for _, pl in p do if not reports[pl.UserId] then return false end end
			return true
		end, 60, "reports")
		local row = { stations = pr }
		for i, pl in p do row["client" .. i] = reports[pl.UserId] end
		table.insert(result.rounds, row)
	end
end, debug.traceback)
result.passed = ok
result.error = if ok then nil else err
local encoded = Http:JSONEncode(result)
_G.GuardianQAResult = encoded
print("[GuardianQA] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
