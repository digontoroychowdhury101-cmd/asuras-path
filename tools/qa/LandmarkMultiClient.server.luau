--!nonstrict
-- win-134 two-player Play check (temporary, in memory only; never saved). Two real local clients via
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). The players stand at two different stations at once, then swap,
-- so each station is checked by each client while the other client keeps a far region built.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("LandmarkQA", 15)
local Shared = RS:WaitForChild("AsurasPath"):WaitForChild("Shared")
local BD = require(Shared.BiomeDressing)
local Characters = require(game:GetService("ServerScriptService").AsurasPath:FindFirstChild("CharacterService", true))

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data end
end)

local result = { kind = "win-134 two-player Play: two local clients, server-placed stations, client reports", rounds = {} }
local function untilTrue(fn, seconds, label)
	local deadline = os.clock() + seconds
	repeat if fn() then return end task.wait(0.25) until os.clock() > deadline
	error("Timed out: " .. label)
end

local function mid(key)
	local pts = BD.pathOf(key).Points
	local p = pts[math.ceil(#pts / 2)]
	return Vector3.new(p[1], (p[3] or 300) + 30, p[2])
end

local ok, err = xpcall(function()
	untilTrue(function() return #Players:GetPlayers() == 2 end, 240, "two players")
	local p = Players:GetPlayers()
	table.sort(p, function(a, b) return a.UserId < b.UserId end)
	untilTrue(function() return p[1].Character and p[2].Character and p[1].Character:FindFirstChild("HumanoidRootPart") and p[2].Character:FindFirstChild("HumanoidRootPart") end, 240, "both characters")
	untilTrue(function() return ready[p[1].UserId] and ready[p[2].UserId] end, 240, "both client harnesses")
	-- 22:00 world time (EnvironmentProfiles.hourAt: 14.5 + t / 1800 * 24)
	workspace:SetAttribute("AsuraWorldEpoch", workspace:GetServerTimeNow() - 562.5)

	-- the roar is built with the Amberfall landmark, about two minutes into a two-client start
	local roarAt
	pcall(untilTrue, function()
		for _, d in workspace:GetDescendants() do
			if d:IsA("Sound") and d.Name == "WaterfallRoar" and d.Parent:IsA("BasePart") then roarAt = d.Parent.Position return true end
		end
		return false
	end, 300, "WaterfallRoar")
	local S = {
		chasm = Vector3.new(-7060, 1460, -7640),
		roar = if roarAt then roarAt + Vector3.new(40, 15, 40) else Vector3.new(-6159, 330, -3526),
		sword = Vector3.new(-9160, 200, -3218),
		nave = Vector3.new(-2520, 940, -5759),
		street = mid("G4_FarSide>B1_CaravanDescent"),
		whitepass = mid("S5_WhitePass>M1_WhitePassFoot"),
	}
	local pairsOf = { { "chasm", "roar" }, { "roar", "chasm" }, { "sword", "nave" }, { "nave", "sword" }, { "street", "whitepass" }, { "whitepass", "street" } }
	for _, pr in pairsOf do
		-- The overworld guard returns a body over unwritten ground to an altar; it skips an entity marked Respawning, so the
		-- harness marks both stationed players for the round and the ground is written under them (focus follows the root).
		for i = 1, 2 do
			local hrp = p[i].Character.HumanoidRootPart
			hrp.Anchored = true
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = true end
			p[i].Character:PivotTo(CFrame.new(S[pr[i]]))
		end
		task.wait(32)
		for i = 1, 2 do
			local e = Characters.GetEntity(p[i].UserId)
			if e then e.Respawning = false end
		end
		table.clear(reports)
		for i = 1, 2 do event:FireClient(p[i], "Report", pr[i]) end
		untilTrue(function() return reports[p[1].UserId] and reports[p[2].UserId] end, 60, "reports " .. pr[1] .. "/" .. pr[2])
		-- server side: pieces built within 400 studs of each player
		local built = {}
		for i = 1, 2 do
			local at = p[i].Character.HumanoidRootPart.Position
			local n = 0
			for _, d in workspace:GetDescendants() do
				if d:GetAttribute("BiomePiece") and (d:IsA("Model") or d:IsA("BasePart")) then
					local pos = if d:IsA("Model") then d:GetPivot().Position else d.Position
					if (pos - at).Magnitude < 400 then n += 1 end
				end
			end
			built[i] = n
		end
		table.insert(result.rounds, { stations = pr, client1 = reports[p[1].UserId], client2 = reports[p[2].UserId], serverPiecesNear = built })
	end
	local bell = {}
	for _, d in workspace:GetDescendants() do
		local s = d:GetAttribute("AsuraStoodSeconds")
		if s then table.insert(bell, { name = d.Name, stood = s, carved = d:GetAttribute("AsuraCarvedSeconds") }) end
	end
	result.bellwood = bell
	result.landmarksQueued = workspace:FindFirstChild("Map_Overworld") and workspace.Map_Overworld:GetAttribute("LandmarksQueuedSeconds")
end, debug.traceback)
result.passed = ok
result.error = if ok then nil else err
local encoded = Http:JSONEncode(result)
_G.LandmarkQAResult = encoded
print("[LandmarkQA] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
