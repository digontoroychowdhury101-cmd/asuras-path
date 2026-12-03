-- Studio Play probe for expansion card M4-03 (the Twin Sentinels' move reads). Not a test suite: paste this as the Source
-- of a temporary Script in ServerScriptService during a one-player Play (an execute_luau require gets its own module
-- copies, and this probe must share WorldService, AIService, BossAttackService and CharacterService with the running
-- server). Read the result from the script's "Log" and "Done" attributes; "Stage" names the step in progress.
-- The probe changes only the live session's boss flags (WorldService.GetSession(pid).Bosses, never the saved profile) and
-- always puts them back. The player is kept from falling by topping their health back up to what it was each frame (no
-- death, so no Essence lost and no bloodstain); the Twins never fall, and the fight ends by despawning them, unrewarded.
-- It changes no timing: every number below is read from the server's own schedules.
--
-- What it measures (acceptance 2), part B, a free fight of FIGHT_SECONDS in the court, every cue as the server sends it:
--   - Zhao's light-swing lead: for each BossSwing cue, impact minus the cue's time. The Ox's too. Alongside, the lead the
--     server's own planner (AIService.Telegraph.plan) gives each light swing of the guandao and the maul when the player
--     can answer at once, and Shen's 0.25 s override (BossAnimationRules.LightLead) for comparison. Observed leads can be
--     longer than planned: the lead counts from when the player can first answer, so a player in hitstun gets more;
--   - the overlap of one Twin's perilous pulses with the other's melee: for every melee impact of one Twin (BossSwing or a
--     melee Heavy warning), the offset to the other Twin's nearest perilous pulse, how many fall within the pair's 0.9 s
--     gap (BossEncounterRules.DuoPerilousGap), and how many land while Colossal Hammer's wave is still travelling.
-- What it checks (acceptances 1, 3 and 5), part A, each special forced once in the court (BossAttackService.start, as the
-- AI would), with the Twins' own special timers held so only the forced one plays:
--   - Lightning Spear: its three beats land 0.8, 1.5 and 2.2 s after its warning (BossAnimationRules.Contacts), with the
--     Ox's distance logged for the capture;
--   - Thunder Quickstep and Iron Charge: the warning carries the segment the server strikes (origin ox, oz to aim x, z);
--     the lane the client draws from it is 10 studs wide and the segment plus 10 long (CHARGE_REACH 5 each side); and the
--     server struck the player standing at the lane's far end;
--   - Colossal Hammer: the warning is centred on the Ox, and the wave leaves from there with radius 65 at speed 26.
-- Server versus client: the server sees the cue each lane or wave is drawn from, and where its own strike lands. The lane
-- and ring parts exist only on the client (under workspace.CurrentCamera), so the drawn sizes need the client snippet.
--
-- Client snippet (run in the Play client before part A starts, e.g. execute_luau in the client; prints as parts appear):
--   local cam = workspace.CurrentCamera
--   cam.DescendantAdded:Connect(function(p)
--     task.defer(function() -- BossEffects names the part just after parenting it
--       if p.Name == "TwinsChargeLane" then
--         print(string.format("M4-03 lane %.2f wide, %.2f long, centre %s", p.Size.X, p.Size.Z, tostring(p.Position)))
--       elseif p.Name == "TwinsWave" then
--         local o, far = p.Position, 0
--         local c; c = game:GetService("RunService").RenderStepped:Connect(function()
--           if not p.Parent then c:Disconnect(); if far > 1 then print(string.format("M4-03 wave piece reached %.1f", far)) end; return end
--           local d = p.Position - o; far = math.max(far, Vector3.new(d.X, 0, d.Z).Magnitude)
--         end)
--       end
--     end)
--   end)
--   Expected: each lane 10 wide and as long as the probe's "segment + 10"; the hammer's pieces reach 65.0 (32 for the
--   warning, then 32 for the wave). A piece that reports 30 is the old shared ring.
-- Capture (acceptance 3): part A sets Stage to "spear in 5 s" and waits five seconds before Lightning Spear. Start a
-- video capture of the Play window then (about 4 s long), or take stills 0.8, 1.5 and 2.2 s after the warning ring
-- appears. The player is placed facing Zhao with the Ox to the side; the log gives the Ox's distance from Zhao and from
-- the player. Readable means each of the three thrusts is visible as its own beat, and the Ox is in the same frame.
local FIGHT_SECONDS = 40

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
	if condition then
		log("PASS " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	else
		failures += 1
		log("FAIL " .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	end
end
local function stats(list)
	if #list == 0 then return "none" end
	local sorted = table.clone(list)
	table.sort(sorted)
	local sum = 0
	for _, v in sorted do sum += v end
	return string.format("n %d, min %.3f, median %.3f, mean %.3f, max %.3f s", #sorted, sorted[1], sorted[math.ceil(#sorted / 2)], sum / #sorted, sorted[#sorted])
end

local s, saved, AI, Chars, pid, home, originalCue, originalHit, keeper
local ok, err = pcall(function()
	local SSS, RS, Players, Workspace = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"),
		game:GetService("Players"), game:GetService("Workspace")
	local Services = SSS.AsurasPath.Services
	Chars = require(Services.CharacterService)
	AI = require(Services.AIService)
	local WorldService = require(Services.WorldService)
	local BossArenas = require(Services.BossArenas)
	local Duo = require(Services.BossDuo)
	local Attacks = require(Services.BossAttackService)
	local Tactics = require(Services.BossTactics)
	local Handoff = require(Services.EncounterHandoff)
	local Shared = RS.AsurasPath.Shared
	local World = require(Shared.WorldDefinitions)
	local Overworld = require(Shared.Overworld)
	local Rules = require(Shared.BossEncounterRules)
	local AnimRules = require(Shared.BossAnimationRules)
	local Catalog = require(Shared.BossAttackCatalog)
	local Weapons = require(RS.AsurasPath.Simulation.WeaponSchema)
	local court = Overworld.Courts.TwinSentinels
	local gate, A = court.Gate, court.Arena
	local boss = World.Bosses.TwinSentinels
	local function move(list, id) for _, a in Catalog[list] do if a.Id == id then return a end end return nil end
	local REACH = 5 -- BossAttackService strike: Rules.segmentHit(..., 5); BossEffects CHARGE_REACH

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

	-- Every boss cue and every boss strike, as the game sends them (the wrappers only listen; restored at the end).
	local events, strikes = {}, {}
	originalCue = Chars.Cue
	Chars.Cue = function(kind, source, payload)
		table.insert(events, { Kind = kind, Source = source, T = Chars.Now(), D = payload })
		return originalCue(kind, source, payload)
	end
	originalHit = Chars.ApplyBossAttack
	Chars.ApplyBossAttack = function(source, target, damage, posture, kind)
		table.insert(strikes, { Source = source, Target = target, Kind = kind, T = Chars.Now() })
		return originalHit(source, target, damage, posture, kind)
	end

	-- The player stands and takes hits but never falls: health and posture go back to the starting values every frame.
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

	-- Enter the court with Shen's flag, as the gate admits a player.
	s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = true, nil
	Chars.Teleport(pid, CFrame.new(gate.Outside.X, court.Floor + 4, gate.Placement.Z + 8))
	task.wait(0.6)
	local opened, why = Chars.GetHooks().Interact(pid)
	local twins = waitFor(function()
		local members = Duo.members(boss.Id)
		local z, o = Chars.GetEntity(members[1] or 0), Chars.GetEntity(members[2] or 0)
		return if z and o then { z, o } else nil
	end, 15)
	check("with Shen's flag the gate opens and both Twins stand", opened and twins ~= nil, why)
	assert(twins, "no Twins")
	local zhao, ox = twins[1], twins[2]
	waitFor(function() return Handoff.window(boss.Id) == nil end, 12) -- the entry shot ends and the Twins take control
	local function partnerOf(id) return if id == zhao.Id then ox.Id elseif id == ox.Id then zhao.Id else nil end
	local function name(id) return if id == zhao.Id then "Zhao" elseif id == ox.Id then "the Ox" else tostring(id) end

	-- Part B first (the Twins' own timers run): the free fight.
	stage("part B: free fight")
	Chars.Teleport(pid, CFrame.lookAt(Vector3.new(A.Center.X, court.Floor + 3, A.Center.Z + 10), zhao.Root.Position))
	local fightStart = #events + 1
	local deadline = os.clock() + FIGHT_SECONDS
	while os.clock() < deadline and AI.IsBossPresent(boss.Id) and standing() do task.wait(0.25) end
	check("the player stood through the free fight", standing() ~= nil and WorldService.IsInBossFight(pid))
	local fight = {}
	for i = fightStart, #events do table.insert(fight, events[i]) end

	-- Light-swing leads, observed and planned.
	local leads = { [zhao.Id] = {}, [ox.Id] = {} }
	local pulses = { [zhao.Id] = {}, [ox.Id] = {} } -- { At, Ends, Move }
	local melee = { [zhao.Id] = {}, [ox.Id] = {} }
	for _, e in fight do
		local d = e.D or {}
		if not leads[e.Source] or type(d.impact) ~= "number" then continue end
		if e.Kind == "BossSwing" and d.move ~= "Feint" and d.move ~= "Flourish" then
			table.insert(leads[e.Source], d.impact - e.T)
			table.insert(melee[e.Source], d.impact)
		elseif e.Kind == "Telegraph" and d.kind == nil then
			table.insert(melee[e.Source], d.impact) -- a melee Heavy or perilous swing's warning (AIService publishTelegraph)
		elseif e.Kind == "Telegraph" and d.kind ~= nil then
			local spec = move("Zhao", d.move) or move("Bull", d.move)
			local travel = if d.kind == "Shockwave" and spec then spec.Radius / (spec.Speed or 36) else 0
			table.insert(pulses[e.Source], { At = d.impact, Ends = d.impact + travel, Move = tostring(d.move) })
		end
	end
	log("MEASURE Zhao's light-swing lead (BossSwing impact - cue), observed: " .. stats(leads[zhao.Id]))
	log("MEASURE the Ox's light-swing lead, observed: " .. stats(leads[ox.Id]))
	local function planned(weapon, look)
		local list = {}
		for i, m in Weapons.get(weapon).Light do
			local attackAt, warnAt, impactAt = AI.Telegraph.plan(m, 0, 0.25, nil, AnimRules.LightLead[look])
			table.insert(list, string.format("L%d %.3f s (startup %.3f, held %.3f)", i, impactAt - warnAt, m.Timing.StartupSeconds, attackAt))
		end
		return table.concat(list, "; ")
	end
	log("MEASURE planned light lead, Zhao (Guandao): " .. planned("Guandao", "GeneralZhao"))
	log("MEASURE planned light lead, the Ox (IronBullMaul): " .. planned("IronBullMaul", "IronBull"))
	log(string.format("MEASURE Shen's light-lead override for comparison: %.2f s; the Twins have %s", AnimRules.LightLead.GrandmasterShen or 0,
		tostring(AnimRules.LightLead.GeneralZhao or AnimRules.LightLead.IronBull or "none")))
	check("at least three of Zhao's light swings were measured", #leads[zhao.Id] >= 3, #leads[zhao.Id])

	-- One Twin's perilous pulses against the other's melee.
	local within, inWave, offsets, near = 0, 0, {}, {}
	for _, id in { zhao.Id, ox.Id } do
		local other = partnerOf(id)
		for _, m in melee[other] do
			local best
			for _, p in pulses[id] do
				local offset = m - p.At
				if not best or math.abs(offset) < math.abs(best.Offset) then best = { Offset = offset, Move = p.Move } end
				if p.Ends > p.At and m >= p.At and m <= p.Ends then inWave += 1 end
			end
			if best then
				table.insert(offsets, math.abs(best.Offset))
				if math.abs(best.Offset) <= Rules.DuoPerilousGap then
					within += 1
					if #near < 8 then table.insert(near, string.format("%s's melee %+.2f s from %s's %s", name(other), best.Offset, name(id), best.Move)) end
				end
			end
		end
	end
	local pulseCount = #pulses[zhao.Id] + #pulses[ox.Id]
	log(string.format("MEASURE perilous pulses: Zhao %d, the Ox %d; melee impacts: Zhao %d, the Ox %d", #pulses[zhao.Id], #pulses[ox.Id],
		#melee[zhao.Id], #melee[ox.Id]))
	log("MEASURE |partner melee - nearest perilous pulse|: " .. stats(offsets))
	log(string.format("MEASURE partner melee within the %.1f s pair gap of a perilous pulse: %d; landing while the hammer's wave travels: %d",
		Rules.DuoPerilousGap, within, inWave))
	for _, line in near do log("MEASURE   " .. line) end
	check("perilous pulses and partner melee were both seen", pulseCount > 0 and #offsets > 0, string.format("%d pulses, %d melee", pulseCount, #offsets))

	-- Part A: each special once, the Twins' own special and gap-closer timers held so only the forced one plays.
	local function hold(seconds) for _, e in { zhao, ox } do Tactics.hold(e.Id, Chars.Now() + seconds) end end
	-- A point `distance` studs from the attacker along the axis with the most room inside the court (12-stud margin,
	-- the server's Motion.clamp), so the aim is not clamped short.
	local function placeAt(attacker, distance)
		local at = attacker.Root.Position
		local best, room = Vector3.zAxis, -math.huge
		for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			local p = at + dir * distance
			local slack = math.min(A.Size.X / 2 - 12 - math.abs(p.X - A.Center.X), A.Size.Z / 2 - 12 - math.abs(p.Z - A.Center.Z))
			if slack > room then best, room = dir, slack end
		end
		local spot = Vector3.new(at.X, court.Floor + 3, at.Z) + best * distance
		Chars.Teleport(pid, CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)))
		task.wait(0.4)
		return spot
	end
	local function force(attacker, attack, distance)
		hold(20)
		waitFor(function() return Attacks.lastImpact(zhao.Id) == nil and Attacks.lastImpact(ox.Id) == nil end, 6)
		local spot = placeAt(attacker, distance)
		local first = #events + 1
		local firstStrike = #strikes + 1
		local t0 = Chars.Now()
		Attacks.start(attacker.Id, attack, pid, { [pid] = true }, t0)
		local count = Rules.pulseCount(attack)
		local tail = Rules.pulseOffset(attack, count - 1) + math.max(Rules.MinimumWarning, attack.Windup)
			+ (if attack.Kind == "Shockwave" then attack.Radius / (attack.Speed or 36) else 0)
		waitFor(function() return Attacks.lastImpact(attacker.Id) == nil end, tail + 3)
		task.wait(0.3)
		local seen, hits = {}, {}
		for i = first, #events do
			local e = events[i]
			if e.Source == attacker.Id and e.D and e.D.move == attack.Id then table.insert(seen, e) end
		end
		for i = firstStrike, #strikes do
			if strikes[i].Source == attacker.Id and strikes[i].Target == pid then table.insert(hits, strikes[i]) end
		end
		return seen, hits, t0, spot
	end
	local function telegraphs(seen)
		local list = {}
		for _, e in seen do if e.Kind == "Telegraph" then table.insert(list, e) end end
		return list
	end

	-- Lightning Spear, with a pause for the capture.
	do
		local spear = move("Zhao", "LightningSpear")
		hold(20)
		local mid = (zhao.Root.Position + ox.Root.Position) / 2
		local side = (ox.Root.Position - zhao.Root.Position)
		local across = if side.Magnitude > 0.1 then Vector3.new(-side.Z, 0, side.X).Unit else Vector3.zAxis
		if math.abs((mid + across * 22).Z - A.Center.Z) > A.Size.Z / 2 - 14 then across = -across end
		local spot = Vector3.new(mid.X, court.Floor + 3, mid.Z) + across * 22
		Chars.Teleport(pid, CFrame.lookAt(spot, Vector3.new(zhao.Root.Position.X, spot.Y, zhao.Root.Position.Z)))
		stage("spear in 5 s: start the capture now")
		task.wait(5)
		stage("part A: Lightning Spear")
		local first = #events + 1
		local t0 = Chars.Now()
		Attacks.start(zhao.Id, spear, pid, { [pid] = true }, t0)
		waitFor(function() return Attacks.lastImpact(zhao.Id) == nil end, 6)
		local beats = {}
		for i = first, #events do
			local e = events[i]
			if e.Source == zhao.Id and e.Kind == "Telegraph" and e.D and e.D.move == "LightningSpear" then table.insert(beats, e.D.impact - t0) end
		end
		local contacts = AnimRules.Contacts.GeneralZhao.LightningSpear
		local matched = #beats == #contacts
		for i, c in contacts do matched = matched and beats[i] ~= nil and math.abs(beats[i] - c) <= 0.05 end
		check("Lightning Spear's three beats land at 0.8, 1.5 and 2.2 s", matched,
			table.concat((function() local l = {} for _, b in beats do table.insert(l, string.format("%.3f", b)) end return l end)(), ", "))
		log(string.format("MEASURE capture framing: the Ox %.1f studs from Zhao and %.1f from the player; Zhao %.1f from the player",
			(ox.Root.Position - zhao.Root.Position).Magnitude, (ox.Root.Position - spot).Magnitude, (zhao.Root.Position - spot).Magnitude))
	end

	-- The two charges: the warning carries the server's segment; the player at the lane's far end is struck.
	for _, case in { { zhao, move("Zhao", "ThunderQuickstep"), 32 }, { ox, move("Bull", "IronCharge"), 46 } } do
		local attacker, attack, distance = case[1], case[2], case[3]
		stage("part A: " .. attack.Id)
		local seen, hits, t0 = force(attacker, attack, distance)
		local warning = telegraphs(seen)[1]
		local d = warning and warning.D or {}
		local segment = if type(d.ox) == "number" and type(d.x) == "number" then math.sqrt((d.x - d.ox) ^ 2 + (d.z - d.oz) ^ 2) else nil
		check(attack.Id .. " plays once and its warning carries the struck segment", #telegraphs(seen) == 1 and segment ~= nil,
			segment and string.format("segment %.2f studs from (%.1f, %.1f) to (%.1f, %.1f); the client draws a lane %d wide and %.2f long at Y %.1f",
				segment, d.ox, d.oz, d.x, d.z, REACH * 2, segment + REACH * 2, (d.y or 0) + 0.2) or nil)
		check(attack.Id .. " warns " .. string.format("%.2f", math.max(Rules.MinimumWarning, attack.Windup)) .. " s before impact",
			warning and math.abs(d.impact - t0 - math.max(Rules.MinimumWarning, attack.Windup)) < 0.05, warning and string.format("%.3f s", d.impact - t0))
		check(attack.Id .. ": the server struck the player standing at the lane's far end", #hits >= 1, string.format("%d strikes", #hits))
	end

	-- Colossal Hammer: the warning is centred on the Ox and the wave leaves from there at full radius.
	do
		local hammer = move("Bull", "ColossalHammer")
		stage("part A: ColossalHammer")
		local seen = force(ox, hammer, 30)
		local warning = telegraphs(seen)[1]
		local wave
		for _, e in seen do if e.Kind == "BossHazard" then wave = e end end
		local w, d = wave and wave.D or {}, warning and warning.D or {}
		check("ColossalHammer plays once and sends its wave", #telegraphs(seen) == 1 and wave ~= nil)
		check("the hammer's wave is radius 65 at speed 26", w.radius == 65 and w.speed == 26, string.format("radius %s, speed %s", tostring(w.radius), tostring(w.speed)))
		check("the hammer's warning is centred where the wave leaves (the Ox)", type(d.ox) == "number" and type(w.x) == "number"
			and math.abs(d.ox - w.x) < 0.01 and math.abs(d.oz - w.z) < 0.01,
			string.format("warning (%.1f, %.1f), wave (%.1f, %.1f); the client draws both to 65", d.ox or 0, d.oz or 0, w.x or 0, w.z or 0))
	end
	log(if failures == 0 then "PASS" else string.format("FAIL %d checks", failures))
end)
if not ok then log("ERROR " .. tostring(err)) end
-- Always: stop the health keeper, restore the cue and strike paths and the flags, end the fight unrewarded, go home.
-- Each step in its own pcall, so one that throws cannot skip the rest.
pcall(function() if keeper then keeper:Disconnect() end end)
pcall(function() if originalCue and Chars then Chars.Cue = originalCue end end)
pcall(function() if originalHit and Chars then Chars.ApplyBossAttack = originalHit end end)
pcall(function() if AI and AI.IsBossPresent("TwinSentinels") then AI.DespawnBoss("TwinSentinels") end end)
task.wait(1.5) -- WorldService resets the court on its next tick
pcall(function() if s and saved then s.Bosses.GrandmasterShen, s.Bosses.TwinSentinels = saved.Shen, saved.Twins end end)
pcall(function() if Chars and pid and home then Chars.Teleport(pid, home) end end)
script:SetAttribute("Stage", "done")
script:SetAttribute("Done", true)
