--!nonstrict
-- Unmapped Studio-only harness, expansion card O-03 part 1: the two-player checks owed by M2-01 to M2-05, driven with
-- TWO real local clients. Evidence type: seeded Studio diagnostic. It changes no rule and saves nothing.
-- Launch (in memory only, never saved): inject this Script, Part1.client.luau as a LocalScript and a RemoteEvent
-- "TwoPlayerQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Results: "[TwoPlayer] PASS|FAIL|INFO <name> <json>" lines and one "[TwoPlayer RESULT] {json}", also returned
-- through EndTest. A check that needs a real hand (a held prompt, a real friendship, a ranked match) is INFO with
-- {"owed":"needs a hand"}; it is never faked.
-- Hygiene: Studio persistence is the in-memory mock; the profile and session fields touched are snapshotted first
-- and put back at the end; nothing is saved; the mobs and the RemoteEvent are destroyed before EndTest.
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local event = RS:WaitForChild("TwoPlayerQA", 15)
if not event then return end

local ready, replies, seq = {}, {}, 0
event.OnServerEvent:Connect(function(p, op, id, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Reply" then replies[id] = data end
end)

local result = { kind = "Seeded Studio diagnostic: two-player checks for M2-01 to M2-05, 2 local clients", checks = {}, info = {}, owed = {} }
local function enc(v)
	local ok, text = pcall(Http.JSONEncode, Http, v)
	return if ok then text else tostring(v)
end
local function check(name, ok, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[TwoPlayer] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then enc(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[TwoPlayer] INFO %s %s", name, if details ~= nil then enc(details) else ""))
end
local function owed(name, reason)
	table.insert(result.owed, { name = name, reason = reason })
	info(name, { owed = "needs a hand", reason = reason })
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat
		local value = fn()
		if value then return value end
		task.wait(0.2)
	until os.clock() > deadline
	return nil
end
local function close(a, b) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.01 end
local function deepCopy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in v do out[k] = deepCopy(x) end
	return out
end

-- Asks one client to do something and waits for its reply.
local function ask(p, what, args, timeout)
	seq += 1
	local id = seq
	event:FireClient(p, "Ask", id, what, args or {})
	untilTrue(function() return replies[id] ~= nil end, timeout or 15)
	return replies[id] or { timeout = true }
end

local A, B, C, AI, World, Scaling, Party, Lift, WorldS, Persistence, Actions, Witness, Catalog
local state = { partyId = nil, partyFormed = false, holding = false, mobs = {}, snaps = {}, site = nil }

local function nearestAltar(position)
	local best, bestDistance = nil, math.huge
	for _, tagged in CS:GetTagged("AsuraAltar") do
		local part = if tagged:IsA("BasePart") then tagged elseif tagged:IsA("Model") then tagged.PrimaryPart else nil
		if part and part:IsDescendantOf(workspace) then
			local d = (part.Position - position).Magnitude
			if d < bestDistance then best, bestDistance = part, d end
		end
	end
	return best
end

-- Puts both players beside the nearest altar, 6 studs apart, and holds them there.
local function gather()
	local altar = assert(nearestAltar(C.GetEntity(A.UserId).Root.Position), "no altar in the world")
	local top = altar.Position + Vector3.new(0, altar.Size.Y / 2 + 3, 0)
	local cfA = CFrame.lookAt(top + Vector3.new(-3, 0, 0), top + Vector3.new(3, 0, 0))
	local cfB = CFrame.lookAt(top + Vector3.new(3, 0, 0), top + Vector3.new(-3, 0, 0))
	untilTrue(function() return not C.IsSettling(A.UserId) and not C.IsSettling(B.UserId) end, 10)
	C.Teleport(A.UserId, cfA)
	C.Teleport(B.UserId, cfB)
	ask(A, "Hold", { cf = cfA })
	ask(B, "Hold", { cf = cfB })
	state.holding = true
	task.wait(1.5)
	state.site = { altar = altar, top = top }
	return state.site
end
local function release()
	if state.holding then
		for _, p in { A, B } do if p.Parent then ask(p, "Release") end end
		state.holding = false
	end
end

-- Test-profile snapshots: the Essence, souls, lore flags and the session's unbanked pay, put back at the end.
local function snapshot(p)
	local profile = Persistence.Get(p.UserId)
	local s = WorldS.GetSession(p.UserId)
	return {
		profile = profile and { qi = profile.qiEssence, souls = deepCopy(profile.souls), lore = deepCopy(profile.inventory.LoreEntries) },
		session = s and { Unbanked = s.Unbanked, PendingOre = s.PendingOre, PendingMastery = deepCopy(s.PendingMastery), Elixirs = s.Elixirs },
	}
end
local function transaction(p, fn)
	for _ = 1, 8 do
		local ok = pcall(Persistence.Transaction, p.UserId, fn)
		if ok then return true end
		task.wait(0.5)
	end
	return false
end
local function restore(p, snap)
	if not snap then return true end
	local restored = true
	if snap.profile then
		restored = transaction(p, function(profile)
			profile.qiEssence = snap.profile.qi
			profile.souls = deepCopy(snap.profile.souls)
			profile.inventory.LoreEntries = deepCopy(snap.profile.lore)
		end)
	end
	local s = WorldS.GetSession(p.UserId)
	if s and snap.session then
		s.Unbanked, s.PendingOre, s.Elixirs = snap.session.Unbanked, snap.session.PendingOre, snap.session.Elixirs
		s.PendingMastery = deepCopy(snap.session.PendingMastery)
		p:SetAttribute("AsuraUnbanked", s.Unbanked)
	end
	return restored
end
local function qiOf(p)
	local profile = Persistence.Get(p.UserId)
	return profile and profile.qiEssence
end
local function storyFlag(p, flag)
	local profile = Persistence.Get(p.UserId)
	local story = profile and profile.souls.world.story
	return story ~= nil and story[flag] == true
end

local function spawnFoe(dx, label)
	local def = World.Mobs.CorruptWanderingMonk
	local at = state.site.top + Vector3.new(dx, 0, -22)
	local id = C.SpawnEnemy({ Name = label, Weapon = def.Weapon, Definition = def.Id, Stats = def.Stats,
		CFrame = CFrame.lookAt(at, state.site.top) })
	assert(id, "could not spawn the foe")
	table.insert(state.mobs, id)
	assert(untilTrue(function() return AI.GetAgent(id) end, 6), "AI did not register the foe")
	task.wait(1.5) -- let it land
	local e = assert(C.GetEntity(id), "foe vanished")
	e.Root.Anchored = true
	return id, e, def
end
local function despawn(id)
	pcall(C.DespawnEnemy, id)
	local index = table.find(state.mobs, id)
	if index then table.remove(state.mobs, index) end
end

-- The player with a KOProtected body, standing, ready for a check.
local function standing(p)
	local e = C.GetEntity(p.UserId)
	return if e and e.Fighter.State ~= "KO" and not e.Respawning and p.Character == e.Model then e else nil
end
local function protect(on)
	for _, p in { A, B } do
		local e = standing(p)
		if e then e.Fighter.KOProtected = on end
	end
end

-------------------------------------------------------------------------------------------------
-- Checks
-------------------------------------------------------------------------------------------------

-- M2-02, strangers: outside a duel nobody can hurt a stranger, and Walk on hides one viewer's view only.
local function m202Strangers()
	assert(not state.partyFormed, "run before the party forms")
	local ea, eb = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
	check("M2-02.strangers_not_hostile", ea.Kind == "Player" and eb.Kind == "Player" and ea.Duel == nil and eb.Duel == nil
		and not C.IsHostile(ea.Id, eb.Id) and not C.IsHostile(eb.Id, ea.Id), { partyA = Party.PartyIdOf(A.UserId), partyB = Party.PartyIdOf(B.UserId) })
	local hpA, hpB = ea.Fighter.ActiveHP, eb.Fighter.ActiveHP
	local ab = C.ApplyArea(ea.Id, eb.Id, 12, 5, true)
	local ba = C.ApplyArea(eb.Id, ea.Id, 12, 5, true)
	task.wait(0.3)
	check("M2-02.strangers_no_damage", ab == "Ignored" and ba == "Ignored" and ea.Fighter.ActiveHP == hpA and eb.Fighter.ActiveHP == hpB,
		{ aToB = ab, bToA = ba, hpA = ea.Fighter.ActiveHP, hpB = eb.Fighter.ActiveHP })
	owed("M2-02.colosseum_duel_hits", "a Colosseum duel runs through the ranked flow and writes match records to the profile; walk two accounts into a ring")

	-- Walk on: A hides B; B must still see A.
	local trigger = ask(A, "WalkOn", { other = B.UserId })
	if not trigger.found then
		owed("M2-02.walk_on", "A's client has no Walk on prompt over B (" .. enc(trigger) .. ")")
		return
	end
	if trigger.after ~= "Show again" then
		owed("M2-02.walk_on", "a scripted prompt hold was not honoured by the prompt service; hold N on the other player")
		return
	end
	local bView = ask(B, "Transparency", { other = A.UserId })
	check("M2-02.walk_on_one_viewer", trigger.hidden > 0 and trigger.hidden == trigger.total and bView.hidden == 0,
		{ aSeesBHidden = trigger.hidden, parts = trigger.total, bSeesAHidden = bView.hidden })
	local again = ask(A, "WalkOn", { other = B.UserId })
	check("M2-02.walk_on_show_again", again.after == "Walk on" and again.hidden == 0, again)
end

-- M2-01: A makes a party at an altar; B joins by the real friend-gated path; each client sees the other's state.
local function m201()
	gather()
	local pid = Http:GenerateGUID(false)
	check("M2-01.create_at_altar", Party.CreateAtAltar(A, pid) == true, { partyId = pid })
	state.partyId = pid
	task.wait(0.5)
	local leader = tostring(A.UserId)
	check("M2-01.leader_attributes", A:GetAttribute("PartyId") == pid and A:GetAttribute("PartyLeader") == leader
		and A:GetAttribute("PartyMembers") == leader, { id = A:GetAttribute("PartyId"), members = A:GetAttribute("PartyMembers") })

	-- A request naming a party the player is not in is rejected.
	ask(B, "FirePartyRemote", { payload = { action = "leave", partyId = pid } })
	ask(B, "FirePartyRemote", { payload = { action = "remove", partyId = pid, targetUserId = A.UserId } })
	task.wait(1)
	check("M2-01.outsider_requests_rejected", A:GetAttribute("PartyMembers") == leader and A:GetAttribute("PartyId") == pid
		and B:GetAttribute("PartyId") == "", { members = A:GetAttribute("PartyMembers"), bParty = B:GetAttribute("PartyId") })

	local friend = select(2, pcall(A.IsFriendsWithAsync, A, B.UserId))
	local hints = untilTrue(function()
		local value = B:GetAttribute("PartyJoinHints")
		return if type(value) == "string" and value ~= "" then value else nil
	end, 15)
	if not hints then
		info("M2-01.join_not_offered", { areFriends = friend, userIds = { A.UserId, B.UserId } })
		owed("M2-01.join", "the join is friend-gated and these two test accounts are not Roblox friends; run with two friends")
		return
	end
	local key, joinParty = nil, nil
	local decoded = Http:JSONDecode(hints)
	for k, v in decoded do key, joinParty = tonumber(k), v break end
	ask(B, "FirePartyRemote", { payload = { action = "join", partyId = joinParty, altarKey = key } })
	local joined = untilTrue(function() return B:GetAttribute("PartyId") == pid end, 10)
	local want = leader .. "," .. tostring(B.UserId)
	check("M2-01.friend_joins", joined ~= nil and A:GetAttribute("PartyMembers") == want and B:GetAttribute("PartyMembers") == want,
		{ a = A:GetAttribute("PartyMembers"), b = B:GetAttribute("PartyMembers") })
	if not joined then return end
	state.partyFormed = true
	task.wait(0.5)
	local fromA = ask(A, "Party", { other = B.UserId })
	local fromB = ask(B, "Party", { other = A.UserId })
	check("M2-01.each_client_sees_the_other", fromA.otherId == pid and fromA.otherMembers == want and fromA.otherLeader == leader
		and fromB.otherId == pid and fromB.otherMembers == want and fromB.otherLeader == leader, { A = fromA, B = fromB })
end

-- M2-02, party: members cannot hurt each other, and bell-calls come from a fixed list and are rate limited.
local function m202Party()
	if state.partyFormed then
		local ea, eb = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
		local hpA, hpB = ea.Fighter.ActiveHP, eb.Fighter.ActiveHP
		local ab = C.ApplyArea(ea.Id, eb.Id, 12, 5, true)
		local ba = C.ApplyArea(eb.Id, ea.Id, 12, 5, true)
		task.wait(0.3)
		check("M2-02.party_members_no_damage", ab == "Ignored" and ba == "Ignored" and ea.Fighter.ActiveHP == hpA
			and eb.Fighter.ActiveHP == hpB and not C.IsHostile(ea.Id, eb.Id), { aToB = ab, bToA = ba })
	else
		owed("M2-02.party_members_no_damage", "no party formed (the join is friend-gated); the stranger check above ran the same rule")
	end
	local invalid = Party.SendBellCall(A, "Retreat", nil)
	local accepted = 0
	for _ = 1, 3 do
		if Party.SendBellCall(A, "Rest", nil) then accepted += 1 end
	end
	local fourth = Party.SendBellCall(A, "Rest", nil)
	check("M2-02.bell_calls_rate_limited", invalid == false and accepted == 3 and fourth == false,
		{ outsideTheList = invalid, accepted = accepted, fourthInsideWindow = fourth })
	task.wait(2.3)
	check("M2-02.bell_call_after_the_window", Party.SendBellCall(A, "Danger", nil) == true)
	task.wait(6.5) -- let the burst refill for anyone who calls later
end

-- M2-05: a shared tablet and a quest step reach a party friend's own profile, and the Essence is paid once.
local function m205()
	gather()
	protect(true)
	local id
	for _, candidate in Catalog.LoreOrder do
		local entry = Catalog.Lore[candidate]
		if entry and entry.Qi > 0 then id = candidate break end
	end
	assert(id, "no lore entry with Essence")
	local qi = Catalog.Lore[id].Qi
	-- A fresh read on a test profile: clear the flag on both so the pay can be seen.
	for _, p in { A, B } do
		assert(transaction(p, function(profile) profile.inventory.LoreEntries[id] = nil end), "profile busy")
	end
	ask(A, "Listen")
	ask(B, "Listen")
	local qiA, qiB = qiOf(A), qiOf(B)
	local function read()
		local ok = pcall(Actions.lore, A, id, function() return true end)
		Actions.share(A, "Lore", id)
		return ok
	end
	assert(read(), "A's own read failed")
	local readerPaid = untilTrue(function() return qiOf(A) == qiA + qi end, 5)
	check("M2-05.reader_paid_once", readerPaid ~= nil, { before = qiA, after = qiOf(A), tablet = qi })
	if state.partyFormed then
		local witnessed = untilTrue(function() return qiOf(B) == qiB + qi end, 10)
		check("M2-05.witness_flag_and_pay", witnessed ~= nil and Persistence.Get(B.UserId).inventory.LoreEntries[id] == true,
			{ before = qiB, after = qiOf(B), tablet = qi })
		-- A second read on both: nobody is paid again.
		read()
		pcall(Actions.lore, B, id, function() return true end)
		task.wait(2)
		check("M2-05.essence_once_per_tablet_per_player", qiOf(A) == qiA + qi and qiOf(B) == qiB + qi,
			{ a = qiOf(A) - qiA, b = qiOf(B) - qiB, tablet = qi })
		local heardB, heardA = ask(B, "Heard"), ask(A, "Heard")
		check("M2-05.notice_to_the_witness_only", heardB.witnessed >= 1 and heardA.witnessed == 0 and heardA.lore == 0,
			{ B = heardB, A = heardA })

		-- A shared quest step writes each player's own flag.
		local flag = "BellQuest"
		if storyFlag(A, flag) or storyFlag(B, flag) then
			info("M2-05.quest_step", { skipped = "a test profile is already past the errand's first step" })
		else
			local stepOk, err = pcall(Actions.quest, A, "accept", function() return true end)
			Actions.share(A, "Step", "accept")
			local both = untilTrue(function() return storyFlag(A, flag) and storyFlag(B, flag) end, 10)
			check("M2-05.quest_step_own_flags", stepOk and both ~= nil and qiOf(B) == qiB + qi,
				{ aFlag = storyFlag(A, flag), bFlag = storyFlag(B, flag), error = if stepOk then nil else tostring(err) })
		end
	else
		-- Without a party nobody witnesses: a stranger gets nothing from A's read.
		task.wait(2)
		check("M2-05.stranger_gets_no_share", qiOf(B) == qiB and Persistence.Get(B.UserId).inventory.LoreEntries[id] == nil
			and #Witness.GetWitnesses(A) == 0, { b = qiOf(B) - qiB })
		read()
		task.wait(1)
		check("M2-05.reader_essence_once", qiOf(A) == qiA + qi, { a = qiOf(A) - qiA, tablet = qi })
		owed("M2-05.witness_share", "no party formed (the join is friend-gated); needs two Roblox friends to witness a tablet and a quest step")
	end
	owed("M2-05.tablet_prompt_and_window", "the real memorial prompt and the reader's own dialogue window need a hand; the server read path above is driven directly")
end

-- M2-03: foes scale by the party in range; every player's reward follows the 10 percent rule.
local function m203()
	gather()
	protect(true)

	-- Boss rule, on the real PartyScaling code and a real boss base: x1.2 health and x1.08 posture for two.
	local boss = World.Bosses.GrandmasterShen
	local base = boss.Phases[1].Stats
	local dummy = { State = "Idle", MaxHP = base.MaxHP, PostureCapacity = base.PostureCapacity, ActiveHP = base.MaxHP,
		RecoverableHP = 0, PermanentDeficit = 0, Posture = 0 }
	Scaling.applyBoss(dummy, base, 2)
	check("M2-03.boss_rule_x1_2_for_two", close(Scaling.bossHealthMultiplier(2), 1.2) and close(dummy.MaxHP, base.MaxHP * 1.2)
		and close(dummy.PostureCapacity, base.PostureCapacity * 1.08), { maxHP = dummy.MaxHP, base = base.MaxHP, posture = dummy.PostureCapacity })
	info("M2-03.live_boss", { covered = "tools/qa/BossScaleMultiClient.*", note = "the live Shen fight needs the lake relic wake" })

	-- A live foe beside two players: scaled when they are one party, unscaled when they are strangers.
	local id, e, def = spawnFoe(0, "TwoPlayer foe")
	local base2 = { MaxHP = def.Stats.MaxHP, PostureCapacity = def.Stats.PostureCapacity }
	local wantSize = if state.partyFormed then 2 else nil
	local wantHP = base2.MaxHP * (if state.partyFormed then Scaling.healthMultiplier(2) else 1)
	local settled = untilTrue(function()
		return e.Model:GetAttribute("AsuraSizedFor") == wantSize and close(e.Fighter.MaxHP, wantHP)
	end, 12)
	check(if state.partyFormed then "M2-03.mob_scales_for_a_party_of_two" else "M2-03.mob_unscaled_for_strangers",
		settled ~= nil and (not state.partyFormed or close(e.Fighter.PostureCapacity, base2.PostureCapacity * Scaling.postureMultiplier(2))),
		{ maxHP = e.Fighter.MaxHP, want = wantHP, posture = e.Fighter.PostureCapacity, sizedFor = e.Model:GetAttribute("AsuraSizedFor") })
	for _, p in { A, B } do
		local view = ask(p, "MobView", { name = "TwoPlayer foe" })
		if view.found then
			check("M2-03.client_" .. p.UserId .. "_sees_the_caps", close(view.maxHealth, e.Humanoid.MaxHealth),
				{ client = view.maxHealth, server = e.Humanoid.MaxHealth })
			if state.partyFormed and view.tagRunning then
				check("M2-03.client_" .. p.UserId .. "_sees_the_tag", view.tag == "Sized for 2", { tag = view.tag })
			end
		else
			info("M2-03.client_" .. p.UserId .. "_has_no_view_of_the_foe", view)
		end
	end
	if not state.partyFormed then
		owed("M2-03.party_of_two_scaling", "no party formed (the join is friend-gated); needs two Roblox friends")
	end
	despawn(id)

	-- Rewards: A takes the larger share, B 30 percent: both are paid. A second foe: B takes 4 percent: B is not.
	local function reward(label, bFraction, expectB)
		local foeId, foe = spawnFoe(0, label)
		local s = { [A.UserId] = WorldS.GetSession(A.UserId), [B.UserId] = WorldS.GetSession(B.UserId) }
		local agent = AI.GetAgent(foeId)
		local before = {}
		for uid, session in s do
			before[uid] = { unbanked = session.Unbanked, ore = session.PendingOre, mastery = deepCopy(session.PendingMastery) }
		end
		task.wait(1) -- the size settles before the first blow, so the shares are measured on a steady cap
		local max = foe.Fighter.MaxHP
		local eA, eB = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
		local hitB = C.ApplyArea(eB.Id, foeId, max * bFraction, 0, true)
		task.wait(0.4)
		local hitA = C.ApplyArea(eA.Id, foeId, max * 0.4, 0, true)
		task.wait(0.4)
		local shareB, shareA = AI.Earned(foeId, B.UserId, nil), AI.Earned(foeId, A.UserId, nil)
		C.ApplyArea(eA.Id, foeId, foe.Fighter.ActiveHP + foe.Fighter.RecoverableHP + 5, 0, true)
		local fell = untilTrue(function() return foe.Fighter.State == "KO" end, 4)
		task.wait(1)
		local paidA = s[A.UserId].Unbanked - before[A.UserId].unbanked
		local paidB = s[B.UserId].Unbanked - before[B.UserId].unbanked
		local oreA = s[A.UserId].PendingOre - before[A.UserId].ore
		local oreB = s[B.UserId].PendingOre - before[B.UserId].ore
		local masteryB = enc(s[B.UserId].PendingMastery) ~= enc(before[B.UserId].mastery)
		check(label, hitB == "Hit" and hitA == "Hit" and fell ~= nil and shareA == true and shareB == expectB
			and paidA == agent.Essence and oreA == 1 and paidB == (if expectB then agent.Essence else 0)
			and oreB == (if expectB then 1 else 0) and not masteryB,
			{ hitB = hitB, hitA = hitA, fell = fell ~= nil, earnedA = shareA, earnedB = shareB, essence = agent.Essence,
				paidA = paidA, paidB = paidB, oreA = oreA, oreB = oreB, masteryPaidToB = masteryB })
		despawn(foeId)
	end
	reward("M2-03.reward_B_at_30_percent_paid_own_share", 0.30, true)
	reward("M2-03.reward_B_at_4_percent_paid_nothing", 0.04, false)
end

-- M2-04: a fallen player is held down with a prompt for a party friend; the Lift is once per fight.
local function m204()
	release()
	protect(false)
	assert(standing(A), "A is not standing")
	local s = assert(WorldS.GetSession(A.UserId), "no world session for A")
	local function home()
		local resolver = C.GetHooks().RespawnPoint
		local point = resolver and resolver(A.UserId)
		return point and point.Position
	end
	local function knockOut()
		local e = assert(untilTrue(function() return standing(A) end, 20), "A is not standing before the knockout")
		untilTrue(function() return not C.IsSettling(A.UserId) end, 10)
		task.wait(1)
		e = assert(standing(A), "A fell over before the knockout")
		e.Fighter.KOProtected = false
		s.Unbanked += 1 -- one Essence so the drop is real; the snapshot puts it back
		local fall, body = e.Root.Position, e.Model
		e.Humanoid.Health = 0
		assert(untilTrue(function() local f = C.GetFighter(A.UserId); return f == nil or f.State == "KO" end, 3), "no knockout")
		return fall, body
	end
	local function woke(body)
		return untilTrue(function()
			local e = standing(A)
			return if e and e.Model ~= body and not C.IsSettling(A.UserId) then e else nil
		end, 35)
	end

	if state.partyFormed then
		-- Bring B beside A, then fell A: the real friend is near, so A is held down.
		local e = standing(A)
		C.Teleport(B.UserId, CFrame.new(e.Root.Position + Vector3.new(4, 0, 0)))
		task.wait(1.5)
		local fall, body = knockOut()
		task.wait(0.5)
		local ends = A:GetAttribute("AsuraDownEnds")
		check("M2-04.friend_near_holds_the_player_down", Lift.IsDown(A.UserId) and typeof(ends) == "number", { ends = ends })
		local fromB, fromA = ask(B, "Lifts"), ask(A, "Lifts")
		local function mine(list) for _, l in list.prompts or {} do if l["for"] == A.UserId then return l end end return nil end
		check("M2-04.prompt_enabled_for_the_friend_only", mine(fromB) ~= nil and mine(fromB).enabled == true and mine(fromA) ~= nil
			and mine(fromA).enabled == false, { B = fromB, A = fromA })
		owed("M2-04.real_hold_lifts", "a real 1.5 s interact hold by B, walking out of 10 studs to cancel it, and the card's countdown and give-up button need a hand")
		check("M2-04.give_up_returns_to_the_altar", Lift.GiveUp(A) == true and woke(body) ~= nil)
	else
		owed("M2-04.friend_prompt", "no party formed (the join is friend-gated); needs two Roblox friends for the prompt on a friend's client")
	end

	-- The once-per-fight rule, with the Studio-only unseen friend's completed hold (LiftService.ProbeLift).
	assert(Lift.ProbeFriend(A.UserId, true), "ProbeFriend refused")
	local fall, body = knockOut()
	task.wait(0.8)
	check("M2-04.held_down_for_the_lift", Lift.IsDown(A.UserId) == true)
	check("M2-04.lift_completes", Lift.ProbeLift(A.UserId) == true)
	local e = woke(body)
	check("M2-04.lifted_where_they_fell_at_half_health", e ~= nil and (e.Root.Position - fall).Magnitude <= 6
		and math.abs(e.Fighter.ActiveHP - e.Fighter.MaxHP * 0.5) < 1.5, e and { distance = (e.Root.Position - fall).Magnitude, hp = e.Fighter.ActiveHP })
	check("M2-04.lift_is_spent", Lift.WasLifted(A.UserId) == true)
	fall, body = knockOut()
	task.wait(0.8)
	check("M2-04.second_lift_in_the_same_fight_refused", Lift.IsDown(A.UserId) == false and Lift.ProbeLift(A.UserId) == false)
	local back = woke(body)
	local at = home()
	check("M2-04.wakes_at_the_altar_and_the_fight_ends", back ~= nil and at ~= nil and (back.Root.Position - at).Magnitude <= 12
		and Lift.WasLifted(A.UserId) == false, back and at and { distance = (back.Root.Position - at).Magnitude })
	Lift.ProbeFriend(A.UserId, false)
end

-- M2-02, remove: a leader removes a member through the real remote (last, so it also ends the party).
local function m202Remove()
	if not state.partyFormed then
		owed("M2-02.leader_removes_member", "no party formed (the join is friend-gated); needs two Roblox friends")
		return
	end
	if B.UserId <= 0 then
		owed("M2-02.leader_removes_member", "the server accepts a remove only for a positive Roblox user id; this test account's is " .. B.UserId)
		return
	end
	ask(A, "FirePartyRemote", { payload = { action = "remove", partyId = state.partyId, targetUserId = B.UserId } })
	local removed = untilTrue(function() return B:GetAttribute("PartyId") == "" and A:GetAttribute("PartyId") == "" end, 8)
	check("M2-02.leader_removes_member", removed ~= nil, { a = A:GetAttribute("PartyMembers"), b = B:GetAttribute("PartyMembers") })
	state.partyFormed = false
end

-------------------------------------------------------------------------------------------------
-- Run
-------------------------------------------------------------------------------------------------

local function section(card, fn)
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then check(card .. ".harness_error", false, { error = tostring(err) }) end
end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() == 2 end, 900), "two players")
	local S = game:GetService("ServerScriptService").AsurasPath
	C = require(S:FindFirstChild("CharacterService", true))
	AI = require(S:FindFirstChild("AIService", true))
	Party = require(S:FindFirstChild("PartyService", true))
	Lift = require(S:FindFirstChild("LiftService", true))
	WorldS = require(S:FindFirstChild("WorldService", true))
	Persistence = require(S:FindFirstChild("PersistenceService", true))
	Actions = require(S:FindFirstChild("DialogueActions", true))
	Witness = require(S:FindFirstChild("WitnessService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	World = require(RS.AsurasPath.Shared.WorldDefinitions)
	Scaling = require(RS.AsurasPath.Shared.PartyScaling)
	Catalog = require(RS.AsurasPath.Shared.NarrativeCatalog)
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	A, B = list[1], list[2]
	assert(untilTrue(function()
		return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) and C.GetEntity(B.UserId)
			and WorldS.GetSession(A.UserId) and WorldS.GetSession(B.UserId) and Persistence.Get(A.UserId) and Persistence.Get(B.UserId)
	end, 300), "client and profile bootstraps")
	check("two real clients booted", true, { A = A.UserId, B = B.UserId, mockProfiles = Persistence.IsMock })
	assert(Persistence.IsMock, "profiles are live, not the Studio mock: refusing to touch them")
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 900)
	info("overworld terrain generation finished", { done = gen ~= nil, stats = OW.Stats() })

	state.snaps[A.UserId], state.snaps[B.UserId] = snapshot(A), snapshot(B)
	gather()
	protect(true)
	section("M2-02", m202Strangers)
	section("M2-01", m201)
	section("M2-02", m202Party)
	section("M2-05", m205)
	section("M2-03", m203)
	section("M2-04", m204)
	section("M2-02", m202Remove)
end, debug.traceback)

-- Put everything back, whatever happened above.
local cleanup = {}
pcall(function() if Lift then Lift.ProbeFriend(A.UserId, false) end end)
for _, id in table.clone(state.mobs) do despawn(id) end
pcall(release)
if state.partyId then
	for _, p in { A, B } do
		if p and p.Parent and p:GetAttribute("PartyId") == state.partyId then
			pcall(ask, p, "FirePartyRemote", { payload = { action = "leave", partyId = state.partyId } }, 5)
		end
	end
	task.wait(1)
	cleanup.partyCleared = A:GetAttribute("PartyId") == "" and B:GetAttribute("PartyId") == ""
end
for _, p in { A, B } do
	if p and state.snaps[p.UserId] then
		local e = standing(p)
		if e then e.Fighter.KOProtected = false end
		cleanup["restored_" .. p.UserId] = restore(p, state.snaps[p.UserId])
	end
end
info("cleanup", cleanup)

result.passed = ok
result.error = if ok then nil else err
local failed, passed = 0, 0
for _, c in result.checks do if c.passed then passed += 1 else failed += 1 end end
result.failed, result.passes, result.owedCount = failed, passed, #result.owed
if not ok then print("[TwoPlayer] FAIL harness aborted " .. tostring(err)) end
pcall(function() event:Destroy() end)
local encoded = enc(result)
print("[TwoPlayer RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
