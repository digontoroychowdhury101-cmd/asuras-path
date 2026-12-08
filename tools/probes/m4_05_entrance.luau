-- Studio Play probe for expansion card M4-05 (the Twin Sentinels: entrance, oath sounds and the pair's clue). Not a test
-- suite: paste this as the Source of a temporary Script in ServerScriptService during a one-player Play (an execute_luau
-- require gets its own module copies, and this probe must share WorldService, AIService, BossAttackService and
-- CharacterService with the running server). Read the result from the script's "Log" and "Done" attributes; "Stage" names
-- the step in progress. The offline half is tools/test_twins_entrance.luau.
-- It changes only the live session's boss flags (WorldService.GetSession(pid).Bosses, never the saved profile) and always
-- puts them back. The player is kept standing by topping health back up each frame; the Twins never fall, and the fight
-- ends by despawning them, unrewarded. The codex check runs on its own in-memory ProfileStore, never the player's profile.
--
-- What it checks on the server:
--   1. entrance: with Shen's flag the gate opens; the BossIntro cue lists both Twins (Zhao first), carries the exact full
--      title and the 2.4 s shot; both models carry their entrance clips (AsuraBossAnimation_GeneralZhao_P1_Intro,
--      _IntroReady, IronBull_P1_Transform); the Ox stands 16 studs from Zhao; neither moves while the shot holds;
--   3. sounds: each special forced once (as in M4-03), its warnings logged with the element and the sound keys and times
--      the client should play (TwinsPresentationData), for the client snippet's lines to be compared against;
--   6a. the clue: the court's OathTablet carries NarrativeCatalog.Carvings.TwinOath, is non-solid and decorative, set in
--      the west guard plinth's face, near the gate;
--   6b. the codex, on an in-memory store: unbound before, still unbound after Shen only, the pair named after a seeded
--      first clear ("The Twin Sentinels" / "Marshal Voss and the Horned Bulwark, at rest").
-- Client side (the clips, the frame, the sounds) cannot be seen from here: run the client snippet first.
--
-- Client snippet: run in the Play client (execute_luau in the client) BEFORE the probe's Stage reads "entering". It
-- prints every Twins clip and sound as it starts, timed from Zhao's Intro, and adds _G.M405View(n) to pin the camera.
--   local RS, Run = game:GetService("ReplicatedStorage"), game:GetService("RunService")
--   local Audio = require(RS.AsurasPath.Shared.PresentationAssets).Audio
--   local O = require(RS.AsurasPath.Shared.Overworld)
--   local byId = {} for k, v in Audio do byId[v] = k end
--   local t0 = nil
--   local function stamp() return if t0 then string.format("%+.2f", os.clock() - t0) else "pre" end
--   -- AsuraAnimationPlaying is set on the client's copy by BossAnimations.play, so only a client can see Zhao's Intro. The
--   -- watcher attaches at once if AsuraEncounter is already set, and again whenever it changes (the attribute can arrive
--   -- after the model); Animator.AnimationPlayed is a second source that logs the clip's asset id (Intro matched by id).
--   local seen = {}
--   local function hook(m)
--     if m:GetAttribute("M405") then return end
--     m:SetAttribute("M405", true)
--     local function animator(an)
--       an.AnimationPlayed:Connect(function(track)
--         local id = track.Animation and track.Animation.AnimationId or "?"
--         local intro = m:GetAttribute("AsuraBossAnimation_GeneralZhao_P1_Intro")
--         if intro ~= nil and id == intro and t0 == nil then t0 = os.clock() end
--         print("M4-05 animator", stamp(), m:GetAttribute("AsuraLookKey"), track.Name, id, if intro ~= nil and id == intro then "INTRO" else "")
--       end)
--     end
--     for _, d in m:GetDescendants() do if d:IsA("Animator") then animator(d) end end
--     m:GetAttributeChangedSignal("AsuraAnimationPlaying"):Connect(function()
--       local a = tostring(m:GetAttribute("AsuraAnimationPlaying"))
--       if string.find(a, "GeneralZhao_P1_Intro|", 1, true) then t0 = os.clock(); print("M4-05 INTRO started", stamp()) end
--       print("M4-05 clip", stamp(), m:GetAttribute("AsuraLookKey"), a)
--     end)
--     m.DescendantAdded:Connect(function(d)
--       if d:IsA("Animator") then animator(d) end
--       if d:IsA("Sound") then task.defer(function()
--         print("M4-05 sound", stamp(), m:GetAttribute("AsuraLookKey"), byId[d.SoundId] or d.SoundId, string.format("pitch %.2f rolloff %d", d.PlaybackSpeed, d.RollOffMaxDistance))
--       end) end
--     end)
--   end
--   local function watch(m)
--     if seen[m] then return end
--     seen[m] = true
--     if m:GetAttribute("AsuraEncounter") == "TwinSentinels" then hook(m) end
--     m:GetAttributeChangedSignal("AsuraEncounter"):Connect(function()
--       if m:GetAttribute("AsuraEncounter") == "TwinSentinels" then hook(m) end
--     end)
--   end
--   for _, m in workspace:GetDescendants() do if m:IsA("Model") then watch(m) end end
--   workspace.DescendantAdded:Connect(function(m) if m:IsA("Model") then task.defer(watch, m) end end)
--   local c = O.Courts.TwinSentinels
--   local tab = Vector3.new(c.Arena.Center.X - 32, c.Floor + 2.5, c.Gate.Placement.Z + 21.2)
--   local views = {
--     { tab + Vector3.new(0, 1.2, 7), tab },                                       -- 1: the tablet, square on
--     { Vector3.new(c.Gate.Outside.X, c.Floor + 6, c.Gate.Outside.Z + 14), tab },  -- 2: the tablet from the approach
--     { Vector3.new(c.Arena.Center.X, c.Floor + 9, c.Arena.Center.Z + 46), Vector3.new(c.Spawn.X + 8, c.Floor + 5, c.Spawn.Z) }, -- 3: the pair from the door
--   }
--   _G.M405View = function(n)
--     Run:UnbindFromRenderStep("M405View")
--     local dof = workspace.CurrentCamera:FindFirstChild("AsuraTitleDOF")
--     if dof then dof.Enabled = n == nil end
--     if not n then return end
--     local v = views[n]
--     Run:BindToRenderStep("M405View", Enum.RenderPriority.Last.Value + 10, function()
--       workspace.CurrentCamera.CFrame = CFrame.lookAt(v[1], v[2]); workspace.CurrentCamera.FieldOfView = 56
--     end)
--   end
-- Expected snippet lines: "clip +0.00 GeneralZhao GeneralZhao_P1_Intro|Override" (or |Custom), "clip +0.78 IronBull
-- IronBull_P1_Transform|...", "sound +1.40 IronBull AnvilHammer pitch 0.85", "clip ~+2.4..2.6 GeneralZhao
-- GeneralZhao_P1_IntroReady|..."; then per special the keys the probe lists, at the times it lists (+-0.05 s).
--
-- Visual checks for the loop (stills or a short video; call _G.M405View(n) in the client, then _G.M405View() to release):
--   V1 (live, Stage "entering"): the entry shot holds both Twins whole, heads and feet, Zhao's face readable; the Ox's
--      maul meets his shield as Zhao's head lifts; Zhao steps into guard when control returns. Capture 3 s from the gate.
--   V2 (_G.M405View(1)): the carved line is legible, flush on the plinth, unlit by any glow; nothing flashes.
--   V3 (_G.M405View(2)): the tablet reads as part of the empty plinth from the way in; not a pickup, no prompt.
--   V4 (_G.M405View(3) during part B's pause): both Twins and both bars and tags in one frame (readability is the UI
--      session's: report only).
--   V5 (live, with sound, Stage "spear in 5 s"): Lightning Spear's riser then three cracks on the three beats; Iron Charge's
--      anvil and the stone hit; the two read as different elements.
local out = {}
local function log(s)
	table.insert(out, s)
	script:SetAttribute("Log", table.concat(out, "\n"))
end
local function stage(s) script:SetAttribute("Stage", s) end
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
	log((if condition then "PASS " else "FAIL ") .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	if not condition then failures += 1 end
end
local function v3(v) return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z) end

local s, saved, AI, Chars, pid, home, originalCue, keeper, traceConn
local ok, err = pcall(function()
	local SSS, RS, Players = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("Players")
	local Services = SSS.AsurasPath.Services
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	local WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local Duo = require(Services.BossDuo)
	local Attacks = require(Services.BossAttackService)
	local Tactics = require(Services.BossTactics)
	local Handoff = require(Services.EncounterHandoff)
	local ProfileStore = require(Services.ProfileStore)
	local Shared = RS.AsurasPath.Shared
	local World = require(Shared.WorldDefinitions)
	local Overworld = require(Shared.Overworld)
	local Narrative = require(Shared.NarrativeCatalog)
	local Schema = require(RS.AsurasPath.ProfileSchema) -- ProfileSchema sits beside Shared, not in it
	local Catalog = require(Shared.BossAttackCatalog)
	local Data = require(Shared.TwinsPresentationData)
	local Codex = require(game:GetService("StarterPlayer").StarterPlayerScripts.AsurasPath.Controllers.CodexView)
	local court = Overworld.Courts.TwinSentinels
	local gate, A = court.Gate, court.Arena
	local boss = World.Bosses.TwinSentinels
	local function move(list, id) for _, a in Catalog[list] do if a.Id == id then return a end end return nil end

	-- 6b first (no fight needed): the codex on an in-memory store.
	stage("codex")
	do
		local memory = {}
		local db = { UpdateAsync = function(_, key, fn)
			local value = fn(ProfileStore.Copy(memory[key]))
			if value ~= nil then memory[key] = ProfileStore.Copy(value) end
			return ProfileStore.Copy(value)
		end }
		local engine = ProfileStore.new(db, Schema, { owner = "m4_05-codex", now = os.time, wait = task.wait, attempts = 1, leaseSeconds = 180 })
		local key = 1 -- a test key on the in-memory table only
		assert(engine:Load(key), "codex test profile did not load")
		local function entry()
			local souls = engine:Souls(key)
			for _, e in Codex.summary({ inventory = { LoreEntries = {} }, bosses = souls.world.bosses, story = souls.world.story }).Souls do
				if e.Id == "TwinSentinels" then return e end
			end
			return nil
		end
		local fresh = entry()
		check("codex, fresh profile: the pair is unbound and unnamed", fresh and not fresh.Known and fresh.Title == "Unbound sovereign", fresh and fresh.Hint)
		assert(engine:RecordBossDefeat(key, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence))
		local shen = entry()
		check("codex, Shen at rest: the pair is still unbound", shen and not shen.Known, shen and shen.Hint)
		assert(engine:RecordBossDefeat(key, "TwinSentinels", boss.Essence))
		local rested = entry()
		check("codex, after the seeded first clear: the pair's name and both fighters", rested and rested.Known and rested.Title == "The Twin Sentinels"
			and rested.Hint == "Marshal Voss and the Horned Bulwark, at rest", rested and (rested.Title .. " / " .. rested.Hint))
	end

	local player = assert(waitFor(function() local list = Players:GetPlayers(); return if #list == 1 then list[1] else nil end, 45),
		"run with one ready player")
	pid = player.UserId
	local function standing()
		local e = Chars.GetEntity(pid)
		return if e and e.Fighter.State ~= "KO" and not e.Respawning and player.Character == e.Model then e else nil
	end
	assert(waitFor(function() return standing() ~= nil and not Chars.IsSettling(pid) end, 30), "no standing player entity")
	s = assert(waitFor(function() return WorldService.GetSession(pid) end, 30), "no world session")
	saved = { Shen = s.Bosses.GrandmasterShen, Twins = s.Bosses.TwinSentinels }
	local altar = World.Altars.Altar_BambooShrine
	home = CFrame.new(altar.Spawn.X, altar.Spawn.Y, altar.Spawn.Z)
	check("the player is not in a boss fight or a duel", not WorldService.IsInBossFight(pid) and not Chars.IsInDuel(pid))
	check("the Twins are not already fighting", not AI.IsBossPresent(boss.Id))
	check("the court reports ready", waitFor(function() return BossArenas.ready(boss.Id) end, 90) == true)

	-- 6a. The clue tablet, as BossArenas built it.
	stage("clue tablet")
	do
		local tablet
		for _, d in workspace:GetDescendants() do
			if d.Name == "OathTablet" and d:IsA("BasePart") then tablet = d; break end
		end
		check("the court has one OathTablet", tablet ~= nil)
		if tablet then
			local gui = tablet:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChildOfClass("TextLabel")
			check("the tablet carries the catalogue's line, on its face toward the approach", label and label.Text == Narrative.Carvings.TwinOath.Text
				and gui.Face == Enum.NormalId.Back, label and label.Text)
			check("the tablet is decorative: no collision, no query, no touch", not tablet.CanCollide and not tablet.CanQuery and not tablet.CanTouch
				and tablet:GetAttribute("AsuraDecorative") == true)
			check("no prompt or light on the tablet", tablet:FindFirstChildWhichIsA("ProximityPrompt", true) == nil and tablet:FindFirstChildWhichIsA("Light", true) == nil)
			local d = Vector3.new(tablet.Position.X - gate.Outside.X, 0, tablet.Position.Z - gate.Outside.Z).Magnitude
			check("the tablet stands by the gate", d < 40, string.format("%.1f studs from the gate's outside mark", d))
			log("VIEW V2 camera " .. v3(tablet.Position + Vector3.new(0, 1.2, 7)) .. " looking at " .. v3(tablet.Position) .. " (_G.M405View(1))")
			log("VIEW V3 camera " .. v3(Vector3.new(gate.Outside.X, court.Floor + 6, gate.Outside.Z + 14)) .. " looking at the tablet (_G.M405View(2))")
		end
	end

	-- Every boss cue as the game sends it (the wrapper only listens; restored at the end).
	local events = {}

	-- Per-frame trace of the entrance shot (O-06 item 4: why the Twins moved ~99 studs in a held 2.4 s shot). It starts
	-- inside the BossIntro cue, so the first frame is the shot's start, and runs until 1 s after the shot ends. Per boss and
	-- Heartbeat it samples: time from the shot start, root position (0.1), the step since the last frame, the velocity
	-- magnitude, Root.Anchored, Humanoid MoveDirection and WalkSpeed, the fighter state, and whether a boss attack is in
	-- flight. Only frames that moved more than 0.05 studs, plus each boss's first and last frame, are logged (at most 120
	-- rows); a summary per boss names the biggest step and what was true on that frame.
	local TRACE_ROWS, TRACE_MIN = 120, 0.05
	local function startTrace(members, shot)
		if traceConn then return end
		local t0, endAt = os.clock(), os.clock() + shot + 1
		local bosses = {}
		for _, id in members do
			local e = Chars.GetEntity(id)
			if e and e.Root then
				local label = if e.Model:GetAttribute("AsuraLookKey") == "IronBull" then "Ox" else "Zhao"
				table.insert(bosses, { E = e, Label = label, Last = e.Root.Position, Total = 0, Frames = 0, Moving = 0, Rows = {}, Max = nil })
			end
		end
		local logged = 0
		local function sample(b, isFirst)
			local e = b.E
			if not e.Root.Parent then return nil end
			local pos = e.Root.Position
			local step = if isFirst then 0 else (pos - b.Last).Magnitude
			b.Last = pos
			b.Total += step
			b.Frames += 1
			local hum = e.Humanoid
			local row = {
				T = os.clock() - t0,
				Label = b.Label,
				Pos = Vector3.new(math.round(pos.X * 10) / 10, math.round(pos.Y * 10) / 10, math.round(pos.Z * 10) / 10),
				Step = step,
				Vel = e.Root.AssemblyLinearVelocity.Magnitude,
				Anchored = e.Root.Anchored,
				Move = if hum then hum.MoveDirection.Magnitude else nil,
				Walk = if hum then hum.WalkSpeed else nil,
				State = e.Fighter and e.Fighter.State or "?",
				Attack = Attacks.lastImpact(e.Id) ~= nil,
			}
			if step > TRACE_MIN then b.Moving += 1 end
			if not b.Max or step > b.Max.Step then b.Max = row end
			return row
		end
		local function text(r)
			return string.format("TRACE %s +%.3f pos %s step %.2f vel %.1f anchored %s move %s walk %s state %s attack %s", r.Label, r.T, v3(r.Pos), r.Step,
				r.Vel, tostring(r.Anchored), if r.Move then string.format("%.2f", r.Move) else "none", if r.Walk then string.format("%.1f", r.Walk) else "none",
				tostring(r.State), tostring(r.Attack))
		end
		local rows, lastRow = {}, {}
		for _, b in bosses do
			local r = sample(b, true)
			if r then table.insert(rows, r); lastRow[b] = r end
		end
		traceConn = game:GetService("RunService").Heartbeat:Connect(function()
			local done = os.clock() >= endAt
			for _, b in bosses do
				local r = sample(b, false)
				if r then
					lastRow[b] = r
					if r.Step > TRACE_MIN then table.insert(rows, r) end
				end
			end
			if not done then return end
			traceConn:Disconnect()
			traceConn = nil
			log(string.format("TRACE shot %.1f s from the BossIntro cue, plus 1 s; rows are frames that moved over %.2f studs", shot, TRACE_MIN))
			for _, b in bosses do if lastRow[b] and lastRow[b] ~= rows[#rows] then table.insert(rows, lastRow[b]) end end
			for _, r in rows do
				if logged >= TRACE_ROWS then log("TRACE rows capped at " .. TRACE_ROWS .. "; the summary below covers every frame"); break end
				logged += 1
				log(text(r))
			end
			for _, b in bosses do
				local m = b.Max
				log(string.format("TRACE SUMMARY %s: %d frames, %d moved over %.2f, total %.2f studs; biggest step %.2f at +%.3f (state %s, anchored %s, vel %.1f, move %s, walk %s, attack %s)",
					b.Label, b.Frames, b.Moving, TRACE_MIN, b.Total, m and m.Step or 0, m and m.T or 0, m and tostring(m.State) or "?", m and tostring(m.Anchored) or "?",
					m and m.Vel or 0, m and (if m.Move then string.format("%.2f", m.Move) else "none") or "?", m and (if m.Walk then string.format("%.1f", m.Walk) else "none") or "?",
					m and tostring(m.Attack) or "?"))
			end
		end)
	end

	originalCue = Chars.Cue
	Chars.Cue = function(kind, source, payload)
		table.insert(events, { Kind = kind, Source = source, T = Chars.Now(), D = payload })
		if kind == "BossIntro" and type(payload) == "table" and payload.boss == boss.Id and type(payload.members) == "table" then
			pcall(startTrace, payload.members, payload.shot or 2.4)
		end
		return originalCue(kind, source, payload)
	end
	local start = standing()
	local fullHP, debt = start.Fighter.ActiveHP, start.Fighter.RecoverableHP
	keeper = game:GetService("RunService").Heartbeat:Connect(function()
		local e = Chars.GetEntity(pid)
		if e and e.Fighter.State ~= "KO" then
			e.Fighter.ActiveHP = math.max(e.Fighter.ActiveHP, fullHP)
			e.Fighter.RecoverableHP = math.min(e.Fighter.RecoverableHP, debt)
			e.Fighter.Posture = 0
		end
	end)

	-- 1. The entrance: enter with Shen's flag, as the gate admits a player.
	s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = true, nil
	Chars.Teleport(pid, CFrame.lookAt(Vector3.new(gate.Outside.X, court.Floor + 4, gate.Placement.Z + 8), Vector3.new(A.Center.X, court.Floor + 4, A.Center.Z)))
	stage("entering in 8 s: run the client snippet and start V1's capture")
	task.wait(8)
	stage("entering")
	local first = #events + 1
	local opened, why = Chars.GetHooks().Interact(pid)
	local twins = waitFor(function()
		local members = Duo.members(boss.Id)
		local z, o = Chars.GetEntity(members[1] or 0), Chars.GetEntity(members[2] or 0)
		return if z and o then { z, o } else nil
	end, 15)
	check("with Shen's flag the gate opens and both Twins stand", opened and twins ~= nil, why)
	assert(twins, "no Twins")
	local zhao, ox = twins[1], twins[2]
	local intro = waitFor(function()
		for i = first, #events do if events[i].Kind == "BossIntro" and events[i].D and events[i].D.boss == boss.Id then return events[i] end end
		return nil
	end, 5)
	local d = intro and intro.D or {}
	check("the entry cue lists both Twins, Zhao first", type(d.members) == "table" and #d.members == 2 and d.members[1] == zhao.Id and d.members[2] == ox.Id
		and zhao.Model:GetAttribute("AsuraLookKey") == "GeneralZhao" and ox.Model:GetAttribute("AsuraLookKey") == "IronBull")
	check("the entry cue carries the exact full title", d.title == "The Twin Sentinels: Marshal Voss and the Horned Bulwark", d.title)
	check("the entry shot is 2.4 s", d.shot == 2.4, d.shot)
	for _, case in { { zhao, "GeneralZhao_P1_Intro" }, { zhao, "GeneralZhao_P1_IntroReady" }, { ox, "IronBull_P1_Transform" } } do
		local id = case[1].Model:GetAttribute("AsuraBossAnimation_" .. case[2])
		check(case[2] .. " is bound on the model", type(id) == "string" and string.match(id, "^rbxassetid://%d+$") ~= nil, id)
	end
	local zAt, oAt = zhao.Root.Position, ox.Root.Position
	check("the Ox stands 16 studs from Zhao", math.abs((oAt - zAt).Magnitude - 16) < 1, string.format("%.2f", (oAt - zAt).Magnitude))
	waitFor(function() return Handoff.window(boss.Id) == nil end, 12)
	local drift = math.max((zhao.Root.Position - zAt).Magnitude, (ox.Root.Position - oAt).Magnitude)
	log(string.format("MEASURE entry hold: the Twins moved %.2f studs during the shot (the server holds them)", drift))
	local beat = Data.beat(Data.Entrance.IronBull)
	log(string.format("EXPECT client: Zhao Intro at +0.00 from 0 (Action4); the Ox Transform at +%.2f from %.2f s (Action4); AnvilHammer from the Ox at +%.2f; "
		.. "Zhao IntroReady when the shot ends (+2.4 plus the camera's return) or at once on a skip", Data.Entrance.IronBull.Start, Data.Entrance.IronBull.From, beat))

	-- 3. Sounds: each special once (Tactics.hold keeps the Twins' own specials from overlapping).
	local function hold(seconds) for _, e in { zhao, ox } do Tactics.hold(e.Id, Chars.Now() + seconds) end end
	local function force(attacker, attack, distance)
		hold(20)
		waitFor(function() return Attacks.lastImpact(zhao.Id) == nil and Attacks.lastImpact(ox.Id) == nil end, 6)
		local at = attacker.Root.Position
		local dir = if at.Z > A.Center.Z then -Vector3.zAxis else Vector3.zAxis
		local spot = Vector3.new(at.X, court.Floor + 3, at.Z) + dir * distance
		Chars.Teleport(pid, CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)))
		task.wait(0.4)
		local from = #events + 1
		local t0 = Chars.Now()
		Attacks.start(attacker.Id, attack, pid, { [pid] = true }, t0)
		waitFor(function() return Attacks.lastImpact(attacker.Id) == nil end, 8)
		task.wait(0.4)
		local warnings = {}
		for i = from, #events do
			local e = events[i]
			if e.Source == attacker.Id and e.Kind == "Telegraph" and e.D and e.D.move == attack.Id then table.insert(warnings, e) end
		end
		return warnings, t0
	end
	local function expect(attackerName, attack, warnings, t0)
		local element = Data.Element[attack.Id]
		local set = Data.Sfx[element]
		check(attack.Id .. " has a sound element", set ~= nil, element)
		if not set then return end
		local lines = {}
		for i, w in warnings do
			local layers = table.clone(set.Impact)
			if w.D.ox ~= nil then for _, l in set.Windup do table.insert(layers, l) end end
			for _, l in layers do
				local at = (if l.Anchor == "Cue" then w.T else w.D.impact) + l.Onset - t0
				table.insert(lines, string.format("%s %+.2f", l.Key, at))
			end
			if i == 1 then check(attack.Id .. "'s first warning carries its origin (the windup layer's trigger)", w.D.ox ~= nil) end
		end
		log(string.format("EXPECT client sounds for %s's %s (%s), from the warning: %s", attackerName, attack.Id, element, table.concat(lines, ", ")))
	end
	stage("spear in 5 s: start V5's capture (with sound)")
	task.wait(5)
	for _, case in { { zhao, "Zhao", move("Zhao", "LightningSpear"), 22 }, { zhao, "Zhao", move("Zhao", "ThunderQuickstep"), 32 },
		{ ox, "the Ox", move("Bull", "IronCharge"), 46 }, { ox, "the Ox", move("Bull", "ColossalHammer"), 30 } } do
		stage("sounds: " .. case[3].Id)
		local warnings, t0 = force(case[1], case[3], case[4])
		check(case[3].Id .. " warned", #warnings >= 1, #warnings)
		expect(case[2], case[3], warnings, t0)
	end

	-- V4: a pause with both Twins in the door's view for the bars and tags still.
	stage("V4: _G.M405View(3) now; 6 s")
	hold(8)
	task.wait(6)
	log("VIEW V4 camera " .. v3(Vector3.new(A.Center.X, court.Floor + 9, A.Center.Z + 46)) .. " (_G.M405View(3)); report bar and tag readability to the UI session")
	log("OWED two-player run: a second player in the fight hears the same sounds from the same Twin; an outsider at the gate hears none")
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always: stop the health keeper, restore the cue path and the flags, end the fight unrewarded, go home.
pcall(function() if keeper then keeper:Disconnect() end end)
pcall(function() if traceConn then traceConn:Disconnect() end end)
pcall(function() if originalCue and Chars then Chars.Cue = originalCue end end)
pcall(function() if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end end)
task.wait(1.5) -- WorldService resets the court on its next tick
pcall(function() if s and saved then s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = saved.Shen, saved.Twins end end)
pcall(function() if Chars and pid and home then Chars.Teleport(pid, home) end end)
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)
