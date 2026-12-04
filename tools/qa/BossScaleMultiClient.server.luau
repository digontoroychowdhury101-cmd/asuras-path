--!nonstrict
-- Unmapped Studio-only harness: boss health by fighter count (758ce4f) with TWO real local clients. Evidence type: seeded
-- Studio diagnostic. Shen is spawned through AIService.SpawnBoss with both players as the fight roster (the lake fight
-- itself needs the relic wake), players are held near him with KO protection, and one is felled by seeded damage.
-- Observes AIService.updatePartyScale and PartyScaling.applyBoss on the live server; changes no rule.
-- Rule under test (creator, 3 Dec 2026): health = base x (1 + 0.2 x (fighters - 1)), posture rises by 0.4 of that rise.
-- Launch (in memory only, never saved): inject this Script, BossScaleMultiClient.client.luau as a LocalScript and a
-- RemoteEvent "BossScaleQA" in ReplicatedStorage, then StudioTestService:ExecuteMultiplayerTestAsync(2, {}).
-- Boss under test: ReplicatedStorage attribute BossScaleQA_Boss (a World.Bosses id), Shen when unset (Titan: 4 Dec 2026).
-- Results: "[BossScale] PASS|FAIL|INFO ..." lines and one "[BossScale RESULT] {json}", also returned through EndTest.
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

local result = { kind = "Seeded Studio diagnostic: boss health by fighter count, 2 local clients", checks = {}, info = {} }
local function check(ok, name, details)
	table.insert(result.checks, { name = name, passed = ok == true, details = details })
	print(string.format("[BossScale] %s %s %s", if ok then "PASS" else "FAIL", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function info(name, details)
	table.insert(result.info, { name = name, details = details })
	print(string.format("[BossScale] INFO %s %s", name, if details ~= nil then Http:JSONEncode(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end
local function close(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end
local function vec(v) return { math.round(v.X), math.round(v.Y), math.round(v.Z) } end
local function report(p)
	reports[p.UserId] = nil
	event:FireClient(p, "Report")
	untilTrue(function() return reports[p.UserId] ~= nil end, 10)
	return reports[p.UserId] or {}
end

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
	-- The overworld ground guard bounces a body over unwritten terrain to an altar; wait for generation first.
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 900)
	info("overworld terrain generation finished", { done = gen, stats = OW.Stats() })

	local boss = World.Bosses[RS:GetAttribute("BossScaleQA_Boss") or "GrandmasterShen"]
	assert(boss, "no such boss")
	local base = boss.Phases[1].Stats
	local spawn = Vector3.new(boss.Spawn.X, boss.Spawn.Y, boss.Spawn.Z)
	local function hold(p, dx)
		local at = spawn + Vector3.new(dx, 2, 16)
		local f = CFrame.lookAt(at, spawn + Vector3.new(0, 2, 0))
		C.Teleport(p.UserId, f)
		event:FireClient(p, "Hold", f)
	end
	-- A long generation can outlast a body (5 Dec 2026: entity nil after 437 s); wait for both to stand again.
	assert(untilTrue(function() return C.GetEntity(A.UserId) ~= nil and C.GetEntity(B.UserId) ~= nil end, 60), "players respawned after generation")
	for i, p in { A, B } do
		C.GetEntity(p.UserId).Fighter.KOProtected = true
		hold(p, if i == 1 then -5 else 5)
	end
	task.wait(3)
	-- Without the relic wake the lake has no floor: run 2 found Shen KO at y -408 and the ground guard had returned both
	-- players to the nearest written altar. Stage the fight there instead: Shen is set on that ground, anchored and held
	-- under the combat lock his waiting rig uses, so he stands through the drop window. His attack-timing guards on the
	-- rescale are covered by tools/test_party_scaling.luau, not by this probe.
	local site = C.GetEntity(B.UserId).Root.Position
	info("players after the lake hold (the ground guard may have moved them)", { A = vec(C.GetEntity(A.UserId).Root.Position), B = vec(site) })

	local id = AI.SpawnBoss(boss.Id, { A.UserId, B.UserId })
	check(id ~= nil, boss.Name .. " spawned with both players as the fight roster", id)
	local e = id and C.GetEntity(id)
	assert(e, "no boss entity")
	do
		local stand = e.Humanoid.HipHeight + e.Root.Size.Y * 0.5
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local skip = { e.Model }
		for _, p in { A, B } do if p.Character then table.insert(skip, p.Character) end end
		params.FilterDescendantsInstances = skip
		local at = site + Vector3.new(0, 0, if boss.Id == "GrandmasterShen" then -16 else -28) -- a hull body stands clear of the players
		local hit = workspace:Raycast(at + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
		local groundY = if hit then hit.Position.Y else site.Y - 3
		e.Root.Anchored = true
		C.Cinematic(id, math.huge)
		C.Teleport(id, CFrame.lookAt(Vector3.new(at.X, groundY + stand, at.Z), Vector3.new(site.X, groundY + stand, site.Z)))
		info(boss.Name .. " staged beside the players", { at = vec(e.Root.Position), ground = hit ~= nil, state = e.Fighter.State })
	end
	info(boss.Name .. " caps at spawn", { maxHP = e.Fighter.MaxHP, posture = e.Fighter.PostureCapacity, base = { base.MaxHP, base.PostureCapacity } })
	untilTrue(function() return e.Model:GetAttribute("AsuraSkinStatus") ~= nil end, 5) -- BossSkin attaches just after spawn
	info(boss.Name .. " skin on the server", { skin = e.Model:GetAttribute("AsuraSkinStatus"), body = e.Model:GetAttribute("AsuraBody") })

	local want2 = { hp = base.MaxHP * 1.2, posture = base.PostureCapacity * 1.08 }
	local scaled = untilTrue(function()
		return e.Model:GetAttribute("AsuraSizedFor") == 2 and close(e.Fighter.MaxHP, want2.hp)
	end, 20)
	check(scaled and close(e.Fighter.PostureCapacity, want2.posture),
		"two living fighters: " .. boss.Name .. " health x1.2, posture x1.08, AsuraSizedFor 2",
		{ maxHP = e.Fighter.MaxHP, wantHP = want2.hp, posture = e.Fighter.PostureCapacity, wantPosture = want2.posture,
			sizedFor = e.Model:GetAttribute("AsuraSizedFor"), activeFraction = e.Fighter.ActiveHP / e.Fighter.MaxHP })

	-- Hold both players 14 studs from where Shen stands now (the tag shows within 70 studs), refreshed while it fades in.
	local function holdNear(p, dx)
		local at = e.Root.Position + Vector3.new(dx, 0, 14)
		local f = CFrame.lookAt(at, e.Root.Position)
		C.Teleport(p.UserId, f)
		event:FireClient(p, "Hold", f)
	end
	for _ = 1, 4 do
		holdNear(A, -5); holdNear(B, 5)
		task.wait(0.5)
	end
	task.wait(1) -- the tag fades in over 0.4 s
	info("server positions before the client reports", { shenRoot = vec(e.Root.Position), shenPivot = vec(e.Model:GetPivot().Position),
		A = vec(C.GetEntity(A.UserId).Root.Position), B = vec(C.GetEntity(B.UserId).Root.Position) })
	for _, p in { A, B } do
		local r = report(p)
		check(r.found == true and close(r.maxHealth, want2.hp), "client " .. p.UserId .. " sees " .. boss.Name .. " MaxHealth " .. want2.hp, r)
		if r.tagRunning then
			check(r.tag == "Sized for 2", "client " .. p.UserId .. " shows 'Sized for 2' over " .. boss.Name, { tag = r.tag, transparency = r.tagTransparency })
		else
			info("client " .. p.UserId .. " has no party tag view (controller not started on this client)", r)
		end
	end

	-- A falls: one living fighter, so Shen returns to his own base at the next safe step.
	local ea = C.GetEntity(A.UserId)
	ea.Fighter.KOProtected = false
	local outcome = C.ApplyArea(id, ea.Id, ea.Fighter.ActiveHP + ea.Fighter.RecoverableHP + 5, 0, true)
	local fellAt = os.clock()
	local function down() local x = C.GetEntity(A.UserId); return A.Parent == nil or x == nil or x.Fighter.State == "KO" or x.Respawning end
	local route = "seeded damage"
	if not untilTrue(down, 4) then
		-- Damage can be refused (title-screen or cinematic guards); a player leaving is the other way the count drops.
		info("seeded damage did not fell A; A leaves the test instead", { outcome = outcome, state = ea.Fighter.State, hp = ea.Fighter.ActiveHP })
		route = "leave"
		fellAt = os.clock()
		event:FireClient(A, "Leave")
	end
	check(untilTrue(down, 25), "A is out of the fight by " .. route, { outcome = outcome })
	-- Sample the two rescale guards we can see from outside (Shen's fighter state, an attack in flight) every step of
	-- the drop window, so a missed drop names its blocker.
	local Attacks = require(S:FindFirstChild("BossAttackService", true))
	local samples, safe, states, firstSafe = 0, 0, {}, nil
	local dropped = false
	local watchStart = os.clock()
	while os.clock() - watchStart < 30 do
		samples += 1
		local st = e.Fighter.State
		states[st] = (states[st] or 0) + 1
		local attacking = Attacks.lastImpact(id) ~= nil
		if st ~= "Startup" and st ~= "Active" and st ~= "KO" and not attacking then
			safe += 1
			firstSafe = firstSafe or (os.clock() - watchStart)
		end
		if e.Model:GetAttribute("AsuraSizedFor") == nil and close(e.Fighter.MaxHP, base.MaxHP) then dropped = true break end
		Run.Heartbeat:Wait()
	end
	local aState = C.GetEntity(A.UserId)
	info("rescale guard samples during the drop window", { samples = samples, safeSamples = safe, firstSafeAt = firstSafe,
		states = states, attackAttr = e.Model:GetAttribute("AsuraBossAttack"), aState = aState and aState.Fighter.State,
		aRespawning = aState and aState.Respawning, shenAt = vec(e.Root.Position), bAt = vec(C.GetEntity(B.UserId).Root.Position) })
	check(dropped and close(e.Fighter.PostureCapacity, base.PostureCapacity),
		"one fighter left: " .. boss.Name .. " back to base health and posture, tag cleared",
		{ maxHP = e.Fighter.MaxHP, posture = e.Fighter.PostureCapacity, sizedFor = e.Model:GetAttribute("AsuraSizedFor"),
			seconds = os.clock() - fellAt, bAlive = C.GetEntity(B.UserId).Fighter.State ~= "KO" })

	if B.Parent then
		task.wait(0.6) -- PartyScaleTag fades out over 0.4 s keeping its last text, then destroys the label
		local r = report(B)
		info("client B after the drop", r)
	end
	AI.DespawnBoss(boss.Id)
	for _, p in { A, B } do if p.Parent then event:FireClient(p, "Release") end end
end, debug.traceback)

result.passed = ok
result.error = if ok then nil else err
local failed = 0
for _, c in result.checks do if not c.passed then failed += 1 end end
result.failed = failed
if not ok then print("[BossScale] FAIL harness aborted " .. tostring(err)) end
local encoded = Http:JSONEncode(result)
print("[BossScale RESULT] " .. encoded)
pcall(function() STS:EndTest(encoded) end)
