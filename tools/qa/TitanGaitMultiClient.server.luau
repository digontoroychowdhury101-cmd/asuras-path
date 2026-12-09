--!nonstrict
-- Unmapped Studio-only harness: the Slumbering Titan's planted-foot gait (CreatureBones.Gaits, BossBones) seen by TWO
-- real local clients (or one: ReplicatedStorage attribute TitanGaitQA_Players = 1). Evidence type: seeded Studio
-- diagnostic. AIService.SpawnBoss wakes him straight into Engage with the players as his roster, so the AI walks him: the
-- players (held, KO-protected) are moved ~90 studs one side of him and then the other, and he turns and walks after them
-- at his own pace while each client samples his toes and thigh. (8 Dec runs 1-3 drove Humanoid:Move against the AI, which
-- pulled him back toward the players: 3 to 14 studs per 6 s leg.) The clients hold the camera beside him while sampling:
-- AsuraClientReady comes before the title, so a test client still sits at the title camera (0, 6000, -24000), and
-- BossBones rests any boss beyond CreatureMotion.Range (260 studs) of the camera (runs 2-3 read 0 degrees of thigh turn).
-- Rule under test (creator, 5 Dec 2026): feet planted in a pose must not slide or sink.
-- Launch (in memory only, never saved): inject this Script, TitanGaitMultiClient.client.luau as a LocalScript and a
-- RemoteEvent "TitanGaitQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[TitanGait] PASS|FAIL|INFO ..." lines and one "[TitanGait RESULT] {json}", also returned through EndTest.
-- Slip mode (ReplicatedStorage attribute TitanGaitQA_Mode = "slip"; one client in Play solo through
-- StudioTestService:ExecutePlayModeAsync, Studio focused so the client draws at full rate): six lure legs instead of three,
-- and with tools/qa/FootPlants.luau injected as ReplicatedStorage.QA_FootPlants the client reports each plant's slide and
-- sink in studs. Launcher: tools/qa/titan_foot_slip.py.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("TitanGaitQA", 15)
if not event then return end

local SLIP_MAX, SINK_MIN, FRAMES_MIN = 0.10, -0.1, 30 -- median slip share, 5th-percentile clearance (studs), walking frames
-- Pace mode ("pace", Studio queue 22c): slip mode's measures in two windows, the first while the overworld is still being
-- written and the second once it is done (a 600 s cap). Each window also logs how the server steps and moves his root
-- and how often his root's position reaches the client, to tell a starved server from replication or the gait.
local PACE_MODE = RS:GetAttribute("TitanGaitQA_Mode") == "pace"
local SLIP_MODE = RS:GetAttribute("TitanGaitQA_Mode") == "slip" or PACE_MODE
local PLANTS_MIN, SINK_DROP_MAX = 6, 0.3 -- slip mode: plants needed; p90 drop of a planted toe (studs; 0.1 at scale 1)
local ready, reports, fps = {}, {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data
	elseif op == "Fps" then fps[p.UserId] = data end
end)

local result = { kind = if SLIP_MODE then "Seeded Studio diagnostic: Titan foot slip per plant, single client (Play solo)"
	else "Seeded Studio diagnostic: Titan planted-foot gait, 2 local clients", checks = {}, info = {} }
local tag = "" -- pace mode: the window's label, put before every check and info name
local function check(ok, name, details)
	name = tag .. name
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[TitanGait] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	name = tag .. name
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
	local COUNT = RS:GetAttribute("TitanGaitQA_Players") or 2
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == COUNT end, 900), "players joined")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	local A, B = list[1], list[2] or list[1]
	local who = if B == A then { A } else { A, B } -- each distinct client once
	assert(untilTrue(function() return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) and C.GetEntity(B.UserId) end, 300), "client bootstraps")
	check(true, COUNT .. " real client(s) booted", { A = A.UserId, B = B.UserId })
	-- Clients drew ~1 fps while the world was still being written (7 Dec 2026 run 1, 3161/4356 tiles at 900 s), too few
	-- frames to see a stride: wait for the whole overworld.
	-- only his region's ground, not all 4,356 tiles (585 s and 1,253 s on 8 Dec)
	-- QA_SiteWait (tools/qa/SiteWait.luau, injected beside this Script) walks the players toward his spawn as the ground is
	-- written, so the generator writes his region first; without it, poll the region from wherever they stand.
	local boss0 = World.Bosses.SlumberingTitan
	local waiter = game:GetService("ServerScriptService"):FindFirstChild("QA_SiteWait")
	local gen
	if waiter then
		local r = require(waiter).hold({ players = who, area = "Forest", timeout = 900,
			site = CFrame.new(boss0.Spawn.X, boss0.Spawn.Y + 2, boss0.Spawn.Z + 16) })
		gen = r.ok
		info("site wait", { ok = r.ok, reason = r.reason, seconds = r.seconds, siteSeconds = r.siteSeconds, moves = r.moves, atSite = r.atSite })
	end
	if not gen then gen = untilTrue(function() return OW.Ready("Forest") or OW.Ready("All") end, 1500) end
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
	-- Stage him on open ground 40 studs from the players.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { e.Model }
	for _, p in { A, B } do if p.Character then table.insert(skip, p.Character) end end
	params.FilterDescendantsInstances = skip
	local function ground(x, z, fallback)
		local hit = workspace:Raycast(Vector3.new(x, site.Y + 80, z), Vector3.new(0, -250, 0), params)
		return if hit then hit.Position.Y else fallback
	end
	local start = site + Vector3.new(-30, 0, -40)
	local stand = e.Humanoid.HipHeight + e.Root.Size.Y * 0.5
	local groundY = ground(start.X, start.Z, site.Y - 3)
	C.Teleport(id, CFrame.lookAt(Vector3.new(start.X, groundY + stand, start.Z), Vector3.new(start.X + 10, groundY + stand, start.Z)))
	task.wait(2)
	info("Titan staged", { at = vec(e.Root.Position), state = e.Fighter.State, skin = e.Model:GetAttribute("AsuraSkinStatus"),
		scale = e.Model:GetScale(), awaiting = e.Model:GetAttribute("AsuraBossAwaiting"), anchored = e.Root.Anchored,
		walkSpeed = e.Humanoid.WalkSpeed })
	-- lure: hold both players ~90 studs to one side of him (the AI turns him and walks him there), then the other side
	local function lure(dx)
		local base = e.Root.Position
		for i, p in { A, B } do
			if i == 2 and B == A then break end
			local x, z = base.X + dx, base.Z + (if i == 1 then -6 else 6)
			local at = Vector3.new(x, ground(x, z, base.Y) + 3, z)
			local f = CFrame.lookAt(at, Vector3.new(base.X, at.Y, base.Z))
			C.Teleport(p.UserId, f)
			event:FireClient(p, "Hold", f)
		end
	end

	-- both clients must draw a usable frame rate, or the per-frame slip measure has nothing to measure
	local function rates()
		for _, p in who do fps[p.UserId] = nil; event:FireClient(p, "Fps") end
		untilTrue(function() return fps[A.UserId] ~= nil and fps[B.UserId] ~= nil end, 10)
		return fps[A.UserId] or 0, fps[B.UserId] or 0
	end
	local fa, fb = rates()
	local deadline = os.clock() + 180
	while (fa < 10 or fb < 10) and os.clock() < deadline do task.wait(5); fa, fb = rates() end
	check(fa >= 10 and fb >= 10, "clients draw at least 10 fps before the walk", { A = fa, B = fb })
	local function window(label)
		tag = label
		local LEGS = if PACE_MODE then { 90, -90, 90, -90 } elseif SLIP_MODE then { 90, -90, 90, -90, 90, -90 } else { 90, -90, 90 }
		local SAMPLE = #LEGS * 7.5 + 3
		for _, p in who do reports[p.UserId] = nil; event:FireClient(p, "Sample", SAMPLE) end
		-- the server's own track, stamped in server time, for the desync check
		local track, from = {}, e.Root.Position
		local tracking = true
		-- pace: each server step's length, and how his root moved in it against its own velocity
		local steps, moved, anchored, jumps, glides, speeds = {}, 0, 0, 0, 0, {}
		local mem0, tiles0 = game:GetService("Stats"):GetTotalMemoryUsageMb(), OW.Stats()
		local owner = nil
		pcall(function() owner = e.Root:GetNetworkOwner() end)
		-- 22d: who owns his root on every step, and BossMotion.holdOwner's catches (AsuraOwnerReasserts) over the window
		local playerOwned, autoSteps = 0, 0
		local reasserts0 = e.Model:GetAttribute("AsuraOwnerReasserts") or 0
		task.spawn(function()
			local prev = e.Root.Position
			while tracking do
				table.insert(track, { workspace:GetServerTimeNow(), e.Root.Position })
				local dt = Run.Heartbeat:Wait()
				local pos, v = e.Root.Position, e.Root.AssemblyLinearVelocity
				local d = ((pos - prev) * Vector3.new(1, 0, 1)).Magnitude
				local speed = Vector3.new(v.X, 0, v.Z).Magnitude
				table.insert(steps, dt)
				if e.Root.Anchored then anchored += 1 else
				local okOwner, stepOwner = pcall(e.Root.GetNetworkOwner, e.Root)
				local okAuto, auto = pcall(e.Root.GetNetworkOwnershipAuto, e.Root)
				if okOwner and stepOwner ~= nil then playerOwned += 1 end
				if okAuto and auto then autoSteps += 1 end
			end
				if d > 1e-3 then
					moved += 1
					table.insert(speeds, speed)
					if d / dt >= 1 and d / dt - speed > 2 then glides += 1 end -- moved faster than its own velocity says
					if d > math.max(speed * dt * 2, 0.5) then jumps += 1 end -- a step no velocity explains (a CFrame write)
				end
				prev = pos
			end
		end)
		local legs = {}
		for leg, dx in LEGS do
			local at = e.Root.Position
			lure(dx)
			-- Sampled through the leg, not read at its end (a leg read at its end was labelled with the attack that began last,
			-- so the walk in CryptHand's gap was booked as Ritual: Combat Systems, 8 Dec 2026). Studs split by the attack flag.
			local seen, order, attackStuds, walkStuds, attackSeconds, last = {}, {}, 0, 0, 0, at
			local legStart = os.clock()
			while os.clock() - legStart < 7.5 do
				task.wait(0.1)
				local flag = e.Model:GetAttribute("AsuraBossAttack")
				local step = ((e.Root.Position - last) * Vector3.new(1, 0, 1)).Magnitude
				last = e.Root.Position
				if flag then
					attackStuds += step
					attackSeconds += 0.1
					if not seen[flag] then seen[flag] = true; table.insert(order, flag) end
				else
					walkStuds += step
				end
			end
			table.insert(legs, { studs = math.round(((e.Root.Position - at) * Vector3.new(1, 0, 1)).Magnitude * 10) / 10,
				state = e.Fighter.State, attacks = order, attackSeconds = math.round(attackSeconds * 10) / 10,
				studsInAttack = math.round(attackStuds * 10) / 10, studsWalking = math.round(walkStuds * 10) / 10 })
		end
		info("AI walk toward the lured players", { legs = legs, from = vec(from), to = vec(e.Root.Position), walkSpeed = e.Humanoid.WalkSpeed })
		assert(untilTrue(function() return reports[A.UserId] ~= nil and reports[B.UserId] ~= nil end, SAMPLE + 15), "both client reports")
		tracking = false
		if PACE_MODE then
			table.sort(steps)
			local function q(list, f) return if #list > 0 then math.round(list[math.clamp(math.ceil(f * #list), 1, #list)] * 1000) / 1000 else nil end
			local total = 0
			for _, s in steps do total += s end
			table.sort(speeds)
			info("server pace (his root as the server steps it)", { heartbeatHz = if total > 0 then math.round(#steps / total * 10) / 10 else nil,
				stepP50 = q(steps, 0.5), stepP90 = q(steps, 0.9), stepMax = q(steps, 1), steps = #steps, movedSteps = moved,
				anchoredSteps = anchored, jumpSteps = jumps, glideSteps = glides, speedP50 = q(speeds, 0.5), speedP90 = q(speeds, 0.9),
				networkOwner = if owner then owner.Name else "server", playerOwnedSteps = playerOwned, autoOwnershipSteps = autoSteps,
			ownerReasserts = (e.Model:GetAttribute("AsuraOwnerReasserts") or 0) - reasserts0, memoryMb = { math.round(mem0), math.round(game:GetService("Stats"):GetTotalMemoryUsageMb()) },
				tiles = { tiles0, OW.Stats() } })
		end
		-- Functional checks that hold at any frame rate: each client saw him travel with his legs swinging, and its last view
		-- of him matches where the server had him within the second before (the client draws him ~0.1-0.3 s behind).
		for _, p in who do
			local r = reports[p.UserId]
			local gap = nil
			if r.endRoot and r.endTime then
				local seen = Vector3.new(r.endRoot[1], r.endRoot[2], r.endRoot[3])
				for _, row in track do
					if row[1] >= r.endTime - 1 and row[1] <= r.endTime + 0.1 then
						local d = ((row[2] - seen) * Vector3.new(1, 0, 1)).Magnitude
						gap = if gap then math.min(gap, d) else d
					end
				end
			end
			check((r.travel or 0) >= 20 and (r.thighSwing or 0) >= 5, "client " .. p.UserId .. " saw the Titan walk with his legs swinging",
				{ travel = r.travel, thighSwingDeg = r.thighSwing })
			check(gap ~= nil and gap <= 2, "client " .. p.UserId .. " sees the Titan where the server had him (no desync)",
				{ gapStuds = gap and math.round(gap * 100) / 100 })
		end
		for _, p in who do
			local r = reports[p.UserId]
			info("client " .. p.UserId .. " sample", r)
			check(r.bones == true and (r.walking or 0) >= FRAMES_MIN, "client " .. p.UserId .. " saw the Titan's toe bones walk",
				{ walking = r.walking, frames = r.frames, fps = r.fps })
			check(r.slipMedian ~= nil and r.slipMedian <= SLIP_MAX, "client " .. p.UserId .. ": planted toe slips a median <= 10% of body travel",
				{ median = r.slipMedian, p75 = r.slipP75, p90 = r.slipP90 })
			check(r.clearP5 ~= nil and r.clearP5 >= SINK_MIN, "client " .. p.UserId .. ": planted toe never sinks below the terrain",
				{ p5 = r.clearP5, median = r.clearMedian, p95 = r.clearP95, min = r.clearMin })
			if SLIP_MODE then
				local s = r.plants or {}
				info("client " .. p.UserId .. " plants (toe, frames, slide, body, sink, clearMin; studs)", r.plantList)
				check((s.plants or 0) >= PLANTS_MIN and (s.fps or 0) >= 10, "client " .. p.UserId .. ": enough plants seen at 10 fps or more",
					{ plants = s.plants, fps = s.fps, walkingFrames = s.walkingFrames, attackFrames = s.attackFrames, airFrames = s.airFrames,
						glideFrames = s.glideFrames })
				info("client " .. p.UserId .. " per foot (studs)", s.feet)
				-- S4b walk check: facing step per frame, measured speed, longest stands (a stand in reach of the held players
				-- while a move cools down reads as a chase stand too, so it is reported, not judged)
				local w = r.walk or {}
				info("client " .. p.UserId .. " walk (yaw deg/frame, speed studs/s, stands s)", w)
				check((w.turnFrames or 0) > 0 and (w.snaps or 0) == 0, "client " .. p.UserId .. ": he turns without snapping (no facing step over 6 degrees in one frame)",
					{ snaps = w.snaps, yawP50 = w.yawP50, yawP90 = w.yawP90, yawMax = w.yawMax, turnFrames = w.turnFrames })
				check((r.frozenLegFrames or 0) <= 0.05 * math.max(r.movingFrames or 0, 1), "client " .. p.UserId .. ": his legs turn while he moves (a frozen thigh on 5% of moving frames or fewer)",
					{ frozenLegFrames = r.frozenLegFrames, movingFrames = r.movingFrames })
				check((s.glideFrames or 0) <= 0.05 * math.max(s.walkingFrames or 0, 1), "client " .. p.UserId .. ": no glide (a planted toe carried with the body on 5% of walking frames or fewer, measured travel)",
					{ glideFrames = s.glideFrames, walkingFrames = s.walkingFrames })
				check(s.ratioMedian ~= nil and s.ratioMedian <= SLIP_MAX, "client " .. p.UserId .. ": a planted foot slides a median <= 10% of the body's travel per plant",
					{ ratioMedian = s.ratioMedian, ratioP90 = s.ratioP90, slideMedianStuds = s.slideMedian, slideP90Studs = s.slideP90,
						slideMaxStuds = s.slideMax, driftP90Studs = s.driftP90 })
				check(s.sinkP90 ~= nil and s.sinkP90 <= SINK_DROP_MAX and (s.clearMin or -1) >= SINK_MIN,
					"client " .. p.UserId .. ": a planted foot does not sink (drop p90 <= 0.3 studs, never below the terrain)",
					{ sinkP90Studs = s.sinkP90, sinkMaxStuds = s.sinkMax, clearMin = s.clearMin, clearMedian = s.clearMedian })
			end
		end
	end
	if PACE_MODE then
		window("[during terrain] ")
		local t0 = os.clock()
		local done = untilTrue(function() return OW.Ready("All") end, 600)
		tag = ""
		info("waited for the whole overworld", { done = done, seconds = math.round(os.clock() - t0), stats = OW.Stats() })
		window(if done then "[after terrain] " else "[terrain still writing at 600 s] ")
	else
		window("")
	end
	tag = ""
	AI.DespawnBoss(boss.Id)
	for _, p in who do if p.Parent then event:FireClient(p, "Release") end end
end, debug.traceback)

result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[TitanGait] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[TitanGait RESULT] " .. encoded)
-- A recording (perf-lag F1s, 9 Dec): EndTest ends Play at once, and a video capture still running then is lost ("Client
-- datamodel is not available in Edit mode"). With ReplicatedStorage attribute TitanGaitQA_HoldEnd = N the harness waits up
-- to N seconds first, or until TitanGaitQA_EndNow is set (titan_foot_slip.py release), so the capture is stopped in Play.
local hold = tonumber(RS:GetAttribute("TitanGaitQA_HoldEnd")) or 0
if hold > 0 then
	print(string.format("[TitanGait] HOLD up to %d s before EndTest: stop the capture, then release", hold))
	local until_ = os.clock() + math.min(hold, 600)
	repeat task.wait(0.25) until RS:GetAttribute("TitanGaitQA_EndNow") == true or os.clock() > until_
end
pcall(function() STS:EndTest(encoded) end)
