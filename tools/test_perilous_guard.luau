--!nonstrict
-- Perilous attacks against guard in CombatRules: neither a held guard nor a tap-spammed Guard key blocks one,
-- the counters the rules allow (timed deflect, dash i-frames) work when timed and lose to spam.
-- Run from the project root: work/bin/luau/luau tools/test_perilous_guard.luau
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local TICK, HALF = Tempo.TickSeconds, Tempo.HalfTick
local T0 = 100
local FRONT = { Facing = true, Region = "Torso" }
local SPAM_FLOOR = Settings.Posture.DeflectChainFloor + HALF

local function has(events: { any }, kind: string): boolean
	for _, event in events do
		if event.Kind == kind then return true end
	end
	return false
end

-- An attacker caught in the active frames of `move`; move selection and costs are not under test.
local function weaponStrike(weapon: string, move: any): (any, number, { any }) -> string
	return function(defender, at, events)
		local attacker = Combat.new(1, weapon, at)
		attacker.Move, attacker.MoveStart, attacker.State = move, at, "Active"
		return Combat.resolveHit(attacker, defender, at, FRONT, events)
	end
end

local function bossStrike(kind: string): (any, number, { any }) -> string
	return function(defender, at, events)
		local boss = Combat.new(-1, "Jian", at)
		boss.PostureCapacity = 400
		return Combat.applyBossAttack(boss, defender, at, 20, 30, kind, true, events)
	end
end

local function areaStrike(unblockable: boolean): (any, number, { any }) -> string
	return function(defender, at, events)
		return Combat.applyArea(Combat.new(-1, "Jian", at), defender, at, 20, 30, unblockable, true, events)
	end
end

-- Perilous weapon moves are the ones marked Unblockable; the schema makes every one of them deflectable.
local perilous: { any } = {}
for weaponName, weapon in Weapons.Weapons do
	for _, move in { weapon.Heavy, weapon.RunningAttack, weapon.WeaponArt, table.unpack(weapon.Light or {}) } do
		if move and move.Unblockable then
			table.insert(perilous, { name = move.Id, deflect = move.Deflectable, weapon = true, strike = weaponStrike(weaponName, move) })
		end
	end
end
table.sort(perilous, function(a, b) return a.name < b.name end)
check("at least one weapon move is perilous", #perilous > 0)
for _, kind in { "PerilousThrust", "PerilousCut", "PerilousGrab", "PerilousSweep" } do
	table.insert(perilous, { name = kind, deflect = kind == "PerilousThrust" or kind == "PerilousCut", weapon = false, strike = bossStrike(kind) })
end
table.insert(perilous, { name = "unblockable area strike", deflect = false, weapon = false, strike = areaStrike(true) })

local ordinary = {
	{ name = "Jian light", strike = weaponStrike("Jian", Weapons.get("Jian").Light[1]) },
	{ name = "boss ShieldCharge", strike = bossStrike("ShieldCharge") },
	{ name = "boss Barrage", strike = bossStrike("Barrage") },
	{ name = "blockable area strike", strike = areaStrike(false) },
}

-- The server's tick order: timers first (a held guard rises again once allowed), then this tick's input.
local function tick(d: any, t: number)
	Combat.step(d, t, TICK, nil)
	if d.GuardHeld and (d.State == "Idle" or d.State == "Hitstun") then
		Combat.setGuard(d, true, t)
	end
end

-- The Guard key from T0 to the contact tick: a press raises the guard and deflects, as InputController sends
-- it, and the release lowers the guard `hold` ticks later (nil: held through the contact).
local function guarding(contact: number, pressed: (number) -> boolean, hold: number?): (any, number, number)
	local d = Combat.new(2, "Jian", T0)
	local last, release = -math.huge, -1
	for k = 0, contact do
		local t = T0 + k * TICK
		tick(d, t)
		if pressed(k) then
			Combat.setGuard(d, true, t)
			Combat.tryDeflect(d, t, t)
			last, release = t, if hold then k + hold else -1
		elseif k == release then
			Combat.setGuard(d, false, t)
		end
	end
	return d, T0 + contact * TICK, last
end

local function dashing(contact: number, dashes: { number }): (any, number)
	local d = Combat.new(2, "Jian", T0)
	local at: { [number]: boolean } = {}
	for _, k in dashes do at[k] = true end
	for k = 0, contact do
		local t = T0 + k * TICK
		tick(d, t)
		if at[k] then assert(Combat.tryDash(d, "Dash", t, 0, 1, nil), "dash refused") end
	end
	return d, T0 + contact * TICK
end

-- Taps at 15, 12 and 10 a second, each released two ticks after the press; after a second of tapping the
-- contact is swept across every tick of the tap period.
local function tapSweep(strike: (any, number, { any }) -> string): any
	local result = { outcomes = {}, landedSilently = 0, wideDeflects = 0 }
	for _, period in { 4, 5, 6 } do
		for phase = 0, period - 1 do
			local d, at, last = guarding(60 + phase, function(k) return k % period == 0 end, 2)
			local hp = d.ActiveHP
			local outcome = strike(d, at, {})
			result.outcomes[outcome] = (result.outcomes[outcome] or 0) + 1
			if outcome == "Deflected" then
				if at - last > SPAM_FLOOR + 1e-9 then result.wideDeflects += 1 end
			elseif d.ActiveHP >= hp then
				result.landedSilently += 1
			end
		end
	end
	return result
end

-- 1. Tap-spammed guard through the contact never turns a perilous attack into a Block.
for _, attack in perilous do
	attack.sweep = tapSweep(attack.strike)
	check(attack.name .. " through tap-spammed guard never resolves as Blocked", (attack.sweep.outcomes.Blocked or 0) == 0)
	check(attack.name .. " through tap-spammed guard deals damage whenever it is not deflected", attack.sweep.landedSilently == 0)
end

-- 2. A held guard does not stop one either: neither Blocking nor the Blockstun of an ordinary strike it just blocked.
for _, attack in perilous do
	local open, openAt = guarding(60, function() return false end, nil)
	local openHp = open.ActiveHP
	attack.strike(open, openAt, {})
	local d, at = guarding(60, function(k) return k == 0 end, nil)
	check(attack.name .. ": the guard is held at the contact", d.State == "Blocking")
	local hp, events = d.ActiveHP, {}
	local outcome = attack.strike(d, at, events)
	check(attack.name .. " into a held guard is not Blocked", outcome ~= "Blocked" and outcome ~= "Deflected")
	check(attack.name .. " into a held guard deals what it deals an open defender",
		hp - d.ActiveHP > 0 and math.abs((hp - d.ActiveHP) - (openHp - open.ActiveHP)) < 1e-9)
	if attack.weapon then
		check(attack.name .. " into a held guard breaks it, then lands as a clean hit", has(events, "GuardBreak") and has(events, "Hit"))
	end
	local reeling, reelAt = guarding(60, function(k) return k == 0 end, nil)
	check(attack.name .. ": an ordinary strike is blocked first", ordinary[1].strike(reeling, reelAt, {}) == "Blocked" and reeling.State == "Blockstun")
	local reelHp = reeling.ActiveHP
	local follow = attack.strike(reeling, reelAt + TICK, {})
	check(attack.name .. " into blockstun is not Blocked and deals damage", follow ~= "Blocked" and follow ~= "Deflected" and reeling.ActiveHP < reelHp)
end

-- 3. The counters. Four ticks after a fresh press is inside the deflect window but past the spam floor, and three
-- ticks after a dash is inside its i-frames; the same timing at the end of a burst misses.
for _, attack in perilous do
	if attack.deflect then
		local fresh, at = guarding(64, function(k) return k == 60 end, 2)
		local hp = fresh.ActiveHP
		check(attack.name .. ": a timed deflect works", attack.strike(fresh, at, {}) == "Deflected" and fresh.ActiveHP == hp)
		local spammed, spamAt = guarding(64, function(k) return k % 5 == 0 end, 2)
		check(attack.name .. ": a tap burst shrinks the window to the floor",
			spammed.DeflectChain > 0 and spammed.DeflectWindow <= Settings.Posture.DeflectChainFloor + 1e-9)
		local spamHp = spammed.ActiveHP
		local outcome = attack.strike(spammed, spamAt, {})
		check(attack.name .. ": the same deflect after spamming misses", outcome ~= "Deflected" and outcome ~= "Blocked" and spammed.ActiveHP < spamHp)
		check(attack.name .. ": under spam a deflect only lands inside the spam floor", attack.sweep.wideDeflects == 0)
		-- A perilous strike needs a deliberate press (DeflectChain 0 or 1), so a tap burst never deflects it.
		check(attack.name .. ": a tap burst never deflects it, at any timing", (attack.sweep.outcomes.Deflected or 0) == 0)
		local corrected, fixAt = guarding(62, function(k) return k == 56 or k == 60 end, 2)
		check(attack.name .. ": one quick correction still deflects it",
			corrected.DeflectChain == 1 and attack.strike(corrected, fixAt, {}) == "Deflected")
		local third, thirdAt = guarding(61, function(k) return k == 52 or k == 56 or k == 60 end, 2)
		local thirdHp = third.ActiveHP
		check(attack.name .. ": the third rapid press misses it even inside its own window",
			third.DeflectChain == 2 and Combat.isDeflectTimed(third, thirdAt)
				and attack.strike(third, thirdAt, {}) ~= "Deflected" and third.ActiveHP < thirdHp)
		local rested, restAt = guarding(84, function(k) return k == 40 or k == 44 or k == 48 or k == 80 end, 2) -- 32 ticks: past DeflectSpamLockout
		check(attack.name .. ": after a pause the next press deflects it again",
			rested.DeflectChain == 0 and attack.strike(rested, restAt, {}) == "Deflected")
	else
		local d, at = guarding(61, function(k) return k == 60 end, 2)
		local hp = d.ActiveHP
		check(attack.name .. ": a timed deflect is not a counter", attack.strike(d, at, {}) ~= "Deflected" and d.ActiveHP < hp)
	end
	local dodger, at = dashing(63, { 60 })
	local hp = dodger.ActiveHP
	check(attack.name .. ": a timed dash evades", attack.strike(dodger, at, {}) == "Whiff" and dodger.ActiveHP == hp)
	local spammer, spamAt = dashing(63, { 15, 30, 45, 60 })
	local spamHp = spammer.ActiveHP
	check(attack.name .. ": the same dash after spamming is hit", attack.strike(spammer, spamAt, {}) ~= "Whiff" and spammer.ActiveHP < spamHp)
end

-- 4. Controls: an ordinary attack into a held guard is Blocked, and the tap-spam that never blocks a perilous
-- attack does block an ordinary one, so the sweeps above can see a Block.
for _, attack in ordinary do
	local d, at = guarding(60, function(k) return k == 0 end, nil)
	check(attack.name .. " into a held guard is Blocked", attack.strike(d, at, {}) == "Blocked")
end
local control = tapSweep(ordinary[1].strike)
check("Jian light through tap-spammed guard is Blocked at some timings", (control.outcomes.Blocked or 0) > 0)
-- Past Posture.DeflectChainMax rapid presses the press only guards, so a tap burst deflects nothing at all
-- (tools/test_combat_styles.luau covers the chain cap and the one or two corrections it still allows).
check("Jian light through tap-spammed guard is never deflected (the chain cap)", (control.outcomes.Deflected or 0) == 0)

print(string.format("perilous guard: %d passed, %d failed", passed, failed))
if failed > 0 then error("perilous guard failed") end
