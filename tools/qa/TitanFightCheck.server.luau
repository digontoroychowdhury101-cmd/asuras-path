--!nonstrict
-- Studio-only QA (Combat Systems, 10 Dec 2026): Cairn's fight at scale 5.8 in the Underhall, one client in Play solo, for the
-- recorded check with the agy and Codex critique. Injected in memory by tools/qa/titan_fight_check.py; nothing is saved.
-- Phases, each started by the driver (ReplicatedStorage TitanFightQA_Go = name) so a video capture can start first:
--   stand : the player stands still where he engages them; his blows land (Hit events on the player)
--   move  : the client walks the player in a circle round him (24 studs): his reach and lead on a moving foe, his turn rate
--   guard : the player holds guard; his lights are guarded, his perilous specials still land
--   pocket: the player stands behind the east pillar row; he answers with specials that reach it, without wedging on a pillar
--   answer: each special gets its listed answer (BossEncounterRules.classify): a slide dash through CryptHand's contact, and the
--           client's jump, double jump and glide (the game's own movement numbers) over each WorldTremor ring and MagmaWake;
--           guard is held in between, so his fists meet it. Each hit logs the player's height above the floor (alt).
--   stone : HeaveStone (TitanRock, not yet in his fight) thrown at the player 50 studs off, four times: a held guard, then a
--           Deflect pressed 0.05 s before the stone lands, alternating. Its Block, DeflectSpark or Hit events carry move Hurl.
--   wipe  : last phase only. The harness's Titan goes; the player opens his fog gate with Interact, stands unguarded and
--           unprotected until KO, and the gate fight's end (BossReset, wipe) is logged. Up to 90 s.
-- Before each phase and each thrown stone his attack and the player's stun are waited out and the player's posture cleared.
-- Every phase logs boss cues (BossTaunt, BossReset...) with the BossVoiceCues beat and the voice key each would play.
-- Phases run: ReplicatedStorage TitanFightQA_Phases (comma list, set by the driver), else stand,move,guard,pocket.
-- The player is KO-protected except in wipe. Status: ReplicatedStorage TitanFightQA_Status ("ready:<phase>", "run:<phase>", "done"); the result JSON is
-- printed as "[TitanFight RESULT] {json}" and returned through EndTest once the driver sets TitanFightQA_EndNow.
-- Evidence type: seeded Studio diagnostic.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Http = game:GetService("HttpService")
local STS = game:GetService("StudioTestService")

local PHASE_SECONDS = 26
local PILLARS = { { 106, 78 }, { 106, 2 }, { 106, -74 } } -- the east row, hall-relative (OverworldService)
local result = { kind = "Seeded Studio diagnostic: Cairn's fight at scale 5.8 in the Underhall, one client (Play solo)", info = {}, phases = {} }
local function status(text: string)
	RS:SetAttribute("TitanFightQA_Status", text)
	print("[TitanFight] " .. text)
end
local function untilTrue(fn, seconds: number): boolean
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.25) until os.clock() > deadline
	return false
end
local function r1(x: number): number return math.round(x * 10) / 10 end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 1 end, 900), "player joined")
	local S = SSS:WaitForChild("AsurasPath")
	local C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Layout = require(RS.AsurasPath.Shared.UnderhallLayout)
	local A = Players:GetPlayers()[1]
	local PID = A.UserId
	assert(untilTrue(function() return C.GetEntity(PID) ~= nil end, 300), "player entity")
	local boss = World.Bosses.SlumberingTitan
	local waiter = SSS:FindFirstChild("QA_SiteWait")
	if waiter then
		local w = require(waiter).hold({ players = { A }, area = "Forest", timeout = 900,
			site = CFrame.new(boss.Spawn.X, boss.Spawn.Y + 2, boss.Spawn.Z + 16) })
		result.info.siteWait = { ok = w.ok, seconds = w.seconds }
	end
	local hall
	local built = untilTrue(function()
		hall = workspace:FindFirstChild("TitanUnderhall", true)
		return hall ~= nil and hall:GetAttribute("UnderhallBuilt") == true
	end, 600)
	result.info.hallBuilt = built
	assert(built, "the Underhall was not built")
	local o = Layout.Origin
	local floor = o[2] + Layout.FloorTop
	local function at(x: number, z: number): Vector3 return Vector3.new(o[1] + x, floor + 3, o[3] + z) end

	C.GetEntity(PID).Fighter.KOProtected = true
	-- A teleport can be undone while the client still loads (11 Dec v580: the player stayed in the forest), so it is repeated
	-- until the player stands in the hall.
	local function place(cf: CFrame)
		result.info.placed = untilTrue(function()
			local root = C.GetEntity(PID).Root
			if (root.Position - cf.Position).Magnitude < 8 then return true end
			C.Teleport(PID, cf)
			task.wait(1)
			return false
		end, 30)
	end
	place(CFrame.lookAt(at(0, -20), at(0, 0)))
	assert(result.info.placed, "the player could not be placed in the hall")
	task.wait(2)
	local id = AI.SpawnBoss(boss.Id, { PID })
	assert(id, "the Titan did not spawn")
	local e = C.GetEntity(id)
	assert(e, "no Titan entity")
	local Attacks = require(S:FindFirstChild("BossAttackService", true))
	local heave
	for _, row in require(RS.AsurasPath.Shared.BossAttackCatalog).TitanRock do if row.Id == "HeaveStone" then heave = row end end
	local VoiceCues = require(RS.AsurasPath.Shared.BossVoiceCues)
	result.info.titan = { scale = e.Model:GetScale(), at = { r1(e.Root.Position.X - o[1]), r1(e.Root.Position.Z - o[3]) } }

	-- Logs for the phase that runs: events touching the player, his attack starts, his ground path (hall-relative).
	local log, lastMove
	C.Subscribe(function(event)
		local me = C.GetEntity(PID)
		if log and me and (event.Target == PID or event.Source == PID) then
			table.insert(log.events, { t = r1(os.clock() - log.t0), kind = event.Kind, source = if event.Source == PID then "player" else "titan",
				value = r1(event.Value or 0), move = e.Model:GetAttribute("AsuraBossAttack"), tell = lastMove,
				alt = r1(me.Root.Position.Y - (floor + 3)), apart = r1((me.Root.Position - e.Root.Position).Magnitude) })
		end
	end)
	-- Boss cues in a phase with the voice key each would play: the lines are silent until the uploads, so this log is the evidence.
	local cue = C.Cue
	C.Cue = function(kind: string, source: number, payload: { [string]: any })
		if log and string.sub(kind, 1, 4) == "Boss" then
			local beat = VoiceCues.beat(kind, payload or {})
			table.insert(log.cues, { t = r1(os.clock() - log.t0), kind = kind, beat = beat, wipe = (payload or {}).wipe,
				keys = if beat then VoiceCues.pick(boss.Id, beat) else nil })
			if kind == "BossReset" or kind == "BossDefeated" then log.ended = os.clock() end
		end
		return cue(kind, source, payload)
	end
	-- Waits out his attack and the player's stun, then clears the player's posture, so a phase or a throw never inherits the
	-- last one's stance meter (11 Dec: MagmaWake left 95 and broke the first guarded stone).
	local function settle()
		untilTrue(function()
			local state = C.GetEntity(PID).Fighter.State
			return e.Model:GetAttribute("AsuraBossAttack") == nil and state ~= "StanceBroken" and state ~= "Hitstun" and state ~= "GuardBroken"
		end, 15)
		C.GetEntity(PID).Fighter.Posture = 0
	end
	local function phase(name: string, setup: (() -> ())?)
		status("ready:" .. name)
		assert(untilTrue(function() return RS:GetAttribute("TitanFightQA_Go") == name end, 900), "driver started " .. name)
		if setup then setup() end
		settle()
		task.wait(2)
		status("run:" .. name)
		log = { name = name, t0 = os.clock(), events = {}, attacks = {}, path = {}, answers = {}, cues = {} }
		if name == "wipe" and result.info.wipeEntry and result.info.wipeEntry.mockStore then C.GetEntity(PID).Fighter.KOProtected = false end
		local lastTell, busySince, ends = nil, nil, {}
		local guard, answer = name == "guard", name == "answer"
		local thrown, nextThrow = 0, 0
		local acting = 0 -- the answer phase: until this server time the player is dashing or in the air, guard down
		local stop = os.clock() + (if name == "wipe" then 90 else PHASE_SECONDS)
		while os.clock() < stop and not (log.ended and os.clock() > log.ended + 3) do
			if guard or (answer and workspace:GetServerTimeNow() > acting) then C.SetGuard(PID, true) end
			if name == "stone" and thrown < 4 and C.Now() > nextThrow and e.Model:GetAttribute("AsuraBossAttack") == nil then
				settle()
				thrown += 1
				local mode = if thrown % 2 == 1 then "guard" else "deflect"
				C.SetGuard(PID, mode == "guard")
				Attacks.start(id, heave, PID, { [PID] = true }, C.Now())
				local release = tonumber(string.match(e.Model:GetAttribute("AsuraTelegraph") or "", "|([%d%.]+)$"))
				local land = (release or C.Now() + heave.Windup) + (heave.Flight or 1)
				nextThrow = land + 2.5
				table.insert(log.answers, { move = "HeaveStone", mode = mode, t = r1(os.clock() - log.t0), landIn = r1(land - C.Now()) })
				if mode == "deflect" then
					task.delay(math.max(0, land - 0.05 - C.Now()), function()
						table.insert(log.answers, { move = "HeaveStone", t = r1(os.clock() - log.t0), deflectPushed = C.PushIntent(PID, "Deflect") })
					end)
				end
			end
			local tell = e.Model:GetAttribute("AsuraTelegraph")
			if tell and tell ~= lastTell then
				local _, move, impact = string.match(tell, "^(%w+)|(%w+)|([%d%.]+)")
				lastMove = move
				table.insert(log.attacks, { t = r1(os.clock() - log.t0), move = move })
				impact = tonumber(impact)
				if answer and impact and (move == "CryptHand" or move == "WorldTremor" or move == "MagmaWake") then
					local me = C.GetEntity(PID).Root.Position
					local away = (me - e.Root.Position) * Vector3.new(1, 0, 1)
					if move == "CryptHand" then
						-- Inside the dash's invulnerable start (Movement.DashInvulnerable 0 to 0.10 s), sideways to his reach
						local side = Vector3.new(-away.Z, 0, away.X).Unit
						acting = impact + 0.4
						task.delay(math.max(0, impact - 0.04 - workspace:GetServerTimeNow()), function()
							C.SetGuard(PID, false)
							table.insert(log.answers, { move = move, t = r1(os.clock() - log.t0), pushed = C.PushIntent(PID, "Dash", nil, side.X, side.Z) })
						end)
					else
						-- A ring meets the player at impact + pulse + distance / speed; the jump is timed so its double jump and
						-- glide hold the player highest then (about 0.6 s after leaving the ground). The ritual starts at impact.
						local a = nil
						for _, row in require(RS.AsurasPath.Shared.BossAttackCatalog).Titan do if row.Id == move then a = row end end
						local hops = {}
						if move == "WorldTremor" then
							for pulse = 0, (a.Repeats or 1) - 1 do
								table.insert(hops, impact + pulse * (a.Interval or 1) + away.Magnitude / (a.Speed or 36) - 0.6)
							end
						else
							table.insert(hops, impact - 0.45) -- in the air and above the burn when it starts
						end
						acting = hops[#hops] + (if move == "MagmaWake" then 4.5 else 1.4)
						C.SetGuard(PID, false)
						RS:SetAttribute("TitanFightQA_Hop", Http:JSONEncode({ move = move, at = hops, glide = if move == "MagmaWake" then 3.5 else 0.45 }))
						table.insert(log.answers, { move = move, t = r1(os.clock() - log.t0), hops = #hops, height = a.Height, firstIn = r1(hops[1] - workspace:GetServerTimeNow()) })
					end
				end
			end
			lastTell = tell
			local busy = e.Model:GetAttribute("AsuraBossAttack") ~= nil
			if busy and not busySince then busySince = os.clock() end
			if not busy and busySince then table.insert(ends, r1(os.clock() - log.t0)); busySince = nil end
			local p = e.Root.Position
			local look = e.Root.CFrame.LookVector
			table.insert(log.path, { r1(p.X - o[1]), r1(p.Z - o[3]), math.round(math.deg(math.atan2(look.X, look.Z))) })
			task.wait(0.25)
		end
		if guard or answer then C.SetGuard(PID, false) end
		local hits, guarded = 0, 0
		for _, ev in log.events do
			if ev.source == "titan" and (ev.kind == "Hit" or ev.kind == "CounterHit") then hits += 1 end
			if ev.source == "titan" and (ev.kind == "Block" or ev.kind == "DeflectSpark") then guarded += 1 end
		end
		local turn = 0 -- his fastest turn between samples, degrees per second
		for i = 2, #log.path do
			local d = math.abs((log.path[i][3] - log.path[i - 1][3] + 180) % 360 - 180)
			turn = math.max(turn, d / 0.25)
		end
		local nearest = math.huge
		for _, q in log.path do
			for _, c in PILLARS do nearest = math.min(nearest, math.sqrt((q[1] - c[1]) ^ 2 + (q[2] - c[2]) ^ 2)) end
		end
		local summary = { attacks = log.attacks, answers = log.answers, events = log.events, cues = log.cues, attackEnds = ends, hits = hits, guarded = guarded,
			nearestEastPillar = r1(nearest), fastestTurn = math.round(turn), path = log.path }
		result.phases[name] = summary
		print("[TitanFight] PHASE " .. Http:JSONEncode({ name = name, attacks = #log.attacks, hits = hits, guarded = guarded,
			nearestEastPillar = summary.nearestEastPillar, fastestTurn = summary.fastestTurn }))
		log = nil
	end
	local setups = { pocket = function() place(CFrame.lookAt(at(120, 2), at(0, 2))) end,
		stone = function()
			local from = e.Root.Position * Vector3.new(1, 0, 1) + Vector3.new(0, floor + 3, 0)
			local look = e.Root.CFrame.LookVector * Vector3.new(1, 0, 1)
			place(CFrame.lookAt(from + look.Unit * 50, from))
		end,
		-- A wipe ends only a gate's fight (WorldService.endFight sends BossReset with wipe), so the harness's own Titan goes and the
		-- player opens his gate with Interact from 8 studs outside it, as a player would.
		wipe = function()
			-- A gate fight and a KO reach the profile store: only ever on Studio's in-memory store (Config.Backend.StudioLiveData false).
			local mock = require(S:FindFirstChild("PersistenceService", true)).IsMock == true
			result.info.wipeEntry = { mockStore = mock }
			if not mock then return end
			AI.DespawnBoss(boss.Id)
			local gate = World.FogGates[boss.FogGate]
			local part = gate and workspace:FindFirstChild("FogGate_" .. gate.Id, true)
			result.info.wipeEntry.gate, result.info.wipeEntry.part = boss.FogGate, part ~= nil
			if not (gate and part and part:IsA("BasePart")) then return end
			local out = Vector3.new(gate.Outside.X, gate.Outside.Y, gate.Outside.Z)
			local dir = ((out - part.Position) * Vector3.new(1, 0, 1)).Unit
			local stand = Vector3.new(part.Position.X, out.Y, part.Position.Z) + dir * 8
			place(CFrame.lookAt(stand, Vector3.new(part.Position.X, out.Y, part.Position.Z)))
			task.wait(1)
			result.info.wipeEntry.pushed = C.PushIntent(PID, "Interact")
			task.wait(2)
			result.info.wipeEntry.answer = A:GetAttribute("AsuraResult")
			result.info.wipeEntry.encounter = A:GetAttribute("AsuraEncounter")
			result.info.wipeEntry.present = AI.IsBossPresent(boss.Id)
		end }
	for name in string.gmatch(RS:GetAttribute("TitanFightQA_Phases") or "stand,move,guard,pocket", "[^,]+") do phase(name, setups[name]) end
	status("done")
end, debug.traceback)
if not ok then
	result.error = tostring(err)
	status("error")
end
local encoded = Http:JSONEncode(result)
print("[TitanFight RESULT] " .. encoded)
RS:SetAttribute("TitanFightQA_Result", encoded)
untilTrue(function() return RS:GetAttribute("TitanFightQA_EndNow") == true end, 900)
STS:EndTest(result)
