--!nonstrict
-- Run from the project root: work/bin/luau/luau tools/combat_answer_table.luau (no Roblox runtime required).
-- Prints what each defensive answer earns against the same incoming contact, through the real CombatRules:
-- nothing, a held guard, a deflect pressed at several leads, a dash and a roll at several leads, and a
-- rhythm of guard taps. Use it to compare the three styles before and after a rule change.
-- Evidence type: offline behaviour table. It has no geometry, so a dodge is judged by its i-frames only;
-- stepping off the line of a committed swing is measured in Studio, not here.
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")

local TICK = Tempo.TickSeconds
local T0 = 100
local CONTACT_TICK = 240
local FRONT = { Facing = true, Region = "Torso" }
local PUNISH = Weapons.get("Jian").Light[1] -- the defender answers back with a Jian light

local function ms(seconds: number): number
	return math.floor(seconds * 1000 + 0.5)
end

local function at(tick: number): number
	return T0 + tick * TICK
end

-------------------------------------------------------------------------------------------------
-- Incoming contacts
-------------------------------------------------------------------------------------------------

-- An attacker on the first active frame of `move`; move selection and costs are not under test.
local function weaponStrike(weapon: string, move: any)
	return function(defender, now, events)
		local attacker = Combat.new(1, weapon, now)
		attacker.Move, attacker.MoveStart, attacker.State = move, now - move.Timing.StartupSeconds, "Active"
		attacker.StateStart, attacker.StateEnd = now, now + move.Timing.ActiveSeconds
		local outcome = Combat.resolveHit(attacker, defender, now, FRONT, events)
		local free = if attacker.State == "Blockstun" then attacker.StateEnd - now else move.Timing.ActiveSeconds + move.Timing.RecoverySeconds
		return outcome, attacker, free
	end
end

local function bossStrike(kind: string)
	return function(defender, now, events)
		local boss = Combat.new(-1, "Jian", now)
		boss.PostureCapacity = 400
		return Combat.applyBossAttack(boss, defender, now, 20, 30, kind, true, events), boss, nil
	end
end

local function areaStrike(unblockable: boolean)
	return function(defender, now, events)
		local source = Combat.new(-1, "Jian", now)
		return Combat.applyArea(source, defender, now, 20, 30, unblockable, true, events), source, nil
	end
end

local attacks = {
	{ name = "Jian light 1 (ordinary light)", strike = weaponStrike("Jian", Weapons.get("Jian").Light[1]) },
	{ name = "Dao heavy (ordinary sweep)", strike = weaponStrike("Dao", Weapons.get("Dao").Heavy) },
	{ name = "Odachi heavy (slow sweep)", strike = weaponStrike("Odachi", Weapons.get("Odachi").Heavy) },
}
local perilous = {}
for weaponName, weapon in Weapons.Weapons do
	for _, move in { weapon.Heavy, weapon.RunningAttack, weapon.WeaponArt, table.unpack(weapon.Light or {}) } do
		if move and move.Unblockable then
			table.insert(perilous, { name = move.Id .. " (perilous weapon move)", strike = weaponStrike(weaponName, move) })
		end
	end
end
table.sort(perilous, function(a, b) return a.name < b.name end)
if perilous[1] then
	table.insert(attacks, perilous[1])
end
for _, kind in { "PerilousThrust", "PerilousCut", "PerilousGrab", "PerilousSweep", "Barrage", "ShieldCharge" } do
	table.insert(attacks, { name = "boss " .. kind, strike = bossStrike(kind) })
end
table.insert(attacks, { name = "area pulse, blockable", strike = areaStrike(false) })
table.insert(attacks, { name = "area pulse, unblockable", strike = areaStrike(true) })

-------------------------------------------------------------------------------------------------
-- Answers: each returns the presses to make, as { tick offset before contact -> action }
-------------------------------------------------------------------------------------------------

local function ticksFor(leadMs: number): number
	return math.floor(leadMs / 1000 / TICK + 0.5)
end

local answers = { { name = "nothing", lead = nil, act = function() end } }
table.insert(answers, { name = "held guard", lead = nil, act = function(f, before, now)
	if before == 30 then Combat.setGuard(f, true, now) end
end })
for _, lead in { 150, 125, 100, 75, 50, 25, 0 } do
	table.insert(answers, { name = "deflect", lead = lead, act = function(f, before, now)
		if before == ticksFor(lead) then
			Combat.setGuard(f, true, now)
			Combat.tryDeflect(f, now, now)
		end
	end })
end
for _, lead in { 200, 150, 100, 50, 0 } do
	table.insert(answers, { name = "dash", lead = lead, act = function(f, before, now, events)
		if before == ticksFor(lead) then Combat.tryDash(f, "Dash", now, 1, 0, events, now) end
	end })
end
for _, lead in { 300, 250, 200, 150, 100, 50, 0 } do
	table.insert(answers, { name = "roll", lead = lead, act = function(f, before, now, events)
		if before == ticksFor(lead) then Combat.tryDash(f, "Roll", now, 1, 0, events, now) end
	end })
end

-------------------------------------------------------------------------------------------------
-- One exchange
-------------------------------------------------------------------------------------------------

local function freeAfter(f: any, now: number): number?
	local state = f.State
	if state == "KO" then
		return nil
	elseif state == "Dashing" then
		return math.max(0, f.StateStart + f.DashDuration * Settings.Backdash.CancelFraction - now)
	elseif state == "Idle" or state == "Blocking" or state == "Deflecting" then
		return 0
	end
	return math.max(0, f.StateEnd - now)
end

-- The defender's fastest answer back, resolved for real: a Jian light started the moment the defender is free,
-- against an attacker that raises its guard the moment the rules let it. Weapon rows only.
local function counter(defender: any, attacker: any, now: number, defenderFree: number?): (string?, number?)
	if defenderFree == nil or attacker.Id < 0 or defender.State == "KO" then
		return nil, nil
	end
	local contact = now + defenderFree + PUNISH.Timing.StartupSeconds
	local t = now
	while t + TICK <= contact + 1e-9 do
		t += TICK
		Combat.step(attacker, t, TICK, nil)
		Combat.setGuard(attacker, true, t)
	end
	local hp = attacker.ActiveHP
	defender.Move, defender.MoveStart, defender.State = PUNISH, contact - PUNISH.Timing.StartupSeconds, "Active"
	defender.StateStart, defender.StateEnd = contact, contact + PUNISH.Timing.ActiveSeconds
	table.clear(defender.HitRegistry)
	local outcome = Combat.resolveHit(defender, attacker, contact, FRONT, {})
	return outcome, hp - attacker.ActiveHP
end

local function exchange(attack: any, act: (any, number, number, { any }) -> ())
	local defender = Combat.new(2, "Jian", T0)
	local events = {}
	for tick = 1, CONTACT_TICK do
		local now = at(tick)
		Combat.step(defender, now, TICK, events)
		act(defender, CONTACT_TICK - tick, now, events)
	end
	local now = at(CONTACT_TICK)
	local hp = defender.ActiveHP
	defender.Qi = 0 -- so the column shows what the contact itself granted
	local outcome, attacker, attackerFree = attack.strike(defender, now, events)
	local defenderFree = freeAfter(defender, now)
	local row = {
		outcome = outcome,
		hpLost = hp - defender.ActiveHP,
		stamina = defender.MaxStamina - defender.Stamina,
		ownPosture = defender.Posture,
		theirPosture = attacker.Posture,
		qi = defender.Qi,
		defenderFree = defenderFree,
		attackerFree = attackerFree,
	}
	row.counter, row.counterDamage = counter(defender, attacker, now, defenderFree)
	return row
end

local function cell(value: number?): string
	return if value == nil then "n/a" else tostring(ms(value))
end

print("# Defensive answer table (offline, real CombatRules)")
print("")
print(string.format("Deflect window %d ms, recovery %d ms; dash i-frames %d-%d ms of %d; roll i-frames %d-%d ms of %d; tempo %.1fx.",
	ms(Settings.Posture.DeflectWindow), ms(Settings.Posture.DeflectRecovery),
	ms(Settings.Movement.DashInvulnerable.Start), ms(Settings.Movement.DashInvulnerable.Finish), ms(Settings.Movement.DashDuration),
	ms(Settings.Movement.RollInvulnerable.Start), ms(Settings.Movement.RollInvulnerable.Finish), ms(Settings.Movement.RollDuration),
	Settings.Tempo.Scalar))
print("Lead is how long before contact the answer was pressed. Free is how long after contact each side waits before it")
print("may attack. Margin is attacker free minus defender free minus the defender's Jian light startup: above zero, the")
print("counter lands before the attacker can act. Counter is that Jian light resolved for real against an attacker that")
print("guards as soon as it may, with the damage it dealt. Boss and area rows have no attacker frame data here (n/a).")

for _, attack in attacks do
	print("")
	print("## " .. attack.name)
	print("")
	print("| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |")
	print("|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|")
	for _, answer in answers do
		local r = exchange(attack, answer.act)
		local margin = if r.attackerFree and r.defenderFree then r.attackerFree - r.defenderFree - PUNISH.Timing.StartupSeconds else nil
		print(string.format("| %s | %s | %s | %.1f | %.1f | %.1f | %.1f | %d | %s | %s | %s | %s |", answer.name,
			if answer.lead then tostring(answer.lead) else "", r.outcome, r.hpLost, r.stamina, r.ownPosture, r.theirPosture, r.qi,
			cell(r.defenderFree), cell(r.attackerFree), cell(margin),
			if r.counter then string.format("%s %.1f", r.counter, r.counterDamage) else "n/a"))
	end
end

-------------------------------------------------------------------------------------------------
-- Guard taps on a rhythm, with the contact landing at every phase of the rhythm
-------------------------------------------------------------------------------------------------

local TAP_HOLD = 3 -- ticks the key stays down
print("")
print("## Guard tapped on a rhythm (no read of the attack)")
print("")
print("The key is pressed every period and held 50 ms. The contact lands once at each tick of the period. A press that meets")
print("nothing spends no stamina, so the stamina column is the mean cost of the contact itself.")
print("")
print("| Attack | Period ms | Deflected % | Blocked % | Hit % | Other % | Mean stamina |")
print("|---|---:|---:|---:|---:|---:|---:|")
for _, attack in { attacks[1], attacks[2], attacks[5] } do
	for _, period in { 12, 15, 19, 24, 30 } do
		local counts, total, stamina = {}, 0, 0
		for phase = 0, period - 1 do
			local r = exchange(attack, function(f, before, now)
				local since = (before - phase) % period
				if before >= phase and since == 0 and before <= phase + 5 * period then
					Combat.setGuard(f, true, now)
					Combat.tryDeflect(f, now, now)
				elseif (phase - before) % period == TAP_HOLD and before < phase + 5 * period then
					Combat.setGuard(f, false, now)
				end
			end)
			counts[r.outcome] = (counts[r.outcome] or 0) + 1
			total += 1
			stamina += r.stamina
		end
		local deflected, blocked, hit = counts.Deflected or 0, counts.Blocked or 0, counts.Hit or 0
		print(string.format("| %s | %d | %.0f | %.0f | %.0f | %.0f | %.1f |", attack.name, ms(period * TICK),
			100 * deflected / total, 100 * blocked / total, 100 * hit / total, 100 * (total - deflected - blocked - hit) / total, stamina / total))
	end
end
