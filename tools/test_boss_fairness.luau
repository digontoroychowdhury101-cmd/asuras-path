--!nonstrict
-- Lune test: three faults that broke boss fights (Bosses in play's measurements, 23 Dec 2026).
--   1. A fighter whose posture bar is longer than 100 froze from 100 up: no swing, guard, deflect or dash until it drained.
--   2. A finisher that ended a boss's first form left it as little as 1 health, and the second form lasted about four seconds.
--   3. A boss warned one swing and started another over it, or warned a follow-up its combo no longer allowed.
-- Run: python3 tools/lune_compat.py tools/test_boss_fairness.luau
local fs = require("@lune/fs")
local Combat = require("../src/simulation/CombatRules")
local Prediction = require("../src/simulation/LocalPrediction")
local Settings = require("../src/shared/CombatSettings")
local Strike = require("../src/simulation/StrikeGeometry")
local Sim = require("./foe_sim")
local Players = require("./foe_players")

local passed, failed = 0, 0
local function check(ok, message)
	if ok then passed += 1 else failed += 1; print("FAIL " .. message) end
end

-- 1. The bar that counts is the fighter's own.
local function standing(capacity, posture)
	local f = Combat.new(1, "Jian", 0)
	Combat.applyStats(f, { PostureCapacity = capacity, MaxStamina = 200 }, true)
	f.Posture = posture
	return f
end
for _, row in { { "a player with armour", 130, 110 }, { "Anselm's first form", 240, 200 }, { "Anselm's second form", 280, 279 }, { "the Bulwark", 460, 300 } } do
	local name, capacity, posture = row[1], row[2], row[3]
	check(Combat.tryAttack(standing(capacity, posture), "Light", 1), name .. " still swings before the bar is full")
	check(Combat.tryDeflect(standing(capacity, posture), 1), name .. " still deflects")
	check(Combat.setGuard(standing(capacity, posture), true, 1), name .. " still guards")
	check(Combat.tryDash(standing(capacity, posture), "Dash", 1, 0, 1, {}), name .. " still dashes")
	check(not Combat.tryAttack(standing(capacity, capacity), "Light", 1), name .. " cannot swing on a full bar")
end
local function snapshot(capacity, posture)
	return { State = "Idle", ActiveHP = 100, Posture = posture, PostureCapacity = capacity, Injuries = {}, Weapon = "Jian", Stamina = 100, Sprinting = false }
end
check(Prediction.attack(snapshot(130, 110), "Light") ~= nil, "the player's own screen shows that swing at once")
check(Prediction.attack(snapshot(100, 100), "Light") == nil and Prediction.attack(snapshot(130, 130), "Light") == nil, "a full bar still shows nothing")

-- 2. A finisher leaves a boss with a form to come the 40% it leaves a fresh one. The last form can still be finished.
local function finish(share, protected, signature, lethal)
	local player, boss = Combat.new(1, "Jian", 0), Combat.new(-1, "Guandao", 0)
	Combat.applyStats(boss, { MaxHP = 900, PostureCapacity = 240 }, true)
	boss.ActiveHP, boss.KOProtected, boss.FormToCome, boss.State = 900 * share, protected ~= false, protected == true, "StanceBroken"
	player.SignatureFinisher = signature
	local dealt = Combat.executeDeathblow(player, boss, 1, {}, lethal)
	return boss.ActiveHP / 900, dealt, boss
end
for _, share in { 1, 0.9, 0.7, 0.55, 0.51 } do
	local left, dealt = finish(share, true)
	check(math.abs(left - 0.4) < 1e-6 and math.abs(dealt - (share - 0.4) * 900) < 1e-6, string.format("a finisher at %d%% leaves the first form 40%%, not %.1f%%", share * 100, left * 100))
end
check(math.abs(finish(0.95, true, true) - 0.4) < 1e-6, "a signature finisher does not eat into the second form either")
check(math.abs(finish(0.3, true) - 0.3) < 1e-6, "a finisher never gives health back")
local left, _, boss = finish(0.55, false)
check(left == 0 and boss.PendingKO, "the last form still falls to a finisher")
check(math.abs(finish(1, false) - (1 - Settings.Deathblow.DamageFraction)) < 1e-6, "a fresh boss with one form still keeps 40%")
check(finish(1, false, false, true) == 0, "an ordinary foe's finisher still kills outright")
local _, knot = finish(0.3, "knots")
check(knot > 200, string.format("a guard captain with a knot left still pays for the finish that takes it (%.0f)", knot))

-- 3. AIService's own code, with ordinary bodies marked as bosses and given a boss look, whose lights are warned longer ahead:
-- every swing starts when its warning said it would.
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local swings = 0
for _, mob in { "CorruptWanderingMonk", "CursedSwordsman", "TollCaptain", "GraveRobberCaptain" } do
	local astray, count = 0, 0
	for seed = 1, 6 do
		local r = Sim.fight({ Source = SOURCE, Mob = mob, Seed = seed, Seconds = 40, PlayerStats = { MaxHP = 3000 }, Policy = Players.make("Newcomer", Sim, seed),
			Setup = function(fight)
				for id, agent in fight.Agents do
					agent.Boss = {}
					agent.Profile.ThinkRate = 15 -- Anselm's: some thoughts fall on the tick a warned swing goes in
					fight.Entities[id].Model:SetAttribute("AsuraLookKey", "GrandmasterShen")
				end
			end })
		astray += r.Astray
		count += r.Swings
	end
	swings += count
	check(astray == 0, string.format("%s as a boss: %d of %d swings missed their warned moment", mob, astray, count))
end
check(swings > 100, "the swing check saw enough swings: " .. swings)

-- 4. A broken player is finished by one of the foes round them. The rest throw nothing: a finish that will not take is a heavy nobody was warned of.
for _, boss in { false, true } do
	local loose, finished = 0, 0
	for seed = 1, 8 do
		local broken = nil
		Sim.fight({ Source = SOURCE, Mob = "CursedSwordsman", Count = 3, Seed = seed, Seconds = 20, PlayerStats = { MaxHP = 5000 },
			Setup = function(fight) if boss then for _, agent in fight.Agents do agent.Boss = {} end end end,
			Policy = function(fight, player, now)
				if not broken then
					for id in fight.Agents do
						if fight.Agents[id].Mode ~= "Combat" or fight.Entities[id].Fighter.State ~= "Idle" or fight.Agents[id].Pending then return end
					end
					broken = now
					for id in fight.Agents do -- all three within reach of him, facing him
						local e = fight.Entities[id]
						local to = player.Root.Position - e.Root.Position
						e.Root.Position = player.Root.Position - to.Unit * 4
						e.Root.Yaw = Strike.yaw(to.X, to.Z)
					end
					player.Fighter.State, player.Fighter.StateStart, player.Fighter.StateEnd = "StanceBroken", now, now + 1.5
				elseif now < broken + 0.3 then
					for id in fight.Agents do
						local e = fight.Entities[id]
						if e.Fighter.State == "DeathblowAttacker" then finished += 1 elseif e.Fighter.State == "Startup" and e.Fighter.MoveStart >= broken and not e.WarnedAt then loose += 1 end
					end
				end
			end })
	end
	check(finished > 0 and loose == 0, string.format("%s: a finish that did not take became an unwarned heavy (%d ticks, finished %d)", if boss then "bosses" else "foes", loose, finished))
end
-- 5. A boss does not pass a blow it has warned on to somebody who was never shown it.
check(string.find(SOURCE, "spreadTarget(agent, self, now, not agent.TacticsBusy and agent.Pending == nil and", 1, true) ~= nil, "a boss changes target with a warned blow still to come")
check(string.find(SOURCE, "f.FormToCome = f.KOProtected", 1, true) ~= nil, "a boss's phases say when a form is still to come")

print(string.format("boss fairness: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss fairness failed") end
