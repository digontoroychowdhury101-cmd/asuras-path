--!nonstrict
-- Unmapped Studio-only Play harness for Sovereign Wu's court (queue item 24b), with TWO real local clients. Modelled on
-- tools/qa/BossScaleMultiClient.server.luau. Evidence type: seeded Studio diagnostic (live AI, KO-protected players).
-- Observes, and changes no game rule:
--   * Wu is spawned through AIService.SpawnBoss with both players as the fight roster, in her Observatory court
--     (World.Bosses.SovereignWu.Spawn, repointed by Overworld to the Starless Observatory); players are held near her under
--     KO protection, re-placed beside her as she teleports.
--   * At each attack start (the AsuraTelegraph attribute "<warning>|<move>|<impact>", or Fighter.Move for a melee swing) it logs the
--     move, the phase, the template the actor wears, the playing AsuraBossAnimation_* track names and their TimePosition (read from
--     the server's Animator; the game plays boss clips on the clients, so this is usually "none" and the clients report their own
--     tracks), the key BossAnimationRules.resolve would pick (and whether the actor carries that clip id), and the contact time:
--     BossAnimationRules.Contacts.SovereignWu when src has it, else the fallback Strike 0.5, SoulSpears 1.25,
--     StarlessSingularity 1.8, BloodflameRitual 2.5.
--   * It then seeds damage to cross the phase threshold (the only state it changes, as BossProbe ops.phase does), and logs the
--     phase change P1 -> P2 Transform and which template (AsuraBossSkin attribute Template) the actor wears after it.
-- Launch (in memory only, never saved): during Play insert this Script into ServerScriptService, WuCourtMultiClient.client.luau as a
-- LocalScript in StarterPlayerScripts and a RemoteEvent "WuCourtQA" in ReplicatedStorage, then
-- StudioTestService:ExecuteMultiplayerTestAsync(2, {}). Optional ReplicatedStorage attributes, set before launch:
--   WuCourtQA_Boss (World.Bosses id, default SovereignWu; TwinSentinels shows the Iron Bull for the client's Bull close-up),
--   WuCourtQA_Players (default 2), WuCourtQA_Seconds (observe window per phase, default 45), WuCourtQA_Phase2 (false skips the
--   seeded phase change), WuCourtQA_Camera ("Wu" or "Bull": the clients' optional camera hold).
-- Results: flat "[WuCourt] key=value" prints, the same lines in workspace attribute WuCourtQA_Result (newline separated), the
-- counts in WuCourtQA_Passed / WuCourtQA_Failed, WuCourtQA_Done = true when finished, and the string returned through EndTest
-- (skipped when ReplicatedStorage attribute WuCourtQA_Hold is true, for recorded takes: EndTest ends a running capture).
-- Functional checks only: the two-client timing is not trusted (see memory: PC RAM and Studio focus throttle).
local Run = game:GetService("RunService")
if not Run:IsStudio() then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local STS = game:GetService("StudioTestService")
local event = RS:WaitForChild("WuCourtQA", 15)
if not event then return end

local BOSS_ID = RS:GetAttribute("WuCourtQA_Boss") or "SovereignWu"
local WANT_PLAYERS = RS:GetAttribute("WuCourtQA_Players") or 2
local WINDOW = RS:GetAttribute("WuCourtQA_Seconds") or 45
local WANT_PHASE2 = RS:GetAttribute("WuCourtQA_Phase2") ~= false
local LOOKS = { SovereignWu = "SovereignWu", TwinSentinels = "IronBull" } -- boss id -> the actor's AsuraLookKey
local LOOK = LOOKS[BOSS_ID] or BOSS_ID
local FALLBACK_CONTACTS = { Strike = 0.5, SoulSpears = 1.25, StarlessSingularity = 1.8, BloodflameRitual = 2.5 }

local ready, reports = {}, {}
event.OnServerEvent:Connect(function(p, op, data)
	if op == "Ready" then ready[p.UserId] = true
	elseif op == "Report" then reports[p.UserId] = data end
end)

local lines, passed, failed = {}, 0, 0
local function put(key, value)
	local line = key .. "=" .. string.gsub(tostring(value), "[\r\n]+", " ")
	table.insert(lines, line)
	print("[WuCourt] " .. line)
	workspace:SetAttribute("WuCourtQA_Result", table.concat(lines, "\n"))
end
local function check(ok, name, details)
	if ok then passed += 1 else failed += 1 end
	put("check." .. name, (if ok then "PASS" else "FAIL") .. (if details ~= nil then " " .. tostring(details) else ""))
end
local function untilTrue(fn, seconds)
	local deadline = os.clock() + seconds
	repeat if fn() then return true end task.wait(0.2) until os.clock() > deadline
	return false
end
local function vec(v) return string.format("%d,%d,%d", math.round(v.X), math.round(v.Y), math.round(v.Z)) end
local function report(p, stage)
	reports[p.UserId] = nil
	event:FireClient(p, "Report")
	untilTrue(function() return reports[p.UserId] ~= nil end, 10)
	local r = reports[p.UserId]
	local keys = {}
	for k in r or {} do table.insert(keys, k) end
	table.sort(keys)
	if not r then put("client." .. p.UserId .. "." .. stage .. ".report", "NONE (no reply in 10 s)") end
	for _, k in keys do put("client." .. p.UserId .. "." .. stage .. "." .. k, r[k]) end
	return r or {}
end

local ok, err = xpcall(function()
	assert(untilTrue(function() return workspace:GetAttribute("AsuraReady") and #Players:GetPlayers() >= WANT_PLAYERS end, 900), "players")
	local S = game:GetService("ServerScriptService").AsurasPath
	local C = require(S:FindFirstChild("CharacterService", true))
	local AI = require(S:FindFirstChild("AIService", true))
	local OW = require(S:FindFirstChild("OverworldService", true))
	local World = require(RS.AsurasPath.Shared.WorldDefinitions)
	local Rules = require(RS.AsurasPath.Shared.BossAnimationRules)
	local arenasModule = S:FindFirstChild("BossArenas", true)
	local Arenas = arenasModule and require(arenasModule)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b) return a.UserId < b.UserId end)
	assert(untilTrue(function()
		for _, p in list do if not (ready[p.UserId] and C.GetEntity(p.UserId)) then return false end end
		return true
	end, 300), "client bootstraps")
	put("players", #list)
	put("boss", BOSS_ID)
	put("look", LOOK)
	check(true, "real clients booted", #list)

	-- The ground guard bounces a body over unwritten terrain to an altar; wait for generation, then for the court itself.
	local gen = untilTrue(function() local st = OW.Stats(); return st.Total ~= nil and st.Done >= st.Total end, 900)
	put("overworld_generation_finished", gen)
	if Arenas and Arenas.ready then
		put("court_ready", untilTrue(function() return Arenas.ready(BOSS_ID) end, 180))
	else
		put("court_ready", "BossArenas module not found")
	end
	assert(untilTrue(function()
		for _, p in list do if not C.GetEntity(p.UserId) then return false end end
		return true
	end, 60), "players respawned after generation")

	local boss = World.Bosses[BOSS_ID]
	assert(boss, "no such boss " .. BOSS_ID)
	local spawn = Vector3.new(boss.Spawn.X, boss.Spawn.Y, boss.Spawn.Z)
	put("court_spawn", vec(spawn))
	put("court_region", boss.Region)
	local function hold(p, i, near)
		local base = near or spawn
		local at = base + Vector3.new((i - (#list + 1) / 2) * 4, 2, 16)
		local f = CFrame.lookAt(at, base + Vector3.new(0, 2, 0))
		C.Teleport(p.UserId, f)
		event:FireClient(p, "Hold", f)
	end
	for i, p in list do
		C.GetEntity(p.UserId).Fighter.KOProtected = true
		hold(p, i)
	end
	task.wait(2)

	local id = AI.SpawnBoss(boss.Id, (function() local t = {} for _, p in list do table.insert(t, p.UserId) end return t end)())
	check(id ~= nil, boss.Name .. " spawned with every player as the fight roster", id)
	local e = id and C.GetEntity(id)
	assert(e, "no boss entity")
	local model = e.Model
	untilTrue(function() return model:GetAttribute("AsuraSkinStatus") ~= nil end, 10) -- BossSkin attaches just after spawn
	put("spawn.actor", model.Name)
	put("spawn.look_key", model:GetAttribute("AsuraLookKey"))
	put("spawn.skin_status", model:GetAttribute("AsuraSkinStatus"))
	put("spawn.phase", model:GetAttribute("AsuraBossPhase"))
	put("spawn.position", vec(e.Root.Position))
	put("spawn.scale", string.format("%.2f", model:GetScale()))
	local function template()
		local skin = model:FindFirstChild("AsuraBossSkin")
		return skin and skin:GetAttribute("Template") or "none"
	end
	untilTrue(function() return template() ~= "none" end, 10)
	put("spawn.template", template())
	local clipAttrs = 0
	for k in model:GetAttributes() do if string.sub(k, 1, 19) == "AsuraBossAnimation_" then clipAttrs += 1 end end
	put("spawn.clip_attributes", clipAttrs)

	-- Attack starts.
	local attacks, seen = 0, {}
	local function serverTracks()
		local animator = e.Humanoid and e.Humanoid:FindFirstChildOfClass("Animator")
		if not animator then return "no_animator" end
		local names = {}
		for k, v in model:GetAttributes() do
			if string.sub(k, 1, 19) == "AsuraBossAnimation_" and type(v) == "string" then names[v] = string.sub(k, 20) end
		end
		local out = {}
		for _, t in animator:GetPlayingAnimationTracks() do
			table.insert(out, string.format("%s@%.3f", names[t.Animation.AnimationId] or t.Animation.AnimationId, t.TimePosition))
		end
		return if #out > 0 then table.concat(out, ",") else "none"
	end
	local function logAttack(source, move, kind, impact, stamp)
		local now = C.Now()
		local key = string.format("%s|%.2f", move, impact or stamp or now)
		if seen[key] then return end
		seen[key] = true
		attacks += 1
		local phase = model:GetAttribute("AsuraBossPhase") or 1
		local contacts = Rules.Contacts and Rules.Contacts[LOOK] and Rules.Contacts[LOOK][move]
		local contact, csource = nil, "none"
		if contacts then contact, csource = contacts[1], "BossAnimationRules.Contacts" elseif FALLBACK_CONTACTS[move] then contact, csource = FALLBACK_CONTACTS[move], "fallback" end
		local rig = if e.Humanoid and e.Humanoid.RigType == Enum.HumanoidRigType.R6 then "R6" else "R15"
		local okr, resolved = pcall(Rules.resolve, LOOK, phase, move, kind, rig, function(name) return model:GetAttribute(name) end)
		local p = string.format("attack.%02d", attacks)
		put(p .. ".t", string.format("%.2f", now))
		put(p .. ".source", source)
		put(p .. ".move", move)
		put(p .. ".kind", kind)
		put(p .. ".phase", phase)
		put(p .. ".template", template())
		put(p .. ".state", e.Fighter.State)
		put(p .. ".impact_in", if impact then string.format("%.2f", impact - now) else "n/a")
		put(p .. ".contact_s", if contact then string.format("%.2f", contact) else "none")
		put(p .. ".contact_source", csource)
		put(p .. ".resolved_key", if okr then resolved.Key else "ERR")
		put(p .. ".resolved_source", if okr then resolved.Source else tostring(resolved))
		put(p .. ".tracks_server", serverTracks())
		put(p .. ".animation_playing_attr", model:GetAttribute("AsuraAnimationPlaying") or "nil")
		task.delay(0.3, function() put(p .. ".tracks_server_plus_0.3s", serverTracks()) end)
	end
	model:GetAttributeChangedSignal("AsuraTelegraph"):Connect(function()
		local raw = model:GetAttribute("AsuraTelegraph")
		if type(raw) ~= "string" then return end
		local f = string.split(raw, "|")
		if f[2] then task.spawn(logAttack, "telegraph", f[2], f[1] or "?", tonumber(f[3])) end
	end)
	local function sample(seconds)
		local stop = os.clock() + seconds
		local nextHold = 0
		while os.clock() < stop and model.Parent do
			local fm = e.Fighter.Move
			if fm and fm.Id and e.Fighter.MoveStart then
				task.spawn(logAttack, "fighter_move", fm.Id, tostring(fm.Kind), nil, e.Fighter.MoveStart)
			end
			if os.clock() >= nextHold then -- she teleports: keep everyone beside her
				nextHold = os.clock() + 1.5
				for i, p in list do
					if p.Parent and C.GetEntity(p.UserId) then
						C.GetEntity(p.UserId).Fighter.KOProtected = true
						hold(p, i, e.Root.Position)
					end
				end
			end
			task.wait(0.1)
		end
	end

	-- Phase 1.
	task.wait(3) -- the entry handoff's framing shot
	for _, p in list do report(p, "phase1_start") end
	sample(WINDOW)
	put("phase1.attacks_seen", attacks)
	put("phase1.hp", string.format("%.0f/%.0f", e.Fighter.ActiveHP, e.Fighter.MaxHP))
	check(attacks > 0, "an attack started in phase 1", attacks)
	for _, p in list do report(p, "phase1_end") end

	-- The phase change P1 -> P2 Transform.
	local def2 = boss.Phases[2]
	if WANT_PHASE2 and def2 and def2.HPFraction then
		local before = template()
		local changed
		local conn = model:GetAttributeChangedSignal("AsuraBossPhase"):Connect(function()
			if model:GetAttribute("AsuraBossPhase") == 2 and not changed then changed = C.Now() end
		end)
		local attackerEntity = C.GetEntity(list[1].UserId)
		local deal = e.Fighter.ActiveHP - (e.Fighter.MaxHP * def2.HPFraction - 1)
		put("phase_change.template_before", before)
		put("phase_change.seeded_damage", string.format("%.0f", deal))
		if deal > 0 then C.ApplyArea(attackerEntity.Id, e.Id, deal, 0, true) end
		local reached = untilTrue(function() return model:GetAttribute("AsuraBossPhase") == 2 end, 30)
		check(reached, "phase attribute reached 2", model:GetAttribute("AsuraBossPhase"))
		conn:Disconnect()
		put("phase_change.t", if changed then string.format("%.2f", changed) else "n/a")
		put("phase_change.animation_set", model:GetAttribute("AsuraAnimationSet") or "nil")
		put("phase_change.animation_playing_attr", model:GetAttribute("AsuraAnimationPlaying") or "nil")
		put("phase_change.tracks_server", serverTracks())
		local swapped = untilTrue(function() return template() ~= before and template() ~= "none" end, 15)
		put("phase_change.template_after", template())
		check(swapped and string.find(template(), "_P2", 1, true) ~= nil, "the actor wears the P2 template after the Transform", template())
		local at = attacks
		sample(math.min(WINDOW, 30))
		put("phase2.attacks_seen", attacks - at)
		put("phase2.hp", string.format("%.0f/%.0f", e.Fighter.ActiveHP, e.Fighter.MaxHP))
		check(attacks > at, "an attack started in phase 2", attacks - at)
		for _, p in list do report(p, "phase2_end") end
	else
		put("phase_change", "skipped (no phase 2 for this boss or WuCourtQA_Phase2 is false)")
	end

	AI.DespawnBoss(boss.Id)
	for _, p in list do if p.Parent then event:FireClient(p, "Release") end end
end, debug.traceback)

if not ok then
	failed += 1
	put("harness.aborted", err)
end
put("summary.passed", passed)
put("summary.failed", failed)
workspace:SetAttribute("WuCourtQA_Passed", passed)
workspace:SetAttribute("WuCourtQA_Failed", failed)
workspace:SetAttribute("WuCourtQA_Done", true)
if not RS:GetAttribute("WuCourtQA_Hold") then -- Hold = true keeps Play running, so a video capture survives to its stop call
	pcall(function() STS:EndTest(table.concat(lines, "\n")) end)
end
