--!nonstrict
-- Anselm goes into the game in two steps. Step one: his own mind (AsuraAnselmStrings) leads the first form alone, and what has no picture or clip yet stays
-- out until Workspace.AsuraAnselmNew names it. Checked in whole fights of the simulator, in the wide ring.
local lake = require("../src/shared/LandmarkLayout").Landmarks.Bellwood.Basin.ShenLake
lake.Across, lake.Along, lake.Width, lake.Depth = -20, 325, 330, 330
local Sim = require("./an_sim")
local P = require("./an_players")
local boss = Sim.World.Bosses.GrandmasterShen
assert((boss.Arena :: any).Radius, "the wide ring is not there")
local Strings = require("../src/shared/AnselmStrings")
local Catalog = require("../src/shared/BossAttackCatalog")
local V3 = Sim.Vector3new
local passed, failed = 0, 0
local function check(name, ok, detail)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local REACH = {} -- from how far off he may begin a movement of several cuts
for _, blow in Strings.Forms[1] do if blow.Move and not blow.Great and Strings.Moves[blow.Move].Cuts then REACH[blow.Move] = blow.To end end
-- One fight, and what was seen in each form: his moves by name, how he carried the glaive, who led him, his stance.
local function watch(new: string?, seed: number, more)
	more = more or {}
	local out = { { Moves = {}, Carries = {}, Led = 0, Ticks = 0 }, { Moves = {}, Carries = {}, Led = 0, Ticks = 0 }, Far = 0, Wave = 0, Cancels = 0, Lights = 0, Great = 0, Open = 0, Counts = 0, Early = 0, Whole = 0, Beyond = 0 }
	local act, seen, gathers = if more.Act then more.Act else P.make(more.Player or "Skilled", Sim, nil, 3), 0, false
	local holds, beads, clicks = nil, -9, 0
	Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = more.Seconds or 60, Stats = Sim.level(6), Both = true, Immortal = true, Life = more.Life, Apart = more.Apart or 28, At = 0,
		Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = new }, Policy = function(fight, player, now)
			act(fight, player, now)
			local _, foe = next(fight.Foes)
			local him = foe.E
			local form = if him.Model:GetAttribute("AsuraBossPhase") == 2 then 2 else 1
			local one = out[form]
			one.Ticks += 1
			one.Stance = him.Fighter.PostureCapacity
			if fight.Modules.BossTactics.leads(him.Id) then one.Led += 1 end
			if form == 2 and (him.Fighter.Covers or him.Fighter.ParryCost or him.Model:GetAttribute("AsuraBossGait") or him.Model:GetAttribute("AsuraGuardWay") or him.Steered or fight.Modules.AnselmLights.awake(him.Id) > 0) then one.Left = true end
			local carry = him.Model:GetAttribute("AsuraGlaiveCarry")
			if carry then one.Carries[carry] = true end
			if carry ~= holds then holds = carry; if carry == "Beads" then beads = now end end
			for i = clicks + 1, #(fight.Lights or {}) do
				local d = fight.Lights[i].Data
				if d.state == "wake" and d.n == 1 then
					out.Counts += 1
					if now - beads < 0.6 - 1 / 30 then out.Early += 1 end
				end
				if d.state == "wake" and d.n == d.of then out.Whole += 1 end
				clicks = i
			end
			for i = seen + 1, #fight.Cues do
				local cue = fight.Cues[i]
				local d = cue.Data or {}
				if cue.Kind == "Telegraph" and (d.pulse or 1) == 1 and d.move then
					if d.move == "HuntingLight" then gathers = d.impact else
						one.Moves[d.move] = (one.Moves[d.move] or 0) + 1
						if form == 1 and REACH[d.move] and V3(him.Root.Position.X - player.Root.Position.X, 0, him.Root.Position.Z - player.Root.Position.Z).Magnitude > REACH[d.move] + 0.5 then out.Beyond += 1 end
						if d.move == "SplitLake" then out.Great += 1; if fight.Modules.AnselmLights.awake(him.Id) > 0 then out.Open += 1 end end
						if d.ox and d.x then
							local far = V3(d.x - d.ox, 0, d.z - d.oz).Magnitude
							if d.kind == "Leap" or d.move == "PhantomDrift" or d.move == "CrimsonEmbrace" then out.Far = math.max(out.Far, far) end
						end
						if d.move == "BloodWave" then out.Wave = math.max(out.Wave, (V3(him.Root.Position.X, 0, him.Root.Position.Z) - V3(player.Root.Position.X, 0, player.Root.Position.Z)).Magnitude) end
					end
				elseif cue.Kind == "HuntingLight" then out.Lights += 1
				elseif cue.Kind == "BossHazardCancel" and d.move == "HuntingLight" then out.Cancels += 1 end
			end
			seen = #fight.Cues
			if fight.Lights then out.Lights = math.max(out.Lights, #fight.Lights) end
		end })
	return out
end
local function names(set) local list = {}; for name in set do table.insert(list, name) end; table.sort(list); return table.concat(list, " ") end

-- 1. The second form is today's: his mind lets go of him, he picks from today's list, and his stance is today's.
local today = {}
for _, move in Catalog.Chimera do today[move.Id] = true end
today.Pursuit = true -- today's leap at whoever keeps away
local first, second = {}, {}
for seed = 1, 6 do
	local out = watch("Unbroken Split Lights Trailing", seed, { Life = 0.55, Seconds = 70 })
	check(seed .. ": the first form is his own", out[1].Ticks > 0 and out[1].Led == out[1].Ticks, out[1].Led .. " of " .. out[1].Ticks)
	check(seed .. ": the second is not", out[2].Ticks > 600 and out[2].Led == 0, out[2].Led .. " of " .. out[2].Ticks)
	check(seed .. ": with today's stance", out[2].Stance == boss.Phases[2].Stats.PostureCapacity, out[2].Stance)
	check(seed .. ": and carries nothing", next(out[2].Carries) == nil, names(out[2].Carries))
	check(seed .. ": nothing of the first is left on him", not out[2].Left)
	for move in out[1].Moves do first[move] = true end
	for move in out[2].Moves do second[move] = true; if not today[move] and string.sub(move, 1, 8) ~= "Guandao_" then check(seed .. ": the second form keeps to today's moves", false, move) end end
end
check("three or more of today's five were seen in it", (function() local n = 0; for _, move in Catalog.Chimera do if second[move.Id] then n += 1 end end; return n end)() >= 3, names(second))
local both = watch(Sim.New, 1, { Life = 0.55, Seconds = 40 })
check("step two is one word more", both[2].Ticks > 0 and both[2].Led == both[2].Ticks, both[2].Led .. " of " .. both[2].Ticks)

-- 2. What waits for its picture or clip never comes, whatever the player does; and once it is named, it does.
local ALL = string.gsub(Sim.New, "Second ", "")
local without, with = {}, {}
local carried, shown = {}, {}
local lights, lit = 0, 0
local great, open, counts, early, whole = 0, 0, 0, 0, 0
for seed, player in { "Skilled", "BacksAndDodges", "OnlyDodges", "AlwaysDeflects" } do
	local a, b = watch(nil, seed, { Player = player, Seconds = 80 }), watch(ALL, seed, { Player = player, Seconds = 80 })
	great += b.Great; open += b.Open; counts += b.Counts; early += b.Early; whole += b.Whole
	for move in a[1].Moves do without[move] = true end
	for move in b[1].Moves do with[move] = true end
	for name in a[1].Carries do carried[name] = true end
	for name in b[1].Carries do shown[name] = true end
	lights += a.Lights; lit += b.Lights
end
check("unnamed he throws none of them", not without.UnbrokenGlaive and not without.SplitLake and not without.RisingLake and not without.TurningStaff and not without.TurningTide and not without.WheelOfHeaven, names(without))
for seed = 5, 16 do -- one of them is for whoever dodges again and again, and rare otherwise
	if with.RisingLake and with.TurningStaff and with.TurningTide then break end
	local more = watch(ALL, seed, { Player = "OnlyDodges", Seconds = 80 })
	for move in more[1].Moves do with[move] = true end
	great += more.Great; open += more.Open
end
check("and the three newest once they are named", with.RisingLake and with.TurningStaff and with.TurningTide, names(with))
check("his great blow comes into a silent lake: no light swims, no bead waits", great >= 3 and open == 0, open .. " of " .. great)
check("no first bead is moved while his hand is on its way to them, 0.6 s", counts >= 8 and early == 0, early .. " of " .. counts)
check("three counts of four reach their last bead", whole >= counts * 0.75, whole .. " of " .. counts)
check("wakes no light", lights == 0, lights)
check("and never trails the blade nor sets it down like a staff", not carried.Trailing and not carried.Staff and carried.Shoulder and carried.Beads, names(carried))
check("names are whole words: the turning staff does not bring that way of holding it", not watch("TurningStaff", 1, { Player = "StaysUp", Seconds = 80 })[1].Carries.Staff)
check("he has blows enough without them", (function() local n = 0; for _ in without do n += 1 end; return n end)() >= 5, names(without))
check("named, they come", with.UnbrokenGlaive and with.SplitLake and lit > 0 and shown.Trailing and shown.Staff, names(with) .. ", " .. names(shown) .. ", " .. lit)

-- His own movement comes early: nobody leaves the first form without having met it. And no whirl in the first 20 seconds.
local met, whirls, later = 0, 0, 0
for seed = 1, 12 do
	local seen, here, act = 0, false, P.make("Newcomer", Sim, nil, 3)
	Sim.fight({ Key = "GrandmasterShen", Boss = boss, Seed = seed, Seconds = 50, Stats = Sim.level(6), Both = true, Immortal = true, Apart = 28, At = 0,
		Attributes = { AsuraAnselmStrings = true, AsuraAnselmNew = "Unbroken" }, Policy = function(fight, player, now)
			act(fight, player, now)
			local _, foe = next(fight.Foes)
			foe.E.Fighter.ActiveHP = foe.E.Fighter.MaxHP
			for i = seen + 1, #fight.Cues do
				local d = fight.Cues[i].Data or {}
				if fight.Cues[i].Kind == "Telegraph" and d.move == "UnbrokenGlaive" and now - fight.Began < 20 then here = true end
				if fight.Cues[i].Kind == "Telegraph" and d.move == "Guandao_Art" then if now - fight.Began < 20 then whirls += 1 else later += 1 end end
			end
			seen = #fight.Cues
		end })
	if here then met += 1 end
end
check("the three-cut attack is there in the first 20 seconds", met >= 11, met .. " of 12")
check("the whirl is not, and comes later", whirls == 0 and later >= 6, whirls .. ", " .. later)

-- 3. In the wide ring no flight of his carries further than 60 studs, and the wave is for whoever it can reach.
local function far(fight, player) -- they stay 110 studs off
	local _, foe = next(fight.Foes)
	local c, at = boss.Arena.Center, foe.E.Root.Position
	local out = V3(at.X - c.X, 0, at.Z - c.Z)
	local way = if out.Magnitude > 1 then -out.Unit else V3(1, 0, 0)
	player.Root.Position = V3(at.X + way.X * 110, player.Root.Position.Y, at.Z + way.Z * 110)
end
local wide, wave, flew = 0, 0, 0
for seed = 1, 4 do
	local out = watch("Unbroken Split Lights Trailing", seed, { Life = 0.45, Seconds = 60, Act = far })
	wide, wave = math.max(wide, out.Far), math.max(wave, out.Wave)
	for _, move in { "GuandaoSkyfall", "PhantomDrift", "CrimsonEmbrace", "Pursuit" } do flew += out[2].Moves[move] or 0 end
end
check("he flies at whoever stands 110 studs off", flew >= 8, flew)
check("60 studs at most", wide > 50 and wide <= 60.01, wide)
check("no wave at whom it cannot reach", wave <= 90, wave)
for _, move in Catalog.Chimera do if move.Id == "BloodWave" then check("and in his old ring the wave is as it was", move.MaxRange == nil and move.RingRange == 90) end end

-- 4. The change takes back the warning of a light that was about to leap.
local cancels = 0
for seed = 1, 6 do
	local hurt = false
	local act = P.make("BacksAndDodges", Sim, nil, 3)
	local out = watch("Lights", seed, { Seconds = 40, Life = 0.6, Act = function(fight, player, now)
		act(fight, player, now)
		local _, foe = next(fight.Foes)
		local last = fight.Lights and fight.Lights[#fight.Lights]
		if not hurt and last and last.Data.state == "gather" and now - last.At < 0.1 then
			hurt = true
			foe.E.Fighter.ActiveHP = foe.E.Fighter.MaxHP * 0.45 -- the form ends here
		end
	end })
	if hurt then cancels += out.Cancels else cancels = -99 end
end
check("its mark goes with the form", cancels == 6, cancels)

do -- somebody who runs is not met with three cuts into the air
	local blows, beyond = 0, 0
	for seed = 1, 4 do
		local out = watch("Unbroken Split Lights Rising TurningTide", seed, { Player = "RunsEdge", Seconds = 80 })
		beyond += out.Beyond
		for _, n in out[1].Moves do blows += n end
	end
	check("he begins several cuts only where they reach", blows >= 20 and beyond == 0, beyond .. " of " .. blows)
end

print(string.format("anselm steps: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_anselm_steps failed") end
