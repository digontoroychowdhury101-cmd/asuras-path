--!nonstrict
-- Bellwood v21 tree, two-player Play check (temporary, in memory only; never saved). Two real local clients via
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). One player stands at the temple's front view while the other holds a
-- far station, then they swap, so each client must stream in and show the whole tree on its own.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("BellwoodQA", 15)
local Characters = require(game:GetService("ServerScriptService").AsurasPath:FindFirstChild("CharacterService", true))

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

local result = { kind = "Bellwood v21 tree two-player Play: two local clients, temple and far station, swapped", rounds = {} }
local ok, err = xpcall(function()
	untilTrue(function() return #Players:GetPlayers() == 2 end, 240, "two players")
	local p = Players:GetPlayers()
	table.sort(p, function(a, b) return a.UserId < b.UserId end)
	untilTrue(function() return p[1].Character and p[2].Character and p[1].Character:FindFirstChild("HumanoidRootPart") and p[2].Character:FindFirstChild("HumanoidRootPart") end, 240, "both characters")
	untilTrue(function() return ready[p[1].UserId] and ready[p[2].UserId] end, 240, "both client harnesses")
	local map
	untilTrue(function() map = workspace:FindFirstChild("Map_Overworld") return map ~= nil and map:GetAttribute("AsuraBlockoutBuilt") == true end, 360, "overworld built")
	local pack = map:FindFirstChild("Landmark_Bellwood", true):FindFirstChild("Bellwood_ColossalTemple")
	local foot = pack:GetPivot() * CFrame.new(0, -394, 0)
	local S = {
		temple = foot * Vector3.new(0, 115, 580),
		nave = Vector3.new(-2520, 940, -5759),
	}
	result.templeStation = tostring(S.temple)
	for _, pr in { { "temple", "nave" }, { "nave", "temple" } } do
		for i = 1, 2 do
			p[i].Character.HumanoidRootPart.Anchored = true
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = true end
			p[i].Character:PivotTo(CFrame.new(S[pr[i]]))
		end
		task.wait(35)
		for i = 1, 2 do
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = false end
		end
		table.clear(reports)
		for i = 1, 2 do event:FireClient(p[i], "Report", pr[i], foot) end
		untilTrue(function() return reports[p[1].UserId] and reports[p[2].UserId] end, 180, "reports " .. pr[1] .. "/" .. pr[2])
		table.insert(result.rounds, { stations = pr, client1 = reports[p[1].UserId], client2 = reports[p[2].UserId] })
	end
	local pass = true
	for _, round in result.rounds do
		for i, report in { round.client1, round.client2 } do
			if round.stations[i] == "temple" and not (report.tree == 665 and report.grip and report.empty == 0) then pass = false end
		end
	end
	result.pass = pass
end, debug.traceback)
if not ok then result.error = err end
local encoded = Http:JSONEncode(result)
print("[BellwoodQA] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
