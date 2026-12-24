--!nonstrict
-- The Oath-Bound Monk by his Tactics list (FoeTactics), offline (tools/foe_sim.luau).
-- Each rule is a function of `new`: it must hold for him, and the ones marked DICE FAIL must not hold for the same body on the
-- dice a foe without a list rolls, or the list would be doing nothing.
local fs = require("@lune/fs")
local Vector3 = require("@lune/roblox").Vector3
local Sim = require("./foe_sim")
local Players = require("./foe_players")
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local Combat, Settings, World, Tactics = Sim.Combat, Sim.Settings, Sim.World, Sim.Tactics
local FIGHTS = 12
local spec = World.Mobs.CorruptWanderingMonk.Tactics

local function fight(name, new, count, seed, more)
	local opts = { Source = SOURCE, New = new, Count = count, Seed = seed, Seconds = 60, Policy = Players.make(name, Sim, seed) }
	for key, value in more or {} do opts[key] = value end
	-- How long the player has seen a hand before it turns a blow. It may drop out of sight for a tick or two between them.
	local policy, stance, since, gone, shown = opts.Policy, nil, nil, 0, math.huge
	opts.Policy = function(f, player, now)
		local foe = f.Entities[-1001]
		local s = foe and foe.Model.Attributes.AsuraFoeStance
		if s ~= "Listening" and s ~= "Reach" then
			gone = gone or now
		else
			if s ~= stance or gone and now - gone > 0.05 then since = now end
			stance, gone = s, nil
			if since and foe.Fighter.Turning then shown, since = math.min(shown, now - since), nil end
		end
		return policy(f, player, now)
	end
	local r = Sim.fight(opts)
	r.Shown = shown
	return r
end

-- Every Oath-Bound Monk fights by his list, with no switch left to turn it off, and a foe without a list has no mind.
assert(Settings.FoeTactics == nil and not string.find(SOURCE, "oldMonk", 1, true), "the old Monk is gone")
fight("Mixed", true, 2, 1, { OnEvent = function(f)
	for id, agent in f.Agents do assert(agent.Mind and f.Entities[id].Model.Attributes.AsuraFoeTactics, "he fights by his list") end
end })
local plain = Sim.fight({ Source = SOURCE, New = true, Mob = "CursedSwordsman", Count = 1, Seed = 2, Seconds = 20, Policy = Players.make("Mixed", Sim, 2),
	OnEvent = function(f) assert(f.Agents[-1001].Mind == nil, "no list, no mind") end })
assert(plain.Swings > 0)

-- Every list names steps, phrases and moves that exist: a wrong id would stop the shared AI step in a live server.
for id, mob in World.Mobs do
	local list = mob.Tactics
	if list then
		for name, step in list.Steps do
			assert(step.Move == nil or Sim.Weapons.Weapons[mob.Weapon].Moves[step.Move], id .. " step " .. name .. " names no move")
		end
		local phrases = {}
		for _, phrase in list.Phrases do
			phrases[phrase.Id] = true
			for _, step in phrase.Steps do assert(list.Steps[step], id .. " phrase " .. phrase.Id .. " names no step") end
		end
		assert(phrases[list.Opener] and phrases[list.Answer] and phrases[list.Chase] and phrases[list.Cover], id .. " names a phrase it lacks")
	end
end

-- What each player pays, over the same seeds.
local function tally(name, new, count, fights)
	fights = fights or FIGHTS
	local won, lost, unwarned, rear, soonest, moves, bead, time, first, shown = 0, 0, 0, 0, math.huge, {}, math.huge, 0, true, math.huge
	for seed = 1, fights do
		local r = fight(name, new, count, seed)
		for id, n in r.Moves do moves[id] = (moves[id] or 0) + n end
		won += if r.Won then 1 else 0
		lost += 100 - r.Health
		unwarned += r.Unwarned
		rear += r.Rear
		for _, tell in r.Warnings do
			soonest = math.min(soonest, tell.Impact - tell.At)
			if tell.Move == "Unarmed_L1" then bead = math.min(bead, tell.Impact - tell.At) end
		end
		local early = false
		for n = 1, 3 do early = early or r.Warnings[n] ~= nil and r.Warnings[n].Move == "Unarmed_HangingPalm" end
		first = first and early
		time += r.Time / fights
		shown = math.min(shown, r.Shown)
	end
	return { Won = won / fights, Lost = lost / fights, Unwarned = unwarned, Rear = rear, Soonest = soonest, Moves = moves, Bead = bead, Time = time, First = first, Shown = shown }
end
local results = { [true] = {}, [false] = {} }
for _, new in { true, false } do
	for count = 1, 2 do
		for _, list in { Players.Lazy, Players.Readers } do
			for _, name in list do results[new][name .. count] = tally(name, new, count) end
		end
	end
end

-- DICE FAIL. One button pressed without looking, at whatever speed, loses at least eight fights in ten.
local function blindLoses(new)
	local function loses(name, fights, weapon)
		local won = 0
		for seed = 1, fights do won += if fight(name, new, 1, seed, { Weapon = weapon }).Won then 1 else 0 end
		return won <= fights * 0.2, string.format("%s with the %s won %d of %d", name, weapon, won, fights)
	end
	for _, name in Players.Blind do
		local ok, what = loses(name, 20, "Jian")
		if not ok then return false, what end
	end
	-- And whatever the player carries: one heavy of a great weapon is worth half his health.
	for weapon in Sim.Weapons.Weapons do
		for _, name in { "HeaviesOnly", "SlowHeavies", "Heavy every 6.0 s, give or take 10%" } do
			local ok, what = loses(name, 5, weapon)
			if not ok then return false, what end
		end
	end
	return true
end
local blind, winner = blindLoses(true)
assert(blind, "a blind button does too well: " .. tostring(winner))
assert(not blindLoses(false), "the dice lose to a blind button")
do -- but heavies alone are no wall: a player who waits for what a dodge opens, and leaves a reaching hand be, is in no danger
	local lost = 0
	for seed = 1, 12 do lost += (100 - fight("PatientHeavy", true, 1, seed).Health) / 12 end
	assert(lost < 40, string.format("a patient player with heavies alone loses %.0f health in a minute", lost))
end

-- DICE FAIL. No lazy tactic comes near a player who reads and mixes answers. (Fifteen health, not the twenty it was: his hand is now
-- always seen before it turns a blow, and stepping in for one light and out again got three health cheaper for it.)
local function lazyLoses(new)
	for count = 1, 2 do
		local mixed = results[new]["Mixed" .. count]
		if mixed.Won < 0.95 then return false, "Mixed" .. count end
		for _, name in Players.Lazy do
			local r = results[new][name .. count]
			-- A loop that wins or loses on one guess swings widely over a dozen fights: a close one is measured again over five dozen.
			if new and r.Won > 0 and r.Lost < mixed.Lost + 15 then r = tally(name, new, count, 60) end
			if r.Won > 0 and r.Lost < mixed.Lost + 15 then return false, string.format("%s%d %.0f", name, count, r.Lost) end
		end
	end
	return true
end
local ok, which = lazyLoses(true)
assert(ok, "a lazy tactic does too well: " .. tostring(which))
assert(not lazyLoses(false), "the dice lose to a lazy tactic")

-- He opens with the long hand; struck first, he answers that before it. And reading him ends it in far less time than deflecting everything.
for _, name in Players.Readers do
	assert(results[true][name .. 1].First and results[true][name .. 2].First, name .. ": he did not open with the long hand")
end
assert(results[true].Mixed1.Time < 0.6 * results[true].OnlyDeflect1.Time, "deflecting everything does as well as the right answers")

-- He uses his whole list.
for _, id in { "Unarmed_L1", "Unarmed_RaisedElbow", "Unarmed_HangingPalm", "Unarmed_Running" } do
	assert((results[true].Newcomer1.Moves[id] or 0) > 0, "he never throws " .. id)
end

-- DICE FAIL. The same holds whatever the player carries (the heavy weapons once broke his posture before the hand opened).
-- A looser bar than the Jian's above: no lazy win under 5 health, or under what reading him costs with that weapon.
-- KNOWN GAP, left out of this check (10 fights each, 24 Dec): heavy-then-lights on a loop still wins for 4 to 9 health with the
-- dao, chain scythe, guandao, iron bull maul, odachi and calamity cleaver (reading: 0 to 2). A heavy is the right answer to his
-- opening blow, and those weapons take most of his health from it.
local function everyWeapon(new)
	for weapon in Sim.Weapons.Weapons do
		local paid = {}
		for _, name in { "Mixed", "LightsOnly", "SprintLights", "HeaviesOnly", "SlowHeavies", "DodgeAndPoke", "BackAwayAndPoke", "TapGuardAndLight" } do
			local lost, won = 0, 0
			for seed = 1, 5 do
				local r = fight(name, new, 1, seed, { Weapon = weapon })
				lost += (100 - r.Health) / 5
				won += if r.Won then 1 else 0
			end
			if name ~= "Mixed" and won > 0 and lost < math.max(5, paid.Mixed) then return false, string.format("%s %s %.0f against %.0f", weapon, name, lost, paid.Mixed) end
			paid[name] = lost
		end
	end
	return true
end
local held, weak = everyWeapon(true)
assert(held, "a lazy tactic does too well: " .. tostring(weak))
assert(not everyWeapon(false), "the dice lose to a lazy tactic with some weapon")

-- He catches a player who walks away, guard down, as fast as the dice do.
local function arrives(new)
	local at = nil
	Sim.fight({ Source = SOURCE, New = new, Count = 1, Seed = 1, Seconds = 12, Apart = 54, Policy = function(f, player, now)
		f.Characters.MoveTo(1, player.Root.Position + Vector3.new(0, 0, 20))
		f.Characters.SetPace(1, 0.45)
		if not at and (f.Entities[-1001].Root.Position - player.Root.Position).Magnitude < 10 then at = now - 100 end
	end })
	return at or math.huge
end
assert(arrives(true) <= arrives(false) + 0.5, "he cannot catch a walking player")

-- Two players, one Monk. Whatever he had begun for a player who dies or leaves never lands on the other, and what he learned goes too.
for _, how in { "left while warned", "left in the wind-up", "fell in the wind-up" } do
	local cases = 0
	for seed = 1, 12 do
		local lostAt = nil
		Sim.fight({ Source = SOURCE, New = true, Count = 1, Seed = seed, Seconds = 14,
			Setup = function(f)
				f.Entities[2] = f.Body(2, "Jian", 3, 0)
				f.Entities[1].Root.Position = Vector3.new(-3, 3, 0)
				f.Agents[-1001].Target = 2
			end,
			OnContact = function(f, attacker)
				assert(not lostAt or attacker.Id > 0 or attacker.Fighter.MoveStart > lostAt + spec.Notice, "player 2 " .. how .. ", and his blow landed on player 1")
			end,
			Policy = function(f, _, now)
				local agent, foe, two = f.Agents[-1001], f.Entities[-1001], f.Entities[2]
				f.Characters.Face(1, foe.Root.Position)
				if lostAt then assert(agent.Target ~= 2 and (agent.Pending == nil or now > lostAt + spec.Notice), "player 2 " .. how .. ", and what he had begun lived on") end
				if lostAt or agent.Target ~= 2 then return end
				f.Characters.Face(2, foe.Root.Position)
				agent.Mind.Habits.Heavy = 3
				local ready = if how == "left while warned" then agent.Pending and agent.Pending.At - now <= Sim.TICK + 1e-6 -- the last moment: it is due on his next tick
					else foe.Fighter.State == "Startup" and now - foe.Fighter.MoveStart > 0.05
				if not ready then return end
				lostAt = now
				cases += 1
				if how == "fell in the wind-up" then two.Respawning = true else f.Entities[2] = nil end
			end })
	end
	assert(cases >= 8, "too few cases of: " .. how .. " " .. cases)
end

-- DICE FAIL. Someone who only half reads him has a fair fight, not a wall.
assert(results[true].Newcomer1.Won >= 0.35 and results[true].Newcomer1.Won > results[false].Newcomer1.Won, "a newcomer has a chance")
do
	local won = 0
	for seed = 1, 30 do won += if fight("Newcomer", true, 2, seed, { Seconds = 90 }).Won then 1 else 0 end
	assert(won >= 18, "a pair is a wall to a newcomer: " .. won .. " of 30")
end

-- DICE FAIL. No blow without its own warning (half a second for a fist), none from behind that was not announced in front, and never less warning than the reaction floor.
local function fair(new)
	for name, r in results[new] do
		if r.Unwarned > 0 or r.Rear > 0 or r.Soonest < 0.45 - Sim.TICK or r.Bead < 0.5 - Sim.TICK or r.Shown < spec.Hand.Show - 2 * Sim.TICK then
			return false, string.format("%s unwarned %d rear %d soonest %.2f hand seen for %.2f", name, r.Unwarned, r.Rear, r.Soonest, r.Shown)
		end
	end
	return true
end
local clean, why = fair(true)
assert(clean, why)
assert(not fair(false), "the dice strike unwarned")

-- DICE FAIL. He does not react to a button: the same fight with and without a heavy pressed at `at` is the same foe until
-- Notice has passed. (The dice raise a guard on the tick the swing starts.)
local function readsButtons(new)
	local differs = 0
	for seed = 1, 20 do
		for step = 0, 5 do
			local at = 101.4 + step * 0.35
			local function run(press)
				local seen, path, pressed = {}, {}, false
				Sim.fight({ Source = SOURCE, New = new, Count = 1, Seed = seed, Seconds = 4, Policy = function(f, player, now)
					local foe = f.Entities[-1001]
					f.Characters.Face(1, foe.Root.Position)
					if now >= at and not pressed then
						pressed = true
						if press then f.Characters.PushIntent(1, "Heavy", nil, 0, -1) end
					end
					if now >= at and now < at + spec.Notice - Sim.TICK then
						local mind = f.Agents[-1001].Mind
						table.insert(path, foe.Root.Position)
						table.insert(seen, tostring(mind and mind.Phrase and mind.Phrase.Id) ..  foe.Fighter.State .. tostring(foe.Fighter.GuardHeld) .. tostring(foe.Fighter.Turning))
					end
				end })
				return table.concat(seen, " "), path
			end
			local a, pathA = run(true)
			local b, pathB = run(false)
			local same = a == b
			-- Where he stands follows the player's body, which turns more slowly in a swing: a few hundredths of a stud.
			for index, point in pathA do same = same and (point - pathB[index]).Magnitude < 0.5 end
			if not same then differs += 1 end
		end
	end
	return differs
end
assert(readsButtons(true) == 0, "he answered a press inside his notice time")
assert(readsButtons(false) > 0, "the dice answer the press itself")

-- The openings, one answer at a time, on real fighters with a stub body.
local function stage()
	local self: any, foe, calls, mind = Combat.new(-1, "Unarmed", 0), Combat.new(1, "Jian", 0), {}, nil
	Combat.applyStats(self, World.Mobs.CorruptWanderingMonk.Stats, true)
	local s = { Self = self, Foe = foe, Now = 10, Calls = calls, Stance = nil, Stances = {} }
	local function note(name) return function() table.insert(calls, name) end end
	mind = Tactics.new(spec, {
		Attack = function(step, ready) s.Ready = ready; table.insert(calls, step.Action .. (step.Move or "")) end, CanPay = function() return not s.Winded end, Cancel = note("Cancel"),
		Guard = function(up) Combat.setGuard(self, up, s.Now) end, Hand = function(turns) self.Turning = turns end, Stance = function(name) if name ~= s.Stance then s.Stance = name; table.insert(s.Stances, name or "none") end end,
		SlipBack = note("SlipBack"), StepBack = note("StepBack"), Break = note("Break"), Hurt = function(hurt) s.Hurt = hurt end, Approach = note("Approach"), Hover = note("Hover"), Hold = note("Hold"),
	}, 0, function() return 0.1 end, s.Now)
	s.Mind = mind
	mind.Seen = 1 -- the player has been looking at him
	function s.view() return { Now = s.Now, Dt = Sim.TICK, Self = self, Foe = foe, Gap = s.Gap or 5, Reach = 4, Away = 0, InView = true, Turn = s.Turn or "Open", Pending = false } end
	function s.run(seconds, each)
		for _ = 1, math.floor(seconds / Sim.TICK + 0.5) do
			s.Now += Sim.TICK
			Combat.step(self, s.Now, Sim.TICK, {})
			Combat.step(foe, s.Now, Sim.TICK, {})
			Tactics.tick(mind, s.view())
			if each then each() end
		end
	end
	function s.strike(kind) -- the player's blow lands on him now
		assert(Combat.tryAttack(foe, kind, s.Now), "the player swings")
		local events = {}
		s.run(foe.Move.Timing.StartupSeconds + Sim.TICK)
		local outcome = Combat.resolveHit(foe, self, s.Now, { Facing = true, Region = "Torso" }, events)
		for _, e in events do
			local defended = e.Kind == "DeflectSpark" or e.Kind == "Evade"
			if e.Source ~= e.Target then Tactics.event(mind, self, e.Kind, if (e.Source == self.Id) ~= defended then "Dealt" else "Took", foe.Move and foe.Move.Kind, s.Now) end
		end
		return outcome
	end
	s.run(0.1)
	assert(self.State == "Blocking" and s.Stance == "Guard", "between phrases he stands behind his guard")
	return s
end
local function opened(s, seconds)
	assert(s.Stance == "Open" and Combat.recoiling(s.Self, s.Now), "he is open, and the model says so")
	assert(math.abs(s.Self.StateEnd - s.Now - seconds) < 0.02, "open for the time the list says")
	assert(seconds >= 0.5, "long enough to see and to hit")
end

do -- a heavy breaks the guard and the listening hand, whatever the dice say
	for _, dice in { 0, 0.5, 0.99 } do
		for _, listening in { false, true } do
			local s = stage()
			s.Mind.Random = function() return dice end
			s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = if listening then s.Now else math.huge, s.Now + 5, true
			s.run(0.05)
			assert(not listening or (s.Stance == "Listening" and s.Self.Turning == "Light"), "the hand shows")
			assert(s.strike("Heavy") == "Blocked")
			opened(s, spec.Open.Broken)
		end
	end
end
-- After a heavy has hurt him he steps back and shows a hand, long enough to read before it turns anything.
local function wary(dice, lights)
	local s = stage()
	s.Mind.Habits.Light = lights
	s.Mind.Random = function() return dice end
	s.strike("Heavy")
	local shown = nil
	s.run(1.2, function()
		if s.Turns then return end
		if s.Stance == "Listening" or s.Stance == "Reach" then shown = shown or s.Now end
		if s.Self.Turning then s.Turns = s.Self.Turning; s.Seen = s.Now - shown end
	end)
	assert(table.find(s.Calls, "SlipBack") and s.Turns, "he steps back and shows a hand")
	assert(s.Seen >= 0.28, "the hand turns blows before it can be read")
	return s
end
do -- reaching: the next heavy is turned and answered, a light goes under it and leaves him open
	local s = wary(0.1)
	assert(s.Turns == "Heavy" and s.Stance == "Reach")
	local heavies = s.Mind.Habits.Heavy
	assert(s.strike("Heavy") == "Deflected" and Combat.recoiling(s.Foe, s.Now) and s.Mind.Phrase.Id == "Answer", "a heavy is turned")
	assert(s.Mind.Habits.Heavy > heavies and not s.Mind.Habits.Light, "and remembered as a heavy")
	assert(s.Foe.Posture >= Settings.Posture.TurnedHeavyReflect - 2, "and costs its thrower his balance")
	s = wary(0.1)
	assert(s.strike("Light") == "Hit", "a light goes under")
	opened(s, spec.Open.Dodged)
	assert(wary(0.95, 1).Turns == "Light", "for a player who throws lights too he listens now and then, and shows it")
end
do -- a heavy into his wind-up: the stagger, then he stands open; that is worth more than deflecting it
	local s = stage()
	Combat.setGuard(s.Self, false, s.Now)
	s.Mind.GuardAt = math.huge
	s.Self.HeavyMove = "Unarmed_HangingPalm"
	assert(Combat.tryAttack(s.Self, "Heavy", s.Now))
	assert(s.strike("Heavy") == "CounterHit")
	local stagger = s.Now
	repeat s.run(Sim.TICK) until s.Stance == "Open" or s.Now > stagger + 2
	opened(s, spec.Open.Countered)
end
-- The last exchange: at 30% health he drops his guard and offers the long hand once. A heavy that lands first breaks his stance;
-- a light does not, and once it is over he fights on as before.
for _, case in { { "Heavy", true }, { "Light", false } } do
	local s = stage()
	local function offer()
		s.Mind.NextAt = s.Now
		s.run(Sim.TICK)
		Tactics.think(s.Mind, s.view())
	end
	s.Mind.Queued, s.Self.ActiveHP = nil, 0.31 * s.Self.MaxHP
	offer()
	assert(not s.Mind.Bare and not s.Mind.Offered, "above 30% he offers nothing")
	s = stage()
	s.Mind.Queued, s.Self.ActiveHP = nil, 0.3 * s.Self.MaxHP
	offer()
	assert(s.Calls[#s.Calls] == "HeavyUnarmed_HangingPalm" and s.Mind.Bare and s.Mind.Offered, "at 30% the long hand comes next")
	assert(s.Self.State == "Idle" and not s.Self.GuardHeld, "with his guard down")
	s.Self.HeavyMove = "Unarmed_HangingPalm"
	assert(Combat.tryAttack(s.Self, "Heavy", s.Now))
	s.run(0.1)
	assert(s.Stance == "Last", "and the model says so")
	assert(s.strike(case[1]) == "CounterHit" or case[1] == "Light")
	if case[1] == "Light" then Tactics.event(s.Mind, s.Self, "Hit", "Took", "Light", s.Now) end -- even one his poise does not shrug off
	s.run(0.05)
	assert((table.find(s.Calls, "Break") ~= nil) == case[2], case[1] .. " into the last hand")
	s.run(2)
	offer()
	assert(not s.Mind.Bare, "he offers it once")
	Tactics.forget(s.Mind, s.Self, s.Now)
	s.run(0.05)
	assert(s.Mind.Offered, "nor to the next player, or two could trade him back and forth for it")
	s.Self.ActiveHP = s.Self.MaxHP
	s.run(0.05)
	assert(not s.Mind.Offered, "healed and whole, he has it to give again")
end
do -- a single blow that takes a third of his health is reward enough: he does not stand open after it as well, he steps back
	for _, case in { { 0.25, true }, { 0.4, false } } do
		local s = stage()
		s.run(0.05)
		s.Self.ActiveHP -= case[1] * s.Self.MaxHP
		Tactics.event(s.Mind, s.Self, "CounterHit", "Took", "Heavy", s.Now)
		assert(s.Mind.Countered == case[2] and s.Mind.Slip, string.format("a blow of %.0f%%", case[1] * 100))
	end
end
do -- he bares his chest to nobody who throws only heavies
	for _, lights in { 0, 1 } do
		local s = stage()
		s.Mind.Queued, s.Self.ActiveHP = nil, 0.3 * s.Self.MaxHP
		s.Mind.Habits.Heavy, s.Mind.Habits.Light, s.Mind.NextAt = 1, lights, s.Now
		s.run(Sim.TICK)
		Tactics.think(s.Mind, s.view())
		assert(s.Mind.Offered == (lights == 1), "the last offer")
	end
end
do -- the player who runs before the last blow has begun has not used it up, and it is firm from the moment it is warned
	for _, begun in { false, true } do
		local s = stage()
		s.Mind.Queued, s.Self.ActiveHP, s.Mind.NextAt = nil, 0.3 * s.Self.MaxHP, s.Now
		s.run(Sim.TICK)
		Tactics.think(s.Mind, s.view())
		assert(s.Mind.Bare and s.Self.PoiseArmor >= spec.Poise, "a light on the very tick of the warning does not stop it")
		s.Self.HeavyMove = "Unarmed_HangingPalm"
		if begun then assert(Combat.tryAttack(s.Self, "Heavy", s.Now)) end
		Tactics.pursue(s.Mind, s.Self, s.Now)
		assert(s.Mind.Offered == begun, "only a blow that began is spent")
	end
	-- Begun, it is spent though it kills its man, or is deflected and breaks his own stance, before his next thought.
	local s = stage()
	s.Mind.Queued, s.Self.ActiveHP, s.Mind.NextAt = nil, 0.3 * s.Self.MaxHP, s.Now
	s.run(Sim.TICK)
	Tactics.think(s.Mind, s.view())
	s.Self.HeavyMove = "Unarmed_HangingPalm"
	assert(Combat.tryAttack(s.Self, "Heavy", s.Now))
	repeat s.run(Sim.TICK) until s.Self.StateEnd - s.Now < 1.5 * Sim.TICK
	Combat.step(s.Self, s.Now + 2 * Sim.TICK, Sim.TICK, {})
	assert(s.Self.State == "Active" and s.Mind.Bare)
	Tactics.forget(s.Mind, s.Self, s.Now)
	assert(s.Mind.Offered, "once a life")
end
do -- a hand that fell due while he reels from a deflect waits until his guard is up, and is seen for its whole time then
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now - 0.1, s.Now + 5, false
	Combat.setGuard(s.Self, false, s.Now)
	s.Self.State, s.Self.StateStart, s.Self.StateEnd, s.Self.RecoilFrom, s.Self.RecoilUntil = "Blockstun", s.Now, s.Now + 0.32, s.Now, s.Now + 0.32
	local seen, turned = nil, nil
	s.run(1.2, function()
		assert(not Combat.recoiling(s.Self, s.Now) or (s.Stance ~= "Listening" and s.Self.Turning == nil), "no hand while he reels")
		if s.Stance == "Listening" then seen = seen or s.Now end
		if s.Self.Turning then turned = turned or s.Now end
	end)
	assert(seen and turned and turned - seen >= spec.Hand.Show - 2 * Sim.TICK, "it is seen before it turns anything")
end
do -- one hand, one sound: the hand that turned a light is shown again once, not once a tick
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now, s.Now + 5, true
	s.run(0.05)
	local from = #s.Stances
	assert(s.strike("Light") == "Deflected")
	s.run(3 * Sim.TICK)
	local times = 0
	for n = from + 1, #s.Stances do times += if s.Stances[n] == "Listening" then 1 else 0 end
	assert(times <= 1, "his hand is shown " .. times .. " times for one light")
end
do -- a burn's tick, or a spell his poise bore, neither teaches him nor makes him drop what he had warned of; one that staggers him does
	local tried = 0
	for _, stagger in { false, true } do
		local done = false
		Sim.fight({ Source = SOURCE, New = true, Count = 1, Seed = 1, Seconds = 8, Policy = function(f)
			local agent, foe = f.Agents[-1001], f.Entities[-1001]
			if done or not agent.Pending then return end
			done = true
			tried += 1
			-- Every pulse finds him staggered; only this one's own stagger is its doing, not that of a heavy a moment ago.
			foe.Fighter.State, foe.Fighter.StateStart = "Hitstun", if stagger then f.Now else f.Now - 0.2
			f.TacticsEvent({ Kind = "Hit", Source = 1, Target = -1001, Value = 4 })
			assert((agent.Pending ~= nil) ~= stagger and (agent.Mind.Habits.Light == nil) ~= stagger, "a pulse that staggers him: " .. tostring(stagger))
			foe.Fighter.State = "Idle"
			if not stagger then
				f.TacticsEvent({ Kind = "Hit", Source = 1, Target = -1001, Value = 4 })
				assert(agent.Pending and agent.Mind.Habits.Light == nil, "nor does one that staggers nobody")
			end
			foe.Fighter.State = "Idle"
		end })
	end
	assert(tried == 2)
end
do -- the word is over his hand on the very tick he begins to count how long it has been read; a rounding error once left it a tick behind, and a
	-- step away on that tick hid it for the whole count
	for ticks = 1, 60 do
		local s = stage()
		s.Now = 127.5 + ticks * Sim.TICK -- only as the clock nears a power of two do those sums round the wrong way
		s.Mind.Hand, s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown, s.Mind.NextAt = "Listening", s.Now - 0.1, s.Now + 5, false, s.Now + 60
		s.run(Sim.TICK)
		assert(s.Mind.Shown and s.Stance == "Listening", "he counts, and nothing shows it")
	end
end
do -- room between exchanges: back at his guard and too close, he takes one step away
	local room = spec.Room
	assert(room.Rest > 5.6 and room.Given >= 2, "a sword's length, not a fist's")
	for _, case in { { room.Rest - 1, 1 }, { room.Rest + 1, 0 } } do
		local s = stage()
		s.Mind.NextAt = s.Now + 60
		s.Gap = case[1]
		Tactics.event(s.Mind, s.Self, "DeflectSpark", "Dealt", "Heavy", s.Now)
		s.Mind.NextAt = s.Now + 60
		s.run(0.5)
		local steps = 0
		for _, call in s.Calls do steps += if call == "StepBack" then 1 else 0 end
		assert(steps == case[2], string.format("%d steps away from %.1f studs", steps, case[1]))
		assert(s.Self.GuardHeld, "and his guard is up again")
	end
end
do -- that step goes the studs the list says, away from the player, and can be struck; a leap back is a whole dash, even after a step that was refused
	local steps, leaps = 0, 0
	for seed = 1, 6 do
		for _, name in { "OnlyDeflect", "HeavyOneLight" } do
			local walk = Players.make(name, Sim, seed)
			Sim.fight({ Source = SOURCE, New = true, Mob = "CorruptWanderingMonk", Seed = seed, Seconds = 25, Policy = function(f, player, now)
				if f.Agents[-1001].Mind.Slip then f.Entities[-1001].Fighter.StepScale = 0.25 end
				return walk(f, player, now)
			end, OnEvent = function(f, event)
				if event.Kind ~= "Dash" or event.Source ~= -1001 then return end
				local foe, away = f.Entities[-1001], f.Entities[-1001].Root.Position - f.Entities[1].Root.Position
				assert(foe.Fighter.DashDirX * away.X + foe.Fighter.DashDirZ * away.Z > 0, "he steps toward the player")
				if f.Agents[-1001].Mind.Backed then
					leaps += 1
					assert(event.Value > 2 * spec.Room.Step, string.format("he leaps back %.1f studs", event.Value))
				else
					steps += 1
					assert(event.Value <= spec.Room.Step + 1e-6 and foe.Fighter.IFrameEnd < foe.Fighter.IFrameStart and foe.Fighter.StepScale == nil, "a step, not a dodge")
				end
			end })
		end
	end
	assert(steps > 0 and leaps > 0, string.format("%d steps, %d leaps", steps, leaps))
end
do -- on the tick a broken player stands up there is no finish to take: no foe asks for one, or it would be a heavy nobody was warned of
	for _, mob in { "CorruptWanderingMonk", "CursedSwordsman" } do
		local broken = 0
		for seed = 1, 8 do
			local r = Sim.fight({ Source = SOURCE, New = mob == "CorruptWanderingMonk", Mob = mob, Seed = seed, Seconds = 20, Policy = function(f, player, now)
				local agent, foe = f.Agents[-1001], f.Entities[-1001]
				player.Fighter.ActiveHP = 100
				f.Characters.MoveTo(1, foe.Root.Position)
				if player.Fighter.State ~= "Idle" or foe.Fighter.State ~= "Idle" and foe.Fighter.State ~= "Blocking" or agent.Pending or (foe.Root.Position - player.Root.Position).Magnitude > 4.5 or now % 0.5 > Sim.TICK then return end
				broken += 1
				player.Fighter.State, player.Fighter.StateStart, player.Fighter.StateEnd, agent.NextThink = "StanceBroken", now, now + (broken % 6 * 0.5 + 0.25) * Sim.TICK, now
			end })
			local loose = r.Unwarned + (if mob == "CorruptWanderingMonk" then r.Astray else 0) -- his: begun is enough, hit or not
			assert(loose == 0, string.format("%s %d: %d unwarned blows", mob, seed, loose))
		end
		assert(broken >= 8, mob .. " was asked " .. broken .. " times")
	end
end
do -- asking for a finish, he drops what he had warned of, mark and all, and a last offer not yet begun is still to make
	local asked = 0
	for seed = 1, 6 do
		local set = nil
		Sim.fight({ Source = SOURCE, New = true, Mob = "CorruptWanderingMonk", Seed = seed, Seconds = 12, Policy = function(f, player, now)
			local agent, foe = f.Agents[-1001], f.Entities[-1001]
			if set then
				if now > set and foe.Fighter.State == "DeathblowAttacker" then
					asked += 1
					assert(agent.Pending == nil and foe.Model.Attributes.AsuraTelegraph == nil and not agent.Mind.Offered, "he still means the blow he warned of")
					assert(foe.Fighter.Turning == "Heavy" and agent.Mind.Held == "Heavy", "the hand he had out went down with it")
					set = math.huge
				end
				return
			end
			if agent.Pending and foe.Fighter.State == "Idle" and agent.Pending.At - now > 0.2 and (foe.Root.Position - player.Root.Position).Magnitude < 4.5 then
				set = now
				agent.Mind.Bare, agent.Mind.Offered = true, true
				agent.Mind.Habits.Heavy, agent.Mind.Habits.Light, agent.Mind.Held, foe.Fighter.Turning = 3, nil, "Heavy", "Heavy" -- to a player of heavies alone
				player.Fighter.State, player.Fighter.StateStart, player.Fighter.StateEnd, agent.NextThink = "StanceBroken", now, now + 1, now
			end
		end })
	end
	assert(asked > 0, "no finish was asked for over a warned blow")
end
do -- run down after a chase, he does not stand out a wait that began before it
	local s = stage()
	s.Mind.NextAt = s.Now + 5
	Tactics.pursue(s.Mind, s.Self, s.Now)
	assert(s.Mind.NextAt <= s.Now + spec.Rest[1] + 1e-6)
end
do -- what he learns comes from the blow that landed, not from what its striker is doing by then
	local tried = false
	Sim.fight({ Source = SOURCE, New = true, Count = 1, Seed = 1, Seconds = 4, Policy = function(f, player)
		local mind = f.Agents[-1001].Mind
		if tried or not mind then return end
		tried = true
		local jian = Sim.Weapons.Weapons.Jian
		player.Fighter.Move = jian.Heavy
		f.TacticsEvent({ Kind = "Block", Source = 1, Target = -1001, Move = jian.Light[1] })
		player.Fighter.Move = nil
		assert(mind.Habits.Light == 1 and not mind.Habits.Heavy, "a light is a light, though its striker has begun a heavy")
	end })
	assert(tried)
end
do -- and when the one it was for is gone before it starts, it names the one who gets it
	local cases = 0
	for seed = 1, 12 do
		local swapped, tell = false, nil
		Sim.fight({ Source = SOURCE, New = true, Mob = "CursedSwordsman", Count = 1, Seed = seed, Seconds = 14, Setup = function(f)
			f.Entities[2] = f.Body(2, "Jian", 3, 0)
			f.Agents[-1001].Target = 2
		end, Policy = function(f, _, now)
			local agent, foe = f.Agents[-1001], f.Entities[-1001]
			for id = 1, 2 do if f.Entities[id] then f.Characters.Face(id, f.Entities[id].Root.Position + Vector3.new(0, 0, 9)) end end -- backs turned: his warnings are long
			if not swapped and agent.Target == 2 and agent.Pending then
				swapped, tell = true, foe.Model.Attributes.AsuraTelegraph
				f.Entities[2] = nil
			elseif swapped and agent.Target == 1 and agent.Pending and foe.Model.Attributes.AsuraTelegraph == tell then
				assert(foe.Model.Attributes.AsuraTelegraphTarget == 1, "the warning still names the one who is gone")
				cases += 1
			end
		end })
	end
	assert(cases > 0, "no blow ever passed to another player")
end
do -- a warning says whom it is for: the sound at a player's back is only for them (EdgeMarks)
	local named = 0
	fight("Newcomer", true, 1, 1, { Policy = function(f, player, now)
		local attributes = f.Entities[-1001].Model.Attributes
		if attributes.AsuraTelegraph then
			named += 1
			assert(attributes.AsuraTelegraphTarget == f.Agents[-1001].Target, "a warning names nobody")
		end
	end, Seconds = 6 })
	assert(named > 0)
end
do -- a wound shows: from the first heavy that hurts him, or from half his health, until he is whole again
	local s = stage()
	assert(s.Hurt == false, "he comes in whole")
	assert(s.strike("Heavy") == "Blocked")
	s.run(0.05)
	assert(s.Hurt == false, "a heavy on his guard is no wound")
	for _, kind in { "Light", "Heavy" } do
		s = stage()
		s.Mind.GuardAt = math.huge
		Combat.setGuard(s.Self, false, s.Now)
		assert(s.strike(kind) == "Hit")
		s.run(0.05)
		assert(s.Hurt == (kind == "Heavy"), "a light is no wound, and a heavy is")
	end
	assert(s.Hurt == true and s.Self.ActiveHP > 0.5 * s.Self.MaxHP, "the first heavy that hurts him shows")
	Tactics.forget(s.Mind, s.Self, s.Now)
	s.run(0.05)
	assert(s.Hurt == true, "and to the next player too")
	s.Self.ActiveHP = s.Self.MaxHP
	s.run(0.05)
	assert(s.Hurt == false, "whole again, he stands straight")
	s.Self.ActiveHP = 0.51 * s.Self.MaxHP
	s.run(0.05)
	assert(s.Hurt == false)
	s.Self.ActiveHP = 0.5 * s.Self.MaxHP
	s.run(0.05)
	assert(s.Hurt == true, "half his health gone shows by itself")
end
do -- a light into the open hand is turned, and he answers with the short hand
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now, s.Now + 5, true
	s.run(0.05)
	assert(s.strike("Light") == "Deflected" and Combat.recoiling(s.Foe, s.Now))
	assert(s.Mind.Phrase.Id == "Answer")
	s.run(0.1)
	assert(table.find(s.Calls, "HeavyUnarmed_RaisedElbow"), "he answers")
end
do -- the hand that turned it stays out while the other winds up, so a second light is turned too, and he comes on
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now, s.Now + 5, true
	s.run(0.05)
	assert(s.strike("Light") == "Deflected")
	assert(s.Mind.Held == "Light" and s.Self.Turning == "Light", "it does not leave for a moment")
	s.Self.HeavyMove = "Unarmed_RaisedElbow"
	s.run(0.1, function() if table.find(s.Calls, "HeavyUnarmed_RaisedElbow") and s.Self.State == "Idle" then assert(Combat.tryAttack(s.Self, "Heavy", s.Now)) end end)
	assert(s.Self.State == "Startup" and s.Stance == "Listening" and s.Self.Turning == "Light", "and the model shows it")
	s.Foe.State, s.Foe.Move = "Idle", nil
	assert(s.strike("Light") == "Deflected" and s.Self.State == "Startup", "a light into the answer is turned, and stops nothing")
	s.run(0.8)
	assert(s.Self.Turning == nil and s.Mind.Held == nil, "once the answer has landed the hand is down")
end
do -- the answering hand stands against a heavy too; the long hand does not (above)
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now, s.Now + 5, true
	s.run(0.05)
	s.strike("Light")
	s.Self.HeavyMove = "Unarmed_RaisedElbow"
	s.run(0.1, function() if table.find(s.Calls, "HeavyUnarmed_RaisedElbow") and s.Self.State == "Idle" then assert(Combat.tryAttack(s.Self, "Heavy", s.Now)) end end)
	s.Foe.State, s.Foe.Move = "Idle", nil
	assert(s.strike("Heavy") == "Armored" and s.Self.State == "Startup", "a heavy does not knock the answer aside")
end
do -- a light that lands, or strikes through his wind-up, teaches him as much as one he guards
	local s = stage()
	Combat.setGuard(s.Self, false, s.Now)
	s.Mind.GuardAt = math.huge
	assert(s.strike("Light") == "Hit")
	local seen, turned = nil, nil
	s.run(1.2, function()
		if s.Stance == "Listening" then seen = seen or s.Now end
		if s.Self.Turning == "Light" then turned = turned or s.Now end
	end)
	assert(seen and turned and turned - seen >= spec.Hand.Show - 2 * Sim.TICK, "struck by a light, he raises his guard with the listening hand")
	s = stage()
	Combat.setGuard(s.Self, false, s.Now)
	s.Mind.HandFrom = math.huge
	Tactics.event(s.Mind, s.Self, "Armored", "Took", "Light", s.Now)
	assert(s.Mind.HandFrom < math.huge and s.Mind.Hand == "Listening", "and one his poise shrugged off counts")
end
-- Thrown a heavy and no light, he keeps the reaching hand out, through his own long hand too. A light goes under it and ends that.
for _, dice in { 0.05, 0.5, 0.99 } do
	local function swinging()
		local s = wary(dice)
		assert(s.Turns == "Heavy", "always the hand that turns a heavy")
		s.run(4)
		assert(s.Stance == "Reach" and s.Self.Turning == "Heavy", "and it does not tire")
		s.From = #s.Stances
		s.Mind.Queued, s.Mind.NextAt, s.Mind.Seen = "LongHand", s.Now, 1
		Tactics.think(s.Mind, s.view())
		assert(s.Calls[#s.Calls] == "HeavyUnarmed_HangingPalm", "nor does it keep him from striking")
		s.Self.HeavyMove = "Unarmed_HangingPalm"
		assert(Combat.tryAttack(s.Self, "Heavy", s.Now))
		s.run(0.1)
		assert(s.Self.State == "Startup" and s.Stance == "Reach" and s.Self.Turning == "Heavy", "it is out while the other hand rises, and the model shows it")
		return s
	end
	local s = swinging()
	assert(s.strike("Heavy") == "Deflected" and s.Self.State == "Startup" and Combat.recoiling(s.Foe, s.Now), "a heavy into it is turned, and the blow comes on")
	repeat s.run(Sim.TICK) until s.Self.State == "Recovery"
	assert(s.Stance == "Reach" and s.Self.Turning == "Heavy", "nor does it go down when the blow is over")
	Tactics.event(s.Mind, s.Self, "Hit", "Dealt", "Heavy", s.Now) -- it landed, so his guard comes up while he recovers
	repeat s.run(Sim.TICK); assert(s.Self.Turning == "Heavy", "not for one tick") until s.Self.State == "Blocking"
	s.run(0.5, function() assert(s.Self.Turning == "Heavy") end)
	assert(#s.Stances == s.From, "and what the player reads never blinks")
	-- A phrase he never got to strike leaves the hand where it is.
	s.Mind.Queued, s.Mind.NextAt, s.Mind.Seen, s.Turn = "LongHand", s.Now, 1, "Open"
	s.Mind.Phrase, s.Mind.Index, s.Mind.DropAt = spec.Phrases[1], 1, s.Now
	Tactics.think(s.Mind, s.view())
	s.run(0.5, function() assert(s.Self.Turning == "Heavy" and s.Stance == "Reach", "it reads REACHING, so it turns heavies") end)
	-- Deflected, he reels: the hand has to be raised again, and seen, before it turns anything.
	s = swinging()
	s.Mind.Habits.Heavy = 3
	s.Self.State, s.Self.Move, s.Self.StateStart, s.Self.StateEnd = "Blockstun", nil, s.Now, s.Now + 0.32
	s.Self.RecoilFrom, s.Self.RecoilUntil = s.Now, s.Now + 0.32
	Tactics.event(s.Mind, s.Self, "DeflectSpark", "Dealt", "Heavy", s.Now)
	local reels, seen, turned = s.Self.RecoilUntil, nil, nil
	s.run(1.5, function()
		if s.Now < reels then assert(s.Self.Turning == nil and s.Stance ~= "Reach", "no hand while he reels") end
		if s.Stance == "Reach" then seen = seen or s.Now end
		if s.Self.Turning then turned = turned or s.Now end
	end)
	assert(seen and turned and turned - seen >= spec.Hand.Show - 2 * Sim.TICK, "a deflect ends it")
	s = swinging()
	repeat s.run(Sim.TICK) until s.Self.State == "Recovery"
	s.Foe.State, s.Foe.Move = "Idle", nil
	assert(s.strike("Heavy") == "Deflected" and s.Mind.Phrase.Id == "Answer", "so there is no moment after it for a blind heavy, and he answers that one")
	s = swinging()
	repeat s.run(Sim.TICK) until s.Self.State == "Recovery"
	s.Mind.Habits.Light = 1
	s.run(2 * Sim.TICK)
	assert(s.Self.Turning == nil and s.Stance ~= "Reach", "it is only for a player who throws nothing else")
	s = swinging()
	s.strike("Light")
	opened(s, spec.Open.Dodged)
	assert(s.Self.Turning == nil and s.Self.Move == nil, "a light goes under it, and his blow goes no further")
end
do -- before his last blow he stands with his chest bare long enough to be seen
	local offer
	for _, phrase in spec.Phrases do if phrase.Id == spec.Last.Phrase then offer = spec.Steps[phrase.Steps[1]] end end
	local startup = Sim.Weapons.Weapons.Unarmed.Moves[offer.Move].Timing.StartupSeconds
	assert(offer.Lead - startup >= 0.5, "he offers it for half a second before the hand rises")
end
do -- a light into the closed guard is only blocked
	local s = stage()
	s.Mind.HandFrom = math.huge
	assert(s.strike("Light") == "Blocked")
end
do -- a dodged fist leaves him open for longer than its own recovery
	local s = stage()
	Combat.setGuard(s.Self, false, s.Now)
	s.Mind.GuardAt = math.huge
	s.Self.HeavyMove = "Unarmed_RaisedElbow"
	assert(Combat.tryAttack(s.Self, "Heavy", s.Now))
	local dodged = false
	s.run(1.5, function()
		if s.Self.State == "Active" and not dodged then
			assert(Combat.tryDash(s.Foe, "Dash", s.Now, 1, 0, {}))
			dodged = true
			assert(Combat.resolveHit(s.Self, s.Foe, s.Now, { Facing = true, Region = "Torso" }, {}) == "Whiff")
		end
		if s.Stance == "Open" and not s.At then s.At, s.Left = s.Now, s.Self.StateEnd - s.Now end
	end)
	assert(s.At and math.abs(s.Left - spec.Open.Dodged) < 0.02, "the dodge opened him")
end
do -- out of turn he waits; while his partner is punished he brings only the long hand
	local s = stage()
	s.run(3)
	s.Turn = "Wait"
	Tactics.think(s.Mind, s.view())
	assert(s.Mind.Phrase == nil, "he waits his turn")
	s.Turn = "Cover"
	Tactics.think(s.Mind, s.view())
	assert(s.Mind.Phrase.Id == spec.Cover and table.find(s.Calls, "HeavyUnarmed_HangingPalm"), "the slow palm, and only that")
end

do -- a phrase begun in his own turn becomes the long hand too, if his partner is being punished when he gets there
	for _, id in { "Beads", "Knee", "Sunder", "Answer" } do
		local s = stage()
		s.run(0.4)
		for _, phrase in spec.Phrases do if phrase.Id == id then s.Mind.Phrase, s.Mind.Index, s.Mind.DropAt = phrase, 1, s.Now + 1 end end
		s.Turn = "Cover"
		Tactics.think(s.Mind, s.view())
		assert(s.Mind.Phrase.Id == spec.Cover and table.find(s.Calls, "HeavyUnarmed_HangingPalm"), id .. " came in under cover")
	end
end
do -- the time to answer counts from when a broken player can act again
	for _, state in { "GuardBroken", "StaminaBroken", "StanceBroken", "DeathblowVictim" } do
		local s = stage()
		s.run(3)
		s.Foe.State, s.Foe.StateStart, s.Foe.StateEnd = state, s.Now, s.Now + 1.4
		Tactics.think(s.Mind, s.view())
		assert(s.Ready and s.Ready >= s.Now + 1.4 - 1e-6, state .. ": he counts from now")
	end
end
do -- hurt by a heavy, he steps back before he starts anything of his own
	local s = stage()
	s.strike("Heavy")
	s.Mind.Slip, s.Mind.NextAt, s.Mind.Seen = true, s.Now, 1
	Tactics.think(s.Mind, s.view())
	assert(s.Mind.Phrase == nil and s.Mind.Slip, "he struck back instead of stepping back")
end
do -- winded, he warns of nothing
	local s = stage()
	s.run(3)
	s.Winded = true
	Tactics.think(s.Mind, s.view())
	assert(s.Ready == nil, "he warned of a blow he has no breath for")
end
do -- his knee carries him in: without the leap, one light and out again costs a player nothing, and he strikes from where he stands
	local lost = 0
	for seed = 1, 12 do
		lost += (100 - Sim.fight({ Source = SOURCE, New = true, Mob = "CorruptWanderingMonk", Seed = seed, Seconds = 60, Policy = Players.make("BackAwayAndPoke", Sim, seed) }).Health) / 12
	end
	assert(lost >= 15, string.format("one light and out again costs %.0f health", lost))
	local s = stage()
	assert(Tactics.pace(s.Mind, s.Self, false) == nil, "at rest he walks as any foe")
	Combat.setGuard(s.Self, false, s.Now)
	s.Self.Sprinting = true
	assert(Combat.tryAttack(s.Self, "RunningAttack", s.Now) and Tactics.pace(s.Mind, s.Self, false) == spec.Leap, "winding up the knee, he flies")
end
do -- breath enough to run but not to strike: the warned knee is dropped, never swapped for a jab nobody was shown
	local tried = 0
	for seed = 1, 12 do
		local walk, dropped = Players.make("CircleQuick", Sim, seed), nil
		local r = Sim.fight({ Source = SOURCE, New = true, Mob = "CorruptWanderingMonk", Seed = seed, Seconds = 25, Policy = function(f, player, now)
			local foe, pending = f.Entities[-1001], f.Agents[-1001].Pending
			if dropped and not pending then
				assert(foe.Model.Attributes.AsuraTelegraph == nil and not foe.Fighter.Sprinting, "the mark of a dropped blow stays up")
			end
			dropped = pending and pending.Run and pending.At - now < 1.5 * Sim.TICK
			if dropped then
				foe.Fighter.Stamina = 5.7
				tried += 1
			end
			return walk(f, player, now)
		end })
		assert(r.Astray == 0, "a winded running blow came out as something else: " .. r.Astray)
	end
	assert(tried > 0, "he never ran")
end
do -- after slipping back he covers up, and that step is not mistaken for the player's flight later on
	local s = stage()
	s.Mind.Slip = true
	Combat.setGuard(s.Self, false, s.Now)
	s.run(0.6)
	assert(table.find(s.Calls, "SlipBack") and s.Self.GuardHeld, "he stands open after slipping back")
	s.run(2)
	Tactics.think(s.Mind, s.view())
	Tactics.pursue(s.Mind, s.Self, s.Now)
	assert(s.Mind.Queued == spec.Chase, "he lets a real flight go")
end
do -- struck while his hand is open, the plate stops saying so
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil, s.Mind.Shown = s.Now, s.Now + 5, true
	s.run(0.05)
	assert(s.Stance == "Listening")
	Tactics.event(s.Mind, s.Self, "Hit", "Took", "Light", s.Now)
	assert(s.Stance == nil and not s.Self.Turning, "the hand still shows")
end
do -- a new player meets a Monk who knows nothing of the last one, and who gives them time to see him
	local s = stage()
	assert(s.strike("Heavy") == "Blocked")
	s.run(1)
	Tactics.pursue(s.Mind, s.Self, s.Now)
	Tactics.forget(s.Mind, s.Self, s.Now)
	assert(next(s.Mind.Habits) == nil and s.Mind.Queued == spec.Opener and not s.Mind.Slip and s.Mind.Seen == 0, "he remembers the last player")
end
-- A light from someone he is not fighting is turned, and he covers up again.
do
	local covered = nil
	Sim.fight({ Source = SOURCE, New = true, Count = 1, Seed = 1, Seconds = 8, Policy = function(f, player, now)
		local agent, foe = f.Agents[-1001], f.Entities[-1001]
		if not covered and agent.Mode == "Combat" and foe.Fighter.State == "Blocking" then
			f.Entities[2] = f.Body(2, "Jian", 3, 0)
			agent.Mind.Phrase, agent.Mind.NextAt = nil, now + 1 -- nothing of his own to do meanwhile
			f.TacticsEvent({ Kind = "DeflectSpark", Source = -1001, Target = 2 })
			assert(not foe.Fighter.GuardHeld, "his hand came down to turn it")
			covered = now
		elseif covered and now > covered + 0.2 and now < covered + 0.3 then
			assert(foe.Fighter.GuardHeld, "he stands open after turning a second player's blow")
		end
	end })
	assert(covered, "never tried")
end

-- What the model shows is true: no warning of a blow stands over a staggered Monk, and a hand is out for as long as it takes to
-- read it before it turns anything.
do
	local ghosts, turned = 0, 0
	for _, name in { "Mixed", "Newcomer", "HeavyThreeLights", "OnlyDeflect" } do
		for seed = 1, FIGHTS do
			local was = nil
			local policy = Players.make(name, Sim, seed)
			local r = fight(name, true, 1, seed, { Policy = function(f, player, now)
				local foe = f.Entities[-1001]
				if foe.Fighter.State == "Hitstun" and foe.Model.Attributes.AsuraTelegraph then ghosts += 1 end
				if foe.Fighter.Turning and not was then turned += 1 end
				was = foe.Fighter.Turning
				policy(f, player, now)
			end })
			assert(r.Shown >= spec.Hand.Show - 2 * Sim.TICK, string.format("%s %d: his hand turns blows %.2f s after it shows", name, seed, r.Shown))
		end
	end
	assert(ghosts == 0 and turned > 20, "a warning stood over a staggered Monk for " .. ghosts .. " ticks; hands " .. turned)
end

-- Someone who runs circles round him, never looking, is struck at all the same.
-- KNOWN GAP (60 fights, 24 Dec): the slow circler still wins for 2 health in 17 s (reading him: 0 in 6), because every blow he
-- throws is narrow and a runner at his side outpaces his turn. It needs a sweeping blow, with its own clip.
for _, name in Players.Circlers do
	for seed = 1, 6 do assert(fight(name, true, 1, seed).Swings >= 3, name .. ": he lets a runner circle him") end
end

-- While the player punishes one of a pair, the other starts nothing until three blows in a row have landed.
do
	local began = 0
	for _, name in { "Mixed", "OnlyDeflect", "Newcomer" } do
		for seed = 1, FIGHTS do
			local phrase, struck = {}, {}
			local policy = Players.make(name, Sim, seed)
			fight(name, true, 2, seed, { Policy = function(f, player, now)
				for _, pair in { { -1001, -1002 }, { -1002, -1001 } } do
					local mine, other = f.Agents[pair[1]].Mind, f.Entities[pair[2]].Fighter
					if mine.Phrase and mine.Phrase ~= phrase[pair[1]] and struck[pair[2]] and other.State == "Hitstun" and mine.Phrase.Id ~= spec.Answer then
						began += 1
						assert(f.Agents[pair[2]].Mind.Struck >= 3, "he stepped in after " .. f.Agents[pair[2]].Mind.Struck)
					end
				end
				for id, agent in f.Agents do
					phrase[id] = agent.Mind.Phrase
					struck[id] = f.Entities[id].Fighter.State == "Hitstun"
				end
				policy(f, player, now)
			end })
		end
	end
	print("stepped in for his partner " .. began .. " times")
end

-- Two of them never land together: their blows are far enough apart to answer both.
local function closest(new)
	local nearest = math.huge
	for _, name in { "Mixed", "OnlyDeflect", "Newcomer" } do
		for seed = 1, FIGHTS do
			local strikes = fight(name, new, 2, seed).Strikes
			for index = 2, #strikes do
				if strikes[index][1] ~= strikes[index - 1][1] then
					local gap = strikes[index][2] - strikes[index - 1][2]
					nearest = math.min(nearest, gap)
				end
			end
		end
	end
	return nearest
end
local nearest = closest(true)
print(string.format("nearest two blows of a pair: %.2f s", nearest))
assert(nearest >= 0.35, "a pair's blows come too close together")
-- The creator's trial (FoeTrial): what may be typed, and that nothing of it exists outside Studio.
local luau = require("@lune/luau")
local function trial(isStudio)
	local touched = 0
	local signal = { Connect = function() touched += 1 end }
	local services = {
		RunService = { IsStudio = function() return isStudio end },
		Players = { PlayerAdded = signal, GetPlayers = function() return {} end },
		Workspace = { GetAttributeChangedSignal = function() return signal end },
		TextChatService = { ChatVersion = "Legacy" }, Debris = {},
		ReplicatedStorage = { AsurasPath = { Shared = { CombatSettings = "Settings" } } },
	}
	return luau.load(fs.readFile("src/server/Services/FoeTrial.luau"), { debugName = "FoeTrial", environment = {
		game = { GetService = function(_, name) return services[name] end }, script = { Parent = { AIService = "AI", CharacterService = "Characters", WorldService = "World" } },
		require = function(module) assert(module, "FoeTrial asks for a module that is not beside it"); return if module == "Settings" then Settings else { Subscribe = function() touched += 1 end } end, Enum = { ChatVersion = { TextChatService = "New" } },
	} })(), function() return touched end
end
local live, touchedLive = trial(false)
live.Start()
assert(touchedLive() == 0, "the trial listens to nothing outside Studio")
local studio, touchedStudio = trial(true)
studio.Start()
assert(touchedStudio() == 4, "in Studio it listens for the command, for the film's attribute, for a new body and for a fall")
assert(studio.choice("/monk") == "one" and studio.choice("/Monk TWO ") == "two" and studio.choice("/monk flow") == "flow" and studio.choice("/monk old") == nil
	and studio.choice("/monk new") == nil and studio.choice("monk") == nil, "what may be typed")
assert(studio.window("/monk window 0.15") == 0.15 and studio.window("/Monk Window 0.2 ") == 0.2 and studio.window("/monk window") == Settings.Posture.DeflectWindow
	and studio.window("/monk window 3") == nil and studio.window("/monk window 0.1.5") == nil and studio.window("/monk two") == nil
	and studio.choice("/monk window") == nil, "which deflect windows may be asked for")
do -- a sitting: what is typed, the fighter, his name and the marker's window go together
	local Roblox = require("@lune/roblox")
	local heard, reborn, raised, attributes, gone = nil, nil, {}, {}, 0
	local quiet = { Connect = function() end }
	local shown, flask, happened, lasts = nil, 0, nil, nil
	local playerGui = { FindFirstChild = function() return if shown then { Destroy = function() shown = nil end } else nil end }
	local player = { UserId = 7, FindFirstChildOfClass = function() return playerGui end, Character = "Body", Chatted = { Connect = function(_, f) heard = f end }, CharacterAdded = { Connect = function(_, f) reborn = f end } }
	local fighter = {}
	local services = {
		RunService = { IsStudio = function() return true end },
		Players = { PlayerAdded = quiet, GetPlayers = function() return { player } end },
		Workspace = { GetAttributeChangedSignal = function() return quiet end, SetAttribute = function(_, k, v) attributes[k] = v end, Raycast = function() return nil end },
		TextChatService = { ChatVersion = "Legacy" }, Debris = { AddItem = function(_, _, seconds) assert(seconds <= 15); lasts = seconds end },
		ReplicatedStorage = { AsurasPath = { Shared = { CombatSettings = "Settings" } } },
	}
	local modules = {
		Settings = Settings,
		AI = { SpawnTrial = function(_, _, name) table.insert(raised, { Name = name, Scale = fighter.DeflectScale, Marker = attributes.AsuraTrialWindow }); return #raised end },
		Characters = { GetEntityByModel = function() return 1 end, GetEntity = function() return { Fighter = fighter, Root = { Position = Roblox.Vector3.new(), CFrame = Roblox.CFrame.new() } } end,
			DespawnEnemy = function() gone += 1 end, RestoreFighter = function() end, SetFlow = function(_, on) fighter.Flow = on end, Subscribe = function(f) happened = f end },
		World = { RefillElixirs = function(id) assert(id == 7); flask += 1 end },
	}
	luau.load(fs.readFile("src/server/Services/FoeTrial.luau"), { debugName = "FoeTrial", environment = {
		game = { GetService = function(_, name) return services[name] end }, script = { Parent = { AIService = "AI", CharacterService = "Characters", WorldService = "World" } },
		require = function(module) return modules[module] end, Enum = { ChatVersion = { TextChatService = "New" }, Font = {} },
		Instance = { new = function(kind) return if kind == "TextLabel" then setmetatable({}, { __newindex = function(_, k, v) if k == "Text" then shown = v end end }) else {} end },
		Vector2 = Roblox.Vector2, UDim2 = Roblox.UDim2, Color3 = Roblox.Color3,
		Vector3 = { new = Roblox.Vector3.new, yAxis = Roblox.Vector3.new(0, 1, 0) }, CFrame = Roblox.CFrame, RaycastParams = { new = function() return {} end },
	} })().Start()
	local function say(text) heard(text); return raised[#raised] end
	local first = say("/monk")
	assert(first.Name == "Monk" and first.Scale == nil and first.Marker == nil, "the game's own window has no trial in it")
	local wide = say("/monk window 0.15")
	assert(wide.Name == "Monk 0.15 s" and math.abs(wide.Scale - 1.5) < 1e-9 and wide.Marker == 0.15, "a tried window is on his name, on the fighter and on the marker")
	assert(gone == 1, "the last one goes")
	assert(flask == 2, "each fight starts with a full flask")
	happened({ Kind = "Hit", Target = #raised }); happened({ Kind = "KO", Target = 99 })
	assert(shown == nil, "nothing is said while he stands")
	happened({ Kind = "KO", Target = #raised })
	assert(shown == "Type /monk to fight again" and lasts, "when he falls, a line says how to fight again, and goes by itself")
	say("/monk two")
	assert(shown == nil, "and it goes with the next fight")
	happened({ Kind = "KO", Target = #raised })
	assert(shown == nil, "with one of two down the fight goes on")
	happened({ Kind = "KO", Target = #raised - 1 })
	assert(shown ~= nil, "with both down it is over")
	say("/monk")
	gone, flask = 1, 2
	say("/monk window 0.15")
	local seen = {}
	for _ = 1, 3 do table.insert(seen, say("/monk blind")) end
	assert(seen[1].Name == "Monk A" and seen[2].Name == "Monk B" and seen[3].Name == "Monk A", "a hidden sitting names no number")
	happened({ Kind = "KO", Target = #raised })
	assert(shown == "Type /monk blind for the other one, /monk reveal to see which was which", "the line never gives a hidden window away")
	assert(say("/monk").Name == "Monk A", "and nor does his name, whatever is typed")
	assert(seen[1].Scale == seen[3].Scale and seen[1].Scale ~= seen[2].Scale and (seen[1].Scale or seen[2].Scale) == 0.15 / Settings.Posture.DeflectWindow, "A and B keep their windows, one the game's own and one 0.15 s")
	say("/monk reveal")
	assert(say("/monk flow").Name == "Monk, flow 0.15 s" or raised[#raised].Name == "Monk, flow", "the rhythm's trial is named")
	assert(fighter.Flow == true, "/monk flow gives the player the rhythm")
	say("/monk")
	assert(fighter.Flow == false, "and the next fight takes it back")
	seen[1] = say("/monk blind")
	if seen[1].Name == "Monk B" then seen[1] = say("/monk blind") end
	assert(say("/monk reveal").Name == string.format("Monk A %.2f s", if seen[1].Scale then 0.15 else Settings.Posture.DeflectWindow), "and says which was which when asked")
	say("/monk blind")
	assert(say("/monk window 0.15").Name == "Monk 0.15 s" and say("/monk").Name == "Monk 0.15 s", "a window asked for by hand ends the hidden sitting")
	local before = gone
	reborn()
	assert(shown ~= nil, "a player who fell is told too")
	assert(gone == before + 1 and attributes.AsuraTrialWindow == nil, "a death ends the round and the marker is the game's own again")
end
-- The window asked for is the window there is, against ordinary blows; red ones keep the game's own, and without the trial nothing changes.
local function turns(scale, early, perilous)
	local f = Combat.new(1, "Jian", 0)
	f.DeflectScale = scale
	assert(Combat.tryDeflect(f, 10, 10))
	return if perilous then Combat.isPerilousDeflectTimed(f, 10 + early) else Combat.isDeflectTimed(f, 10 + early)
end
for _, perilous in { false, true } do
	assert(turns(nil, 0.1, perilous) and not turns(nil, 0.12, perilous), "the game's own window is 0.10 s")
end
assert(turns(1.5, 0.15, false) and not turns(1.5, 0.17, false), "a 0.15 s trial turns a blow pressed 0.15 s early and no earlier")
assert(turns(1.5, 0.1, true) and not turns(1.5, 0.12, true), "and a red one no earlier than today")
-- A wider window makes the second press wait longer, so blind taps gain little: 0.40 s today, 0.50 s at 0.15, 0.65 s at 0.20.
for _, case in { { nil, 0.40 }, { 1.5, 0.50 }, { 2, 0.65 }, { 0.5, 0.40 } } do
	local function chain(gap)
		local f = Combat.new(1, "Jian", 0)
		f.DeflectScale = case[1]
		assert(Combat.tryDeflect(f, 10, 10))
		f.State = "Idle"
		assert(Combat.tryDeflect(f, 10 + gap, 10 + gap))
		return f.DeflectChain
	end
	assert(chain(case[2] - 0.01) == 1 and chain(case[2] + 0.01) == 0, string.format("a second press is weakened within %.2f s", case[2]))
end
for _, path in { "server/CharacterService", "server/Services/AIService", "server/Bootstrap.server", "simulation/LocalPrediction" } do
	assert(not string.find(fs.readFile("src/" .. path .. ".luau"), "DeflectScale", 1, true), path .. " leaves the trial window alone")
end
local spawn = string.match(SOURCE, "function AIService.SpawnTrial.-\nend")
assert(spawn and string.find(spawn, "IsStudio() or not mob then return nil end", 1, true), "SpawnTrial refuses outside Studio")
print("foe tactics ok")
