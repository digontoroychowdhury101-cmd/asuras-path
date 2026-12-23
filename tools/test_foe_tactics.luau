--!nonstrict
-- The Oath-Bound Monk by his Tactics list (FoeTactics) against the Monk before it, offline (tools/foe_sim.luau).
-- Each rule is a function of `new`: it must hold for the new Monk, and the ones marked OLD FAILS must not hold for the old.
local fs = require("@lune/fs")
local Vector3 = require("@lune/roblox").Vector3
local Sim = require("./foe_sim")
local Players = require("./foe_players")
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local Combat, Settings, World, Tactics = Sim.Combat, Sim.Settings, Sim.World, Sim.Tactics
local FIGHTS = 16
local spec = World.Mobs.CorruptWanderingMonk.Tactics

local function fight(name, new, count, seed, more)
	local opts = { Source = SOURCE, New = new, Count = count, Seed = seed, Seconds = 60, Policy = Players.make(name, Sim, seed) }
	for key, value in more or {} do opts[key] = value end
	return Sim.fight(opts)
end

-- The switch ships off, and off means the old Monk: no mind, no new move, no stance on the model.
assert(Settings.FoeTactics.Enabled == false, "the switch ships off")
fight("Mixed", false, 1, 1, { OnEvent = function(f)
	assert(f.Agents[-1001].Mind == nil and f.Entities[-1001].Model.Attributes.AsuraFoeStance == nil, "switch off: the old Monk")
end })
assert(fight("Mixed", false, 2, 3).Moves.Unarmed_RaisedElbow == nil, "switch off: no new move")
-- A foe without a Tactics list fights as before with the switch on.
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
		assert(phrases[list.Answer] and phrases[list.Chase] and phrases[list.Cover], id .. " names a phrase it lacks")
	end
end

-- What each player pays, over the same seeds.
local function tally(name, new, count)
	local won, lost, unwarned, rear, soonest, moves = 0, 0, 0, 0, math.huge, {}
	for seed = 1, FIGHTS do
		local r = fight(name, new, count, seed)
		for id, n in r.Moves do moves[id] = (moves[id] or 0) + n end
		won += if r.Won then 1 else 0
		lost += 100 - r.Health
		unwarned += r.Unwarned
		rear += r.Rear
		for _, tell in r.Warnings do soonest = math.min(soonest, tell.Impact - tell.At) end
	end
	return { Won = won / FIGHTS, Lost = lost / FIGHTS, Unwarned = unwarned, Rear = rear, Soonest = soonest, Moves = moves }
end
local results = { [true] = {}, [false] = {} }
for _, new in { true, false } do
	for count = 1, 2 do
		for _, list in { Players.Lazy, Players.Readers } do
			for _, name in list do results[new][name .. count] = tally(name, new, count) end
		end
	end
end

-- OLD FAILS. No lazy tactic comes near a player who reads and mixes answers.
local function lazyLoses(new)
	for count = 1, 2 do
		local mixed = results[new]["Mixed" .. count]
		if mixed.Won < 0.95 then return false, "Mixed" .. count end
		for _, name in Players.Lazy do
			local r = results[new][name .. count]
			-- Known weak spot: back turned, looking round only for a slow heavy. He may not strike an unseen back, so it can win; it must cost.
			local weak = name == "BackTurnedSlowHeavy"
			if (r.Won > 0.85 and not weak) or r.Lost < mixed.Lost + (if weak then 15 else 30) then return false, name .. count end
		end
	end
	return true
end
local ok, which = lazyLoses(true)
assert(ok, "a lazy tactic does too well: " .. tostring(which))
assert(not lazyLoses(false), "the old Monk loses to a lazy tactic")

-- He uses his whole list.
for _, id in { "Unarmed_L1", "Unarmed_RaisedElbow", "Unarmed_HangingPalm", "Unarmed_Running" } do
	assert((results[true].Newcomer1.Moves[id] or 0) > 0, "he never throws " .. id)
end

-- OLD FAILS. The same holds whatever the player carries (the heavy weapons once broke his posture before the hand opened).
local function everyWeapon(new)
	for weapon in Sim.Weapons.Weapons do
		local paid = {}
		for _, name in { "Mixed", "LightsOnly", "SprintLights", "HeaviesOnly", "SlowHeavies", "HeavyFeintLoop", "DodgeAndPoke", "BackAwayAndPoke", "TapGuardAndLight" } do
			local lost, won = 0, 0
			for seed = 1, 6 do
				local r = fight(name, new, 1, seed, { Weapon = weapon })
				lost += (100 - r.Health) / 6
				won += if r.Won then 1 else 0
			end
			if name ~= "Mixed" and won > 0 and lost < paid.Mixed + 5 then return false, string.format("%s %s %.0f against %.0f", weapon, name, lost, paid.Mixed) end
			paid[name] = lost
		end
	end
	return true
end
local held, weak = everyWeapon(true)
assert(held, "a lazy tactic does too well: " .. tostring(weak))
assert(not everyWeapon(false), "the old Monk loses to a lazy tactic with some weapon")

-- He catches a player who walks away, guard down, as fast as the old one did.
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

-- A blow warned to one player is never thrown at the next: losing the target drops everything he had begun.
do
	local dropped = false
	Sim.fight({ Source = SOURCE, New = true, Count = 1, Seed = 1, Seconds = 20, Policy = function(f, player)
		local agent, foe = f.Agents[-1001], f.Entities[-1001]
		f.Characters.Face(1, foe.Root.Position)
		if player.Gone then
			dropped = dropped or (agent.Pending == nil and agent.Mind.Phrase == nil and foe.Model.Attributes.AsuraTelegraph == nil)
			player.Gone, player.Respawning = false, nil
		elseif agent.Pending and not dropped then
			player.Gone, player.Respawning = true, true
		end
	end })
	assert(dropped, "the warned blow outlived its target")
end

-- OLD FAILS. Someone who only half reads him has a fair fight, not a wall.
assert(results[true].Newcomer1.Won >= 0.35 and results[true].Newcomer1.Won > results[false].Newcomer1.Won, "a newcomer has a chance")

-- OLD FAILS. No blow without its own warning, none from behind that was not announced in front, and never less warning than the reaction floor.
local function fair(new)
	for name, r in results[new] do
		if r.Unwarned > 0 or r.Rear > 0 or r.Soonest < 0.3 then return false, string.format("%s unwarned %d rear %d soonest %.2f", name, r.Unwarned, r.Rear, r.Soonest) end
	end
	return true
end
local clean, why = fair(true)
assert(clean, why)
assert(not fair(false), "the old Monk strikes unwarned")

-- OLD FAILS. He does not react to a button: the same fight with and without a heavy pressed at `at` is the same foe until
-- Notice has passed. (The old one raises his guard on the tick the swing starts.)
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
assert(readsButtons(true) == 0, "the new Monk answered a press inside his notice time")
assert(readsButtons(false) > 0, "the old Monk answers the press itself")

-- The openings, one answer at a time, on real fighters with a stub body.
local function stage()
	local self, foe, calls, mind = Combat.new(-1, "Unarmed", 0), Combat.new(1, "Jian", 0), {}, nil
	Combat.applyStats(self, World.Mobs.CorruptWanderingMonk.Stats, true)
	local s = { Self = self, Foe = foe, Now = 10, Calls = calls, Stance = nil }
	local function note(name) return function() table.insert(calls, name) end end
	mind = Tactics.new(spec, {
		Attack = function(step) table.insert(calls, step.Action .. (step.Move or "")) end, CanPay = function() return true end, Cancel = note("Cancel"),
		Guard = function(up) Combat.setGuard(self, up, s.Now) end, Hand = function(open) self.Turning = open end, Stance = function(name) s.Stance = name end,
		SlipBack = note("SlipBack"), Approach = note("Approach"), Hover = note("Hover"), Hold = note("Hold"),
	}, 0, function() return 0.1 end, s.Now)
	s.Mind = mind
	function s.view() return { Now = s.Now, Dt = Sim.TICK, Self = self, Foe = foe, Gap = 5, Reach = 4, Away = 0, InView = true, Turn = s.Turn or "Open", Pending = false } end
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

do -- a heavy breaks the guard, open hand or not
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil = s.Now, s.Now + 5
	s.run(0.05)
	assert(s.Stance == "Listening" and s.Self.Turning, "the hand shows")
	assert(s.strike("Heavy") == "Blocked")
	opened(s, spec.Open.Broken)
end
do -- a light into the open hand is turned, and he answers with the short hand
	local s = stage()
	s.Mind.HandFrom, s.Mind.HandUntil = s.Now, s.Now + 5
	s.run(0.05)
	assert(s.strike("Light") == "Deflected" and Combat.recoiling(s.Foe, s.Now))
	assert(s.Mind.Phrase.Id == "Answer")
	s.run(0.1)
	assert(table.find(s.Calls, "HeavyUnarmed_RaisedElbow"), "he answers")
end
do -- a light into the closed guard is only blocked
	local s = stage()
	s.Mind.HandFrom = math.huge
	assert(s.strike("Light") == "Blocked")
end
do -- once broken, he reaches for the next heavy: a real one is turned, a feint leaves him open
	local s = stage()
	s.Mind.HandFrom, s.Mind.Lesson = math.huge, "Wise"
	s.Mind.Random = function() return 0.5 end
	assert(s.strike("Heavy") == "Deflected", "the second heavy is turned")
	s = stage()
	s.Mind.HandFrom, s.Mind.Lesson = math.huge, "Wise"
	s.Mind.Random = function() return 0.5 end
	assert(Combat.tryAttack(s.Foe, "Heavy", s.Now))
	s.run(0.1)
	assert(s.Stance == "Guard", "nothing before his notice time")
	assert(Combat.tryFeint(s.Foe, s.Now, {}), "feinted")
	local reached = false
	for _ = 1, 60 do
		if s.Stance == "Open" then break end
		s.run(Sim.TICK)
		reached = reached or s.Stance == "Reach"
	end
	assert(reached, "he reached for a blow that never came")
	opened(s, spec.Open.Baited)
	assert(s.Mind.Lesson == "Fooled", "and he learns")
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
		TextChatService = { ChatVersion = "Legacy" },
	}
	return luau.load(fs.readFile("src/server/Services/FoeTrial.luau"), { debugName = "FoeTrial", environment = {
		game = { GetService = function(_, name) return services[name] end }, script = { Parent = { AIService = "AI", Parent = { CharacterService = "Characters" } } },
		require = function() return {} end, Enum = { ChatVersion = { TextChatService = "New" } },
	} })(), function() return touched end
end
local live, touchedLive = trial(false)
live.Start()
assert(touchedLive() == 0, "the trial listens to nothing outside Studio")
local studio, touchedStudio = trial(true)
studio.Start()
assert(touchedStudio() == 2, "in Studio it listens for the command and for the film's attribute")
assert(studio.choice("/monk old", "new") == "old" and studio.choice("/Monk TWO ", "old") == "two" and studio.choice("/monk", "old") == "new"
	and studio.choice("/monk", "two") == "old" and studio.choice("/monk three", "old") == nil and studio.choice("monk old", "new") == nil, "what may be typed")
local spawn = string.match(SOURCE, "function AIService.SpawnTrial.-\nend")
assert(spawn and string.find(spawn, "IsStudio() or not mob then return nil end", 1, true), "SpawnTrial refuses outside Studio")
print("foe tactics ok")
