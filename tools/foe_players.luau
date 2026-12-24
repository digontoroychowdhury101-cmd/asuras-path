--!nonstrict
-- Test helper (not a test): scripted players for tools/foe_sim.luau. The lazy ones repeat a single tactic without
-- reading the foe. The readers see a warning only after a human reaction time, press with a human timing error and
-- sometimes misread. No player here knows anything a real player could not see on screen.
local Vector3 = require("@lune/roblox").Vector3
local Players = {}

local function nearest(fight, player)
	local best, gap = nil, math.huge
	for id, e in fight.Entities do
		if id < 0 and e.Fighter.State ~= "KO" then
			local d = (e.Root.Position - player.Root.Position).Magnitude
			if d < gap then best, gap = e, d end
		end
	end
	return best, gap
end

local function line(from, to)
	local x, z = to.Root.Position.X - from.Root.Position.X, to.Root.Position.Z - from.Root.Position.Z
	local m = math.max(math.sqrt(x * x + z * z), 1e-6)
	return x / m, z / m
end

local function press(fight, player, action, x, z)
	fight.Characters.PushIntent(player.Id, action, nil, x, z)
end

-- Walks in to `distance`; never retreats (a scripted player backing off without error would outrange every fist).
local function stand(fight, player, foe, gap, distance)
	local x, z = line(player, foe)
	if gap > distance + 0.4 then
		local at = foe.Root.Position
		fight.Characters.MoveTo(player.Id, at + (player.Root.Position - at).Unit * distance)
	else
		fight.Characters.StopMoving(player.Id)
	end
	return x, z
end

local function finish(fight, player, foe, gap, x, z)
	if foe.Fighter.State ~= "StanceBroken" then return false end
	stand(fight, player, foe, gap, 3.5)
	if gap <= 5 then press(fight, player, "Heavy", x, z) end
	return true
end

-- Every `every` seconds, give or take a tenth: no hand is a metronome, and a perfect beat would only measure its own phase.
local function beat(state, key, now, every)
	if now < (state[key] or 0) then return false end
	state.Rng = state.Rng or Players.Sim.rng(state.Seed or 1)
	state[key] = now + every * (0.9 + 0.2 * state.Rng:NextNumber())
	return true
end

-- Wraps a lazy tactic: faces the nearest foe and stands `distance` from it.
local function lazy(distance, act)
	return function(state)
		return function(fight, player, now)
			local foe, gap = nearest(fight, player)
			if not foe then return end
			fight.Characters.Face(player.Id, foe.Root.Position)
			local x, z = stand(fight, player, foe, gap, distance)
			if finish(fight, player, foe, gap, x, z) then return end
			act(state, fight, player, foe, gap, x, z, now)
		end
	end
end

-- Lazy tactics ---------------------------------------------------------------------------------

Players.LightsOnly = lazy(5, function(state, fight, player, _, gap, x, z, now)
	if gap < 8 and beat(state, "Tap", now, 0.13) then press(fight, player, "Light", x, z) end
end)

Players.HeaviesOnly = lazy(5, function(state, fight, player, _, gap, x, z, now)
	if gap < 8 and beat(state, "Tap", now, 0.13) then press(fight, player, "Heavy", x, z) end
end)

-- Hold Guard, let go for one light after every block, hold again.
Players.GuardAndPoke = lazy(5, function(state, fight, player, _, _, x, z)
	local f = player.Fighter
	if f.State == "Blockstun" then state.Poke = true end
	if state.Poke and f.State == "Blocking" then
		fight.Characters.SetGuard(player.Id, false)
		press(fight, player, "Light", x, z)
		state.Poke = false
	elseif f.State == "Idle" then
		fight.Characters.SetGuard(player.Id, true)
	end
end)

-- Dash sideways on a beat with lights between; never looks at the attack.
Players.DodgeAndPoke = lazy(5, function(state, fight, player, _, gap, x, z, now)
	if gap < 9 and beat(state, "Dash", now, 1.1) then
		press(fight, player, "Dash", -z, x)
	elseif gap < 7.4 and beat(state, "Tap", now, 0.3) then
		press(fight, player, "Light", x, z)
	end
end)

-- Stay at the end of the sword: step in, one light, back off.
Players.BackAwayAndPoke = function(state)
	return function(fight, player, now)
		local foe, gap = nearest(fight, player)
		if not foe then return end
		fight.Characters.Face(player.Id, foe.Root.Position)
		if now < (state.Away or 0) then
			fight.Characters.MoveTo(player.Id, player.Root.Position + (player.Root.Position - foe.Root.Position).Unit * 6)
			return
		end
		local x, z = stand(fight, player, foe, gap, 7)
		if finish(fight, player, foe, gap, x, z) then return end
		if gap <= 7.6 and player.Fighter.State == "Idle" then
			press(fight, player, "Light", x, z)
			state.Away = now + 0.9
		end
	end
end

-- Tap Guard on a beat and throw a light between taps.
Players.TapGuardAndLight = lazy(5, function(state, fight, player, _, gap, x, z, now)
	state.Beat = state.Beat or 0.4 + 0.25 * fight.Rng:NextNumber() -- each fight its own rhythm
	if beat(state, "Guard", now, state.Beat) then
		press(fight, player, "Deflect", x, z)
		state.Next = now + 0.2
	elseif gap < 8 and state.Next and now >= state.Next then
		press(fight, player, "Light", x, z)
		state.Next = nil
	end
end)

-- Heavy, then a feint with lights behind it, over and over; never looks at an attack.
Players.HeavyFeintLoop = lazy(5, function(state, fight, player, _, gap, x, z, now)
	local f = player.Fighter
	if state.Turn == nil then state.Turn = fight.Rng:NextNumber() < 0.5 end
	if state.FeintAt and now >= state.FeintAt then
		fight.Sim.Combat.tryFeint(f, now, {})
		state.FeintAt, state.LightsFrom, state.LightsTo = nil, now + 0.2, now + 0.9
	elseif state.LightsTo and now < state.LightsTo then
		if now >= state.LightsFrom and beat(state, "Tap", now, 0.13) then press(fight, player, "Light", x, z) end
	elseif gap < 8 and f.State == "Idle" and not state.FeintAt then
		press(fight, player, "Heavy", x, z)
		state.Turn = not state.Turn
		if not state.Turn then state.FeintAt = now + 0.1 end
	end
end)

-- Hold Sprint and mash Light, so every blow is the running attack.
Players.SprintLights = lazy(5, function(state, fight, player, _, gap, x, z, now)
	fight.Characters.SetSprint(player.Id, true)
	if gap < 9 and beat(state, "Tap", now, 0.13) then press(fight, player, "Light", x, z) end
end)

-- Keep the back turned, and look round only to swing.
local function backTurned(action, every)
	return function(state)
		return function(fight, player, now)
			local foe, gap = nearest(fight, player)
			if not foe then return end
			local f = player.Fighter
			local x, z = stand(fight, player, foe, gap, 5)
			state.Next = state.Next or now
			if f.State ~= "Idle" or now >= state.Next - 0.12 then
				fight.Characters.Face(player.Id, foe.Root.Position)
			else
				fight.Characters.Face(player.Id, player.Root.Position * 2 - foe.Root.Position)
			end
			if finish(fight, player, foe, gap, x, z) then return end
			if gap < 8 and now >= state.Next then
				press(fight, player, action, x, z)
				state.Next = now + every * (0.9 + 0.2 * fight.Rng:NextNumber())
			end
		end
	end
end
Players.BackTurnedLights = backTurned("Light", 0.3)
Players.BackTurnedHeavies = backTurned("Heavy", 1.2)
Players.BackTurnedSlowHeavy = backTurned("Heavy", 2.6)

-- Face him and swing one heavy after another on a slow beat.
Players.SlowHeavies = lazy(5, function(state, fight, player, _, gap, x, z, now)
	if gap < 8 and beat(state, "Tap", now, 2.6) then press(fight, player, "Heavy", x, z) end
end)

-- One heavy and `lights` lights, over and over, as fast as they come; never looks at him.
local function heavyLights(lights)
	return lazy(5, function(state, fight, player, _, gap, x, z, now)
		if gap >= 8 or not beat(state, "Tap", now, 0.13) then return end
		state.N = (state.N or math.floor(fight.Rng:NextNumber() * (lights + 1))) + 1
		press(fight, player, if state.N % (lights + 1) == 0 then "Heavy" else "Light", x, z)
	end)
end
Players.HeavyOneLight, Players.HeavyTwoLights, Players.HeavyThreeLights = heavyLights(1), heavyLights(2), heavyLights(3)

-- Runs round him without locking on, so the body faces the way it runs; turns to him only to swing.
local function circler(every)
	return function(state)
		return function(fight, player, now)
			local foe, gap = nearest(fight, player)
			if not foe then return end
			local x, z = line(player, foe)
			if finish(fight, player, foe, gap, x, z) then fight.Characters.Face(player.Id, foe.Root.Position) return end
			local at = player.Root.Position
			local swinging = player.Fighter.State ~= "Idle"
						local along = Vector3.new(-z, 0, x) * 4 + Vector3.new(x, 0, z) * math.clamp(gap - 5.5, -3, 3)
			if swinging then fight.Characters.Face(player.Id, foe.Root.Position) else fight.Characters.Face(player.Id, at + along) end
			fight.Characters.MoveTo(player.Id, at + along)
			if gap < 7.4 and not swinging and beat(state, "Tap", now, every) then
				fight.Characters.Face(player.Id, foe.Root.Position)
				press(fight, player, "Light", x, z)
			end
		end
	end
end
Players.CircleQuick, Players.CircleSlow = circler(0.6), circler(0.8)

-- One button on a beat, never looking. `stray`: how far the hand wanders from that beat, as a share of it.
Players.Blind = {}
for _, b in { { "Light", 0.4, 0.1 }, { "Light", 0.7, 0.1 }, { "Light", 1.2, 0.1 }, { "Light", 2.0, 0.1 }, { "Light", 1.0, 0.6 },
	{ "Heavy", 1.6, 0.1 }, { "Heavy", 2.0, 0.1 }, { "Heavy", 2.6, 0.1 }, { "Heavy", 2.6, 0.25 }, { "Heavy", 3.4, 0.1 }, { "Heavy", 4.5, 0.1 }, { "Heavy", 6.0, 0.1 }, { "Heavy", 8.0, 0.1 }, { "Heavy", 3.0, 0.5 } } do
	local action, every, stray = b[1], b[2], b[3]
	local name = string.format("%s every %.1f s, give or take %.0f%%", action, every, stray * 100)
	table.insert(Players.Blind, name)
	Players[name] = lazy(5, function(state, fight, player, _, gap, x, z, now)
		if gap >= 8 or now < (state.Next or 0) then return end
		state.Hand = state.Hand or Players.Sim.rng(state.Seed or 1)
		state.Next = now + every * (1 - stray + 2 * stray * state.Hand:NextNumber())
		press(fight, player, action, x, z)
	end)
end

Players.Circlers = { "CircleQuick", "CircleSlow" }
Players.Lazy = { "HeavyOneLight", "HeavyTwoLights", "HeavyThreeLights", "SprintLights", "BackTurnedLights", "BackTurnedHeavies", "BackTurnedSlowHeavy", "SlowHeavies", "HeavyFeintLoop", "LightsOnly", "HeaviesOnly", "GuardAndPoke", "DodgeAndPoke", "BackAwayAndPoke", "TapGuardAndLight" }

-- Readers --------------------------------------------------------------------------------------

-- skill: { Reaction, ReactionSd, Timing, Misread, Answers = { [move id or "Any"]: answer }, ProbeEvery, UseHeavy, Greed }
-- Answers: "Deflect", "Dodge", "Guard", "Heavy" (strike first).
function Players.Reader(state, skill, sim)
	state.Seen = {}
	return function(fight, player, now)
		local foe, gap = nearest(fight, player)
		if not foe then return end
		local f, rng = player.Fighter, fight.Rng
		for id, tell in fight.Warned do -- see each new warning after a reaction
			if state.Seen[id] ~= tell then
				state.Seen[id] = tell
				local answer = skill.Answers[tell.Move] or skill.Answers.Any
				if rng:NextNumber() < skill.Misread then answer = if rng:NextNumber() < 0.5 then "Guard" else "None" end
				local seen = tell.At + math.max(0.16, sim.gauss(rng, skill.Reaction, skill.ReactionSd))
				local at = if answer == "Heavy" or answer == "Guard" then seen else tell.Impact - 0.05 + sim.gauss(rng, 0, skill.Timing)
				state.Plan = { Foe = id, Answer = answer, At = math.max(at, seen), Impact = tell.Impact, Seen = seen, Side = if rng:NextNumber() < 0.5 then 1 else -1 }
			end
		end
		local target, plan = foe, state.Plan
		if plan then
			local source = fight.Entities[plan.Foe]
			if now > plan.Impact + 0.25 or source.Fighter.State == "KO" then
				if plan.Answer == "Guard" then fight.Characters.SetGuard(player.Id, false) end
				state.Plan, plan = nil, nil
			elseif now >= plan.Seen then
				target = source
			end
		end
		fight.Characters.Face(player.Id, target.Root.Position)
		gap = (target.Root.Position - player.Root.Position).Magnitude
		local x, z = line(player, target)
		local stance = target.Model.Attributes.AsuraFoeStance
		if stance ~= state.Stance then state.Stance, state.StanceAt = stance, now + skill.Reaction end
		local hand = if now >= (state.StanceAt or 0) and (stance == "Listening" or stance == "Reach") then stance else nil
		if plan and now >= plan.Seen then
			if plan.Answer == "Heavy" then stand(fight, player, target, gap, 5.5) else fight.Characters.StopMoving(player.Id) end
			if now >= plan.At and not plan.Done then
				if plan.Answer == "Deflect" then
					press(fight, player, "Deflect", x, z)
					plan.Done = true
				elseif plan.Answer == "Dodge" then
					press(fight, player, "Dash", -z * plan.Side, x * plan.Side)
					plan.Done = true
				elseif plan.Answer == "Guard" then
					if f.State == "Idle" or f.State == "Recovery" then fight.Characters.SetGuard(player.Id, true) end
				elseif plan.Answer == "Heavy" and gap < 7.6 then
					press(fight, player, if hand == "Reach" then "Light" else "Heavy", x, z) -- with that hand out only a light gets in
					plan.Done = true
				end
			end
			if not plan.Done or now < plan.Impact + 0.1 then return end
		end
		if finish(fight, player, target, gap, x, z) then return end
		stand(fight, player, target, gap, if skill.Stand and now < (state.Probe or 0) and not (state.PunishAt and now >= state.PunishAt) then skill.Stand else 5.6)
		-- An opening is something on screen: the foe reels, or is still recovering from a swing that missed.
		local s = target.Fighter
		local open = s.State == "GuardBroken" or s.State == "StaminaBroken" or (s.State == "Blockstun" and sim.Combat.recoiling(s, now))
			or (s.State == "Recovery" and (sim.Combat.dodgedOpen(s) or s.StateEnd - s.StateStart > 0.35))
		if open and state.OpenOf ~= s.StateStart then
			state.OpenOf, state.PunishAt = s.StateStart, now + math.max(0.05, sim.gauss(rng, skill.Reaction * 0.5, skill.ReactionSd))
			state.PunishEnd = math.max(s.StateEnd, now + 0.3) + (skill.Greed or 0)
		end
		if state.PunishAt and now >= state.PunishAt then
			if now > state.PunishEnd then
				state.PunishAt = nil
			elseif gap < 7.6 and beat(state, "Tap", now, 0.13) then
				if not skill.Punish then
					press(fight, player, "Light", x, z)
				elseif f.State == "Idle" and stance ~= "Reach" then -- one heavy to an opening: a second would come too late
					press(fight, player, skill.Punish, x, z)
					state.PunishAt = nil
				end
			end
			return
		end
		-- The hand he shows is on screen. A sharp player brings a heavy to the listening hand and a light to the reaching one;
		-- a newcomer who has been turned aside once waits for either to close.
		if f.State == "Blockstun" and sim.Combat.recoiling(f, now) then state.Turned = true end
		local sharp = skill.UseHeavy == 1
		if hand and state.Turned and not sharp then return end
		if sharp and hand and not state.Quick then state.Probe, state.Quick = now, true end -- it is an invitation: no waiting
		if not hand then state.Quick = nil end
		if gap < 7.4 and f.State == "Idle" and now >= (state.Probe or 0) and not skill.Punish then -- neutral: a probe now and then
			state.Probe = now + sim.gauss(rng, skill.ProbeEvery or 1.4, 0.3)
			local heavy = hand ~= "Reach" and s.State == "Blocking" and rng:NextNumber() < (skill.UseHeavy or 0)
			press(fight, player, if heavy then "Heavy" else "Light", x, z)
		end
	end
end

Players.Skills = {
	-- Reads, and picks a different answer for each attack.
	Mixed = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, UseHeavy = 1,
		Answers = { Any = "Deflect", Unarmed_HangingPalm = "Heavy", Unarmed_RaisedElbow = "Dodge", Unarmed_Running = "Dodge" } },
	-- The same player, who keeps the length of the blade between them and steps in to strike.
	Spaced = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, UseHeavy = 1, Stand = 8.2,
		Answers = { Any = "Deflect", Unarmed_HangingPalm = "Heavy", Unarmed_RaisedElbow = "Dodge", Unarmed_Running = "Dodge" } },
	-- As sharp as Mixed, with one answer to everything and lights only.
	OnlyDeflect = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, Answers = { Any = "Deflect" } },
	OnlyDodge = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, Answers = { Any = "Dodge" } },
	-- Heavies and nothing else, but patient: dodges first, and strikes once into what that opened.
	PatientHeavy = { Reaction = 0.25, ReactionSd = 0.035, Timing = 0.035, Misread = 0.08, Punish = "Heavy", Answers = { Any = "Dodge" } },
	-- A first fight: slow, loose, guards what they do not know, hits what is plainly open.
	Newcomer = { Reaction = 0.33, ReactionSd = 0.06, Timing = 0.075, Misread = 0.2, ProbeEvery = 1.8, UseHeavy = 0.35, Greed = 0.15,
		Answers = { Any = "Guard", Unarmed_HangingPalm = "Deflect", Unarmed_Art = "Dodge" } },
}
Players.Readers = { "OnlyDeflect", "OnlyDodge", "Newcomer", "Mixed" }

function Players.make(name, sim, seed)
	Players.Sim = sim
	local state = { Seed = seed }
	return if Players.Skills[name] then Players.Reader(state, Players.Skills[name], sim) else Players[name](state)
end

return Players
