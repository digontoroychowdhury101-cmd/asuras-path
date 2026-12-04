-- Studio Play probe for expansion card O-02 (Shen's reset and victory, played again after the Twins work). Not a test
-- suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies, and this probe must share WorldService, AIService, PersistenceService and BossDuo
-- with the running server). Read the result from the script's "Log", "Stage" and "Done" attributes. About 90 s plus the wait
-- for the relic (see below).
--
-- ONE STEP IS NOT AUTOMATIC. WorldService takes the relic only through the "TakeShenRelic" ProximityPrompt's server
-- Triggered event, and a server Script cannot fire that. The probe stands the player on the relic's plinth, sets Stage to
-- "relic" and waits up to 150 s for Workspace.AsuraShenLake to leave "Dormant"; hold the prompt key (1.5 s) in Play (the
-- Studio MCP's user_keyboard_input does it). If nothing is pressed the probe fails that check and restores everything.
--
-- Safety: the player's own profile is never paid or changed (the same method as m4_04_rewards).
--   * It runs only on Studio's in-memory mock (Persistence.IsMock). Every commit WorldService makes goes through
--     Persistence.Engine; for the test the probe points that field at its own ProfileStore engine on an in-memory table
--     holding a fresh test profile with no Shen flag, keyed by the player's id (the real clear pays the session's UserId).
--   * The queue is drained before the swap and before the swap back. The session's mirrors (boss flags, pending mastery and
--     ore, unbanked Essence, gourd, discoveries) are copied first and put back at the end, then WorldService.Refresh
--     republishes the real record. A deep compare of the real profile before and after must find no difference.
--   * On every path: the lake is put back to Dormant (the session is flagged as having felled Shen for a moment so
--     WorldService's own sweep releases the lake), both bosses are despawned, the cue wrapper, the engine, the player's
--     position, anchoring and KO protection are restored.
--
-- The wipe is seeded as in m4_02_orders and m4_04_rewards: the fighter counts as respawning for one gate tick (no real
-- death, no bloodstain). The win is the player's own unblockable blow (CharacterService.ApplyArea), as BossProbe's damage op.
--
-- Checks (card acceptance 2 to 5, one player):
--   court-before: the Twins' gate is refused (CourtSealed) without Shen's flag; nothing spawns.
--   relic:        the relic is taken (by the key press), the lake goes Summoning then Stilled, Shen waits (AsuraBossAwaiting).
--   fight+wipe:   the fight seals, Shen is cut into phase 2 with posture on him, then the player falls. Shen is a new,
--                 whole, waiting phase-1 boss; the lake attribute, the stilled floor, the storm ring, the gate walls and the
--                 relic prompt equal their pre-fight values; no player encounter attribute; one BossReset cue, no
--                 BossDefeated; nothing paid and no flag on the test profile; the Twins' gate is still shut.
--   win:          Shen falls to the player's blow; one BossDefeated cue; 1 payment of Shen's Essence; the flag is on the
--                 test profile and the session; a replayed record pays nothing (full compare); the lake is Dormant and the
--                 relic is back; Gate_AshColosseum is still absent from World.FogGates and the world (the barrier left with
--                 the cutover) and no wall appears for the lake gate; the player stands at the lake gate's outside.
--   court-after:  the Twins' gate now opens (FogTraversed) and both Twins stand; the fight is ended unrewarded.
--   real profile: unchanged (deep compare), session boss flags back, the lake back to its start state.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function stage(name)
	script:SetAttribute("Stage", name)
	log("STAGE " .. name)
end
local function waitFor(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value ~= nil and value ~= false then return value end
		task.wait(0.1)
	until os.clock() >= deadline
	return nil
end
local failures = 0
local function check(name, condition, detail)
	if condition then
		log("PASS " .. name)
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function deepDiff(a, b, path, diffs)
	if #diffs >= 12 then return end
	if type(a) ~= "table" or type(b) ~= "table" then
		if a ~= b then table.insert(diffs, path .. ": " .. tostring(a) .. " -> " .. tostring(b)) end
		return
	end
	-- lastSaveTime is stamped by every save, the 45 s autosave included, so it is left out of the compare.
	for k, v in a do if k ~= "lastSaveTime" then deepDiff(v, b[k], path .. "." .. tostring(k), diffs) end end
	for k, v in b do if k ~= "lastSaveTime" and a[k] == nil then table.insert(diffs, path .. "." .. tostring(k) .. ": nil -> " .. tostring(v)) end end
end
local function deepCopy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in t do c[k] = deepCopy(v) end
	return c
end

local BOSS_ID = "GrandmasterShen"
local s, Persistence, realEngine, mirror, realBefore, AI, Chars, WorldService, pid, home, originalCue, held, flagsBefore
local pe, koWas, anchoredWas, startAt, lakeAttrBefore, lakeAttr
local ok, err = pcall(function()
	local SSS, RS, Players, RunService, Workspace, CollectionService = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("RunService"), game:GetService("Workspace"), game:GetService("CollectionService")
	local Services = SSS.AsurasPath.Services
	Persistence = require(Services.PersistenceService)
	local ProfileStore = require(Services.ProfileStore)
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local Duo = require(Services.BossDuo)
	local Shared = RS.AsurasPath
	local Schema = require(Shared.ProfileSchema)
	local World = require(Shared.Shared.WorldDefinitions)
	local Overworld = require(Shared.Shared.Overworld)
	local LakeRules = require(Shared.Shared.ShenLakeRules)
	local court = Overworld.Courts.TwinSentinels
	local courtGate = court.Gate
	local twins = World.Bosses.TwinSentinels
	local shen = World.Bosses[BOSS_ID]
	local lakeGate
	for _, gate in World.FogGates do
		if gate.Summons then lakeGate = gate end
	end
	assert(lakeGate, "no summoned (lake) fog gate in World.FogGates")
	local function toCFrame(p) return CFrame.new(p.X, p.Y, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0) end

	-- Safety gate: Studio, on the in-memory mock, with the ProfileStore engine the server booted with.
	assert(RunService:IsStudio(), "run only in Studio Play")
	assert(Persistence.IsMock == true, "refusing: this Play uses live DataStores (Config.Backend.StudioLiveData is on)")
	realEngine = Persistence.Engine
	assert(getmetatable(realEngine) == ProfileStore, "Persistence.Engine is not the ProfileStore engine")
	check("safety: Studio Play on the in-memory mock", true)

	stage("setup")
	local player = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	pid = player.UserId
	local function standing()
		local e = Chars.GetEntity(pid)
		return if e and e.Fighter.State ~= "KO" and not e.Respawning and player.Character == e.Model then e else nil
	end
	assert(waitFor(function() return standing() ~= nil and not Chars.IsSettling(pid) end, 30), "no standing player entity")
	pe = Chars.GetEntity(pid)
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	koWas, anchoredWas, startAt = pe.Fighter.KOProtected, pe.Root.Anchored, pe.Root.CFrame
	pe.Fighter.KOProtected = true
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))
	check("neither Shen's fight nor the Twins' is running", not AI.IsBossPresent(twins.Id) and not WorldService.IsInBossFight(pid))
	lakeAttrBefore = Workspace:GetAttribute(LakeRules.StateAttribute)
	check("the lake starts Dormant", lakeAttrBefore == "Dormant", lakeAttrBefore)
	check("Shen is absent before the relic", not AI.IsBossPresent(BOSS_ID))
	local altar = World.Altars.Altar_BambooShrine
	home = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)

	-- The Forest's ground first (the lake and the Twins' court are both in it), or the unwritten-ground guard moves a player.
	local map = Workspace:FindFirstChild("Map_Overworld")
	check("the Forest's ground is written", waitFor(function()
		map = map or Workspace:FindFirstChild("Map_Overworld")
		return map and (map:GetAttribute("RegionReadySeconds_" .. shen.Region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 180) ~= nil, shen.Region)
	check("the Twins' court reports ready", waitFor(function() return BossArenas.ready(twins.Id) end, 90) == true)

	-- Drain the queue to the real engine, then copy the real profile and the session's mirrors.
	local function drained() return not s.Processing and #s.Queue == 0 end
	WorldService.Flush(pid, 10)
	check("the session's queue is drained before the swap", waitFor(drained, 10) ~= nil)
	realBefore = Persistence.Get(pid)
	assert(realBefore, "no real profile")
	mirror = { Bosses = table.clone(s.Bosses), PendingMastery = table.clone(s.PendingMastery), PendingOre = s.PendingOre, Unbanked = s.Unbanked,
		Elixirs = s.Elixirs, ElixirsDirty = s.ElixirsDirty, Discoveries = table.clone(s.Discoveries), Minibosses = table.clone(s.Minibosses) }
	flagsBefore = table.clone(s.Bosses)

	-- Cues, counted as the game sends them (the wrapper only listens; restored at the end).
	local seen = {}
	originalCue = Chars.Cue
	Chars.Cue = function(kind, source, payload)
		seen[kind] = (seen[kind] or 0) + 1
		return originalCue(kind, source, payload)
	end
	local function cues(kind) return seen[kind] or 0 end

	-- The test profile on an in-memory ProfileStore engine (no Shen flag).
	local function memoryEngine(memory, owner)
		local db = { UpdateAsync = function(_, key, fn)
			local value = fn(ProfileStore.Copy(memory[key]))
			if value ~= nil then memory[key] = ProfileStore.Copy(value) end
			return ProfileStore.Copy(value)
		end }
		return ProfileStore.new(db, Schema, { owner = owner, now = os.time, wait = task.wait, attempts = 1, leaseSeconds = 180 })
	end
	local T = memoryEngine({}, "o_02-test")
	assert(T:Load(pid), "the test profile did not load")
	assert(waitFor(drained, 10), "queue busy before the swap")
	Persistence.Engine = T
	do
		local souls = T:Souls(pid)
		s.Bosses = table.clone(souls.world.bosses)
		s.PendingMastery, s.PendingOre, s.Unbanked = {}, 0, 0
	end
	local function snap()
		local p = T:Get(pid)
		return { Essence = p.souls.essence, Flag = p.souls.world.bosses[BOSS_ID] == true, Defeated = p.defeatedBosses[BOSS_ID] == true,
			Mends = p.souls.inventory.spells.SutraOfMending == true, Whole = deepCopy(p) }
	end
	local function settle()
		WorldService.Flush(pid, 10)
		return waitFor(drained, 10) ~= nil
	end
	local t0 = snap()
	check("the test profile has no Shen flag", not t0.Flag and not t0.Defeated and s.Bosses[BOSS_ID] == nil)

	-- Server-side state of the lake, the storm ring, the gates and Shen (hazards and music are client-side only; see the notes).
	local arenas = Workspace:FindFirstChild("BossArenas", true)
	local function relicPrompt()
		for _, anchor in CollectionService:GetTagged(LakeRules.RelicTag) do
			local prompt = anchor:FindFirstChild("TakeShenRelic")
			if prompt then return prompt, anchor end
		end
		return nil, nil
	end
	local function lakeState()
		arenas = arenas or Workspace:FindFirstChild("BossArenas", true)
		local still = arenas and arenas:FindFirstChild(BOSS_ID .. "Stillwater")
		local storm, sealed, solid = 0, 0, 0
		for _, d in (if arenas then arenas:GetChildren() else {}) do
			if d.Name == "StormPerimeter" then
				storm += 1
				if d:GetAttribute("Sealed") == true then sealed += 1 end
				if d.CanCollide then solid += 1 end
			end
		end
		local names = {}
		for _, d in Workspace:GetDescendants() do
			if d.Name:sub(1, 8) == "FogGate_" and d:IsA("BasePart") then table.insert(names, d.Name) end
		end
		table.sort(names)
		local prompt = relicPrompt()
		return { Lake = Workspace:GetAttribute(LakeRules.StateAttribute), StillSolid = still ~= nil and still.CanCollide, StillAttr = still and still:GetAttribute("Stilled"),
			Storm = storm, StormSealed = sealed, StormSolid = solid, Walls = table.concat(names, ","), Relic = prompt ~= nil and prompt.Enabled,
			Encounter = player:GetAttribute("AsuraEncounter"), InFight = WorldService.IsInBossFight(pid), Present = AI.IsBossPresent(BOSS_ID) }
	end
	local function lakeKey(st)
		return string.format("lake=%s still=%s/%s storm=%d sealed=%d solid=%d walls=[%s] relic=%s encounter=%s fight=%s present=%s", tostring(st.Lake),
			tostring(st.StillSolid), tostring(st.StillAttr), st.Storm, st.StormSealed, st.StormSolid, st.Walls, tostring(st.Relic),
			tostring(st.Encounter), tostring(st.InFight), tostring(st.Present))
	end
	local function bossNow()
		local id = AI.GetBossEntity(BOSS_ID)
		return if id then Chars.GetEntity(id) else nil
	end
	local function bossState(e)
		return { Id = e.Id, Hp = e.Fighter.ActiveHP, MaxHp = e.Fighter.MaxHP, Posture = e.Fighter.Posture, State = e.Fighter.State,
			Phase = e.Model:GetAttribute("AsuraBossPhase"), Awaiting = e.Model:GetAttribute("AsuraBossAwaiting") == true,
			Attack = e.Model:GetAttribute("AsuraBossAttack"), Telegraph = e.Model:GetAttribute("AsuraTelegraph") }
	end

	local function put(cf)
		Chars.Teleport(pid, cf)
		task.wait(0.6)
	end
	local interact = Chars.GetHooks().Interact
	local function atCourtGate()
		put(CFrame.new(courtGate.Outside.X, court.Floor + 4, courtGate.Placement.Z + 8))
	end
	local function calm(bossId)
		AI.Hold(bossId, Chars.Now() + 40)
		Chars.Cinematic(pid, 40)
		held = true
	end
	local function strike(getTarget, amount, posture)
		return waitFor(function()
			local e = getTarget()
			if not e then return nil end
			if e.Fighter.State == "KO" then return true end
			Chars.ApplyArea(pid, e.Id, amount(e), posture or 0, true)
			return e.Fighter.State == "KO"
		end, 20) ~= nil
	end

	local base = lakeState()
	log("NOTE start state: " .. lakeKey(base))
	check("start: the lake is Dormant, nothing is walled, the relic prompt is on", base.Lake == "Dormant" and base.StillSolid == false and base.StormSealed == 0
		and base.StormSolid == 0 and base.Storm == 4 and base.Relic == true and not base.Present and not base.InFight, lakeKey(base))
	check("start: no wall exists for Gate_AshColosseum or the lake gate, and neither is a fog gate but the lake's",
		World.FogGates.Gate_AshColosseum == nil and Workspace:FindFirstChild("FogGate_Gate_AshColosseum", true) == nil
		and Workspace:FindFirstChild("FogGate_" .. lakeGate.Id, true) == nil, base.Walls)

	-- 4a. The Twins' court gate is shut before the win.
	stage("court-before")
	atCourtGate()
	local opened, why = interact(pid)
	check("court-before: without Shen's flag the Twins' gate is refused", not opened and why == "CourtSealed", why)
	task.wait(1)
	check("court-before: nothing spawns and no fight began", not AI.IsBossPresent(twins.Id) and not WorldService.IsInBossFight(pid))

	-- 2. The relic (by the key press), the lake summoning and stilling.
	stage("relic")
	local prompt, anchor = relicPrompt()
	check("the relic's prompt exists on the plinth", prompt ~= nil and anchor ~= nil)
	assert(anchor, "no relic anchor to stand at")
	put(CFrame.new(anchor.Position + Vector3.new(0, anchor.Size.Y / 2 + 3.5, 0)))
	log("NOTE the player stands on the relic's plinth; hold the prompt key (1.5 s) now")
	local taken = waitFor(function()
		-- Re-seat the player if they drift; the prompt needs them within 14 studs.
		local e = standing()
		if e and (e.Root.Position - anchor.Position).Magnitude > 10 then Chars.Teleport(pid, CFrame.new(anchor.Position + Vector3.new(0, anchor.Size.Y / 2 + 3.5, 0))) end
		local state = Workspace:GetAttribute(LakeRules.StateAttribute)
		return if state ~= nil and state ~= "Dormant" then state else nil
	end, 150)
	check("the relic is taken and the lake wakes (Summoning)", taken ~= nil, "no key press within 150 s")
	assert(taken, "relic not taken")
	check("the lake stills after the summoning", waitFor(function() return Workspace:GetAttribute(LakeRules.StateAttribute) == "Stilled" end, LakeRules.SummonSeconds + 15) ~= nil,
		Workspace:GetAttribute(LakeRules.StateAttribute))
	local waiting = waitFor(bossNow, 15)
	check("Shen waits on the lake, not yet fighting", waiting ~= nil and bossState(waiting).Awaiting and bossState(waiting).Phase == 1)
	assert(settle(), "the relic's commits did not land")
	log("NOTE Sutra of Mending on the test profile after the relic: " .. tostring(snap().Mends))
	local pre = lakeState()
	local preBoss = bossState(waiting :: any)
	log("NOTE pre-fight state: " .. lakeKey(pre))
	check("pre-fight: the lake is Stilled, the floor holds, the ring is open, the relic is hidden", pre.Lake == "Stilled" and pre.StillSolid == true
		and pre.StormSealed == 0 and pre.StormSolid == 0 and pre.Relic == false and pre.Present and not pre.InFight, lakeKey(pre))

	-- 2. Enter, fight, wipe.
	stage("fight")
	local function enter()
		put(toCFrame(lakeGate.Outside))
		task.wait(1.2) -- the gate tick arms a player seen outside the arena
		put(toCFrame(lakeGate.Inside))
		local began = waitFor(function() return WorldService.IsInBossFight(pid) end, 8)
		if not began then
			local c = lakeGate.Trigger.Center
			put(CFrame.new(c.X, lakeGate.Trigger.Center.Y - lakeGate.Trigger.Size.Y / 2 + 4, c.Z + 15))
			began = waitFor(function() return WorldService.IsInBossFight(pid) end, 8)
			if began then log("NOTE entered at the trigger's centre; the gate's Inside did not start the fight") end
		end
		if began then calm(BOSS_ID) end
		return began ~= nil
	end
	local intros = cues("BossIntro")
	check("fight: the player enters and the fight starts", enter())
	local fighting = lakeState()
	check("fight: the lake is in Fight, the ring is sealed, the player carries the encounter", fighting.Lake == "Fight" and fighting.StormSealed == fighting.Storm
		and fighting.Storm > 0 and fighting.Encounter == BOSS_ID and fighting.InFight, lakeKey(fighting))
	check("fight: Shen is up and no longer waiting; the intro cue played once", (function()
		local e = bossNow()
		return e ~= nil and not bossState(e).Awaiting and cues("BossIntro") == intros + 1
	end)())
	local first = bossNow()
	assert(first, "no Shen in the fight")
	local oldId = first.Id
	-- Cut him into phase 2 with posture on him: health under the second phase's fraction, a measured share of posture.
	local fraction = shen.Phases[2] and shen.Phases[2].HPFraction or 0.5
	local _reached = strike(function() return Chars.GetEntity(oldId) end, function(e)
		local target = e.Fighter.MaxHP * fraction * 0.9
		return if e.Fighter.ActiveHP > target then e.Fighter.ActiveHP - target else 0
	end, 0)
	local mid = Chars.GetEntity(oldId)
	local midState = if mid then bossState(mid) else nil
	log(string.format("NOTE Shen after the cut: hp %s/%s, phase %s", tostring(midState and midState.Hp), tostring(midState and midState.MaxHp), tostring(midState and midState.Phase)))
	if mid then Chars.ApplyArea(pid, oldId, 1, mid.Fighter.PostureCapacity * 0.4, true) end
	task.wait(0.3)
	midState = if Chars.GetEntity(oldId) then bossState(Chars.GetEntity(oldId)) else midState
	check("fight: Shen is cut down to phase 2 with posture on him", midState ~= nil and midState.Phase == 2 and midState.Hp < midState.MaxHp * fraction + 1
		and midState.Posture > 0 and midState.State ~= "KO", midState and string.format("phase %s hp %.0f/%.0f posture %.1f state %s", tostring(midState.Phase),
			midState.Hp, midState.MaxHp, midState.Posture, midState.State))

	stage("wipe")
	local resets, defeats = cues("BossReset"), cues("BossDefeated")
	do -- the fall: seeded as m4_04 does (one gate tick of Respawning)
		pe.Respawning = true
		local reset = waitFor(function() return not WorldService.IsInBossFight(pid) end, 6)
		pe.Respawning = false
		check("wipe: the fight ends when the player falls", reset ~= nil)
	end
	Chars.Cinematic(pid, 0)
	held = false
	local fresh = waitFor(function()
		local e = bossNow()
		return if e and e.Id ~= oldId and bossState(e).Awaiting then e else nil
	end, 15)
	check("wipe: the old Shen is gone and a new one waits", fresh ~= nil and waitFor(function() return Chars.GetEntity(oldId) == nil end, 5) ~= nil)
	assert(settle(), "the wipe's commits did not land")
	task.wait(1)
	local postBoss = if fresh then bossState(fresh :: any) else nil
	check("wipe: Shen is whole again (health, posture, phase 1, waiting, no attack in flight)", postBoss ~= nil and postBoss.Hp == preBoss.Hp and postBoss.MaxHp == preBoss.MaxHp
		and postBoss.Posture == 0 and postBoss.Phase == 1 and postBoss.Awaiting and postBoss.State == preBoss.State and postBoss.Attack == nil and postBoss.Telegraph == nil,
		postBoss and string.format("hp %.0f/%.0f (was %.0f/%.0f) posture %.1f phase %s state %s", postBoss.Hp, postBoss.MaxHp, preBoss.Hp, preBoss.MaxHp,
			postBoss.Posture, tostring(postBoss.Phase), postBoss.State))
	local post = lakeState()
	log("NOTE post-wipe state: " .. lakeKey(post))
	check("wipe: the lake, floor, ring, gate walls and relic are as before the fight", lakeKey(post) == lakeKey(pre), lakeKey(post))
	check("wipe: no encounter on the player, no session fight", post.Encounter == nil and not WorldService.IsInBossFight(pid) and s.Fight == nil)
	check("wipe: one BossReset cue, no BossDefeated", cues("BossReset") == resets + 1 and cues("BossDefeated") == defeats, cues("BossReset") - resets)
	local w = snap()
	check("wipe: nothing paid and no flag on the test profile", w.Essence == t0.Essence and not w.Flag and not w.Defeated and s.Bosses[BOSS_ID] == nil,
		w.Essence - t0.Essence)
	atCourtGate()
	opened, why = interact(pid)
	check("wipe: the Twins' gate is still refused", not opened and why == "CourtSealed" and not AI.IsBossPresent(twins.Id), why)

	-- 3. Win.
	stage("win")
	defeats = cues("BossDefeated")
	local snapBeforeWin = snap()
	check("win: the player enters again and the fight starts", enter())
	local target = bossNow()
	check("win: Shen stands whole at the start", target ~= nil and bossState(target).Hp == bossState(target).MaxHp and bossState(target).Phase == 1)
	local fell = strike(bossNow, function(e) return e.Fighter.MaxHP * 2 end, 0)
	check("win: Shen falls to the player's blow", fell)
	local won = waitFor(function() return not WorldService.IsInBossFight(pid) and cues("BossDefeated") == defeats + 1 end, 10) ~= nil
	check("win: the fight is won once", won and cues("BossDefeated") == defeats + 1, cues("BossDefeated") - defeats)
	Chars.Cinematic(pid, 0)
	held = false
	check("win: the victory's commits land", settle())
	local w1 = snap()
	check("win: the victory pays Shen's Essence once", w1.Essence - snapBeforeWin.Essence == shen.Essence, w1.Essence - snapBeforeWin.Essence)
	check("win: the flag is on the test profile (souls.world.bosses and defeatedBosses) and the session", w1.Flag and w1.Defeated and s.Bosses[BOSS_ID] == true)
	assert(T:RecordBossDefeat(pid, BOSS_ID, shen.Essence))
	local w2 = snap()
	local replay = {}
	deepDiff(w1.Whole, w2.Whole, "test", replay)
	check("win: a second claim pays nothing (the test profile is identical)", #replay == 0 and w2.Essence == w1.Essence, table.concat(replay, "; "))
	local after = waitFor(function()
		local st = lakeState()
		return if st.Lake == "Dormant" and st.Present == false then st else nil
	end, 10) or lakeState()
	log("NOTE post-win state: " .. lakeKey(after))
	check("win: the lake is Dormant, the floor and ring are open, the relic is back, Shen is gone", lakeKey(after) == lakeKey(base), lakeKey(after))
	check("win: Gate_AshColosseum is still gone (no fog gate, no wall) and the lake gate has no wall", World.FogGates.Gate_AshColosseum == nil
		and World.FogGates[lakeGate.Id] == lakeGate and Workspace:FindFirstChild("FogGate_Gate_AshColosseum", true) == nil
		and Workspace:FindFirstChild("FogGate_" .. lakeGate.Id, true) == nil and after.Walls == base.Walls, after.Walls)
	local e = standing()
	local o = lakeGate.Outside
	check("win: the player is put on the causeway at the lake gate's outside", e ~= nil
		and (Vector3.new(e.Root.Position.X, 0, e.Root.Position.Z) - Vector3.new(o.X, 0, o.Z)).Magnitude <= 20,
		e and string.format("%.1f studs", (Vector3.new(e.Root.Position.X, 0, e.Root.Position.Z) - Vector3.new(o.X, 0, o.Z)).Magnitude))

	-- 4b. The Twins' court gate opens after the win, in the same session.
	stage("court-after")
	atCourtGate()
	opened, why = interact(pid)
	check("court-after: with Shen's flag the Twins' gate opens", opened == true and why == "FogTraversed", why)
	local pair = waitFor(function()
		local members = Duo.members(twins.Id)
		local z, ox = Chars.GetEntity(members[1] or 0), Chars.GetEntity(members[2] or 0)
		return if z and ox and z.Fighter.State ~= "KO" and ox.Fighter.State ~= "KO" then { z, ox } else nil
	end, 15)
	check("court-after: both Twins stand and the fight is sealed", pair ~= nil and WorldService.IsInBossFight(pid))
	if pair then calm(twins.Id) end
	-- End it unrewarded: despawn, and WorldService's tick resets the court.
	AI.DespawnBoss(twins.Id)
	check("court-after: the Twins' fight ends unrewarded when they are despawned", waitFor(function()
		return not AI.IsBossPresent(twins.Id) and not WorldService.IsInBossFight(pid)
	end, 8) ~= nil)
	Chars.Cinematic(pid, 0)
	held = false
	task.wait(1.5)
	assert(settle(), "the court's reset left commits queued")
	local w3 = snap()
	local courtDiff = {}
	deepDiff(w2.Whole, w3.Whole, "test", courtDiff)
	check("court-after: the unrewarded Twins fight changed nothing on the test profile", #courtDiff == 0, table.concat(courtDiff, "; "))

	check("the queue is drained before the swap back", waitFor(drained, 10) ~= nil)
	log(if failures == 0 then "PASS (before the restore check)" else string.format("FAIL %d checks (before the restore check)", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end

-- Always: end any fight, release the lake, put the real engine and the session back, restore the player and the cue path.
pcall(function()
	stage("restore")
	local Workspace = game:GetService("Workspace")
	local LakeRules = require(game:GetService("ReplicatedStorage").AsurasPath.Shared.ShenLakeRules)
	if s then waitFor(function() return not s.Processing and #s.Queue == 0 end, 10) end
	local e = Chars and pid and Chars.GetEntity(pid)
	if e then e.Respawning = false end
	if held and Chars and pid then Chars.Cinematic(pid, 0) end
	if AI then
		if AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end
		if AI.IsBossPresent(BOSS_ID) and WorldService and WorldService.IsInBossFight(pid) then AI.DespawnBoss(BOSS_ID) end
	end
	task.wait(1.5) -- WorldService resets the fights on its next tick
	-- Release the lake: a summoner who has felled Shen is dropped by WorldService's sweep, and a lake with no summoner
	-- (outside a fight) goes back to Dormant and despawns the waiting Shen. The session's flags are put right just after.
	if s and Workspace:GetAttribute(LakeRules.StateAttribute) ~= "Dormant" then
		local had = s.Bosses[BOSS_ID]
		s.Bosses[BOSS_ID] = true
		waitFor(function() return Workspace:GetAttribute(LakeRules.StateAttribute) == "Dormant" end, 12)
		s.Bosses[BOSS_ID] = had
	end
	if AI and AI.IsBossPresent(BOSS_ID) then AI.DespawnBoss(BOSS_ID) end
	-- Put the session's mirrors back before the swap, with no yield between, so a periodic flush cannot bank the test's
	-- pending kill credit into the real profile.
	if s and mirror then
		s.Bosses, s.PendingMastery, s.PendingOre, s.Unbanked = mirror.Bosses, mirror.PendingMastery, mirror.PendingOre, mirror.Unbanked
		s.Elixirs, s.ElixirsDirty, s.Discoveries, s.Minibosses = mirror.Elixirs, mirror.ElixirsDirty, mirror.Discoveries, mirror.Minibosses
	end
	if Persistence and realEngine then Persistence.Engine = realEngine end
	if originalCue and Chars then Chars.Cue = originalCue end
	task.wait(0.5)
	if s and mirror then
		s.Bosses, s.PendingMastery, s.PendingOre, s.Unbanked = mirror.Bosses, mirror.PendingMastery, mirror.PendingOre, mirror.Unbanked
		s.Elixirs, s.ElixirsDirty, s.Discoveries, s.Minibosses = mirror.Elixirs, mirror.ElixirsDirty, mirror.Discoveries, mirror.Minibosses
	end
	if WorldService and pid then WorldService.Refresh(pid) end
	if Chars and pid and (startAt or home) then Chars.Teleport(pid, home or startAt) end
	if pe then
		pcall(function()
			pe.Root.Anchored = anchoredWas == true
			pe.Fighter.KOProtected = koWas == true
		end)
	end
end)
-- If anything above threw, the swaps still go back: the session's mirrors, then the real engine, then the cue path.
pcall(function()
	if Persistence and realEngine and Persistence.Engine ~= realEngine then
		if s and mirror then
			s.Bosses, s.PendingMastery, s.PendingOre, s.Unbanked = mirror.Bosses, mirror.PendingMastery, mirror.PendingOre, mirror.Unbanked
			s.Elixirs, s.ElixirsDirty, s.Discoveries, s.Minibosses = mirror.Elixirs, mirror.ElixirsDirty, mirror.Discoveries, mirror.Minibosses
		end
		Persistence.Engine = realEngine
		log("NOTE restore fallback: the real engine was put back after an error in the restore")
	end
	if originalCue and Chars and Chars.Cue ~= originalCue then Chars.Cue = originalCue end
end)
-- The real profile must be exactly as it was, and the lake as it started.
pcall(function()
	if not (Persistence and realEngine and realBefore and pid) then return end
	local diffs = {}
	local now = Persistence.Get(pid)
	if now then deepDiff(realBefore, now, "profile", diffs) else table.insert(diffs, "no real profile after the probe") end
	check("restore: Persistence.Engine is the server's engine again", Persistence.Engine == realEngine)
	check("restore: the real profile is unchanged (deep compare)", #diffs == 0, table.concat(diffs, "; "))
	local flagDiffs = {}
	if s and flagsBefore then deepDiff(flagsBefore, s.Bosses, "Bosses", flagDiffs) else table.insert(flagDiffs, "no session or no copy") end
	check("restore: the session's boss flags are back", #flagDiffs == 0, table.concat(flagDiffs, "; "))
	lakeAttr = game:GetService("Workspace"):GetAttribute("AsuraShenLake")
	check("restore: the lake is back to its start state and no boss is left", lakeAttr == lakeAttrBefore and not AI.IsBossPresent(BOSS_ID)
		and not AI.IsBossPresent("TwinSentinels") and not WorldService.IsInBossFight(pid), tostring(lakeAttr))
	check("restore: Chars.Cue is the game's again", originalCue == nil or Chars.Cue == originalCue)
end)
log(if ok and failures == 0 then "PASS" else string.format("FAIL %d checks%s", failures, if ok then "" else " (probe error)"))
script:SetAttribute("Done", true)
