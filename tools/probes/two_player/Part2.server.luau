--!nonstrict
-- Unmapped Studio-only harness, expansion card O-03 part 2: the two-player checks owed by M3-01, M3-03, M4-01, M4-02,
-- M4-05, M5-01 and M5-02, driven with TWO real local clients. Evidence type: seeded Studio diagnostic. It changes no rule
-- and saves nothing. Same structure as Part1.server.luau.
-- Launch (in memory only, never saved): inject this Script, Part2.client.luau as a LocalScript and a RemoteEvent
-- "TwoPlayerQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}). Run it on its own,
-- not with Part 1 (both use the same RemoteEvent name).
-- Results: "[TwoPlayer] PASS|FAIL|INFO <name> <json>" lines and one "[TwoPlayer RESULT] {json}", also returned
-- through EndTest. A check that needs a real hand (a held prompt, a key press, a real friendship, a real death, ears) is
-- INFO with {"owed":"needs a hand"}; it is never faked.
-- Hygiene: Studio persistence is the in-memory mock (the harness refuses to run otherwise). It writes no profile at all:
-- the session tables it touches (Bosses, Minibosses, Discoveries, Hearth) are snapshotted and put back, and for the run
-- WorldService.ReadFind is swapped for a stand-in that marks the live session only (no save is queued) and put back at the
-- end, as the M5-02 probe does. Chars.Cue is wrapped to count cues and restored. Fights are ended by despawning the Twins
-- (unrewarded); a death is seeded with Entity.Respawning for one gate tick, as the one-player M4-02 probe does, never a
-- real KO. Nothing is named Probe*; the RemoteEvent is destroyed before EndTest.
-- Known limits, stated in the README: the crows' heard halves are the service's own session memory and are not
-- clearable (they vanish when the test's players leave); the hearth section closes each client's title screen (a client
-- UI object, nothing saved).
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local Http = game:GetService("HttpService")
local event = RS:WaitForChild("TwoPlayerQA", 15)
if not event then return end

local ready, replies, seq = {}, {}, 0
event.OnServerEvent:Connect(function(p, op, id, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Reply" then replies[id] = data end
end)

local result = { kind = "Seeded Studio diagnostic: two-player checks for M3-01, M3-03, M4-01, M4-02, M4-05, M5-01, M5-02, 2 local clients",
	checks = {}, info = {}, owed = {} }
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
local function listed(raw, id)
	return string.find("," .. (if type(raw) == "string" then raw else "") .. ",", "," .. id .. ",", 1, true) ~= nil
end

-- Asks one client to do something and waits for its reply.
local function ask(p, what, args, timeout)
	seq += 1
	local id = seq
	event:FireClient(p, "Ask", id, what, args or {})
	untilTrue(function() return replies[id] ~= nil end, timeout or 20)
	return replies[id] or { timeout = true }
end

local A, B, C, AI, World, Walls, Crows, Duo, Arenas, WorldS, Persistence
local WallKit, CrowKit, ClearedKit, HearthKit, Overworld
local state = { held = {}, snaps = {}, cueSeen = {}, realCue = nil, realReadFind = nil, finds = {}, calm = false }

-------------------------------------------------------------------------------------------------
-- Helpers: standing, holding, snapshots, the ReadFind stand-in
-------------------------------------------------------------------------------------------------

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

-- Teleports one player and holds it there (anchored on its own client), then lets the stream catch up.
local function place(p, cf, settle)
	untilTrue(function() return not C.IsSettling(p.UserId) end, 20)
	C.Teleport(p.UserId, cf)
	ask(p, "Hold", { cf = cf }, 30)
	state.held[p.UserId] = true
	task.wait(settle or 1.2)
end
local function free(p)
	if state.held[p.UserId] and p.Parent then
		ask(p, "Release")
	end
	state.held[p.UserId] = nil
end
local function freeBoth() free(A); free(B) end

local function setIn(dst, src)
	table.clear(dst)
	for k, v in src do dst[k] = v end
end
local function snapshot(p)
	local s = WorldS.GetSession(p.UserId)
	local e = C.GetEntity(p.UserId)
	return {
		bosses = table.clone(s.Bosses), minis = table.clone(s.Minibosses), disc = table.clone(s.Discoveries),
		hearth = if s.Hearth then table.clone(s.Hearth) else nil, hearthAttr = p:GetAttribute("AsuraHearthScene"),
		ko = e and e.Fighter.KOProtected,
	}
end
local function restore(p, snap)
	local s = WorldS.GetSession(p.UserId)
	if not s or not snap then return false end
	setIn(s.Bosses, snap.bosses)
	setIn(s.Minibosses, snap.minis)
	setIn(s.Discoveries, snap.disc)
	s.Hearth = snap.hearth
	p:SetAttribute("AsuraHearthScene", snap.hearthAttr)
	WorldS.Refresh(p.UserId)
	local e = C.GetEntity(p.UserId)
	if e then e.Fighter.KOProtected = snap.ko == true end
	return true
end

local function installReadFind()
	state.realReadFind = WorldS.ReadFind
	WorldS.ReadFind = function(userId, id, after)
		table.insert(state.finds, { userId = userId, id = id })
		local live = WorldS.GetSession(userId)
		if not live or live.Leaving then return "NoSession" end
		if after and not live.Minibosses[after] then return "Locked" end
		if live.Discoveries[id] then return "Known" end
		live.Discoveries[id] = true -- the live session only; no save is queued
		WorldS.Refresh(userId) -- republishes AsuraDiscoveries, as the real call does
		return "Read"
	end
end
local function findsFor(userId, id)
	local n = 0
	for _, f in state.finds do
		if f.userId == userId and (id == nil or f.id == id) then n += 1 end
	end
	return n
end

local function installCue()
	if state.realCue then return end
	state.realCue = C.Cue
	C.Cue = function(kind, source, payload)
		state.cueSeen[kind] = (state.cueSeen[kind] or 0) + 1
		return state.realCue(kind, source, payload)
	end
end
local function cues(kind) return state.cueSeen[kind] or 0 end

-------------------------------------------------------------------------------------------------
-- M3-01: a wall opened by one player stays shut for the other
-------------------------------------------------------------------------------------------------

local function m301()
	local wall = WallKit.byId("BellwoodHiddenRoom")
	local id = wall.Id
	local frame = CFrame.new(wall.X, wall.Floor, wall.Z) * CFrame.Angles(0, math.rad(wall.Yaw), 0)
	-- A stance in the wall's frame: (lx, lz) local, facing into the wall (+Z local) or away.
	local function at(lx, lz, inward)
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(lx, 3, lz + (if inward == false then -1 else 1))).Position
		return CFrame.lookAt(from, toward)
	end
	protect(true)
	place(A, at(0, WallKit.Front - 8), 1.5)
	place(B, at(-4, WallKit.Front - 8), 1.5)
	local model = untilTrue(function() return Walls.Model(id) end, 180)
	if not model then
		check("M3-01.wall_raised_near_the_players", false, { reason = "the Bellwood wall never streamed in on the server" })
		return
	end
	local function clientView(p)
		return untilTrue(function()
			local v = ask(p, "WallView", { id = id })
			return if v.found then v else nil
		end, 90)
	end
	local vA0, vB0 = clientView(A), clientView(B)
	if not vA0 or not vB0 then
		check("M3-01.wall_streamed_to_both_clients", false, { A = vA0 ~= nil, B = vB0 ~= nil })
		return
	end
	if Walls.IsOpen(A.UserId, id) or Walls.IsOpen(B.UserId, id) then
		owed("M3-01.opened_for_one_stays_shut_for_the_other", "this test profile already opened the wall; the mock profile is meant to be fresh")
		return
	end
	check("M3-01.both_clients_see_the_seal_shut_before_any_hit", vA0.seals > 0 and vA0.solid == vA0.seals and vB0.solid == vB0.seals
		and not vA0.promptOn and not vB0.promptOn, { A = vA0, B = vB0 })

	-- A swings three times at the crack; B stands beside, doing nothing.
	place(A, at(0, WallKit.Front - 2), 0.8)
	place(B, at(-4, WallKit.Front - 8), 0.8)
	local counted = {}
	for n = 1, 3 do
		C.PushIntent(A.UserId, "Light")
		task.wait(1.2)
		counted[n] = Walls.Hits(A.UserId, id)
	end
	untilTrue(function() return Walls.IsOpen(A.UserId, id) end, 3)
	if not Walls.IsOpen(A.UserId, id) then
		info("M3-01.swings_did_not_open", { hitsAfterEachSwing = counted })
		owed("M3-01.third_hit_by_a_real_swing", "three swings queued from the server did not open the wall on this run; a real swing by a hand is needed. The wall is opened below through ReadFind, the call the third hit makes, so the per-player checks still run")
		WorldS.ReadFind(A.UserId, id)
	end
	task.wait(0.6)
	local discA, discB = A:GetAttribute("AsuraDiscoveries"), B:GetAttribute("AsuraDiscoveries")
	local function sealsSolid()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute(WallKit.RoleAttribute) == "Seal" and not (d.CanCollide and d.Transparency == 0) then return false end
		end
		return true
	end
	check("M3-01.opened_for_the_opener_only", Walls.IsOpen(A.UserId, id) and not Walls.IsOpen(B.UserId, id) and listed(discA, id)
		and not listed(discB, id) and Walls.Hits(B.UserId, id) == 0 and not (WorldS.GetSession(B.UserId).Discoveries[id]),
		{ aOpen = Walls.IsOpen(A.UserId, id), bOpen = Walls.IsOpen(B.UserId, id), aList = discA, bList = discB, bHits = Walls.Hits(B.UserId, id) })
	check("M3-01.server_seal_stays_solid_for_everyone", sealsSolid())

	local seen = untilTrue(function()
		local v = ask(A, "WallView", { id = id })
		return if v.found and v.hidden == v.seals and v.seals > 0 then v else nil
	end, 10)
	local vA, vB = ask(A, "WallView", { id = id }), ask(B, "WallView", { id = id })
	check("M3-01.each_client_sees_its_own_wall", seen ~= nil and vA.hidden == vA.seals and vA.solid == 0 and vA.promptOn
		and vB.solid == vB.seals and vB.hidden == 0 and not vB.promptOn, { A = vA, B = vB })

	-- Real feet: A, then B, walk at the crack from outside, unanchored; each is recorded separately.
	local target = (frame * CFrame.new(0, 3, WallKit.Front + 4)).Position
	local function walk(p, other)
		place(p, at(0, WallKit.Front - 2.5), 0.8)
		place(other, at(-4, WallKit.Front - 9), 0.8)
		free(p)
		local r = ask(p, "Walk", { frame = frame, target = target, seconds = 8 }, 30)
		state.held[p.UserId] = true -- the client holds itself again at the end of Walk
		return r
	end
	local wa = walk(A, B)
	local passed = wa.endZ ~= nil and wa.endZ >= WallKit.Front + 1.5 and math.abs(wa.endX) <= WallKit.SealHalf + 1
	check("M3-01.opener_walks_through_the_open_seal", passed, wa)
	local wb = walk(B, A)
	local pressed = wb.endZ ~= nil and wb.startZ ~= nil and wb.endZ > wb.startZ + 0.5
	if passed then
		check("M3-01.second_player_is_stopped_by_the_seal", pressed and wb.endZ < WallKit.Front, wb)
	else
		owed("M3-01.second_player_is_stopped_by_the_seal", "the opener's own control walk did not get through, so B being stopped would prove nothing; run again or walk both by hand")
	end

	-- The find in the room: reads for the opener, refused for the other.
	local propAt = at(0, 1)
	place(A, propAt, 0.8)
	local readA = Walls.Read(A, id)
	place(A, at(0, WallKit.Front - 8), 0.5)
	place(B, propAt, 0.8)
	local readB = Walls.Read(B, id)
	check("M3-01.find_reads_for_the_opener_only", readA == "Read" and readB == "Closed", { A = readA, B = readB })
	for _, p in { A, B } do
		local gui = p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("HiddenWallNote")
		if note then note:Destroy() end
	end
	place(B, at(-4, WallKit.Front - 8), 0.5)
	owed("M3-01.real_swing_and_crack_stills", "a real swing by a hand, and the front, left and right stills of the crack, are not driven here")
end

-------------------------------------------------------------------------------------------------
-- M5-01: a player without the Warden's flag, beside one with it, sees no scene
-------------------------------------------------------------------------------------------------

local function m501()
	local scene = ClearedKit.byId("WardenGraves")
	local flag = scene.Flag
	local sA, sB = WorldS.GetSession(A.UserId), WorldS.GetSession(B.UserId)
	local guard = Overworld.Minibosses[scene.Guard].Placement
	local ux, uz = scene.Site.X - guard.X, scene.Site.Z - guard.Z
	local l = math.sqrt(ux * ux + uz * uz)
	local floor = scene.Groups[1].Floor
	local from = Vector3.new(scene.Site.X + ux / l * 14, floor + 3, scene.Site.Z + uz / l * 14)
	local look = Vector3.new(scene.Site.X, from.Y, scene.Site.Z)
	protect(true)
	sA.Minibosses[flag] = true
	sB.Minibosses[flag] = nil
	WorldS.Refresh(A.UserId); WorldS.Refresh(B.UserId)
	place(A, CFrame.lookAt(from, look), 1.5)
	place(B, CFrame.lookAt(from + Vector3.new(3, 0, 0), look), 1.5)
	local map = workspace:FindFirstChild(ClearedKit.MapRoot)
	local grounded = untilTrue(function()
		return map and (map:GetAttribute("RegionReadySeconds_" .. scene.Region) ~= nil or map:GetAttribute("AllReadySeconds") ~= nil)
	end, 180)
	if not grounded then
		check("M5-01.forest_ground_written", false, { reason = "the Forest's terrain never reported ready" })
		return
	end
	local named = ClearedKit.parseCleared(A:GetAttribute(ClearedKit.Attribute))[flag] == true
	local notNamed = ClearedKit.parseCleared(B:GetAttribute(ClearedKit.Attribute))[flag] ~= true
	check("M5-01.attribute_names_the_flag_for_one_player_only", named and notNamed and type(B:GetAttribute(ClearedKit.Attribute)) == "string",
		{ A = A:GetAttribute(ClearedKit.Attribute), B = B:GetAttribute(ClearedKit.Attribute) })
	local viewA = untilTrue(function()
		local v = ask(A, "ClearedView", { id = scene.Id })
		return if v.parts and v.parts > 0 then v else nil
	end, 60)
	local viewB = ask(B, "ClearedView", { id = scene.Id })
	local sep = (standing(A) and standing(B)) and (standing(A).Root.Position - standing(B).Root.Position).Magnitude or math.huge
	check("M5-01.flagged_player_sees_the_scene", viewA ~= nil and viewA.parts <= ClearedKit.MaxParts and viewA.lights <= ClearedKit.MaxLights
		and viewA.solid == 0 and viewA.query == 0, viewA)
	check("M5-01.unflagged_player_beside_them_sees_no_scene", viewA ~= nil and viewB.parts == 0 and viewB.lights == 0 and sep <= 12,
		{ B = viewB, studsApart = sep })
	-- A second look a few seconds on: the client builds twice a second, so a late scene would show by now.
	task.wait(4)
	local laterB = ask(B, "ClearedView", { id = scene.Id })
	check("M5-01.still_none_for_the_unflagged_player_after_a_few_seconds", laterB.parts == 0 and not laterB.timeout, laterB)
	check("M5-01.nothing_of_the_scene_on_the_server", workspace:FindFirstChild("ClearedGround") == nil)
	owed("M5-01.fight_with_the_warden_untouched", "the Warden's own fight beside a cleared player is not driven here; it needs a hand")
end

-------------------------------------------------------------------------------------------------
-- M3-03: one player hears a crow pair; the other's flags do not change
-------------------------------------------------------------------------------------------------

local function m303()
	local sA, sB = WorldS.GetSession(A.UserId), WorldS.GetSession(B.UserId)
	local story
	for _, candidate in CrowKit.Stories do
		local fresh = not sA.Discoveries[candidate.Id] and not sB.Discoveries[candidate.Id]
		for _, half in candidate.Halves do
			fresh = fresh and not Crows.Heard(A, half) and not Crows.Heard(B, half)
		end
		if fresh then story = candidate break end
	end
	if not story then
		owed("M3-03.pair_heard_by_one", "every story is already found or half-heard on this profile or in this server's memory; run again on a fresh Studio session")
		return
	end
	local c1, c2 = CrowKit.byId(story.Halves[1]), CrowKit.byId(story.Halves[2])
	local function stand(crow, lx, lz)
		local site = crow.Site
		local frame = CFrame.new(site.X, site.Floor, site.Z) * CFrame.Angles(0, math.rad(site.Yaw), 0)
		local from = (frame * CFrame.new(lx, 3, lz)).Position
		local toward = (frame * CFrame.new(0, 3, 0)).Position
		return CFrame.lookAt(from, Vector3.new(toward.X, from.Y, toward.Z))
	end
	local function raise(crow)
		place(A, stand(crow, 0, -12), 1.5)
		place(B, stand(crow, 3, -12), 1.5)
		return untilTrue(function() return Crows.Model(crow.Id) end, 180)
	end
	protect(true)
	if not raise(c1) then
		check("M3-03.first_post_raised", false, { crow = c1.Id })
		return
	end
	place(A, stand(c1, 0, -3), 0.6)
	place(B, stand(c1, 3, -4), 0.6)
	local before = { a = A:GetAttribute(CrowKit.HeardAttribute), b = B:GetAttribute(CrowKit.HeardAttribute) }
	local first = Crows.Listen(A, c1.Id)
	task.wait(1.5)
	local linesA, linesB = ask(A, "CrowLines"), ask(B, "CrowLines")
	check("M3-03.first_half_heard_by_A_only", first == "Half" and CrowKit.parseHeard(A:GetAttribute(CrowKit.HeardAttribute)) == c1.Id
		and Crows.Heard(A, c1.Id) and not Crows.Heard(B, c1.Id) and B:GetAttribute(CrowKit.HeardAttribute) == before.b
		and not sA.Discoveries[story.Id] and not sB.Discoveries[story.Id], { result = first, A = A:GetAttribute(CrowKit.HeardAttribute), B = B:GetAttribute(CrowKit.HeardAttribute) })
	check("M3-03.only_A_sees_the_line_on_its_client", linesA.count == 1 and type(linesA.text) == "string" and string.find(linesA.text, c1.Line, 1, true) ~= nil and linesB.count == 0, { A = linesA, B = linesB })

	-- B hears the same crow's half too: kept apart, and one half sets nothing for B.
	local bFirst = Crows.Listen(B, c1.Id)
	task.wait(0.8)
	check("M3-03.B_hears_its_own_half_separately", bFirst == "Half" and Crows.Heard(B, c1.Id) and not Crows.Heard(B, c2.Id)
		and not sB.Discoveries[story.Id] and not sA.Discoveries[story.Id], { result = bFirst })

	-- A walks to the other crow and completes the story; B comes along, standing beside and silent.
	if not raise(c2) then
		check("M3-03.second_post_raised", false, { crow = c2.Id })
		return
	end
	place(A, stand(c2, 0, -3), 0.6)
	local bBefore = { attr = B:GetAttribute(CrowKit.HeardAttribute), disc = B:GetAttribute("AsuraDiscoveries") }
	local second = Crows.Listen(A, c2.Id)
	task.wait(1.2)
	local discB = B:GetAttribute("AsuraDiscoveries")
	check("M3-03.A_completes_the_story_and_the_flag_is_A_only", second == "Read" and sA.Discoveries[story.Id] == true
		and listed(A:GetAttribute("AsuraDiscoveries"), story.Id) and not sB.Discoveries[story.Id] and not listed(discB, story.Id)
		and findsFor(A.UserId, story.Id) == 1 and findsFor(B.UserId, story.Id) == 0, { result = second, A = A:GetAttribute("AsuraDiscoveries"), B = discB })
	check("M3-03.B_untouched_by_A_hearing_the_second_half", not Crows.Heard(B, c2.Id) and B:GetAttribute(CrowKit.HeardAttribute) == bBefore.attr
		and discB == bBefore.disc, { before = bBefore, attr = B:GetAttribute(CrowKit.HeardAttribute), disc = discB })
	owed("M3-03.real_listen_prompt_press", "the Listen prompt's own key press is not driven; the server path the prompt calls (Service.Listen) is. The crows' heard halves are the service's session memory and clear when the test's players leave")
end

-------------------------------------------------------------------------------------------------
-- The Twins' court (M4-01, M4-02, M4-05)
-------------------------------------------------------------------------------------------------

local function courtParts()
	local court = Overworld.Courts.TwinSentinels
	return court, court.Gate, court.Arena, World.Bosses.TwinSentinels
end
local function inArenaAt(pos)
	local _, _, arena = courtParts()
	return World.contains(arena, pos.X, pos.Y, pos.Z)
end
local function forecourt(dx)
	local court, gate, arena = courtParts()
	return CFrame.lookAt(Vector3.new(gate.Outside.X + dx, court.Floor + 4, gate.Placement.Z + 8), Vector3.new(arena.Center.X, court.Floor + 4, arena.Center.Z))
end
local function gatherAtGate()
	freeBoth()
	for dx, p in { [-3] = A, [3] = B } do
		untilTrue(function() return not C.IsSettling(p.UserId) end, 20)
		C.Teleport(p.UserId, forecourt(dx))
	end
	task.wait(1.5)
end
local function setFlags(aShen, bShen)
	local sA, sB = WorldS.GetSession(A.UserId), WorldS.GetSession(B.UserId)
	sA.Bosses.GrandmasterShen, sA.Bosses.TwinSentinels = aShen or nil, nil
	sB.Bosses.GrandmasterShen, sB.Bosses.TwinSentinels = bShen or nil, nil
end
local function pair()
	local _, _, _, boss = courtParts()
	local members = Duo.members(boss.Id)
	local z, o = C.GetEntity(members[1] or 0), C.GetEntity(members[2] or 0)
	if z and o and z.Fighter.State ~= "KO" and o.Fighter.State ~= "KO" then return { z, o } end
	return nil
end
local function calm()
	local _, _, _, boss = courtParts()
	AI.Hold(boss.Id, C.Now() + 40)
	for _, p in { A, B } do C.Cinematic(p.UserId, 40) end
	state.calm = true
end
local function uncalm()
	for _, p in { A, B } do pcall(C.Cinematic, p.UserId, 0) end
	state.calm = false
end
local function endCourt()
	local _, _, _, boss = courtParts()
	for _, p in { A, B } do
		local e = C.GetEntity(p.UserId)
		if e then e.Respawning = false end
	end
	uncalm()
	if AI.IsBossPresent(boss.Id) then AI.DespawnBoss(boss.Id) end
	untilTrue(function() return not WorldS.IsInBossFight(A.UserId) and not WorldS.IsInBossFight(B.UserId) end, 8)
	task.wait(1.5) -- WorldService resets the court on its next tick
end
local function openCourt(openerFlag, otherFlag)
	setFlags(openerFlag, otherFlag)
	gatherAtGate()
	local opened, why = C.GetHooks().Interact(A.UserId)
	return opened, why, untilTrue(pair, 15)
end
local function courtReady()
	local _, _, _, boss = courtParts()
	return untilTrue(function() return Arenas.ready(boss.Id) end, 180)
end

-- M4-01: flagged players enter together; an unflagged one stays out.
local function m401()
	local court, gate, _, boss = courtParts()
	protect(true)
	if not courtReady() then
		check("M4-01.court_ready", false, { reason = "BossArenas never reported the Twins' court ready" })
		return
	end
	local door = workspace:FindFirstChild("FogGate_" .. gate.Id, true)

	-- Phase 1: A has Shen's flag, B does not; both stand in the forecourt. One press by A: A goes in, B stays out.
	local opened, why, twins = openCourt(true, false)
	task.wait(2)
	local eA, eB = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
	local bView = ask(B, "Where")
	check("M4-01.flagged_enters_unflagged_stays_out", opened == true and twins ~= nil and eA and inArenaAt(eA.Root.Position) and WorldS.IsInBossFight(A.UserId)
		and eB and not inArenaAt(eB.Root.Position) and not WorldS.IsInBossFight(B.UserId) and B:GetAttribute("AsuraEncounter") == nil
		and bView.pos ~= nil and not inArenaAt(bView.pos), { opened = opened, why = why, bFromItsOwnClient = bView.pos and { bView.pos.X, bView.pos.Y, bView.pos.Z } })
	if twins then
		task.wait(5) -- past the intro handoff and a party-scale refresh
		check("M4-01.unflagged_player_not_counted_in_the_Twins_size", twins[1].Model:GetAttribute("AsuraSizedFor") == nil
			and twins[2].Model:GetAttribute("AsuraSizedFor") == nil, { zhao = twins[1].Model:GetAttribute("AsuraSizedFor"), ox = twins[2].Model:GetAttribute("AsuraSizedFor") })
	end
	local bPress, bWhy = C.GetHooks().Interact(B.UserId)
	check("M4-01.unflagged_player_cannot_open_the_gate", bPress ~= true and not WorldS.IsInBossFight(B.UserId), { opened = bPress, why = bWhy })
	endCourt()
	gatherAtGate()
	local sealedOpen, sealedWhy = C.GetHooks().Interact(B.UserId)
	check("M4-01.unflagged_player_refused_at_the_gate_with_no_fight", sealedOpen ~= true and sealedWhy == "CourtSealed" and not AI.IsBossPresent(boss.Id),
		{ opened = sealedOpen, why = sealedWhy })
	endCourt()

	-- Phase 2: both flagged, both in the forecourt: one press, both go in together and both Twins size for two.
	opened, why, twins = openCourt(true, true)
	task.wait(2)
	eA, eB = C.GetEntity(A.UserId), C.GetEntity(B.UserId)
	check("M4-01.two_flagged_players_enter_together", opened == true and twins ~= nil and eA and eB and inArenaAt(eA.Root.Position) and inArenaAt(eB.Root.Position)
		and WorldS.IsInBossFight(A.UserId) and WorldS.IsInBossFight(B.UserId) and A:GetAttribute("AsuraEncounter") == boss.Id
		and B:GetAttribute("AsuraEncounter") == boss.Id and door and door:GetAttribute("Sealed") == true,
		{ opened = opened, why = why, sealed = door and door:GetAttribute("Sealed") })
	if twins then
		local sized = untilTrue(function()
			return twins[1].Model:GetAttribute("AsuraSizedFor") == 2 and twins[2].Model:GetAttribute("AsuraSizedFor") == 2
		end, 20)
		check("M4-01.both_Twins_size_for_two", sized ~= nil, { zhao = twins[1].Model:GetAttribute("AsuraSizedFor"), ox = twins[2].Model:GetAttribute("AsuraSizedFor") })
		check("M4-01.both_Twins_stand_on_the_court_floor", inArenaAt(twins[1].Root.Position) and inArenaAt(twins[2].Root.Position)
			and math.abs(twins[1].Root.Position.Y - court.Spawn.Y) <= 8 and math.abs(twins[2].Root.Position.Y - court.Spawn.Y) <= 8)
	end
	endCourt()
	owed("M4-01.gate_prompt_and_walk_from_the_altar", "the real gate prompt press and the walk from the Bamboo Shrine by two hands are not driven; the server's Interact path is")
end

-- M4-02 (items 1, 3 and 5) and M4-05 (the entrance and the oath change seen by both clients), in the same fights.
local function m402()
	local court, gate, _, boss = courtParts()
	protect(true)
	if not courtReady() then
		check("M4-02.court_ready", false, { reason = "BossArenas never reported the Twins' court ready" })
		return
	end
	local door = workspace:FindFirstChild("FogGate_" .. gate.Id, true)
	local function fell(e) e.Humanoid.Health = 0 end
	local function bothOutside()
		return untilTrue(function()
			local a, b = standing(A), standing(B)
			return a and b and not inArenaAt(a.Root.Position) and not inArenaAt(b.Root.Position)
		end, 8) ~= nil
	end
	local function whole(e) return e.Fighter.ActiveHP >= e.Fighter.MaxHP - 1e-3 end
	local function gone(ids)
		for _, id in ids do
			if C.GetEntity(id) then return false end
		end
		return #Duo.members(boss.Id) == 0 and not AI.IsBossPresent(boss.Id)
	end
	local function wipeBoth()
		for _, p in { A, B } do
			local e = C.GetEntity(p.UserId)
			if e then e.Respawning = true end
		end
		local reset = untilTrue(function() return not WorldS.IsInBossFight(A.UserId) and not WorldS.IsInBossFight(B.UserId) end, 6)
		for _, p in { A, B } do
			local e = C.GetEntity(p.UserId)
			if e then e.Respawning = false end
		end
		untilTrue(function() return not AI.IsBossPresent(boss.Id) end, 6)
		uncalm()
		return reset ~= nil
	end
	installCue()

	-- Fight 1: entrance seen by both clients, then Zhao first.
	ask(A, "TwinsWatch"); ask(B, "TwinsWatch")
	ask(A, "TwinsMark", { name = "entrance" }); ask(B, "TwinsMark", { name = "entrance" })
	local opened, why, twins = openCourt(true, true)
	check("M4-02.two_players_open_the_court_for_the_orders", opened == true and twins ~= nil and WorldS.IsInBossFight(A.UserId) and WorldS.IsInBossFight(B.UserId), { why = why })
	if not twins then
		ask(A, "TwinsStop"); ask(B, "TwinsStop")
		endCourt()
		return
	end
	local zhao, ox = twins[1], twins[2]
	local firstIds, firstRoots = { zhao.Id, ox.Id }, { zhao.Root, ox.Root }
	task.wait(5.5) -- the 2.4 s entry shot, the camera's return and the clip that follows
	local entA, entB = ask(A, "TwinsReport"), ask(B, "TwinsReport")
	local function clipsOf(report)
		local b = report.buckets and report.buckets.entrance
		return b and b.clips or {}
	end
	local function sawEntrance(report)
		local clips = clipsOf(report)
		return clips["IronBull_P1_Transform"] == true and clips["GeneralZhao_P1_IntroReady"] == true
	end
	check("M4-05.both_clients_see_the_entrance_clips", sawEntrance(entA) and sawEntrance(entB), { A = clipsOf(entA), B = clipsOf(entB) })
	info("M4-05.zhao_intro_clip_seen_by_each_client", { A = clipsOf(entA)["GeneralZhao_P1_Intro"] == true, B = clipsOf(entB)["GeneralZhao_P1_Intro"] == true,
		note = "Zhao's model can stream in with the clip already started, so a client may join it late; the one-player run saw the same" })
	local function framed(report)
		local b = report.buckets and report.buckets.entrance
		return b ~= nil and b.n >= 30 and b.minPair ~= nil and b.minPair <= 20, b and { samples = b.n, minPairFocus = b.minPair }
	end
	local okA, dA = framed(entA)
	local okB, dB = framed(entB)
	check("M4-05.both_clients_camera_frames_the_pair_in_the_entry_shot", okA and okB, { A = dA, B = dB })
	calm()
	ask(A, "TwinsMark", { name = "oath" }); ask(B, "TwinsMark", { name = "oath" })

	ox.Fighter.ActiveHP = ox.Fighter.MaxHP * 0.3 -- seeded: the Ox has been worn down
	local oaths, defeats = cues("BossEnrage"), cues("BossDefeated")
	fell(zhao)
	local sworn = untilTrue(function() return cues("BossEnrage") > oaths end, 4)
	task.wait(3) -- the oath's cinematic and the shot
	check("M4-02.zhao_first_one_oath_full_restore_fight_stays_sealed", sworn ~= nil and ox.Model:GetAttribute("AsuraBossEnraged") == true
		and ox.Model:GetAttribute("AsuraAffinity") == "Lightning+Iron" and whole(ox) and cues("BossEnrage") == oaths + 1 and cues("BossDefeated") == defeats
		and WorldS.IsInBossFight(A.UserId) and WorldS.IsInBossFight(B.UserId) and door and door:GetAttribute("Sealed") == true,
		{ oaths = cues("BossEnrage") - oaths, hp = ox.Fighter.ActiveHP, max = ox.Fighter.MaxHP })
	local oathA, oathB = ask(A, "TwinsReport"), ask(B, "TwinsReport")
	local function survivorView(report)
		for _, m in report.models or {} do
			if m.look == "IronBull" then return m end
		end
		return nil
	end
	local svA, svB = survivorView(oathA), survivorView(oathB)
	check("M4-05.both_clients_see_the_oath_change", svA ~= nil and svB ~= nil and svA.enraged == true and svB.enraged == true
		and svA.affinity == "Lightning+Iron" and svB.affinity == "Lightning+Iron", { A = svA, B = svB })
	local function shotOnSurvivor(report)
		local b = report.buckets and report.buckets.oath
		return b ~= nil and b.n >= 20 and b.minTo.IronBull ~= nil and b.minTo.IronBull <= 20, b and { samples = b.n, minFocusToOx = b.minTo.IronBull }
	end
	local sA, dA2 = shotOnSurvivor(oathA)
	local sB, dB2 = shotOnSurvivor(oathB)
	check("M4-05.both_clients_oath_shot_frames_the_survivor", sA and sB, { A = dA2, B = dB2 })
	ask(A, "TwinsStop"); ask(B, "TwinsStop")

	-- Wipe of two (item 3), then the same client retries.
	local resets = cues("BossReset")
	local wiped = wipeBoth()
	check("M4-02.wipe_of_two_resets_both_fighters", wiped and cues("BossReset") == resets + 1 and cues("BossDefeated") == defeats
		and gone(firstIds) and WorldS.GetSession(A.UserId).Bosses.TwinSentinels == nil and WorldS.GetSession(B.UserId).Bosses.TwinSentinels == nil,
		{ reset = wiped, resets = cues("BossReset") - resets })
	check("M4-02.both_players_put_back_outside_after_the_wipe", bothOutside())
	local retried, whyRetry, twins2 = openCourt(true, true)
	check("M4-02.same_client_retries_and_both_players_return", retried == true and twins2 ~= nil and WorldS.IsInBossFight(A.UserId) and WorldS.IsInBossFight(B.UserId)
		and door and door:GetAttribute("Sealed") == true, { why = whyRetry })
	if twins2 then
		local z2, o2 = twins2[1], twins2[2]
		check("M4-02.retry_brings_fresh_whole_unsworn_Twins", z2.Id ~= firstIds[1] and o2.Id ~= firstIds[2] and z2.Root ~= firstRoots[1] and o2.Root ~= firstRoots[2]
			and whole(z2) and whole(o2) and z2.Model:GetAttribute("AsuraBossEnraged") == nil and o2.Model:GetAttribute("AsuraBossEnraged") == nil)
		-- Ox first.
		z2.Fighter.ActiveHP = z2.Fighter.MaxHP * 0.25
		task.wait(2.5) -- the entry handoff
		calm()
		local oaths2, defeats2 = cues("BossEnrage"), cues("BossDefeated")
		fell(o2)
		local sworn2 = untilTrue(function() return cues("BossEnrage") > oaths2 end, 4)
		task.wait(3)
		check("M4-02.ox_first_one_oath_full_restore_fight_stays_sealed", sworn2 ~= nil and z2.Model:GetAttribute("AsuraBossEnraged") == true and whole(z2)
			and cues("BossEnrage") == oaths2 + 1 and cues("BossDefeated") == defeats2 and WorldS.IsInBossFight(A.UserId) and WorldS.IsInBossFight(B.UserId),
			{ oaths = cues("BossEnrage") - oaths2, hp = z2.Fighter.ActiveHP, max = z2.Fighter.MaxHP })
		local ids2 = { z2.Id, o2.Id }
		check("M4-02.second_wipe_of_two_ends_it", wipeBoth() and gone(ids2))
		bothOutside()
	end

	-- Item 5: one player's death leaves the fight running for the other (the death is seeded, as in the one-player probe).
	local up, whyUp, twins3 = openCourt(true, true)
	if twins3 then
		task.wait(2.5)
		calm()
		local eB = C.GetEntity(B.UserId)
		local defeats3 = cues("BossDefeated")
		eB.Respawning = true
		local left = untilTrue(function() return not WorldS.IsInBossFight(B.UserId) end, 6)
		task.wait(1)
		local still = pair()
		check("M4-02.one_death_leaves_the_fight_running_for_the_other", up == true and left ~= nil and WorldS.IsInBossFight(A.UserId) and still ~= nil
			and AI.IsBossPresent(boss.Id) and door and door:GetAttribute("Sealed") == true and cues("BossDefeated") == defeats3,
			{ bLeft = left ~= nil, aInFight = WorldS.IsInBossFight(A.UserId), twinsAlive = still ~= nil })
		eB.Respawning = false
		check("M4-02.fallen_player_is_kept_out_of_the_running_fight", untilTrue(function()
			local b = standing(B)
			return b and not inArenaAt(b.Root.Position) and not WorldS.IsInBossFight(B.UserId)
		end, 8) ~= nil and B:GetAttribute("AsuraEncounter") == nil)
		local rescaled = untilTrue(function()
			local t = pair()
			return t and t[1].Model:GetAttribute("AsuraSizedFor") == nil and t[2].Model:GetAttribute("AsuraSizedFor") == nil
		end, 12)
		info("M4-02.twins_rescale_for_one_after_the_death", { rescaled = rescaled ~= nil })
	else
		check("M4-02.one_death_leaves_the_fight_running_for_the_other", false, { reason = "the third entry did not open", why = whyUp })
	end
	endCourt()

	owed("M4-02.second_fall_completes_once_and_pays_each", "completing the fight writes the clear and pays Essence into each profile, which this harness never writes; needs two disposable accounts and a hand (items 1 and 2's completion half; the one-player probe never lets the second Twin fall either)")
	owed("M4-02.real_deaths_and_real_blows", "real KOs by the Twins' own attacks are not driven; the deaths and wipes above are seeded through Entity.Respawning")
	owed("M4-02.overhead_tag_after_a_stream_out_on_a_second_client", "a stream-out and return on a second client needs a hand (the tag fix is the UI session's)")
	owed("M4-05.sounds_heard_by_both_players_and_an_outsider_hearing_none", "audio cannot be measured from a script; needs ears on two clients and one outside the gate")
end

-------------------------------------------------------------------------------------------------
-- M5-02: a second player sees no bubbles
-------------------------------------------------------------------------------------------------

local function m502()
	local sA, sB = WorldS.GetSession(A.UserId), WorldS.GetSession(B.UserId)
	local ID = HearthKit.Id
	local lin = HearthKit.Speakers.Lin
	local beside = Vector3.new(lin.X - 6, lin.Y, lin.Z + 2)
	local lookAtLin = Vector3.new(lin.X, beside.Y, lin.Z)
	local promenade = Vector3.new(94, 603, 900)
	protect(true)
	local titles = { A = ask(A, "CloseTitle"), B = ask(B, "CloseTitle") }
	info("M5-02.title_screens_closed_on_the_clients", titles)
	place(A, CFrame.lookAt(promenade, promenade + Vector3.new(0, 0, 1)), 2)
	place(B, CFrame.lookAt(promenade + Vector3.new(4, 0, 0), promenade + Vector3.new(0, 0, 1)), 1)
	-- A holds a sovereign's flag; B holds none. Neither has seen the scene; both have "begun" (walked from where first seen).
	for _, id in HearthKit.Sovereigns do
		sA.Bosses[id] = nil
		sB.Bosses[id] = nil
	end
	sA.Bosses[HearthKit.Sovereigns[2]] = true
	sA.Discoveries[ID], sB.Discoveries[ID] = nil, nil
	A:SetAttribute(HearthKit.Attribute, nil)
	B:SetAttribute(HearthKit.Attribute, nil)
	WorldS.Refresh(A.UserId); WorldS.Refresh(B.UserId)
	state.finds = {}
	sA.Hearth = { From = beside, Last = beside, Begun = true, Since = nil }
	sB.Hearth = { From = beside, Last = beside, Begun = true, Since = nil }
	place(A, CFrame.lookAt(beside, lookAtLin), 0.5)
	place(B, CFrame.lookAt(beside + Vector3.new(0, 0, -3.5), lookAtLin), 0.5)
	local named = untilTrue(function() return A:GetAttribute(HearthKit.Attribute) == ID end, HearthKit.Settle + 15)
	check("M5-02.scene_told_to_A_alone", named ~= nil and B:GetAttribute(HearthKit.Attribute) == nil and findsFor(A.UserId, ID) == 1 and findsFor(B.UserId, ID) == 0
		and sA.Discoveries[ID] == true and sB.Discoveries[ID] == nil, { A = A:GetAttribute(HearthKit.Attribute), B = B:GetAttribute(HearthKit.Attribute), calls = state.finds })
	local viewA = untilTrue(function()
		local v = ask(A, "HearthView")
		return if v.bubbles and v.bubbles > 0 then v else nil
	end, 25)
	task.wait(2)
	local viewB = ask(B, "HearthView")
	local eA, eB = standing(A), standing(B)
	local sep = (eA and eB) and (eA.Root.Position - eB.Root.Position).Magnitude or math.huge
	check("M5-02.A_sees_bubbles", viewA ~= nil and viewA.parts == 0 and viewA.sounds == 0, viewA)
	check("M5-02.second_player_beside_them_sees_no_bubbles", viewA ~= nil and viewB.bubbles == 0 and not viewB.playing and not viewB.timeout and sep <= 12,
		{ B = viewB, studsApart = sep })
	task.wait(4)
	local laterB = ask(B, "HearthView")
	check("M5-02.still_no_bubbles_for_the_second_player_a_few_seconds_on", laterB.bubbles == 0 and not laterB.timeout, laterB)
	-- Leave the scene: both walk far off, so A's client ends its scene ("left") and nothing keeps playing.
	place(A, CFrame.lookAt(promenade, promenade + Vector3.new(0, 0, 1)), 1.5)
	place(B, CFrame.lookAt(promenade + Vector3.new(4, 0, 0), promenade + Vector3.new(0, 0, 1)), 1)
	local ended = untilTrue(function()
		local v = ask(A, "HearthView")
		return if v.bubbles == 0 and not v.timeout then v else nil
	end, 20)
	info("M5-02.scene_ended_on_A_when_it_left", { ended = ended ~= nil })
	owed("M5-02.skip_by_key_or_tap", "a key press or tap by a hand is needed to skip; not driven here")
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
	local function svc(name) return require(S:FindFirstChild(name, true)) end
	C, AI, WorldS, Persistence = svc("CharacterService"), svc("AIService"), svc("WorldService"), svc("PersistenceService")
	Walls, Crows, Duo, Arenas = svc("HiddenWallService"), svc("WitnessBirdService"), svc("BossDuo"), svc("BossArenas")
	local OW = svc("OverworldService")
	local Shared = RS.AsurasPath.Shared
	World = require(Shared.WorldDefinitions)
	Overworld = require(Shared.Overworld)
	WallKit, CrowKit = require(Shared.HiddenWalls), require(Shared.WitnessBirds)
	ClearedKit, HearthKit = require(Shared.ClearedGround), require(Shared.HearthScene)
	local list = Players:GetPlayers(); table.sort(list, function(a, b) return a.UserId < b.UserId end)
	A, B = list[1], list[2]
	assert(untilTrue(function()
		return ready[A.UserId] and ready[B.UserId] and C.GetEntity(A.UserId) and C.GetEntity(B.UserId)
			and WorldS.GetSession(A.UserId) and WorldS.GetSession(B.UserId) and Persistence.Get(A.UserId) and Persistence.Get(B.UserId)
	end, 300), "client and profile bootstraps")
	check("two real clients booted", true, { A = A.UserId, B = B.UserId, mockProfiles = Persistence.IsMock })
	-- The title owns the camera and lighting until it is passed; the 11 Dec run skipped this and M4-05's view checks failed.
	-- QaOpening passes each client's title and appearance screen through their own handlers; the attribute is Play-only
	-- and cleared in cleanup (PreSaveAssetCheck fails if it is ever saved).
	game:GetService("ReplicatedStorage"):SetAttribute("AsuraQAPassOpening", true)
	local openA
	task.spawn(function() openA = ask(A, "PassOpening", { timeout = 120 }, 130) end)
	local openB = ask(B, "PassOpening", { timeout = 120 }, 130)
	untilTrue(function() return openA ~= nil end, 140)
	openA = openA or { timeout = true }
	check("title scene gone on both clients before any view check", openA.gone == true and openB.gone == true, { A = openA, B = openB })
	assert(Persistence.IsMock, "profiles are live, not the Studio mock: refusing to touch them")
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 900)
	info("overworld terrain generation finished", { done = gen ~= nil, stats = OW.Stats() })

	state.snaps[A.UserId], state.snaps[B.UserId] = snapshot(A), snapshot(B)
	installReadFind()
	protect(true)
	section("M3-01", m301)
	section("M5-01", m501)
	section("M3-03", m303)
	section("M4-01", m401)
	section("M4-02", m402)
	section("M5-02", m502)
end, debug.traceback)

-- Put everything back, whatever happened above.
local cleanup = {}
pcall(function()
	for _, p in { A, B } do
		local e = p and C.GetEntity(p.UserId)
		if e then e.Respawning = false end
	end
end)
pcall(function() if state.calm then uncalm() end end)
pcall(function() if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end end)
pcall(function()
	for _, p in { A, B } do
		if p and p.Parent then pcall(ask, p, "TwinsStop", nil, 5) end
	end
end)
pcall(function() task.wait(1.5) end) -- WorldService resets the court on its next tick
pcall(freeBoth)
pcall(function()
	for _, p in { A, B } do
		local gui = p and p:FindFirstChildOfClass("PlayerGui")
		local note = gui and gui:FindFirstChild("HiddenWallNote")
		if note then note:Destroy() end
	end
end)
if state.realCue then
	C.Cue = state.realCue
	cleanup.cueRestored = C.Cue == state.realCue
end
if state.realReadFind then
	WorldS.ReadFind = state.realReadFind
	cleanup.readFindRestored = WorldS.ReadFind == state.realReadFind
end
for _, p in { A, B } do
	if p and state.snaps[p.UserId] then
		cleanup["restored_" .. p.UserId] = restore(p, state.snaps[p.UserId])
	end
end
pcall(function()
	local left = 0
	for _, root in { workspace, RS } do
		for _, d in root:GetDescendants() do
			if string.sub(d.Name, 1, 5) == "Probe" then left += 1 end
		end
	end
	cleanup.probeLeftovers = left
end)
game:GetService("ReplicatedStorage"):SetAttribute("AsuraQAPassOpening", nil)
cleanup.qaOpeningCleared = game:GetService("ReplicatedStorage"):GetAttribute("AsuraQAPassOpening") == nil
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
