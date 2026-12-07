--!nonstrict
-- Unmapped Studio-only harness: the Azure Wyrm's court on the Storm Crown with TWO real local clients. Evidence type:
-- seeded Studio diagnostic (Shen's flag set in each live session only, restored after; both fighters KO-protected).
-- Both players open the court gate by Interact, as a player does; the fight, Skarn's six moves, his flight and landings
-- are the live game. Checks: both are admitted and sealed in, the fight is sized for two, every move is cued, Skarn's
-- lowest part rests on the court floor whenever he is grounded (within 1.5 studs), no fighter sinks through the floor,
-- and both clients see him at the two-fighter health.
-- Launch (in memory only, never saved): set ReplicatedStorage attribute BossScaleQA_Boss = "AzureWyrm", inject this
-- Script, BossScaleMultiClient.client.luau as a LocalScript and a RemoteEvent "BossScaleQA" in ReplicatedStorage, then
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[WyrmCourt] PASS|FAIL|INFO ..." lines and one "[WyrmCourt RESULT] {json}", also returned through EndTest.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("BossScaleQA", 15)
if not event then return end

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data end
end)

local result = { kind = "Seeded Studio diagnostic: Azure Wyrm court, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[WyrmCourt] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[WyrmCourt] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end
local function report(p)
	reports[p.UserId] = nil
	event:FireClient(p, "Report")
	untilTrue(function() return reports[p.UserId] ~= nil end, 10)
	return reports[p.UserId] or {}
end

local saved, A, B, World, C, origCue = {}, nil, nil, nil, nil, nil
local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 2 end, 900), "two players")
	local S = game:GetService("ServerScriptService").AsurasPath
	C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	World = require(S:FindFirstChild("WorldService", true))
	local Overworld = require(RS.AsurasPath.Shared.Overworld)
	local court = Overworld.Courts.AzureWyrm
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	A, B = list[1], list[2]
	assert(untilTrue(function() return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) and C.GetEntity(B.UserId) end, 300), "client bootstraps")
	check(true, "two real clients booted", { A = A.UserId, B = B.UserId })
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 900)
	info("overworld terrain generation finished", { done = gen })
	assert(untilTrue(function() return C.GetEntity(A.UserId) ~= nil and C.GetEntity(B.UserId) ~= nil
		and World.GetSession(A.UserId) ~= nil and World.GetSession(B.UserId) ~= nil end, 60), "players and sessions after generation")

	-- every boss attack begins with a Telegraph cue that names its move
	local cues = {}
	origCue = C.Cue
	C.Cue = function(kind, source, payload)
		if kind == "Telegraph" or kind == "BossHazard" or kind == "BossTeleport" then
			-- StormVanish shows only as BossTeleport cues (depart, warn, arrive), so its move name comes from those
			local move = payload and payload.move
			if move then cues[move] = (cues[move] or 0) + 1 end
			if kind == "BossTeleport" then cues.BossTeleport = (cues.BossTeleport or 0) + 1 end
		elseif kind == "BossIntro" or kind == "FogGateSealed" then
			cues[kind] = (cues[kind] or 0) + 1
		end
		return origCue(kind, source, payload)
	end

	local function wyrm()
		for _, e in C.Entities() do
			if e.Kind == "Enemy" and e.Model and e.Model:GetAttribute("AsuraEncounter") == "AzureWyrm" and e.Fighter.State ~= "KO" then return e end
		end
		return nil
	end
	-- the landing just outside the gate wall: within its prompt range (GATE_RADIUS 18 + slack 2 from the wall's centre,
	-- 17 studs above the floor), where a climber arrives at the top of the Storm Trail
	local gate = court.Gate
	for i, p in { A, B } do
		local s = World.GetSession(p.UserId)
		saved[p.UserId] = s.Bosses.GrandmasterShen
		s.Bosses.GrandmasterShen = true
		C.GetEntity(p.UserId).Fighter.KOProtected = true
		C.Teleport(p.UserId, CFrame.new(gate.Outside.X + (if i == 1 then -4 else 4), court.Floor + 3, gate.Placement.Z + 12))
	end
	check(untilTrue(function() return wyrm() ~= nil end, 30), "Skarn waits coiled in his court when the climbers reach the gate",
		{ awaiting = wyrm() and wyrm().Model:GetAttribute("AsuraBossAwaiting") })
	task.wait(1)
	local opened = {}
	for _, p in { A, B } do
		local okA, why = C.GetHooks().Interact(p.UserId)
		opened[p.Name] = tostring(okA) .. " " .. tostring(why)
	end
	check(untilTrue(function() return World.IsInBossFight(A.UserId) and World.IsInBossFight(B.UserId) end, 10),
		"both players are admitted through the gate and sealed into the fight", opened)

	local w = wyrm()
	assert(w, "no Wyrm entity")
	local base = 1600
	check(untilTrue(function() return math.abs(w.Fighter.MaxHP - base * 1.2) < 0.5 end, 10), "Skarn is sized for two fighters (1600 x 1.2)",
		{ maxHP = w.Fighter.MaxHP, sizedFor = w.Model:GetAttribute("AsuraSizedFor") })

	-- 80 s of the live fight, both fighters held at full health so neither falls out of it
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { w.Model }
	for _, p in { A, B } do if p.Character then table.insert(skip, p.Character) end end
	params.FilterDescendantsInstances = skip
	local c = court.Arena.Center
	local hit = workspace:Raycast(Vector3.new(c.X, court.Floor + 20, c.Z), Vector3.new(0, -60, 0), params)
	local floorTop = if hit then hit.Position.Y else court.Floor + 1
	info("court floor", { top = floorTop, hit = hit ~= nil })
	local function lowest(model)
		local lo = math.huge
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
				local cf, sz = d.CFrame, d.Size
				for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz2 in { -1, 1 } do
					lo = math.min(lo, (cf * Vector3.new(sx * sz.X / 2, sy * sz.Y / 2, sz2 * sz.Z / 2)).Y)
				end end end
			end
		end
		return lo
	end
	local grounded, groundedOff, airborne, highest, playerLow, worstOff = 0, 0, 0, -math.huge, math.huge, 0
	local standMax, tolerance = 9, 1.5
	local t0 = os.clock()
	while os.clock() - t0 < 80 and World.IsInBossFight(A.UserId) and World.IsInBossFight(B.UserId) do
		for _, p in { A, B } do
			local e = C.GetEntity(p.UserId)
			if e then
				e.Fighter.ActiveHP = e.Fighter.MaxHP
				playerLow = math.min(playerLow, e.Root.Position.Y - floorTop)
			end
		end
		w = wyrm()
		if w then
			-- thresholds follow his scale: at 2.2 a standing root sat under 9 studs (4.1 per unit of scale)
			local s = w.Model:GetScale()
			standMax, tolerance = 4.1 * s, 1.5 * math.max(1, s / 2.2)
			local y = w.Root.Position.Y - floorTop
			highest = math.max(highest, y)
			if y < standMax and w.Model:GetAttribute("AsuraBossAttack") == nil then
				grounded += 1
				local off = lowest(w.Model) - floorTop
				if math.abs(off) > tolerance then
					groundedOff += 1
					if math.abs(off) > math.abs(worstOff) then worstOff = off end
				end
			elseif y >= standMax then
				airborne += 1
			end
		end
		task.wait(0.25)
	end
	info("Wyrm samples", { grounded = grounded, airborne = airborne, highestRootAboveFloor = math.round(highest), seconds = math.round(os.clock() - t0) })
	-- Skarn spends most of a fight aloft (orbits, dives, the vanish), so a few grounded, idle samples are expected
	check(grounded >= 3 and groundedOff == 0, "grounded, Skarn's lowest part rests on the court floor (within the scaled tolerance)",
		{ grounded = grounded, off = groundedOff, worst = worstOff, tolerance = tolerance })
	-- the highest flight is the vanish at 52 studs plus his own standing height
	local ceiling = 52 + standMax + 10
	check(airborne > 10 and highest < ceiling, "his flight laps and dives stay below the vanish height plus his own height",
		{ airborne = airborne, highest = highest, ceiling = ceiling })
	check(playerLow > 1.5, "no fighter sinks through the court floor", { lowestRootAboveFloor = playerLow })
	local moves = { "Orbit", "AzureTail", "WingSweep", "DescendingThunder", "StormVanish", "HeavenlyBreathRun" }
	local missing = {}
	for _, m in moves do if not cues[m] then table.insert(missing, m) end end
	check(#missing == 0, "all six of Skarn's moves are cued in the fight", { missing = missing, cues = cues })

	for _, p in { A, B } do
		local r = report(p)
		check(r.found == true and type(r.maxHealth) == "number" and math.abs(r.maxHealth - base * 1.2) < 0.5,
			"client " .. p.UserId .. " sees Skarn at the two-fighter health", { found = r.found, maxHealth = r.maxHealth, me = r.me })
	end
	AI.DespawnBoss("AzureWyrm")
end, debug.traceback)

pcall(function()
	if C and origCue then C.Cue = origCue end
	for _, p in { A, B } do
		if p and p.Parent and World then
			local s = World.GetSession(p.UserId)
			if s then s.Bosses.GrandmasterShen = saved[p.UserId] end
			event:FireClient(p, "Release")
		end
	end
end)
result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[WyrmCourt] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[WyrmCourt RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
