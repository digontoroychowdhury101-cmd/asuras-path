--!nonstrict
-- Unmapped Studio-only harness (post-F26 step 2, omnidirectional combat). Two real local clients through
-- StudioTestService in a casual Colosseum duel on the Promenade; both fighters strike through the shared
-- CharacterService path. Clients fire the production ActionIntent remote with their own aim; the server
-- places the fighters, forces Jian on both and cues the defender's dodge/deflect from the attacker's
-- windup. Evidence type: 2-client Studio diagnostic (seeded placement and cue timing, real client
-- remotes and client-owned bodies; no human input). Launch: insert this, OmniPvP.client.luau (as a
-- LocalScript in StarterPlayerScripts) and a RemoteEvent "OmniPvPQA" in ReplicatedStorage into the open
-- place (never save), then run game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {}).
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("OmniPvPQA", 15)
if not event then return end

local ready, observed, terrainSeen = {}, {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = data
	elseif op == "TerrainSeen" then terrainSeen[p.UserId] = true
	elseif op == "Observed" then observed[p.UserId] = observed[p.UserId] or {}; table.insert(observed[p.UserId], data) end
end)
local result = { kind = "2-client Studio diagnostic: casual Promenade duel, production ActionIntent remotes, seeded placement/cues; no human input", checks = {}, info = {} }
local function check(ok, name, details)
	-- at: wall-clock seconds, joined afterwards with the operator's CPU / free-RAM log for this row
	table.insert(result.checks, { name = name, passed = ok == true, details = details, at = DateTime.now().UnixTimestamp })
	print(string.format("[OmniPvP] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
-- Information rows are reported but never counted in the pass total.
local function info(name, details)
	table.insert(result.info, { name = name, details = details, at = DateTime.now().UnixTimestamp })
	print(string.format("[OmniPvP] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = workspace:GetServerTimeNow() + seconds -- wall time, not os.clock
	repeat if fn() then return true end task.wait(0.1) until workspace:GetServerTimeNow() > deadline
	return false
end

local ok, err = xpcall(function()
	local joined = untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() >= 2 end, 420)
	assert(joined, string.format("two players (have %d, server ready %s)", #Players:GetPlayers(), tostring(workspace:GetAttribute("AsuraReady"))))
	local S = game.ServerScriptService.AsurasPath.Services
	local C = require(S.CharacterService)
	local Coliseum = require(S.ColosseumService)
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	local A, B = list[1], list[2]
	-- Terrain builds in Studio's process for the first minutes of a Play (clients at 8-11 fps, perf-lag 11 Dec): no timing before it is done.
	local perf, buildFrom = game.ReplicatedStorage:WaitForChild("AsurasPath"):WaitForChild("Perf", 60), workspace:GetServerTimeNow()
	local built = perf ~= nil and untilTrue(function() local t = perf:GetAttribute("TerrainTotal") or 0
		return t > 0 and (perf:GetAttribute("TerrainDone") or 0) >= t end, 600)
	check(built, "terrain built before any timed row (Perf TerrainDone = TerrainTotal)", { seconds = math.floor(workspace:GetServerTimeNow() - buildFrom) })
	local handshake = untilTrue(function() return ready[A.UserId] and ready[B.UserId] end, 300)
	local booted = handshake and ready[A.UserId].ok == true and ready[B.UserId].ok == true
	check(booted, "two real clients booted (each reported AsuraClientReady, not a timeout)", { A = handshake and ready[A.UserId].ok, B = handshake and ready[B.UserId].ok })
	assert(booted, "client bootstraps")
	-- Gate on load, not a clock (orchestrator 14 Dec): the challenge waits until both clients see the terrain built.
	local seenFrom = workspace:GetServerTimeNow()
	local seen = untilTrue(function() return terrainSeen[A.UserId] and terrainSeen[B.UserId] end, 600)
	check(seen, "both clients see the terrain built (Perf TerrainDone = TerrainTotal) before the challenge",
		{ A = terrainSeen[A.UserId] == true, B = terrainSeen[B.UserId] == true, seconds = math.floor(workspace:GetServerTimeNow() - seenFrom) })
	assert(seen, "clients still building terrain")

	local events = {}
	C.Subscribe(function(e) table.insert(events, { k = e.Kind, s = e.Source, t = e.Target, v = e.Value }) end)
	local function count(kind, source, target, from)
		local n = 0
		for i = from + 1, #events do
			local e = events[i]
			if e.k == kind and (source == nil or e.s == source) and (target == nil or e.t == target) then n += 1 end
		end
		return n
	end

	local ring
	for _, r in Coliseum.GetRings() do if (r.Id or r.Name) == "Ring_SanctuaryPromenade" then ring = r end end
	assert(ring, "Promenade ring")
	local center = ring.Center
	local function thresh(player, slot)
		local frame = CFrame.new(center) * CFrame.Angles(0, math.rad(ring.Yaw), 0)
		local d = ring.Apothem + 1 + ring.Band * 0.5
		local pos = (frame * CFrame.new(if slot == 1 then 3 else -3, 3.2, if slot == 1 then d else -d)).Position
		local f = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z))
		C.Teleport(player.UserId, f); event:FireClient(player, "Position", f)
	end
	-- A loaded machine can land a client's own move late, and the server then refuses the challenge (not on the
	-- threshold yet). Place and challenge again, up to five times; the first try is the one earlier runs made.
	local allocated, attempts = false, 0
	while not allocated and attempts < 5 do
		attempts += 1
		thresh(A, 1); thresh(B, 2)
		task.wait(2)
		event:FireClient(A, "Challenge", B.UserId)
		allocated = untilTrue(function() return Coliseum.IsInMatch(A.UserId) and Coliseum.IsInMatch(B.UserId) end, if attempts == 1 then 20 else 8)
	end
	-- On a refusal, say why: the server's answer to each client and how far each stands from the ring.
	local refused = nil
	if not allocated then
		refused = { attempts = attempts, answers = {}, studsFromRing = {} }
		for slot, p in { A, B } do
			local who = if slot == 1 then "A" else "B"
			for _, m in observed[p.UserId] or {} do
				if m.action == "ChallengeResult" or m.action == "Challenge" then
					table.insert(refused.answers, string.format("%s %s ok=%s err=%s", who, tostring(m.action), tostring(m.ok), tostring(m.err)))
				end
			end
			local e = C.GetEntity(p.UserId)
			refused.studsFromRing[who] = if e then math.round((e.Root.Position - center).Magnitude * 10) / 10 else "no entity"
		end
	end
	check(allocated, "challenge / accept allocates both duelists", if allocated and attempts > 1 then { attempts = attempts } else refused)
	assert(allocated, "no duel began: the challenge was not accepted, so the rows after it would be swings outside a match")
	check(untilTrue(function()
		local function fighting(p) for _, m in observed[p.UserId] or {} do if m.phase == "Fighting" then return true end end return false end
		return fighting(A) and fighting(B)
	end, 120), "countdown reaches Fighting on both duelists (120 s allowed on a loaded machine)")

	local a, b = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
	C.ForceWeapon(A.UserId, "Jian"); C.ForceWeapon(B.UserId, "Jian")
	a.Fighter.KOProtected, b.Fighter.KOProtected = true, true
	local y = center.Y + 3.4
	local function reset()
		for _, e in { a, b } do
			local f = e.Fighter
			f.ActiveHP, f.RecoverableHP, f.PermanentDeficit, f.Posture, f.Stamina = f.MaxHP, 0, 0, 0, f.MaxStamina
		end
	end
	-- A at +Z facing -Z; B `gap` studs away at `deg` degrees round from A's facing.
	local function place(gap, deg)
		local pa = Vector3.new(center.X, y, center.Z + 2)
		local r = math.rad(deg)
		local pb = pa + Vector3.new(-math.sin(r), 0, -math.cos(r)) * gap
		local fa = CFrame.lookAt(pa, pa + Vector3.new(0, 0, -1))
		local fb = CFrame.lookAt(pb, Vector3.new(pa.X, pb.Y, pa.Z))
		C.Teleport(A.UserId, fa); C.Teleport(B.UserId, fb)
		event:FireClient(A, "Position", fa); event:FireClient(B, "Position", fb)
		task.wait(0.6)
		reset()
	end
	local function act(player, action, x, z)
		local e = C.GetEntity(player.UserId)
		event:FireClient(player, "Act", { action = action, x = x, z = z, seq = e and e.LastSeq or 0 })
	end
	local function idle(e) return untilTrue(function() return e.Fighter.State == "Idle" end, 3) end
	-- How a player's first intent sent after `seq` ended (CharacterService AsuraIntent: seq:status:reason:tick), or "none".
	local function intentAfter(player, seq)
		for _, record in string.split(player:GetAttribute("AsuraIntent") or "", ";") do
			if (tonumber(string.match(record, "^(%d+):")) or 0) > seq then return record end
		end
		return "none"
	end
	local function flatGap(p, q)
		local d = p - q
		return Vector3.new(d.X, 0, d.Z).Magnitude
	end
	local function toward(from, to)
		local d = to.Root.Position - from.Root.Position
		local flat = Vector3.new(d.X, 0, d.Z).Unit
		return flat.X, flat.Z
	end

	-- 1. Aim apart from facing: B stands 90 degrees to A's side and A's light aimed at B lands; with B straight
	-- ahead, the same light aimed 35 degrees beside B whiffs. So the aim, not the body's facing, decides.
	place(4.5, 90); idle(a)
	local mark, hp, sideSeq = #events, b.Fighter.ActiveHP, a.LastSeq or 0
	act(A, "Light", toward(a, b))
	check(untilTrue(function() return count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark) > 0 end, 3), "a light aimed at B, who stands 90 degrees to A's side, hits", { before = hp, after = b.Fighter.ActiveHP, intent = intentAfter(A, sideSeq) })
	-- Point blank (batch 9): the blade starts 4.2 studs ahead of the root, so before the arm was swept a light pressed
	-- this close passed through the foe. Fails on builds before batch 9.
	-- The gap is read at the press; a placement that drifted more than 0.4 studs (a paging client settling late) is redone, twice at most.
	local pressGap
	for _ = 1, 3 do
		place(2.5, 0); idle(a)
		pressGap = flatGap(a.Root.Position, b.Root.Position)
		if math.abs(pressGap - 2.5) <= 0.4 then break end
	end
	mark = #events
	act(A, "Light", toward(a, b))
	check(math.abs(pressGap - 2.5) <= 0.4 and untilTrue(function() return count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark) > 0 end, 3), "the same light from 2.5 studs hits (point blank)",
		{ whiffs = count("Whiff", A.UserId, nil, mark), pressGap = math.floor(pressGap * 10 + 0.5) / 10, gapAfter = math.floor(flatGap(a.Root.Position, b.Root.Position) * 10 + 0.5) / 10 })
	place(4.5, 0); idle(a)
	mark = #events
	local x, z = toward(a, b)
	local r = math.rad(35)
	act(A, "Light", x * math.cos(r) - z * math.sin(r), x * math.sin(r) + z * math.cos(r))
	task.wait(0.6)
	local landed = count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark)
	check(count("Whiff", A.UserId, nil, mark) > 0 and landed == 0, "facing B, a light aimed 35 degrees beside B whiffs (true miss)", { whiffs = count("Whiff", A.UserId, nil, mark), landed = landed })
	local yaw = tonumber(string.match(a.Model:GetAttribute("AsuraStrike") or "", "^[^|]+|[^|]+|[^|]+|([^|]+)"))
	check(yaw ~= nil, "A's committed strike record replicated", a.Model:GetAttribute("AsuraStrike"))

	-- 2. Spin exploit: B stands behind A; A aims away and its client spins the body to face B mid-swing.
	place(3.5, 180); idle(a)
	mark = #events
	act(A, "Light", 0, -1)
	event:FireClient(A, "Spin", { target = b.Root.Position, seconds = 0.4 })
	-- The spin must really reach the server's copy of the body, or the row proves nothing: the most A's look turned toward B.
	local turned = -1
	local spinEnds = workspace:GetServerTimeNow() + 0.4
	repeat
		task.wait()
		local d = b.Root.Position - a.Root.Position
		local flat = Vector3.new(d.X, 0, d.Z).Unit
		local look = a.Root.CFrame.LookVector
		turned = math.max(turned, Vector3.new(look.X, 0, look.Z).Unit:Dot(flat))
	until workspace:GetServerTimeNow() > spinEnds
	task.wait(0.3)
	local struck = count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark)
	check(turned > 0.8 and struck == 0 and count("Whiff", A.UserId, nil, mark) > 0, "a client spinning its body mid-swing to face B (behind it) cannot strike B", { turnedDot = math.round(turned * 100) / 100, struck = struck, whiffs = count("Whiff", A.UserId, nil, mark) })

	-- 3. Dodge and deflect against A's heavy, cued from the server when A's windup is seen.
	-- Information only, so the same harness runs on builds before and after the Dec 2026 combat rules: what a
	-- dodged heavy paid back (the Evade event's value), and how B's Light pressed straight after its deflect
	-- or its dodge resolved on A.
	local ripostes, counters = {}, {}
	local function paid(from)
		local most = 0
		for i = from + 1, #events do
			local e = events[i]
			if e.k == "Evade" and e.s == B.UserId and e.t == A.UserId and type(e.v) == "number" then most = math.max(most, e.v) end
		end
		return most
	end
	local function cued(action, lead, tries)
		-- A try counts only when A's heavy started (an attack that would have hit); a void try is reported with A's own
		-- intent record and replaced, up to two extra attempts.
		local good, outcomes, valid, attempts = 0, {}, 0, 0
		while valid < tries and attempts < tries + 2 do
			attempts += 1
			place(4.5, 0); idle(a); idle(b)
			mark = #events
			local heavySeq = a.LastSeq or 0
			-- How a deflect cue landed, as the server saw it: the press stamp against the heavy's first active frame. A
			-- deflect parries a contact 0 to 0.10 s after its press, so press=-0.09 is the cue and press=+0.05 came late.
			local impact, pressedBefore, defendSeq = nil, b.Fighter.DeflectPressedAt, nil
			act(A, "Heavy", toward(a, b))
			if untilTrue(function() return a.Fighter.State == "Startup" end, 2) then
				impact = a.Fighter.MoveStart + a.Fighter.Move.Timing.StartupSeconds
				untilTrue(function() return C.Now() >= impact - lead end, 1)
				defendSeq = b.LastSeq or 0
				if action == "Dash" then
					local sx, sz = toward(b, a)
					act(B, "Dash", -sz, sx)
				else
					act(B, "Deflect")
				end
			end
			if action == "Deflect" and untilTrue(function() return count("DeflectSpark", B.UserId, A.UserId, mark) > 0 end, 0.6) then
				local at = #events
				act(B, "Light", toward(b, a))
				task.wait(0.7)
				table.insert(ripostes, if count("Hit", B.UserId, A.UserId, at) + count("CounterHit", B.UserId, A.UserId, at) > 0 then "hit"
					elseif count("Block", B.UserId, A.UserId, at) + count("DeflectSpark", A.UserId, B.UserId, at) > 0 then "guarded"
					elseif count("Whiff", B.UserId, nil, at) > 0 then "whiff" else "none")
			elseif action == "Dash" and untilTrue(function() return count("Evade", B.UserId, A.UserId, mark) + count("Whiff", A.UserId, nil, mark) > 0 end, 0.6) then
				-- The dodge avoided the heavy, either through its invulnerable frames (an Evade, paid) or by leaving its reach
				-- (A whiffs, unpaid). Both are read: on a loaded machine the cue lands early and every dodge is the second kind.
				local paid = count("Evade", B.UserId, A.UserId, mark) > 0
				-- B's client presses Light at A the moment the dodge is seen, aimed from where that client sees
				-- both bodies. Read when the Light goes active: the gap, how far B has travelled, and A's state.
				local at, from = #events, b.Root.Position
				-- B's state and time into it at the cue, and the Light's own end (CharacterService AsuraIntent: seq:status:reason:tick)
				local cuedIn = string.format("cued=%s+%.3f", b.Fighter.State, C.Now() - b.Fighter.StateStart)
				local seqBefore, startBefore = b.LastSeq or 0, b.Fighter.MoveStart
				event:FireClient(B, "Strike", { action = "Light", target = A.UserId, seq = seqBefore })
				-- Every frame on sim time: a 0.1 s poll can miss a light's ~33 ms active span (Codex, 11 Dec). A new MoveStart is a started move.
				local live, deadline = false, C.Now() + 0.6
				repeat
					task.wait()
					live = b.Fighter.MoveStart ~= startBefore and b.Fighter.Move ~= nil and b.Fighter.Move.Kind == "Light"
				until live or C.Now() > deadline
				local where = string.format("gap=%.1f moved=%.1f foe=%s", flatGap(a.Root.Position, b.Root.Position), flatGap(b.Root.Position, from), a.Fighter.State)
				task.wait(0.5)
				local result = if not live then "not started"
					elseif count("CounterHit", B.UserId, A.UserId, at) > 0 then "counter"
					elseif count("Hit", B.UserId, A.UserId, at) > 0 then "hit"
					elseif count("Block", B.UserId, A.UserId, at) + count("DeflectSpark", A.UserId, B.UserId, at) > 0 then "guarded"
					elseif count("Whiff", B.UserId, nil, at) > 0 then "whiff" else "none"
				-- The Light's own terminal: the first intent record past the seq B held at the cue (the client sends seqBefore + 1 or more).
				local light = intentAfter(B, seqBefore)
				table.insert(counters, (if paid then "paid, " else "unpaid, ") .. result .. " " .. where .. " " .. cuedIn .. " light=" .. light)
			else
				task.wait(0.8)
			end
			local hit = count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark)
			-- A dodge counts when the dash executed and the heavy did not land: its i-frames absorbed the contact (Evade) or it
			-- left reach (A whiffs). The control heavy below shows the undodged heavy lands. A dash intent that expired never
			-- moved B, so that try is void (a late cue on a loaded machine), like a heavy that never started.
			local defended = if defendSeq then intentAfter(B, defendSeq) else "not sent"
			local expired = action == "Dash" and string.match(defended, "^%d+:Expired:") ~= nil
			if impact ~= nil and not expired then valid += 1 end
			local okay = impact ~= nil and not expired and if action == "Dash" then hit == 0 and string.match(defended, "^%d+:Executed:") ~= nil
					and count("Evade", B.UserId, A.UserId, mark) + count("Whiff", A.UserId, nil, mark) > 0
				else count("DeflectSpark", B.UserId, A.UserId, mark) > 0
			if okay then good += 1 end
			table.insert(outcomes, string.format("hit=%d evade=%d whiff=%d deflect=%d block=%d paid=%.1f", hit, count("Evade", B.UserId, A.UserId, mark), count("Whiff", A.UserId, nil, mark), count("DeflectSpark", B.UserId, A.UserId, mark), count("Block", B.UserId, A.UserId, mark), paid(mark))
				.. (if impact == nil then " VOID heavy=not started A=" .. a.Fighter.State .. " Aintent=" .. intentAfter(A, heavySeq)
					elseif action == "Deflect" then (if b.Fighter.DeflectPressedAt ~= pressedBefore then string.format(" press=%+.3f", b.Fighter.DeflectPressedAt - impact) else " press=never")
					else "")
				.. (if expired then " VOID dash expired" else "") .. " intent=" .. defended)
		end
		return good, outcomes, valid
	end
	-- Control: the same heavy from the same spot, undefended, lands. Without it a dodge row could pass on a heavy that never reached.
	place(4.5, 0); idle(a); idle(b)
	mark = #events
	local controlSeq = a.LastSeq or 0
	act(A, "Heavy", toward(a, b))
	check(untilTrue(function() return count("Hit", A.UserId, B.UserId, mark) + count("CounterHit", A.UserId, B.UserId, mark) > 0 end, 3), "control: A's heavy from 4.5 studs, undefended, hits B",
		{ whiffs = count("Whiff", A.UserId, nil, mark), intent = intentAfter(A, controlSeq) })
	local dodges, dodgeLog, dodgeTries = cued("Dash", 0.16, 3)
	check(dodges >= 2 and dodgeTries == 3, "B's client dodge, cued at A's heavy windup, evades (i-frames or out of reach; 2 of 3 valid tries needed)", { evaded = dodges, tries = dodgeTries, outcomes = dodgeLog })
	info("B's light straight after its dodge, aimed by its client", counters)
	-- Stated rate: 3 of 4. Each outcome names the deflect intent's own end, so a miss says whether the press was refused,
	-- expired or landed late (press=+x) or early (press<-0.10).
	local deflects, deflectLog, deflectTries = cued("Deflect", 0.09, 4)
	check(deflects >= 3 and deflectTries == 4, "B's client deflect, cued at A's heavy windup, parries (3 of 4 valid tries needed)", { parried = deflects, tries = deflectTries, outcomes = deflectLog })
	info("B's light straight after its deflect", ripostes)

	-- 4. Air: one light and no heavy per airtime; the landing costs move-less recovery.
	place(6, 0); idle(a)
	mark = #events
	-- Touching down clears the air counters and a jump lasts about half a second, so they are sampled every
	-- frame from the jump on. One read after the presses (8 Dec 2026) came after the landing and saw zeros.
	local most, owedSeen, airHeavy = 0, false, false
	local watch = Run.Heartbeat:Connect(function()
		local air = a.Omni.Air
		most = math.max(most, air.Attacks)
		owedSeen = owedSeen or air.Landing
		-- The counter only counts lights, so a heavy started in the air is caught here directly.
		local move = a.Fighter.Move
		airHeavy = airHeavy or (air.Airborne and move ~= nil and move.Kind ~= "Light" and (a.Fighter.State == "Startup" or a.Fighter.State == "Active"))
	end)
	event:FireClient(A, "Jump")
	untilTrue(function() return a.Omni.Air.Airborne end, 1.5)
	local airborne = a.Omni.Air.Airborne
	act(A, "Light", 0, -1); task.wait(0.18); act(A, "Light", 0, -1); task.wait(0.05); act(A, "Heavy", 0, -1)
	task.wait(0.15)
	local stillUp = a.Omni.Air.Airborne
	local landed = untilTrue(function() return a.Fighter.State == "Recovery" and a.Fighter.Move == nil end, 2)
	watch:Disconnect()
	check(airborne and most == 1 and not airHeavy and owedSeen and landed, "one air light only, no heavy in the air, then a move-less landing recovery", { airborne = airborne, attacks = most, airHeavy = airHeavy, owed = owedSeen, landed = landed, airborneAfterPresses = stillUp })
	info("air sequence strikes recorded", { whiffs = count("Whiff", A.UserId, nil, mark), hits = count("Hit", A.UserId, B.UserId, mark) })

	info("network round trip (Studio local)", { A = A:GetNetworkPing(), B = B:GetNetworkPing() })
end, debug.traceback)

result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
result.total = #result.checks
result.passed = ok and failed == 0
print(string.format("[OmniPvP] %d of %d checks passed%s", #result.checks - failed, #result.checks, if ok then "" else " (aborted: " .. tostring(err) .. ")"))
local encoded = Http:JSONEncode(result)
print("[OmniPvP RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
