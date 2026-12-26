--!nonstrict
-- Anselm's hunting lights (AnselmLights): the real module, driven by the check, at a player who does as each check says; and then whole fights with his
-- mind (AnselmMind), where they and his own blows share the time. Behind AsuraAnselmStrings.
local fs = require("@lune/fs")
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local function done()
	print(string.format("%d passed, %d failed", passed, failed))
	if failed > 0 then error("test_anselm_lights failed") end
end
check("the lights are there", fs.isFile("src/server/Services/AnselmLights.luau"))
if failed > 0 then done() end
local lake = require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake
lake.Across, lake.Along, lake.Width, lake.Depth = -20, 325, 330, 330
local Sim = require("./an_sim")
local P = require("./an_players")
local boss = Sim.World.Bosses.GrandmasterShen
local V3 = require("./rig_scene").V3
local TICK = 1 / 60
local STANDS = table.clone(boss.Phases[1].Attacks[1]) -- he stands in the warning of a blow that never comes
STANDS.Windup = 300

-- play(player, fight, now, told): told = the last leap that was warned, if it has not landed. more: Beads, Seconds, May, Apart.
local function hunt(seed, play, more)
	more = more or {}
	local out = { Tells = {}, Lights = {}, Hits = {}, Low = math.huge, Him = nil }
	local begun
	local r = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = more.Seconds or 25, Stats = Sim.level(6), Both = true, Immortal = more.Immortal ~= false, Apart = more.Apart or 20, At = 0,
		Alone = { Foe = 1, Move = STANDS },
		Policy = function(fight, player, now)
			local id, foe = next(fight.Foes)
			local Lights = fight.Modules.AnselmLights
			if not begun then begun = now; Lights.count(id, player.Id, more.Beads or 1, now) end
			Lights.step(id, foe.E, now, function(at) return more.May == nil or more.May(at - begun, now - begun) end)
			out.Him, out.Player, out.Begun, out.Fight, out.Awake = foe.E, player, begun, fight, math.max(out.Awake or 0, Lights.awake(id))
			for i = #out.Tells + 1, #fight.Cues do
				local cue = fight.Cues[i]
				table.insert(out.Tells, { At = cue.At, Data = cue.Data, Ours = cue.Kind == "Telegraph" and cue.Data.move == Lights.Move })
				if out.Tells[i].Ours then out.Told = out.Tells[i] end
			end
			play(player, fight, now, if out.Told and now <= out.Told.Data.impact + 0.3 then out.Told.Data else nil, out)
			out.End = now
		end })
	out.Record, out.Lights = r, out.Fight.Lights
	return out
end
local function count(out, state) local n = 0; for _, l in out.Lights do if l.Data.state == state then n += 1 end end; return n end
local function times(out, state) local t = {}; for _, l in out.Lights do if l.Data.state == state then table.insert(t, l.At) end end; return t end
local function contacts(out) local t = {}; for _, c in out.Record.Contacts do if c.Id == "HuntingLight" then table.insert(t, c) end end; return t end
local function stand() end
local function press(action, lead) -- once for each warning, so long before it lands
	local last
	return function(player, fight, now, told, out)
		if told and told ~= last and now >= told.impact - lead then
			last = told
			out.Pressed = (out.Pressed or 0) + 1
			out.Breath = player.Fighter.Stamina
			local to = fight.Entities[1].Root.CFrame.RightVector
			fight.Characters.PushIntent(player.Id, action, nil, if action == "Dash" then 1 else 0, if action == "Dash" then 0 else 1)
		end
		if out.Breath and told and now > told.impact + 0.2 then out.After = player.Fighter.Stamina end
	end
end
local function walk(speed, turns)
	return function(player, fight, now, _, out)
		local a = (now - out.Begun) * (turns or 0)
		fight.Characters.SetSprint(player.Id, speed > 23)
		fight.Characters.MoveTo(player.Id, player.Root.Position + V3.new(math.cos(a) * 12, 0, math.sin(a) * 12))
	end
end

-- 1. How it wakes and what it does to whoever stands and lets it come.
for seed = 1, 4 do
	local out = hunt(seed, stand, { Beads = 2 })
	local woke, hits = times(out, "wake"), contacts(out)
	check(seed .. ": one light for each bead, one after the other", #woke == 2 and math.abs(woke[2] - woke[1] - 0.7) <= TICK * 1.5, #woke)
	for _, l in out.Lights do
		if l.Data.state == "wake" then
			local p = out.Player.Root.Position
			local d = math.sqrt((l.Data.x - p.X) ^ 2 + (l.Data.z - p.Z) ^ 2)
			check(seed .. ": it wakes far off", d >= 24 and d <= 41, d)
		end
		if l.Data.state == "fly" then out.Low = math.min(out.Low, l.Data.y) end
	end
	check(seed .. ": under the lake", out.Low < out.Player.Stand - 2, out.Low - out.Player.Stand)
	check(seed .. ": whoever stands is struck three times, then the whole count sinks", #hits == 3 and count(out, "hit") == 3 and count(out, "spent") == 2, #hits .. " " .. count(out, "spent"))
	local lost = 0
	for _, c in hits do lost += c.Lost end
	check(seed .. ": and a count takes no more than 60 of 100", lost > 50 and lost <= 60, lost)
	local told, wrong, short, waits = 0, 0, 9, {}
	for _, t in out.Tells do if t.Ours then
		told += 1
		short = math.min(short, t.Data.impact - t.At)
		table.insert(waits, t.Data.impact - t.At)
		local near = if t.Data.impact > hits[#hits].At + out.Fight.Began + 0.1 then 0 else 9 -- one that gathers when the count sinks never leaps
		for _, c in hits do near = math.min(near, math.abs(c.At + out.Fight.Began - t.Data.impact)) end
		if near > 0.11 + TICK * 2 then wrong += 1 end
	end end
	check(seed .. ": each is told 0.6 s before or more, and lands when it was told", told >= 3 and short >= 0.6 and wrong == 0, told .. " " .. short .. " " .. wrong)
	table.sort(waits)
	check(seed .. ": and never waits the same time twice", waits[#waits] - waits[1] > 0.02 and waits[#waits] < 1.05, waits[1] .. " " .. waits[#waits])
	local impacts = {}
	for _, t in out.Tells do if t.Ours then table.insert(impacts, t.Data.impact) end end
	for i = 2, #impacts do
		check(seed .. ": never two within 0.9 s", impacts[i] - impacts[i - 1] >= 0.9 - 1e-6, impacts[i] - impacts[i - 1])
		if i > 3 then
			local a, b, c = impacts[i - 2] - impacts[i - 3], impacts[i - 1] - impacts[i - 2], impacts[i] - impacts[i - 1]
			check(seed .. ": never three gaps alike", math.max(math.abs(c - b), math.abs(b - a)) > 0.09, string.format("%.2f %.2f %.2f", a, b, c))
		end
	end
end

-- 2. The answers. Dodged it comes back and pays nothing; guarded it costs breath; parried it breaks and costs him stance.
for seed = 1, 4 do
	local dodge = hunt(seed, press("Dash", 0.05), { Seconds = 16 })
	check(seed .. ": a dash at its moment goes through it", count(dodge, "dodged") >= 2 and count(dodge, "hit") <= 1, count(dodge, "dodged") .. " " .. count(dodge, "hit"))
	check(seed .. ": and it comes back, three leaps in all", count(dodge, "leap") == 3 and count(dodge, "spent") == 1, count(dodge, "leap"))
	check(seed .. ": a dodge gives no breath back", dodge.After ~= nil and dodge.After <= dodge.Breath, tostring(dodge.Breath) .. " " .. tostring(dodge.After))
	local parry = hunt(seed, press("Deflect", 0.05), { Seconds = 12 })
	check(seed .. ": parried it breaks at once", count(parry, "parried") == 1 and count(parry, "break") == 1 and count(parry, "leap") == 1, count(parry, "parried") .. " " .. count(parry, "leap"))
	local before = parry.Him.Fighter
	check(seed .. ": and nothing it did cost life", #contacts(parry) == 1 and contacts(parry)[1].Lost == 0, #contacts(parry))
	local cost = 0
	local parries = press("Deflect", 0.05)
	local gains, qi = 0, nil
	hunt(seed, function(player, fight, now, told, out)
		parries(player, fight, now, told, out)
		if qi then gains = math.max(gains, player.Fighter.Qi - qi) end
		qi = player.Fighter.Qi
		cost = math.max(cost, out.Him.Fighter.Posture)
	end, { Seconds = 8 })
	check(seed .. ": a parry costs him 30 of his stance", cost > 20 and cost <= 30.01, cost)
	check(seed .. ": and pays the player no Qi", gains < 1, gains)
	local guard = hunt(seed, function(player, fight) fight.Characters.SetGuard(player.Id, true) end, { Seconds = 16 })
	check(seed .. ": a held guard stops it, and it comes back", count(guard, "guarded") == 3 and count(guard, "hit") == 0 and count(guard, "spent") == 1, count(guard, "guarded"))
end

-- Real blows, not told ones: whoever dashes off a little late is caught where the dash ends, and still has 0.9 s to the next.
do
	local tight, all = 99, 0
	for seed = 1, 6 do
		local last
		local out
		out = hunt(seed, function(player, fight, now, told)
			if told and now >= told.impact - 0.04 and last ~= told then last = told; local at = player.Root.CFrame.LookVector; fight.Characters.PushIntent(1, "Dash", nil, -at.X, -at.Z) end
		end, { Beads = 6, Seconds = 20 })
		local c = contacts(out)
		for i = 2, #c do all += 1; tight = math.min(tight, c[i].At - c[i - 1].At) end
	end
	check("0.9 s between any two that really reach them", all >= 8 and tight >= 0.9 - 4 / 60, all .. " " .. tight)
end

-- 3. It hunts: nobody loses it by walking, running round or jumping.
for name, play in { ["walks away"] = walk(22), ["runs in rounds"] = walk(33, 0.6), ["walks in rounds"] = walk(22, 0.5) } do
	local hits, leaps = 0, 0
	for seed = 1, 4 do
		local out = hunt(seed, play, { Seconds = 22, Beads = 2 })
		hits += count(out, "hit"); leaps += count(out, "leap")
	end
	check("whoever " .. name .. " is reached", leaps >= 12 and hits >= leaps * 0.7, hits .. " of " .. leaps)
end
do
	local hits, leaps = 0, 0
	for seed = 1, 4 do
		local out = hunt(seed, function(player, fight, now, _, out)
			if player.Root.Position.Y - player.Stand < 0.05 then fight.Characters.Glide(player.Id, false); fight.Characters.Jump(player.Id); out.Up = now
			elseif out.Up and now > out.Up + 0.25 then if fight.Characters.Jump(player.Id) then fight.Characters.Glide(player.Id, true) end end
		end, { Seconds = 22, Beads = 2 })
		hits += count(out, "hit"); leaps += count(out, "leap")
	end
	check("nor by gliding over it", leaps >= 12 and hits >= leaps * 0.6, hits .. " of " .. leaps)
end

-- 4. His own blows come first.
do
	local out = hunt(5, stand, { May = function() return false end, Seconds = 15 })
	check("while his own blow is due it only circles", count(out, "gather") == 0 and #contacts(out) == 0 and count(out, "spent") == 0, count(out, "gather"))
	local near = math.huge
	for _, l in out.Lights do if l.Data.state == "fly" and l.At > out.Begun + 5 then local p = out.Player.Root.Position; near = math.min(near, math.sqrt((l.Data.x - p.X) ^ 2 + (l.Data.z - p.Z) ^ 2)) end end
	check("near them, not on them", near > 3, near)
	local late = hunt(6, stand, { May = function(_, t) return t < 3 or t > 9 end, Seconds = 15 })
	local bad = 0
	for _, c in contacts(late) do local t = c.At + late.Fight.Began - late.Begun; if t > 3.2 and t < 9.4 then bad += 1 end end
	check("one that gathers sinks back when his blow begins, and comes later", bad == 0 and #contacts(late) >= 1, bad .. " " .. #contacts(late))
	local soon = 0 -- it has kept up with whoever ran the whole time, and has them as soon as it may
	for seed = 1, 4 do
		local keeps = hunt(seed, walk(33, 0.6), { May = function(_, t) return t > 11 end, Seconds = 15 })
		local leaps = times(keeps, "leap")
		if leaps[1] and leaps[1] - keeps.Begun < 13 then soon += 1 end
	end
	check("while it waits nobody shakes it off by running", soon >= 3, soon .. " of 4")
end
-- 5. Never more than three at once; none is left when he falls, or they do.
do
	local out = hunt(7, function(player, fight) player.Fighter.Stamina = player.Fighter.MaxStamina; fight.Characters.SetGuard(player.Id, true) end, { Beads = 6, Seconds = 40 }) -- behind a guard: three hits would sink the count
	local awake, most = 0, 0
	for _, l in out.Lights do
		local s = l.Data.state
		if s == "wake" then awake += 1 elseif s == "spent" or s == "break" or s == "gone" then awake -= 1 end
		most = math.max(most, awake)
	end
	check("six beads, six lights, three at once", most == 3 and count(out, "wake") == 6 and awake == 0, most .. " " .. count(out, "wake") .. " " .. awake)
	local cleared = hunt(8, function(_, fight, now, _, o) if now > o.Begun + 2 then fight.Modules.AnselmLights.clear((next(fight.Foes))) end end, { Beads = 3, Seconds = 6 })
	check("cleared, all are gone, and it is told", count(cleared, "wake") == count(cleared, "gone") and count(cleared, "wake") > 0 and cleared.Fight.Modules.AnselmLights.awake((next(cleared.Fight.Foes))) == 0, count(cleared, "wake") .. " " .. count(cleared, "gone"))
end

-- Every click says which it is and of how many, and the count ends once: as the blow it was for lands, or at once if he is stopped before that, or as it is
-- broken off (three of its lights have struck, he changes form). A blow that only makes room ends none.
do
	local Strings, Rules = require("../src/shared/AnselmStrings"), require("../src/shared/BossEncounterRules")
	local over, wrong, false_, short, stopped, struck, again = 0, 0, 0, 0, 0, 0, 0
	for seed = 1, 9 do
		local open, seen, told, last, lands, due, act = nil, 0, 0, 0, {}, 0, P.make("Skilled", Sim, nil, 3)
		Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 90, Stats = Sim.level(6), Both = true, Immortal = true, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New },
			Policy = function(fight, player, now)
				-- One stands, one holds a guard no light gets through, one fights and breaks his stance.
				if seed % 3 == 2 then player.Fighter.Stamina = player.Fighter.MaxStamina; fight.Characters.SetGuard(player.Id, true) elseif seed % 3 == 0 then act(fight, player, now) end
				local _, foe = next(fight.Foes)
				local him = foe.E.Fighter
				for i = told + 1, #fight.Cues do
					local c = fight.Cues[i]
					local d = c.Data or {}
					if c.Kind == "Telegraph" and d.move and d.impact then
						local row = Strings.Moves[d.move]
						table.insert(lands, d.impact)
						due = if d.move == "SplitLake" then d.impact else 0
						if row and not row.Cuts and d.pulse == 1 then table.insert(lands, d.impact + Rules.pulseOffset(row, Rules.pulseCount(row) - 1)) end
					end
				end
				told = #fight.Cues
				if him.Move then table.insert(lands, him.MoveStart + him.Move.Timing.StartupSeconds) end
				for i = seen + 1, #fight.Lights do
					local l = fight.Lights[i]
					local d = l.Data
					if d.state == "wake" then
						if d.n == 1 then
							if open then again += 1 end
							open = { N = 0, Of = d.of }
						end
						if not open or d.n ~= open.N + 1 or d.of ~= open.Of or d.n > d.of then wrong += 1 else open.N = d.n end
						last = l.At
					elseif d.state == "over" then
						over += 1
						if not open or d.impact < last or math.abs(d.impact - l.At) > 0.1 then wrong += 1
						elseif open.N < open.Of then short += 1
						else
							local hit = false
							for _, at in lands do hit = hit or math.abs(at - d.impact) < 0.02 end
							if hit then struck += 1 elseif him.State == "StanceBroken" or him.State == "Hitstun" or him.State == "DeathblowVictim" then stopped += 1 else false_ += 1 end
						end
						open = nil
					end
				end
				seen = #fight.Lights
				-- After a full count his great blow is stopped once, while it is still a warning.
				if seed == 3 and open and open.N == open.Of and due > now + 0.2 and not foe.E.Broke then
					foe.E.Broke, lands = true, {}
					him.State, him.StateStart, him.StateEnd = "StanceBroken", now, now + 2
				end
			end })
	end
	check("each click says which, and of how many", wrong == 0, wrong)
	check("the count ends as a blow of his own lands, or he is stopped, or cut short; never else", false_ == 0 and struck >= 4 and stopped >= 1 and short >= 1, struck .. " " .. stopped .. " " .. short .. " " .. false_ .. " again " .. again)
	local cleared = hunt(8, function(_, fight, now, _, o) if now > o.Begun + 1 and not o.Off then o.Off = true; fight.Modules.AnselmLights.clear((next(fight.Foes))) end end, { Beads = 3, Seconds = 6 })
	local told = times(cleared, "over")
	check("broken off, it ends there, once", #told == 1 and math.abs(told[1] - cleared.Begun - 1) < 0.1, #told)
end

-- 6. A whole fight with his mind.
local early, tight, swam, walked, fights, woke = 0, 0, 0, 0, 0, 0
for seed = 1, 6 do
	local first, blows, lights = nil, {}, nil
	local seen = 0
	local r = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 90, Stats = Sim.level(6), Both = true, Immortal = true, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New },
		Policy = function(fight, player, now)
			lights = fight.Lights
			for i = seen + 1, #fight.Cues do
				local d = fight.Cues[i].Data
				if (fight.Cues[i].Kind == "Telegraph" or fight.Cues[i].Kind == "BossSwing") and d.impact and not d.stray then first = first or d.impact end
				seen = i
			end
			local id, foe = next(fight.Foes)
			if fight.Modules.AnselmLights.awake(id) > 0 and foe.E.Fighter.State == "Idle" then
				swam += 1
				local v = foe.E.Root.AssemblyLinearVelocity
				if math.sqrt(v.X ^ 2 + v.Z ^ 2) > 1 or not foe.E.Goal then walked += 1 end
			end
		end })
	fights += 1
	for _, l in lights do if l.Data.state == "wake" then woke += 1; if not first or l.At < first then early += 1 end end end
	local mine, its = {}, {}
	for _, c in r.Contacts do table.insert(if c.Id == "HuntingLight" then its else mine, c.At) end
	for _, a in its do for _, b in mine do if math.abs(a - b) < 0.88 then tight += 1 end end end
end
check("in every fight he wakes some", woke >= fights * 3, woke)
check("none before his first blow", early == 0, early)
check("never one of his and one of theirs within 0.9 s", tight == 0, tight)
check("he goes on walking while they swim", swam > 600 and walked > swam * 0.6, walked .. " of " .. swam)

-- 7. Whoever has met them and still only gets out of the way has more of them after him, and sooner, than whoever strikes back.
local function woken(strikes: boolean): (number, number)
	local lights, dark, up, gaps, rests, struck = 0, nil, 0, 0, 0, 0
	for seed = 1, 4 do
		local seen = 0
		dark, up = nil, 0
		Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 90, Stats = Sim.level(6), Both = true, Immortal = true, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New },
			Policy = function(fight, player, now)
				local id, foe = next(fight.Foes)
				local him, p = foe.E, player.Root.Position
				him.Fighter.ActiveHP = him.Fighter.MaxHP -- the same number of beads by his life for both
				local d = him.Root.Position - p
				player.Goal = if d.X * d.X + d.Z * d.Z > 36 then him.Root.Position else nil
				if strikes and now > struck + 3 then struck = now; fight.Characters.PushIntent(1, "Light", nil, d.X, d.Z) end
				for i = seen + 1, #fight.Lights do if fight.Lights[i].Data.state == "wake" then lights += 1 end; seen = i end
				local awake = fight.Modules.AnselmLights.awake(id)
				if awake > 0 and up == 0 and dark and now > fight.Began + 30 then gaps += 1; rests += now - dark end -- by then they have met them, and the gentle seconds are over
				if awake == 0 and up > 0 then dark = now end
				up = awake
			end })
	end
	return lights, rests / math.max(gaps, 1)
end
local few, long = woken(true)
local many, short = woken(false)
check("more lights for whoever never strikes", many >= few * 1.5, many .. " and " .. few)
check("and sooner", short < long - 4, string.format("%.1f and %.1f s of dark", short, long))

-- 8. Whoever hugs the wall is reached as well: he keeps 12 studs from the edge, his lights do not. And none swims round and round somebody who stands.
for seed = 1, 4 do
	local out
	out = hunt(seed, function(player) player.Root.Position = V3.new(boss.Arena.Center.X, player.Root.Position.Y, boss.Arena.Center.Z + boss.Arena.Size.Z / 2 - 3) end, { Beads = 1, Seconds = 14 })
	check(seed .. ": whoever stands at the wall is struck", #contacts(out) == 3, #contacts(out))
	check(seed .. ": and at once", #contacts(out) > 0 and contacts(out)[1].At < 6, #contacts(out) > 0 and contacts(out)[1].At)
end

-- 9. The gentle beginning: he finishes nobody in the first 30 s, nor the first time in his first form. After that he does.
do
	local soon, late, first = 0, 0, 99
	for seed = 1, 4 do
		local begun
		local r = Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 75, Stats = Sim.level(6), Both = true, Immortal = true, Apart = 28, At = 0, Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = Sim.New },
			Policy = function(_, player, now)
				begun = begun or now
				local f = player.Fighter
				if f.State == "Idle" then f.Posture = f.PostureCapacity - 1 end -- the next hit breaks them
			end })
		for _, c in r.Contacts do if c.Id == "Deathblow" then if c.At < 30 then soon += 1 else late += 1 end; first = math.min(first, c.At) end end
	end
	check("he finishes nobody in the first 30 s", soon == 0, soon .. ", first after " .. first)
	check("later he does", late >= 4, late)
end
done()
