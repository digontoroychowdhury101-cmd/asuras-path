--!nonstrict
-- Unmapped Studio-only harness: Venerable Baize's paws at game speed, one client in Play solo. Evidence type: seeded
-- Studio diagnostic. Rule under test (creator, 5 Dec 2026): feet planted in a pose must not slide or sink.
-- Launch (in memory only, never saved): tools/qa/baize_gait.py injects this Script as ServerScriptService.QA_BaizeGait,
-- BaizeGait.client.luau as StarterPlayerScripts.QA_BaizeGaitClient, a RemoteEvent "BaizeGaitQA" in ReplicatedStorage,
-- SiteWait.luau as ServerScriptService.QA_SiteWait and FootPlants.luau as ReplicatedStorage.QA_FootPlants (both shared
-- with the Titan's harness and unchanged), then runs StudioTestService:ExecutePlayModeAsync. Studio must have focus: an
-- unfocused Play steps at about 5 Hz, and the paw measure needs 10 fps or more.
--
-- Staging. Baize is an inactive boss on a reserved site (Overworld.ReservedArenas.VenerableBaize: the Frostmere Ossuary
-- court in Snowfields; the BambooPass line in BossRoster is moved there by Overworld.apply), so World.Bosses.VenerableBaize
-- carries the live region and spawn. The player waits by the site through QA_SiteWait, then AIService.SpawnBoss spawns
-- him with an EMPTY roster: with nobody allowed, the AI finds no target, walks home (he is already there) and goes Idle,
-- so it never moves him again. The harness then drives him itself through CharacterService (MoveTo, Face,
-- SetMotionLimits, the calls the AI makes), on a straight line along +X across the court.
-- Sequence, each stage printed with timestamps so a recording can be cut into strips:
--   idle   2 s standing still (also each paw's resting clearance, the contact baseline)
--   walk   25 studs at the WalkForward clip's planted speed (playback 1)
--   run    60 studs at the RunForward clip's planted speed (playback 1)
--   turn   180 degrees in place at the turn clips' rate, no travel
--   walk2  25 studs back along his new facing, then turn2: 180 degrees again. The second walk and turn of one session
--          cannot wait on a clip download, so against the first they separate load lag from a start the clips lack.
--   pounce one MeteorPounce, started from the server with BossAttackService.start (what BossTactics.step calls), the
--          player held in front of him as its target (KO-protected); it then runs to its end through the AI's own step.
--          If the start is refused, the AI is given the player as its roster and fights until a MeteorPounce has run.
-- Speeds and rate come from BossAnimationRules (Locomotion.VenerableBaize, TurnRates) when Baize is listed there, else
-- from assets/animations/venerable_baize/manifest.json's rates (WalkForward 1.5, RunForward 6.5 rig studs/s at playback 1,
-- turns 50 deg/s), times his model scale. ReplicatedStorage attributes BaizeGaitQA_WalkSpeed, _RunSpeed (studs/s) and
-- _TurnRate (deg/s) override them, for a run at the game's own chase speed (logged as "game chase speed").
-- The client (BaizeGait.client.luau) samples his four toe bones every rendered frame and reports, per stage, each paw's
-- plants (slide and sink in studs), the paired-foot summary FootPlants gives for the fore and hind pairs, and which
-- clips played. Results: "[BaizeGait] PASS|FAIL|INFO ..." lines and one "[BaizeGait RESULT] {json}", also returned
-- through EndTest. Launcher: tools/qa/baize_gait.py.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("BaizeGaitQA", 15)
if not event then return end

local BOSS_ID = "VenerableBaize"
local RATIO_MAX = 0.10 -- FootPlants: median slide of a planted foot as a share of the body's travel over the plant
local CLEAR_MIN = -0.1 -- studs: a toe below the terrain by more than this is inside it
-- Clip rates if BossAnimationRules does not list Baize yet (manifest.json, rig studs/s and deg/s at playback 1).
local MANIFEST = { WalkForward = 1.65, RunForward = 7.15, Turn = 50 } -- BossAnimationRules.Locomotion (5.5 studs per rig unit)
local WALK_STUDS, RUN_STUDS, IDLE_SECONDS, POUNCE_RANGE = 25, 60, 6, 35
-- The idle and each settle give a filmed take time to start recording before the stage it films (take 3: ~4 s late).
local SETTLE_SECONDS = 6
local T0 = os.clock()

local ready, report, fps = false, nil, nil
event.OnServerEvent:Connect(function(_, op, data)
	if op == "Ready" then ready = true
	elseif op == "Report" then report = data
	elseif op == "Fps" then fps = data end
end)

local result = { kind = "Seeded Studio diagnostic: Venerable Baize paw slip and sink per stage, single client (Play solo)",
	checks = {}, info = {}, stages = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[BaizeGait] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[BaizeGait] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end
local function vec(v) return { math.round(v.X * 10) / 10, math.round(v.Y * 10) / 10, math.round(v.Z * 10) / 10 } end
local function r2(x) return if x then math.round(x * 100) / 100 else nil end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function yawOf(cf) local look = cf.LookVector; return math.atan2(-look.X, -look.Z) end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
-- play: seconds since this Script started; server: workspace:GetServerTimeNow(); unixMs: wall clock, to line up with a
-- video file's own timestamps
local function stamp()
	return { play = r2(os.clock() - T0), server = math.round(workspace:GetServerTimeNow() * 1000) / 1000,
		unixMs = DateTime.now().UnixTimestampMillis }
end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 1 end, 900), "player joined")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	local Attacks = require(S:FindFirstChild("BossAttackService", true))
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local AnimRules = require(RS.AsurasPath.Shared.BossAnimationRules)
	local Tactics = require(S:FindFirstChild("BossTactics", true))
	local A = Players:GetPlayers()[1]
	assert(untilTrue(function() return ready and C.GetEntity(A.UserId) end, 300), "client bootstrap")
	check(true, "1 real client booted", { A = A.UserId })

	local boss = World.Bosses[BOSS_ID]
	assert(boss, "no World.Bosses." .. BOSS_ID)
	local S0 = Vector3.new(boss.Spawn.X, boss.Spawn.Y, boss.Spawn.Z)
	info("Baize's site", { region = boss.Region, spawn = vec(S0), inactive = boss.Inactive == true, arena = boss.Arena and vec(boss.Arena.Center),
		arenaSize = boss.Arena and vec(boss.Arena.Size), attacks = (function()
			local ids = {}
			for _, a in boss.Phases[1].Attacks or {} do table.insert(ids, a.Id) end
			return ids
		end)() })
	-- the player waits beside the path, 35 studs behind it as the client's camera sees it
	local waitAt = S0 + Vector3.new(0, 2, -45)
	local waiter = game:GetService("ServerScriptService"):FindFirstChild("QA_SiteWait")
	local gen
	if waiter then
		local r = require(waiter).hold({ players = { A }, area = boss.Region, timeout = 900, site = CFrame.new(waitAt) })
		gen = r.ok
		info("site wait", { ok = r.ok, reason = r.reason, area = r.area, seconds = r.seconds, siteSeconds = r.siteSeconds, moves = r.moves, atSite = r.atSite })
	end
	if not gen then gen = untilTrue(function() return OW.Ready(boss.Region) or OW.Ready("All") end, 1500) end
	info("site terrain written", { done = gen, stats = OW.Stats() })
	-- Filmed and timed stages need the whole world built: while the rest of the map generates, the client draws 12-15 fps
	-- and the CPU runs at 100% (12 Dec take), which voids every slide and timing figure.
	local perf = RS:FindFirstChild("AsurasPath") and RS.AsurasPath:FindFirstChild("Perf")
	local built = untilTrue(function()
		local done, total = perf and perf:GetAttribute("TerrainDone"), perf and perf:GetAttribute("TerrainTotal")
		return total ~= nil and total > 0 and done == total
	end, 900)
	info("world built", { built = built, done = perf and perf:GetAttribute("TerrainDone"), total = perf and perf:GetAttribute("TerrainTotal") })
	assert(untilTrue(function() return C.GetEntity(A.UserId) ~= nil end, 60), "player respawned after generation")

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local function ground(x, z, fallback)
		local hit = workspace:Raycast(Vector3.new(x, S0.Y + 80, z), Vector3.new(0, -250, 0), params)
		return if hit then hit.Position.Y else fallback
	end
	local function holdPlayer(at, face)
		local y = ground(at.X, at.Z, at.Y) + 3
		local f = CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(face.X, y, face.Z))
		C.GetEntity(A.UserId).Fighter.KOProtected = true
		C.Teleport(A.UserId, f)
		event:FireClient(A, "Hold", f)
	end
	params.FilterDescendantsInstances = if A.Character then { A.Character } else {}
	holdPlayer(waitAt, S0)
	task.wait(2)

	-- Empty roster: nobody is allowed, so the AI never targets the player and leaves him to the harness once Idle.
	local id = AI.SpawnBoss(boss.Id, {})
	check(id ~= nil, "Baize spawned with an empty fight roster", id)
	local e = id and C.GetEntity(id)
	assert(e, "no boss entity")
	-- Enrol the player in his fight on the client only, as SpawnBoss's own BossIntro does (no framing shot): the client
	-- then drives his clips through the game's path (InterfaceController.UpdateBoss -> BossAnimations.sync) and hears his
	-- telegraphs, while the empty AI roster still leaves him to the harness (11 Dec 2026: without it no clip played).
	C.Cue("BossIntro", id, { boss = boss.Id, title = boss.Title, phase = 1, name = boss.Phases[1].Name, members = { id },
		participants = { A.UserId } })
	untilTrue(function() return e.Model:GetAttribute("AsuraSkinStatus") ~= nil end, 8)
	local idle = untilTrue(function() return AI.GetMode(id) == "Idle" end, 15)
	check(idle, "the AI left him Idle (it will not move him during the stages)", { mode = AI.GetMode(id) })
	local skip = { e.Model }
	if A.Character then table.insert(skip, A.Character) end
	params.FilterDescendantsInstances = skip
	local SCALE = e.Model:GetScale()
	local SLIDE_MAX, SINK_MAX = 0.1 * SCALE, 0.1 * SCALE -- studs per plant (0.1 at scale 1, as the Titan's 0.3 at scale 3)

	-- Rates: the landed rule if Baize is listed in it, else the clip manifest's.
	local loco = AnimRules.Locomotion[BOSS_ID] or AnimRules.Locomotion[BOSS_ID .. "_P1"]
	local turnListed = AnimRules.Turns[BOSS_ID] == true
	local walkRate = (loco and loco.WalkForward) or MANIFEST.WalkForward
	local runRate = (loco and loco.RunForward) or MANIFEST.RunForward
	local turnRate = tonumber(RS:GetAttribute("BaizeGaitQA_TurnRate")) or AnimRules.TurnRates[BOSS_ID] or MANIFEST.Turn
	local walkSpeed = tonumber(RS:GetAttribute("BaizeGaitQA_WalkSpeed")) or walkRate * SCALE
	local runSpeed = tonumber(RS:GetAttribute("BaizeGaitQA_RunSpeed")) or runRate * SCALE
	local registered = {}
	for name in e.Model:GetAttributes() do
		local key = string.match(name, "^AsuraBossAnimation_(" .. BOSS_ID .. "_.+)$")
		if key then table.insert(registered, key) end
	end
	table.sort(registered)
	info("clips and rates", { scale = SCALE, locomotionListed = loco ~= nil, turnsListed = turnListed,
		walkSpeed = r2(walkSpeed), runSpeed = r2(runSpeed), turnRate = turnRate,
		-- the AI's own uncapped chase speed for him, and the skin's turn limit: what a real fight asks of the clips
		gameChaseSpeed = r2(e.Humanoid.WalkSpeed), skinTurnRate = e.Model:GetAttribute("AsuraTurnRate"),
		gaitPlaybackMax = AnimRules.GaitRate.Max, animationStatus = e.Model:GetAttribute("AsuraAnimationStatus"),
		registered = registered })
	check(#registered > 0, "Baize's authored clips are registered on the model (AsuraBossAnimation_" .. BOSS_ID .. "_*)", { count = #registered })
	if not loco then
		info("note: BossAnimationRules.Locomotion has no " .. BOSS_ID .. " entry, so BossAnimations plays no gait clip for him (walk, run)", nil)
	end
	if not turnListed then
		info("note: BossAnimationRules.Turns does not list " .. BOSS_ID .. ", so no TurnLeft/TurnRight clip plays when he turns in place", nil)
	end

	-- Stage him on the court: start 40 studs west of the spawn and 10 north, facing +X.
	local P0 = S0 + Vector3.new(-40, 0, -10)
	local stand = e.Humanoid.HipHeight + e.Root.Size.Y * 0.5
	local function standAt(p) return Vector3.new(p.X, ground(p.X, p.Z, S0.Y - 3) + stand, p.Z) end
	local start = standAt(P0)
	C.Teleport(id, CFrame.lookAt(start, start + Vector3.xAxis))
	C.SetPace(id, 1)
	-- SetMotionLimits replaces every limit at once and nil means none: pass his NeutralTurnRate, MotionRamp and StopRamp as AIService
	-- does (films 7-14 left them out, so they ran with no walk ease and no neutral turn cap).
	C.SetMotionLimits(id, walkSpeed, turnRate, (boss :: any).Colossal == true, (boss :: any).NeutralTurnRate, (boss :: any).MotionRamp, (boss :: any).StopRamp)
	C.StopMoving(id)
	task.wait(2)
	info("Baize staged", { at = vec(e.Root.Position), state = e.Fighter.State, mode = AI.GetMode(id), skin = e.Model:GetAttribute("AsuraSkinStatus"),
		look = e.Model:GetAttribute("AsuraLookKey"), phase = e.Model:GetAttribute("AsuraBossPhase"), anchored = e.Root.Anchored })

	local function rate()
		fps = nil
		event:FireClient(A, "Fps")
		untilTrue(function() return fps ~= nil end, 10)
		return fps or 0
	end
	local fa = rate()
	local deadline = os.clock() + 180
	while fa < 10 and os.clock() < deadline do task.wait(5); fa = rate() end
	check(fa >= 10, "the client draws at least 10 fps before the stages", { fps = fa })

	-- The server's own track of his root, per stage: travel over the ground, net turn, steps anchored, highest point.
	local current, srv, tracking = nil, {}, true
	task.spawn(function()
		local prev, prevYaw = e.Root.Position, yawOf(e.Root.CFrame)
		while tracking do
			Run.Heartbeat:Wait()
			if not e.Root.Parent then break end
			local pos, yaw = e.Root.Position, yawOf(e.Root.CFrame)
			local s = current and srv[current.label]
			if s then
				s.travel += flat(pos - prev).Magnitude
				s.turn += wrap(yaw - prevYaw)
				s.steps += 1
				if e.Root.Anchored then s.anchored += 1 end
				s.peakY = math.max(s.peakY, pos.Y)
				s.last = pos
			end
			prev, prevYaw = pos, yaw
		end
	end)
	local function stage(label)
		if current then
			current.ends = stamp()
			local s = srv[current.label]
			current.server = { travel = r2(s.travel), net = r2(flat(s.last - s.from).Magnitude), turnDeg = math.round(math.deg(s.turn)),
				anchoredSteps = s.anchored, steps = s.steps, peakRise = r2(s.peakY - s.from.Y), from = vec(s.from), to = vec(s.last) }
			info("stage " .. current.label .. " end", { at = current.ends, server = current.server })
		end
		if not label then current = nil; RS:SetAttribute("BaizeGaitQA_Stage", nil); return end
		current = { label = label, begins = stamp() }
		if not srv[label] then
			local p = e.Root.Position
			srv[label] = { travel = 0, turn = 0, steps = 0, anchored = 0, peakY = p.Y, from = p, last = p }
		end
		table.insert(result.stages, current)
		RS:SetAttribute("BaizeGaitQA_Stage", label)
		info("stage " .. label .. " begin", current.begins)
	end
	-- Walks him to `goal` at `speed`, renewing the order as the AI would; returns seconds taken and whether he arrived.
	local function travel(goal, speed, budget)
		C.SetMotionLimits(id, speed, turnRate, (boss :: any).Colossal == true, (boss :: any).NeutralTurnRate, (boss :: any).MotionRamp, (boss :: any).StopRamp)
		local t0 = os.clock()
		while os.clock() - t0 < budget do
			C.MoveTo(id, goal)
			task.wait(0.1)
			if flat(goal - e.Root.Position).Magnitude < 0.75 then break end
		end
		C.StopMoving(id, true) -- eased neutral stop over StopRamp, as the AI's in-reach halt (a plain call stops him dead)
		return os.clock() - t0, flat(goal - e.Root.Position).Magnitude < 1.5
	end

	local turns = {}
	event:FireClient(A, "Begin", { scale = SCALE, boss = BOSS_ID })
	task.wait(0.5)
	-- (a) idle
	stage("idle")
	task.wait(IDLE_SECONDS)
	-- (b) walk
	stage("walk")
	local P1 = standAt(e.Root.Position + Vector3.xAxis * WALK_STUDS)
	local wt, wArrived = travel(P1, walkSpeed, WALK_STUDS / walkSpeed * 1.6 + 4)
	stage("settle")
	task.wait(SETTLE_SECONDS)
	-- (c) run
	stage("run")
	local P2 = standAt(e.Root.Position + Vector3.xAxis * RUN_STUDS)
	local rt, rArrived = travel(P2, runSpeed, RUN_STUDS / runSpeed * 1.6 + 4)
	stage("settle")
	task.wait(SETTLE_SECONDS)
	-- (d) turn in place: aim 90 degrees left, then on to 180, so it turns one way the whole time
	local function turnInPlace(label, sign) -- sign 1 turns left, -1 right
		stage(label)
		C.StopMoving(id)
		local from = e.Root.Position
		local look0 = flat(e.Root.CFrame.LookVector).Unit
		local t = os.clock()
		for _, deg in { 90, 180 } do
			local aim = CFrame.Angles(0, math.rad(deg * sign), 0):VectorToWorldSpace(look0)
			local budget = 90 / turnRate * 2 + 2
			local t0 = os.clock()
			while os.clock() - t0 < budget do
				C.Face(id, e.Root.Position + aim * 30)
				task.wait(0.1)
				local look = flat(e.Root.CFrame.LookVector).Unit
				if math.deg(math.acos(math.clamp(look:Dot(aim), -1, 1))) < 1.5 then break end
			end
		end
		local look1 = flat(e.Root.CFrame.LookVector).Unit
		turns[label] = { seconds = os.clock() - t, turned = math.deg(math.acos(math.clamp(look0:Dot(look1), -1, 1))),
			travel = flat(e.Root.Position - from).Magnitude }
		stage("settle")
		task.wait(SETTLE_SECONDS)
		return look1
	end
	local lookEnd = turnInPlace("turn", 1)
	-- (d2) a second walk and turn in the same session: the first of each can wait on its clip's download, the second
	-- cannot, so the pair separates load lag from a start the clips themselves lack
	stage("walk2")
	local P3 = standAt(e.Root.Position + lookEnd * WALK_STUDS)
	local w2t, w2Arrived = travel(P3, walkSpeed, WALK_STUDS / walkSpeed * 1.6 + 4)
	stage("settle")
	task.wait(SETTLE_SECONDS)
	lookEnd = turnInPlace("turn2", -1) -- the other way (16 Dec ruling: turns in both directions)

	-- (e) MeteorPounce: the player is held POUNCE_RANGE studs in front of him (inside the gap closer's 40, so a fallback
	-- fight opens with the first listed move, MeteorPounce, rather than the Pursuit leap).
	local front = e.Root.Position + lookEnd * POUNCE_RANGE
	holdPlayer(front, e.Root.Position)
	-- the pounce, and the phase-2 turns after it, as the game runs them: AIService's exact call, NeutralTurnRate included (without
	-- it turn3/turn4 ran uncapped at the skin's 220 deg/s, 180 in 0.77 s, and the paws slid 4.2/7.5; take 9, 19 Dec)
	C.SetMotionLimits(id, (boss :: any).MoveSpeedCap, (boss :: any).TurnRate, (boss :: any).Colossal == true, (boss :: any).NeutralTurnRate, (boss :: any).MotionRamp, (boss :: any).StopRamp)
	task.wait(1.5)
	local pounceMove = nil
	for _, a in boss.Phases[1].Attacks or {} do if a.Id == "MeteorPounce" then pounceMove = a end end
	assert(pounceMove, "MeteorPounce is not in Baize's phase 1 attacks")
	stage("pounce")
	local launchFrom = e.Root.Position
	local cueAt = os.clock()
	-- pounce curve for Combat: from the cue, ~30 Hz for 9 s, rows { server time, x, y, z, anchored 0/1, AsuraBossAttack
	-- or "", the telegraph's impact time }; the client adds the clip's TimePosition on the same server clock
	local curve = {}
	task.spawn(function()
		local last = -1
		while os.clock() - cueAt < 9 do
			Run.Heartbeat:Wait()
			local now = workspace:GetServerTimeNow()
			if now - last >= 1 / 30 then
				last = now
				local p, tg = e.Root.Position, e.Model:GetAttribute("AsuraTelegraph")
				table.insert(curve, { math.round(now * 1000) / 1000, r2(p.X), r2(p.Y), r2(p.Z), if e.Root.Anchored then 1 else 0,
					e.Model:GetAttribute("AsuraBossAttack") or "", if type(tg) == "string" then tonumber(string.match(tg, "|([^|]*)$")) else nil })
			end
		end
	end)
	local forced = false
	do
		local okStart, startErr = pcall(Attacks.start, id, table.clone(pounceMove), A.UserId, { [A.UserId] = true }, C.Now())
		forced = okStart and untilTrue(function() return e.Model:GetAttribute("AsuraBossAttack") ~= nil end, 0.6)
		if not okStart then info("BossAttackService.start raised", tostring(startErr)) end
	end
	local flags, order, leftAt, peak = {}, {}, nil, launchFrom.Y
	local telegraph = e.Model:GetAttribute("AsuraTelegraph")
	local function watch(seconds, stopWhenDone)
		local t0 = os.clock()
		local sawPounce = false
		while os.clock() - t0 < seconds do
			task.wait(0.05)
			local flag = e.Model:GetAttribute("AsuraBossAttack")
			local tg = e.Model:GetAttribute("AsuraTelegraph")
			if type(tg) == "string" then telegraph = tg end
			local move = if type(tg) == "string" then string.match(tg, "^[^|]*|([^|]*)|") else nil
			local name = if flag then (move or "?") .. ":" .. flag else nil
			if name and not flags[name] then flags[name] = true; table.insert(order, name) end
			if move == "MeteorPounce" and flag then sawPounce = true end
			if not leftAt and flat(e.Root.Position - launchFrom).Magnitude > 0.2 then leftAt = os.clock() - cueAt end
			peak = math.max(peak, e.Root.Position.Y)
			if stopWhenDone and sawPounce and flag == nil and Attacks.lastImpact(id) == nil then return true end
		end
		return false
	end
	local finished
	if forced then
		finished = watch(pounceMove.Windup + (pounceMove.Duration or 0) + 6, true)
	else
		-- Fallback: give the AI the player as its roster; its first move in order is MeteorPounce.
		info("the forced start was refused; the AI fights the held player until a MeteorPounce has run", nil)
		AI.SetBossTargets(boss.Id, { A.UserId })
		finished = watch(25, true)
		AI.SetBossTargets(boss.Id, {})
		C.StopMoving(id)
	end
	local landing = e.Root.Position
	-- what moves him after the attack ends (take 4: a 6.3-stud walk at 684.14 read as a landing slide; Alert, from the hazard's hit noise?)
	local modes, m0 = {}, os.clock()
	while os.clock() - m0 < 2.5 do -- the landing settle stays in the pounce stage
		local mode = AI.GetMode(id)
		if #modes == 0 or modes[#modes][2] ~= mode then table.insert(modes, { r2(os.clock() - m0), mode, vec(e.Root.Position) }) end
		task.wait(0.05)
	end
	stage(nil)
	info("pounce curve (server): t, x, y, z, anchored, AsuraBossAttack, telegraph impact", curve)
	info("pounce", { forced = forced, finished = finished, attacks = order, telegraph = telegraph,
		windup = pounceMove.Windup, motion = pounceMove.Motion, rootLeftAfter = r2(leftAt), peakRise = r2(peak - launchFrom.Y),
		from = vec(launchFrom), landed = vec(landing), target = vec(front), landedToTarget = r2(flat(front - landing).Magnitude),
		modesAfter = modes })

	-- 20 Dec (film 6): one forced move from a settle, filmed as its own stage; the AI's own Pursuit arguments (BossTactics.step)
	local function forceMove(label, move, standAt)
		if not move then info(label, { skipped = "no such move" }); return end
		holdPlayer(standAt, e.Root.Position)
		stage("settle")
		task.wait(SETTLE_SECONDS)
		stage(label)
		local okS = pcall(Attacks.start, id, table.clone(move), A.UserId, { [A.UserId] = true }, C.Now())
		local t0, saw = os.clock(), false
		while os.clock() - t0 < (move.Windup or 1) + (move.Duration or 0) + 6 do
			task.wait(0.05)
			if e.Model:GetAttribute("AsuraBossAttack") then saw = true elseif saw and Attacks.lastImpact(id) == nil then break end
		end
		task.wait(2)
		info(label, { move = move.Id, started = okS, ran = saw, windup = move.Windup, phase = e.Model:GetAttribute("AsuraBossPhase"), at = vec(e.Root.Position) })
	end
	local function pursuitMove(ph)
		local closer = boss.Phases[ph] and boss.Phases[ph].GapCloser
		if not closer then return nil end
		local W = Tactics.PursuitWindup
		return { Id = "Pursuit", Kind = "Leap", Motion = closer.Motion, Windup = W, Radius = 18, Damage = 22, Posture = 30,
			Depart = if closer.Depart then closer.Depart * W else nil, Travel = if closer.Depart then 50 * (1 - closer.Depart) else nil }
	end
	local function ahead(d) return e.Root.Position + flat(e.Root.CFrame.LookVector).Unit * d end
	forceMove("pursuit1", pursuitMove(1), ahead(36))

	-- (f) phase 2 MeteorPounce (16 Dec: the new P2 clip): his phase-2 skin and clips through the game's own phase calls,
	-- the same forced move, filmed as "pounce2" after a settle
	local okP2, p2Err = pcall(function()
		local Appearance = require(S:FindFirstChild("BossAppearance", true))
		local p2 = boss.Phases[2]
		Appearance.stage(e.Model, 2)
		Appearance.phase(e.Model, p2 and p2.AnimationSet, 2)
	end)
	info("phase 2 skin", { ok = okP2, err = if okP2 then nil else tostring(p2Err), phase = e.Model:GetAttribute("AsuraBossPhase") })
	stage("idle2") -- his phase-2 idle: the client takes the P2 skin's resting toe clearance from it
	local front2 = e.Root.Position + flat(e.Root.CFrame.LookVector).Unit * POUNCE_RANGE
	holdPlayer(front2, e.Root.Position)
	task.wait(SETTLE_SECONDS)
	stage("pounce2")
	local okStart2 = pcall(Attacks.start, id, table.clone(pounceMove), A.UserId, { [A.UserId] = true }, C.Now())
	local t2, saw2 = os.clock(), false
	while os.clock() - t2 < pounceMove.Windup + (pounceMove.Duration or 0) + 6 do
		task.wait(0.05)
		if e.Model:GetAttribute("AsuraBossAttack") then saw2 = true elseif saw2 and Attacks.lastImpact(id) == nil then break end
	end
	task.wait(2.5) -- the landing settle stays in the stage
	info("pounce2", { started = okStart2, ran = saw2, phase = e.Model:GetAttribute("AsuraBossPhase"), landed = vec(e.Root.Position) })
	-- (g) 17 Dec: phase 2 on its new idle: turns both ways, then one attack started from the idle (FeralClaws)
	stage("idle2b")
	task.wait(SETTLE_SECONDS)
	turnInPlace("turn3", 1)
	turnInPlace("turn4", -1)
	local attack2 = nil
	for _, a in (boss.Phases[2] and boss.Phases[2].Attacks) or {} do
		if a.Id == "FeralClaws" or (not attack2 and a.Id ~= "MeteorPounce") then attack2 = a end
	end
	local front3 = e.Root.Position + flat(e.Root.CFrame.LookVector).Unit * 14
	holdPlayer(front3, e.Root.Position)
	task.wait(SETTLE_SECONDS)
	stage("attack2")
	local okA2, sawA2 = false, false
	if attack2 then
		okA2 = pcall(Attacks.start, id, table.clone(attack2), A.UserId, { [A.UserId] = true }, C.Now())
		local t3 = os.clock()
		while os.clock() - t3 < attack2.Windup + (attack2.Duration or 0) + 6 do
			task.wait(0.05)
			if e.Model:GetAttribute("AsuraBossAttack") then sawA2 = true elseif sawA2 and Attacks.lastImpact(id) == nil then break end
		end
		task.wait(2)
	end
	stage(nil)
	info("attack2", { move = attack2 and attack2.Id, started = okA2, ran = sawA2 })
	-- 20 Dec (film 6): RidgeMaw and Pursuit in phase 2, then three light hits on him for the phase-2 hit hiss (BossVoiceCues Hit:2)
	local ridge = nil
	for _, a in (boss.Phases[2] and boss.Phases[2].Attacks) or {} do if a.Id == "RidgeMaw" then ridge = a end end
	forceMove("ridgemaw2", ridge, ahead(14))
	forceMove("pursuit2", pursuitMove(2), ahead(36))
	holdPlayer(ahead(10), e.Root.Position)
	stage("settle")
	task.wait(SETTLE_SECONDS)
	stage("hit2")
	local hits = {}
	for _ = 1, 3 do
		local okH, rH = pcall(C.ApplyArea, A.UserId, id, 1, 0, true)
		table.insert(hits, tostring(okH) .. ":" .. tostring(rH))
		task.wait(1.5)
	end
	task.wait(1.5)
	stage(nil)
	info("hit2", { hits = hits, phase = e.Model:GetAttribute("AsuraBossPhase") })

	event:FireClient(A, "Finish")
	assert(untilTrue(function() return report ~= nil end, 30), "client report")
	tracking = false

	-- server-side motion checks
	local srvOf = {}
	for _, st in result.stages do if st.server then srvOf[st.label] = st.server end end
	check(wArrived and (srvOf.walk and srvOf.walk.net or 0) >= WALK_STUDS * 0.8, "walk: he walked the straight line",
		{ seconds = r2(wt), net = srvOf.walk and srvOf.walk.net, travel = srvOf.walk and srvOf.walk.travel, speed = r2(walkSpeed) })
	check(rArrived and (srvOf.run and srvOf.run.net or 0) >= RUN_STUDS * 0.8, "run: he ran the straight line",
		{ seconds = r2(rt), net = srvOf.run and srvOf.run.net, travel = srvOf.run and srvOf.run.travel, speed = r2(runSpeed) })
	check(w2Arrived and (srvOf.walk2 and srvOf.walk2.net or 0) >= WALK_STUDS * 0.8, "walk2: he walked the second straight line",
		{ seconds = r2(w2t), net = srvOf.walk2 and srvOf.walk2.net, travel = srvOf.walk2 and srvOf.walk2.travel, speed = r2(walkSpeed) })
	for _, label in { "turn", "turn2", "turn3", "turn4" } do
		local tn = turns[label] or { turned = 0, travel = 99, seconds = 0 }
		check(tn.turned >= 170 and tn.travel <= 0.5, label .. ": 180 degrees in place with no travel",
			{ turnedDeg = math.round(tn.turned), travelStuds = r2(tn.travel), seconds = r2(tn.seconds), rate = turnRate })
	end
	check(finished, "pounce: a MeteorPounce ran to its end (" .. (if forced then "forced from the server" else "picked by the AI") .. ")",
		{ forced = forced, finished = finished, attacks = order })

	-- client paw checks, stage by stage
	local r = report
	info("client sample", { bones = r.bones, missing = r.missing, frames = r.frames, fps = r.fps, baseline = r.baseline, band = r.band })
	check(r.bones == true, "the client found Baize's four toe bones", { missing = r.missing, found = r.found })
	local function stats(label) return (r.stages or {})[label] end
	local function pawChecks(label, s)
		local w = s.worst or {}
		check((w.plants or 0) >= 1, label .. ": planted paws seen", { plants = w.plants, frames = s.frames, fps = s.fps })
		check(w.slideP90 ~= nil and w.slideP90 <= SLIDE_MAX, label .. ": a planted paw slides at most " .. r2(SLIDE_MAX) .. " studs (p90, worst paw)",
			{ slideP90 = w.slideP90, slideMax = w.slideMax, paw = w.slidePaw, driftP90 = w.driftP90 })
		check(w.sinkMax ~= nil and w.sinkMax <= SINK_MAX and (w.clearMin or -1) >= CLEAR_MIN,
			label .. ": a planted paw does not sink (drop <= " .. r2(SINK_MAX) .. ", never below the terrain)",
			{ sinkMax = w.sinkMax, paw = w.sinkPaw, clearMin = w.clearMin })
	end
	for _, label in { "idle", "walk", "run", "turn", "walk2", "turn2", "turn3", "turn4" } do
		local s = stats(label)
		if s then
			info(label .. " (client)", s)
			pawChecks(label, s)
		else
			check(false, label .. ": the client sampled this stage", nil)
		end
	end
	for _, label in { "walk", "run", "walk2" } do
		local s = stats(label)
		local clip = BOSS_ID .. "_P1_" .. (if label == "run" then "RunForward" else "WalkForward")
		check(s ~= nil and (s.clips or {})[clip] ~= nil, label .. ": the " .. clip .. " clip played", { clips = s and s.clips })
		for _, pair in { "fore", "hind" } do
			local f = s and s[pair]
			check(f ~= nil and f.ratioMedian ~= nil and f.ratioMedian <= RATIO_MAX,
				label .. ": " .. pair .. " pair, a planted paw slides a median <= 10% of the body's travel (FootPlants)",
				f and { plants = f.plants, ratioMedian = f.ratioMedian, ratioP90 = f.ratioP90, slideMedian = f.slideMedian,
					slideP90 = f.slideP90, sinkP90 = f.sinkP90, clearMin = f.clearMin, glideFrames = f.glideFrames, walkingFrames = f.walkingFrames })
		end
	end
	for _, label in { "turn", "turn2", "turn3", "turn4" } do
		local s = stats(label)
		local clips = s and s.clips or {}
		local ph = if label == "turn3" or label == "turn4" then "_P2_" else "_P1_"
		check(clips[BOSS_ID .. ph .. "TurnLeft"] ~= nil or clips[BOSS_ID .. ph .. "TurnRight"] ~= nil, label .. ": a TurnLeft or TurnRight clip played",
			{ clips = clips })
	end
	do -- 17 Dec: the phase-2 attack from the new idle
		local s = stats("attack2")
		if s then info("attack2 (client)", s); pawChecks("attack2", s) else check(false, "attack2: the client sampled this stage", nil) end
		check(s ~= nil and (s.clips or {})[BOSS_ID .. "_P2_FeralClaws"] ~= nil, "attack2: the P2 FeralClaws clip played", { clips = s and s.clips })
		local i2 = stats("idle2b")
		if i2 then info("idle2b (client)", i2); pawChecks("idle2b", i2) end
	end
	-- first against second: seconds from each stage's start until its gait clip carries the body (weight >= 0.9, time moving)
	info("clip takeover, first vs second (client, s after stage start)", { walk = (stats("walk") or {}).takeover, walk2 = (stats("walk2") or {}).takeover,
		turn = (stats("turn") or {}).takeover, turn2 = (stats("turn2") or {}).takeover })
	for ph, label in { "pounce", "pounce2" } do -- pounce2: phase 2, same checks (16 Dec)
		local s = stats(label)
		if s then
			info(label .. " (client)", s)
			if ph == 1 then info("pounce curve (client): server t, MeteorPounce TimePosition, weight", report.pounceCurve) end
			check((s.clips or {})[BOSS_ID .. "_P" .. ph .. "_MeteorPounce"] ~= nil, label .. ": the MeteorPounce clip played", { clips = s.clips })
			for _, part in { "before", "after" } do
				local p = (s.pounce or {})[part] or {}
				local name = label .. (if part == "before" then ", before launch" else ", after landing")
				check((p.plants or 0) >= 1, name .. ": planted paws seen", { plants = p.plants, rootLeftAfter = (s.pounce or {}).rootLeftAfter })
				check(p.slideP90 ~= nil and p.slideP90 <= SLIDE_MAX, name .. ": a planted paw slides at most " .. r2(SLIDE_MAX) .. " studs (p90)",
					{ slideP90 = p.slideP90, slideMax = p.slideMax, paw = p.slidePaw })
				check(p.sinkMax ~= nil and p.sinkMax <= SINK_MAX and (p.clearMin or -1) >= CLEAR_MIN, name .. ": a planted paw does not sink",
					{ sinkMax = p.sinkMax, clearMin = p.clearMin })
			end
		else
			check(false, label .. ": the client sampled this stage", nil)
		end
	end
	info("stage times (client, server clock)", r.stageTimes)
	info("feed: root arrivals and gait speed estimates (client)", r.feed)
	info("pivot: paw centroid in the root frame, idle (client)", r.pivot)
	info("idle footing: each toe and the Root bone in the root frame (client; fits studs per rig unit and the turn pivot)", { paws = r.idlePaws, rootBone = r.rootBone })

	C.SetMotionLimits(id, (boss :: any).MoveSpeedCap, (boss :: any).TurnRate, (boss :: any).Colossal == true, (boss :: any).NeutralTurnRate, (boss :: any).MotionRamp, (boss :: any).StopRamp)
	AI.DespawnBoss(boss.Id)
	if A.Parent then event:FireClient(A, "Release") end
end, debug.traceback)

RS:SetAttribute("BaizeGaitQA_Stage", nil)
result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[BaizeGait] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[BaizeGait RESULT] " .. encoded)
-- A recording: EndTest ends Play at once, and a video capture still running then is lost. With ReplicatedStorage attribute
-- BaizeGaitQA_HoldEnd = N the harness waits up to N seconds first, or until BaizeGaitQA_EndNow is set
-- (baize_gait.py release), so the capture is stopped in Play.
local hold = tonumber(RS:GetAttribute("BaizeGaitQA_HoldEnd")) or 0
if hold > 0 then
	print(string.format("[BaizeGait] HOLD up to %d s before EndTest: stop the capture, then release", hold))
	local until_ = os.clock() + math.min(hold, 600)
	repeat task.wait(0.25) until RS:GetAttribute("BaizeGaitQA_EndNow") == true or os.clock() > until_
end
pcall(function() STS:EndTest(encoded) end)
