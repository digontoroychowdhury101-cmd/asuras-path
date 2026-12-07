--!nonstrict
-- Unmapped Studio-only harness: the Slumbering Titan's planted-foot gait (CreatureBones.Gaits, BossBones) seen by TWO
-- real local clients. Evidence type: seeded Studio diagnostic. The Titan sleeps until woken, so the AI never walks him;
-- this script drives Humanoid:Move along his facing (WalkSpeed 12), out and back, while both clients sample his toes.
-- Rule under test (creator, 5 Dec 2026): feet planted in a pose must not slide or sink.
-- Launch (in memory only, never saved): inject this Script, TitanGaitMultiClient.client.luau as a LocalScript and a
-- RemoteEvent "TitanGaitQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[TitanGait] PASS|FAIL|INFO ..." lines and one "[TitanGait RESULT] {json}", also returned through EndTest.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("TitanGaitQA", 15)
if not event then return end

local SLIP_MAX, SINK_MIN, FRAMES_MIN = 0.10, -0.1, 30 -- median slip share, 5th-percentile clearance (studs), walking frames
local ready, reports, fps = {}, {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data
	elseif op == "Fps" then fps[p.UserId] = data end
end)

local result = { kind = "Seeded Studio diagnostic: Titan planted-foot gait, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[TitanGait] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[TitanGait] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end
local function vec(v) return { math.round(v.X), math.round(v.Y), math.round(v.Z) } end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 2 end, 900), "two players")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	local A, B = list[1], list[2]
	assert(untilTrue(function() return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) and C.GetEntity(B.UserId) end, 300), "client bootstraps")
	check(true, "two real clients booted", { A = A.UserId, B = B.UserId })
	-- Clients drew ~1 fps while the world was still being written (7 Dec 2026 run 1, 3161/4356 tiles at 900 s), too few
	-- frames to see a stride: wait for the whole overworld.
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 1500)
	info("overworld terrain generation finished", { done = gen, stats = OW.Stats() })
	assert(untilTrue(function() return C.GetEntity(A.UserId) ~= nil and C.GetEntity(B.UserId) ~= nil end, 60), "players respawned after generation")

	local boss = World.Bosses.SlumberingTitan
	local spawn = Vector3.new(boss.Spawn.X, boss.Spawn.Y, boss.Spawn.Z)
	for i, p in { A, B } do
		C.GetEntity(p.UserId).Fighter.KOProtected = true
		local f = CFrame.lookAt(spawn + Vector3.new(if i == 1 then -5 else 5, 2, 16), spawn + Vector3.new(0, 2, 0))
		C.Teleport(p.UserId, f)
		event:FireClient(p, "Hold", f)
	end
	task.wait(3)
	local site = C.GetEntity(B.UserId).Root.Position -- the ground guard may have moved the players to written ground
	info("players after the spawn hold", { A = vec(C.GetEntity(A.UserId).Root.Position), B = vec(site) })

	local id = AI.SpawnBoss(boss.Id, { A.UserId, B.UserId })
	check(id ~= nil, "Titan spawned with both players as the fight roster", id)
	local e = id and C.GetEntity(id)
	assert(e, "no boss entity")
	untilTrue(function() return e.Model:GetAttribute("AsuraSkinStatus") ~= nil end, 5)
	-- Stage him on open ground 40 studs from the players, facing along X so his walk passes them side-on.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { e.Model }
	for _, p in { A, B } do if p.Character then table.insert(skip, p.Character) end end
	params.FilterDescendantsInstances = skip
	local start = site + Vector3.new(-30, 0, -40)
	local hit = workspace:Raycast(start + Vector3.new(0, 80, 0), Vector3.new(0, -250, 0), params)
	local groundY = if hit then hit.Position.Y else site.Y - 3
	local stand = e.Humanoid.HipHeight + e.Root.Size.Y * 0.5
	-- He spawns awaiting his wake (AIService: anchored, an endless Cinematic lock, AsuraBossAwaiting), and BossBones poses
	-- no awaiting boss (CreatureMotion.rangeFor is 0), so 8 Dec run 2 read no leg turn at all. Give him his woken state
	-- (as AIService's entry does) without starting the AI, so only this drive moves him.
	C.Cinematic(id, 0)
	e.Model:SetAttribute("AsuraBossAwaiting", nil)
	e.Root.Anchored = false
	C.Teleport(id, CFrame.lookAt(Vector3.new(start.X, groundY + stand, start.Z), Vector3.new(start.X + 10, groundY + stand, start.Z)))
	task.wait(2)
	info("Titan staged", { at = vec(e.Root.Position), ground = hit ~= nil, state = e.Fighter.State,
		skin = e.Model:GetAttribute("AsuraSkinStatus"), scale = e.Model:GetScale() })
	-- both players watch from beside the middle of his path
	for i, p in { A, B } do
		local at = Vector3.new(start.X + 30 + (if i == 1 then -4 else 4), site.Y, start.Z + 40)
		local f = CFrame.lookAt(at, Vector3.new(start.X + 30, site.Y, start.Z))
		C.Teleport(p.UserId, f)
		event:FireClient(p, "Hold", f)
	end
	task.wait(2)

	-- run 1: he was still in Recovery from the spawn and the first leg did not move
	info("Titan idle before the drive", { idle = untilTrue(function() return e.Fighter.State == "Idle" end, 20), state = e.Fighter.State })
	-- both clients must draw a usable frame rate, or the per-frame slip measure has nothing to measure
	local function rates()
		for _, p in { A, B } do fps[p.UserId] = nil; event:FireClient(p, "Fps") end
		untilTrue(function() return fps[A.UserId] ~= nil and fps[B.UserId] ~= nil end, 10)
		return fps[A.UserId] or 0, fps[B.UserId] or 0
	end
	local fa, fb = rates()
	local deadline = os.clock() + 180
	while (fa < 10 or fb < 10) and os.clock() < deadline do task.wait(5); fa, fb = rates() end
	check(fa >= 10 and fb >= 10, "both clients draw at least 10 fps before the drive", { A = fa, B = fb })
	local hum = e.Humanoid
	hum.AutoRotate = true
	local SAMPLE = 22
	for _, p in { A, B } do reports[p.UserId] = nil; event:FireClient(p, "Sample", SAMPLE) end
	local from = e.Root.Position
	local function walk(seconds)
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			hum.WalkSpeed = 12
			local look = e.Root.CFrame.LookVector
			hum:Move(Vector3.new(look.X, 0, look.Z).Unit)
			Run.Heartbeat:Wait()
		end
		hum:Move(Vector3.zero)
	end
	local legs = {}
	for leg = 1, 3 do
		local at = e.Root.Position
		walk(6)
		table.insert(legs, math.round(((e.Root.Position - at) * Vector3.new(1, 0, 1)).Magnitude * 10) / 10)
		if leg < 3 then e.Root.CFrame *= CFrame.Angles(0, math.pi, 0); task.wait(0.5) end
	end
	info("server drive", { legStuds = legs, from = vec(from),
		state = e.Fighter.State, anchored = e.Root.Anchored })
	assert(untilTrue(function() return reports[A.UserId] ~= nil and reports[B.UserId] ~= nil end, SAMPLE + 15), "both client reports")
	local serverEnd = e.Root.Position
	-- Functional two-player checks that hold at any frame rate: each client saw him travel with his legs swinging, and
	-- ends where the server has him (he stands still for the last ~3 s of the sample).
	for _, p in { A, B } do
		local r = reports[p.UserId]
		local gap = r.endRoot and ((Vector3.new(r.endRoot[1], r.endRoot[2], r.endRoot[3]) - serverEnd) * Vector3.new(1, 0, 1)).Magnitude
		check((r.travel or 0) >= 20 and (r.thighSwing or 0) >= 10, "client " .. p.UserId .. " saw the Titan walk with his legs swinging",
			{ travel = r.travel, thighSwingDeg = r.thighSwing })
		check(gap ~= nil and gap <= 2, "client " .. p.UserId .. " ends with the Titan where the server has him (no desync)",
			{ gapStuds = gap and math.round(gap * 100) / 100 })
	end
	for _, p in { A, B } do
		local r = reports[p.UserId]
		info("client " .. p.UserId .. " sample", r)
		check(r.bones == true and (r.walking or 0) >= FRAMES_MIN, "client " .. p.UserId .. " saw the Titan's toe bones walk",
			{ walking = r.walking, frames = r.frames, fps = r.fps })
		check(r.slipMedian ~= nil and r.slipMedian <= SLIP_MAX, "client " .. p.UserId .. ": planted toe slips a median <= 10% of body travel",
			{ median = r.slipMedian, p75 = r.slipP75, p90 = r.slipP90 })
		check(r.clearP5 ~= nil and r.clearP5 >= SINK_MIN, "client " .. p.UserId .. ": planted toe never sinks below the terrain",
			{ p5 = r.clearP5, median = r.clearMedian, p95 = r.clearP95, min = r.clearMin })
	end
	AI.DespawnBoss(boss.Id)
	for _, p in { A, B } do if p.Parent then event:FireClient(p, "Release") end end
end, debug.traceback)

result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[TitanGait] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[TitanGait RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
