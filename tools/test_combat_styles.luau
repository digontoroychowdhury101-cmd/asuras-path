--!nonstrict
-- Strike, deflect and dodge each earn something of their own in CombatRules (Combat Systems, Dec 2026):
--   1. rapid Guard presses stop opening deflect windows, so tapping is never better than holding;
--   2. a deflect pressed early guards a blockable area pulse, as it already guards a blade;
--   3. a clean dodge of a committed attack pays back its stamina, clears the dodge-spam decay and gives Qi;
--   4. the attacker whose swing was dodged is open to a counter-hit from the dodger until that move ends;
--   5. an attacker recoiling from a deflect cannot guard or deflect, so the deflector's counter lands;
--   6. locked on, a strike goes at another foe in reach when the move input points at it;
--   7. a boss contact held for a player's lag grace is judged as of the contact instant.
--   8. a fighter may be given a heavy from its weapon's Alternates (the Oath-Bound Monk's Hanging Palm).
-- Run from the project root: work/bin/luau/luau tools/test_combat_styles.luau
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Settings = require("../src/shared/CombatSettings")
local Tempo = require("../src/simulation/Tempo")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end

local TICK = Tempo.TickSeconds
local T0 = 100
local FRONT = { Facing = true, Region = "Torso" }
local REAR = { Facing = false, Region = "Torso" }
local posture, stamina, qi, dodge = Settings.Posture, Settings.Stamina, Settings.Qi, Settings.Backdash

local function count(events: { any }, kind: string): number
	local n = 0
	for _, event in events do
		if event.Kind == kind then n += 1 end
	end
	return n
end

-- The server's tick order: timers first (a held guard rises again once allowed), then this tick's input.
local function tick(d: any, t: number)
	Combat.step(d, t, TICK, nil)
	if d.GuardHeld and (d.State == "Idle" or d.State == "Hitstun") then
		Combat.setGuard(d, true, t)
	end
end

-- A defender stepped to the contact tick; `act(d, k, t)` runs after each tick's timers.
local function defender(contact: number, act: ((any, number, number) -> ())?): (any, number)
	local d = Combat.new(2, "Jian", T0)
	for k = 0, contact do
		local t = T0 + k * TICK
		tick(d, t)
		if act then act(d, k, t) end
	end
	return d, T0 + contact * TICK
end

-- Guard pressed on the ticks in `presses` and released two ticks later.
local function tapping(contact: number, presses: { number }): (any, number)
	local on, off = {}, {}
	for _, k in presses do on[k], off[k + 2] = true, true end
	return defender(contact, function(d, k, t)
		if on[k] then
			Combat.setGuard(d, true, t)
			Combat.tryDeflect(d, t, t)
		elseif off[k] then
			Combat.setGuard(d, false, t)
		end
	end)
end

local function attackerWith(id: number, weapon: string, move: any, at: number): any
	local a = Combat.new(id, weapon, at)
	a.Move, a.MoveStart, a.State = move, at - move.Timing.StartupSeconds, "Active"
	a.StateStart, a.StateEnd = at, at + move.Timing.ActiveSeconds
	return a
end

local jianLight = Weapons.get("Jian").Light[1]
local daoHeavy = Weapons.get("Dao").Heavy
local function strike(weapon: string, move: any, d: any, at: number, events: { any }?, id: number?): (string, any)
	local a = attackerWith(id or 1, weapon, move, at)
	return Combat.resolveHit(a, d, at, FRONT, events), a
end

-------------------------------------------------------------------------------------------------
-- 1. Rapid presses
-------------------------------------------------------------------------------------------------

check("DeflectChainMax is set and not below the perilous limit",
	type(posture.DeflectChainMax) == "number" and posture.DeflectChainMax >= posture.PerilousDeflectChainMax)

do
	-- Guard tapped ten times a second for a second; the contact is swept across one tap period.
	local outcomes = {}
	for phase = 0, 5 do
		local presses = {}
		for k = 0, 60 + phase, 6 do table.insert(presses, k) end
		local d, at = tapping(60 + phase, presses)
		local outcome = strike("Jian", jianLight, d, at, {})
		outcomes[outcome] = (outcomes[outcome] or 0) + 1
	end
	check("a Jian light through ten taps a second is never deflected", (outcomes.Deflected or 0) == 0)
	check("a Jian light through ten taps a second is blocked, as a held guard would", (outcomes.Blocked or 0) == 6)
end

do
	-- Guard tapped three times a second (every 19 ticks) with no read of the attack; the contact is swept
	-- across one period. The rhythm sits inside DeflectSpamLockout, so the presses chain.
	local outcomes = {}
	for phase = 0, 18 do
		local presses = {}
		for k = 0, 120 + phase, 19 do table.insert(presses, k) end
		local d, at = tapping(120 + phase, presses)
		local outcome = strike("Jian", jianLight, d, at, {})
		outcomes[outcome] = (outcomes[outcome] or 0) + 1
	end
	check("three blind taps a second never deflect a Jian light", (outcomes.Deflected or 0) == 0)
	check("and that rhythm lets some contacts through, where a held guard lets none", (outcomes.Hit or 0) >= 3)
	-- Deliberate presses half a second apart are not a chain: each opens its full window.
	local slow, slowAt = tapping(62, { 30, 60 })
	check("presses half a second apart do not chain", slow.DeflectChain == 0 and strike("Jian", jianLight, slow, slowAt, {}) == "Deflected")
	check("the spam lockout is longer than a three-a-second rhythm", posture.DeflectSpamLockout > 19 * TICK)
end

do
	local one, at1 = tapping(62, { 52, 60 })
	check("one miss, then a timed press: deflected", one.DeflectChain == 1 and strike("Jian", jianLight, one, at1, {}) == "Deflected")
	local two, at2 = tapping(61, { 52, 56, 60 })
	check("two misses, then a press inside its shrunken window: deflected",
		two.DeflectChain == 2 and strike("Jian", jianLight, two, at2, {}) == "Deflected")
	local three, at3 = tapping(61, { 48, 52, 56, 60 })
	local hp = three.ActiveHP
	check("three misses, then a press: it only guards",
		three.DeflectChain == 3 and strike("Jian", jianLight, three, at3, {}) == "Blocked" and three.ActiveHP < hp)
	local rested, at4 = tapping(92, { 40, 44, 48, 52, 90 })
	check("after a pause the next press deflects again", rested.DeflectChain == 0 and strike("Jian", jianLight, rested, at4, {}) == "Deflected")
end

do
	-- Two blades land on the same tick inside one press's window.
	local d, at = tapping(62, { 60 })
	d.Qi = 0
	local events = {}
	local first = strike("Jian", jianLight, d, at, events, 1)
	local second = strike("Jian", jianLight, d, at, events, 3)
	check("one press deflects both contacts on a tick", first == "Deflected" and second == "Deflected" and count(events, "DeflectSpark") == 2)
	check("one press earns its Qi once", d.Qi == qi.GainOnDeflect)
end

-------------------------------------------------------------------------------------------------
-- 2. An early deflect against area pulses
-------------------------------------------------------------------------------------------------

do
	local source = Combat.new(-1, "Jian", T0)
	local early, at = tapping(69, { 60 }) -- pressed 150 ms before the pulse: the window has closed
	local before, hp = early.Stamina, early.ActiveHP
	local outcome = Combat.applyArea(source, early, at, 20, 30, false, true, {})
	check("an early deflect guards a blockable area pulse", outcome == "Blocked" and hp - early.ActiveHP < 20)
	check("that guard costs the mistimed-deflect stamina", math.abs((before - early.Stamina) - stamina.Costs.DeflectMiss) < 1e-6)

	local pierced, at2 = tapping(69, { 60 })
	local hp2 = pierced.ActiveHP
	check("an early deflect does not guard an unblockable pulse",
		Combat.applyArea(source, pierced, at2, 20, 30, true, true, {}) == "Hit" and hp2 - pierced.ActiveHP >= 20 - 1e-6)

	local flanked, at3 = tapping(69, { 60 })
	check("nor a blockable pulse from outside the front arc", Combat.applyArea(source, flanked, at3, 20, 30, false, false, {}) == "Hit")

	local boss = Combat.new(-2, "Jian", T0)
	local barrage, at4 = tapping(69, { 60 })
	check("an early deflect guards a boss Barrage", Combat.applyBossAttack(boss, barrage, at4, 20, 30, "Barrage", true, {}) == "Blocked")
end

-------------------------------------------------------------------------------------------------
-- 3. What a clean dodge earns
-------------------------------------------------------------------------------------------------

local reward = dodge.CleanEvade
check("CleanEvade is set", type(reward) == "table" and reward.StaminaRefund > 0 and reward.Qi > 0)
reward = reward or { StaminaRefund = 0, Qi = 0 }

-- A dash granted on tick `k`; the contact lands three ticks later, inside the i-frames.
local function dashing(dashes: { number }, contact: number, kind: string?): (any, number)
	local at = {}
	for _, k in dashes do at[k] = true end
	return defender(contact, function(d, k, t)
		if at[k] then assert(Combat.tryDash(d, kind or "Dash", t, 1, 0, nil), "dash refused") end
	end)
end

do
	local d, at = dashing({ 60 }, 63)
	d.Qi = 0
	local spent = d.MaxStamina - d.Stamina
	local events = {}
	local outcome = strike("Dao", daoHeavy, d, at, events)
	check("a dash through a heavy evades it", outcome == "Whiff" and count(events, "Evade") == 1)
	check("the dodge cost was charged first", math.abs(spent - stamina.Costs.Dash) < 1e-6)
	check("a clean dodge of a heavy pays the stamina back", math.abs(d.Stamina - d.MaxStamina) < 1e-6)
	check("and gives Qi", d.Qi == reward.Qi)
	check("and clears the dodge-spam decay", d.DashChain == 0 and d.LastDashAt < T0)
	check("the Evade event carries the refund", events[#events].Kind == "Evade" and events[#events].Value == reward.StaminaRefund)

	-- A second attacker inside the same dash is evaded, but one dodge is paid once.
	d.Qi = 0
	local staminaAfter = d.Stamina
	check("a second heavy inside the same dash is evaded too", strike("Dao", daoHeavy, d, at, {}, 3) == "Whiff")
	check("one dodge is paid once", d.Qi == 0 and d.Stamina == staminaAfter)
end

do
	local d, at = dashing({ 60 }, 63)
	d.Qi = 0
	local outcome = strike("Jian", jianLight, d, at, {})
	check("a dash through a light evades it", outcome == "Whiff")
	check("a light is not a paid dodge", d.Qi == 0 and math.abs((d.MaxStamina - d.Stamina) - stamina.Costs.Dash) < 1e-6)
end

do
	local source = Combat.new(-1, "Jian", T0)
	local d, at = dashing({ 60 }, 63)
	d.Qi = 0
	check("a dash through an area pulse evades it", Combat.applyArea(source, d, at, 20, 30, true, true, {}) == "Whiff")
	check("an area pulse is a paid dodge", d.Qi == reward.Qi and math.abs(d.Stamina - d.MaxStamina) < 1e-6)

	local boss = Combat.new(-2, "Jian", T0)
	local g, at2 = dashing({ 60 }, 63)
	g.Qi = 0
	check("a dash through a boss grab is a paid dodge",
		Combat.applyBossAttack(boss, g, at2, 20, 30, "PerilousGrab", true, {}) == "Whiff" and g.Qi == reward.Qi)
end

do
	-- Invulnerability that is not a dodge (a finisher, a respawn shield) earns nothing.
	local source = Combat.new(-1, "Jian", T0)
	local d, at = defender(63)
	d.Qi, d.InvulnerableUntil = 0, at + 1
	check("a shielded body whiffs the pulse", Combat.applyArea(source, d, at, 20, 30, true, true, {}) == "Whiff")
	check("a shield is not a paid dodge", d.Qi == 0)
end

do
	-- Pulses 1.15 s apart, each dodged: the second dodge keeps its full distance and i-frames.
	local source = Combat.new(-1, "Jian", T0)
	local second
	local d, at = defender(132, function(f, k, t)
		if k == 60 then
			assert(Combat.tryDash(f, "Dash", t, 1, 0, nil))
		elseif k == 63 then
			assert(Combat.applyArea(source, f, t, 20, 30, true, true, {}) == "Whiff")
		elseif k == 129 then
			second = Combat.tryDash(f, "Dash", t, 1, 0, nil)
		end
	end)
	check("the second correct dodge of a pulse train travels the full distance",
		second ~= nil and math.abs(second.Distance - Settings.Movement.DashDistance) < 1e-6)
	check("and keeps its i-frames", Combat.applyArea(source, d, at, 20, 30, true, true, {}) == "Whiff")

	-- A burn tick (damage, no posture) and a zero-damage probe pay nothing; a hazard that ticks faster than
	-- CleanEvade.SourceGap pays the same dodger once, not on every tick.
	local burned, burnAt = dashing({ 60 }, 63)
	burned.Qi = 0
	local burnSpent = burned.MaxStamina - burned.Stamina
	check("a burn tick dodged pays nothing", Combat.applyArea(source, burned, burnAt, 4, 0, true, true, {}) == "Whiff"
		and burned.MaxStamina - burned.Stamina == burnSpent and burned.Qi == 0)
	check("a zero-damage probe pays nothing", Combat.applyArea(source, burned, burnAt, 0, 0, false, true, {}) == "Whiff" and burned.Qi == 0)
	-- A body whose weapon is drawn shorter than its blow reaches may reach less than the weapon's own (the Horned Bulwark).
	local short = Combat.new(-7, "IronBullMaul", T0)
	Combat.applyStats(short, { ReachBonus = -1 }, true)
	check("a boss's reach can be trimmed below his weapon's", short.ReachBonus == -1)
	Combat.applyStats(short, { ReachBonus = -9 }, true)
	check("but not to nothing", short.ReachBonus == -4)
	-- What a pulse stops. A burn's tick hurts and stops nothing (it held a burning boss in stagger half the time); a spell with weight
	-- staggers, unless the one it meets is firm, and being firm never shields the stance.
	local function struck(poise, firm, how)
		local a, d = Combat.new(1, "Jian", T0), Combat.new(-1, "Jian", T0)
		d.PoiseArmor, d.Firm = poise, firm
		assert(Combat.tryAttack(d, "Heavy", T0))
		Combat.step(d, T0 + 1 / 60, 1 / 60, {})
		local before = d.ActiveHP
		how(a, d, T0 + 1 / 60)
		return d.State, before - d.ActiveHP, d.Posture
	end
	local function tick(a, d, now) Combat.applyArea(a, d, now, 4, 0, true, true, {}) end
	local function spell(a, d, now) Combat.applyArea(a, d, now, 20, 30, true, true, {}) end
	local state, hurt = struck(0.5, nil, tick)
	check("a burn's tick hurts and stops nothing", state == "Startup" and hurt > 0)
	check("a spell with weight to it staggers", (struck(0.5, nil, spell)) == "Hitstun")
	local free, _, bare = struck(0.5, nil, spell)
	local held, _, firm = struck(0.5, 0.9, spell)
	check("a firm one goes on with what it does", free == "Hitstun" and held == "Startup")
	check("and its stance pays the same", bare > 0 and math.abs(bare - firm) < 1e-6)
	local function heavy(a, d, now)
		assert(Combat.tryAttack(a, "Heavy", now))
		Combat.step(a, a.StateEnd + 1e-4, 1 / 60, {})
		Combat.resolveHit(a, d, now, { Facing = true, Region = "Torso" }, {})
	end
	free, _, bare = struck(0.5, nil, heavy)
	held, hurt, firm = struck(0.5, 0.9, heavy)
	check("a heavy blow does not stop a firm one either, and hurts it", free == "Hitstun" and held == "Startup" and hurt > 0)
	check("and takes as much of its stance, less only what a counter adds", firm > 0 and math.abs(bare - firm * Settings.Counter.PostureMultiplier) < 1e-6)
	for _, turning in { "Heavy", false } do -- the reaching hand is still out while its owner steps back
		local foe, striker = Combat.new(-3, "Unarmed", T0), Combat.new(3, "Jian", T0)
		foe.Turning = turning or nil
		assert(Combat.tryDash(foe, "Dash", T0, 1, 0, nil))
		assert(Combat.tryAttack(striker, "Heavy", T0))
		Combat.step(striker, striker.StateEnd + 1e-4, 1 / 60, {})
		local outcome = Combat.resolveHit(striker, foe, T0 + 0.15, { Facing = true, Region = "Torso" }, {})
		check("a heavy into a foe stepping back" .. (if turning then " with his hand out is turned" else " lands"), outcome == (if turning then "Deflected" else "Hit"))
	end
	local SpellRules = require("../src/simulation/SpellRules")
	for _, case in { { nil, "Hitstun" }, { 0.9, "Hitstun" }, { 1, "Startup" } } do -- an interrupting spell stops all but the firmest
		local foe = Combat.new(-5, "Catalyst", T0)
		assert(Combat.tryAttack(foe, "Heavy", T0))
		foe.Firm = case[1]
		SpellRules.status(foe, "ThunderclapPalm", T0 + 0.05)
		check("a palm into a foe of firmness " .. tostring(case[1]), foe.State == case[2])
	end
	for _, case in { { nil, 300 }, { 100, 100 } } do -- one proc takes 15% of the whole life, or no more than the foe's own cap
		local foe, striker = Combat.new(-4, "Unarmed", T0), Combat.new(4, "Jian", T0)
		Combat.applyStats(foe, { MaxHP = 2000, BleedCap = case[1] }, true)
		foe.Bleed = Settings.Bleed.Max
		assert(Combat.tryAttack(striker, "Light", T0))
		Combat.step(striker, striker.StateEnd + 1e-4, 1 / 60, {})
		local events, burst = {}, nil
		Combat.resolveHit(striker, foe, striker.StateStart, { Facing = true, Region = "Torso" }, events)
		for _, event in events do if event.Kind == "BleedProc" then burst = event.Value end end
		check("a bleed proc on 2,000 life takes " .. case[2], foe.MaxHP == 2000 and burst ~= nil and math.abs(burst - case[2]) < 1e-6)
	end
	local paidTicks = 0
	local zone = Combat.new(11, "Jian", T0)
	defender(60 + 6 * 48, function(f, k, t)
		local n = (k - 60) / 48 -- a dash every 0.8 s, each through a hazard tick
		if k >= 60 and n == math.floor(n) then
			assert(Combat.tryDash(f, "Dash", t, 1, 0, nil))
		elseif k >= 63 and (k - 63) % 48 == 0 then
			local events = {}
			Combat.applyArea(zone, f, t, 20, 30, true, true, events)
			for _, event in events do
				if event.Kind == "Evade" and event.Value > 0 then paidTicks += 1 end
			end
		end
	end)
	check("six hazard ticks 0.8 s apart pay three dodges, not six", paidTicks == 3)

	-- The same two dashes with nothing dodged between them still decay.
	local wasted
	defender(132, function(f, k, t)
		if k == 60 then
			assert(Combat.tryDash(f, "Dash", t, 1, 0, nil))
		elseif k == 129 then
			wasted = Combat.tryDash(f, "Dash", t, 1, 0, nil)
		end
	end)
	check("two dashes that dodged nothing still decay", wasted ~= nil and wasted.Distance < Settings.Movement.DashDistance - 1e-6)
end

-------------------------------------------------------------------------------------------------
-- 4. The counter window on a dodged swing
-------------------------------------------------------------------------------------------------

local function dodgedHeavy(): (any, any, number)
	local d, at = dashing({ 60 }, 63)
	local outcome, a = strike("Dao", daoHeavy, d, at, {})
	assert(outcome == "Whiff")
	return d, a, at
end

local function punish(by: any, victim: any, at: number, hit: any): (string, number)
	local light = Weapons.get(by.Weapon).Light[1]
	by.Move, by.MoveStart, by.State = light, at - light.Timing.StartupSeconds, "Active"
	by.StateStart, by.StateEnd = at, at + light.Timing.ActiveSeconds
	table.clear(by.HitRegistry)
	local hp = victim.ActiveHP
	local outcome = Combat.resolveHit(by, victim, at, hit, {})
	return outcome, hp - victim.ActiveHP
end

do
	-- Baseline: the same light into the same recovery with no dodge before it.
	local plain = Combat.new(2, "Jian", T0)
	local idle = attackerWith(1, "Dao", daoHeavy, T0 + 1)
	Combat.step(idle, T0 + 1 + daoHeavy.Timing.ActiveSeconds + TICK, TICK, nil)
	assert(idle.State == "Recovery")
	local plainOutcome, plainDamage = punish(plain, idle, T0 + 1 + daoHeavy.Timing.ActiveSeconds + 2 * TICK, FRONT)
	check("a hit into an undodged recovery is a plain hit", plainOutcome == "Hit" and plainDamage > 0)

	local d, a, at = dodgedHeavy()
	local later = at + daoHeavy.Timing.ActiveSeconds + TICK
	Combat.step(a, later, TICK, nil)
	check("the dodged attacker is recovering", a.State == "Recovery")
	local outcome, damage = punish(d, a, later + TICK, FRONT)
	check("the dodger's hit into that recovery is a counter-hit", outcome == "CounterHit")
	check("it deals the counter-hit multiplier", math.abs(damage - plainDamage * Settings.Counter.HitMultiplier) < 1e-6)

	local d2, a2, at2 = dodgedHeavy()
	local later2 = at2 + daoHeavy.Timing.ActiveSeconds + TICK
	Combat.step(a2, later2, TICK, nil)
	local bystander = Combat.new(5, "Jian", T0)
	local thirdOutcome = punish(bystander, a2, later2 + TICK, FRONT)
	check("another fighter's hit into that recovery is a plain hit", thirdOutcome == "Hit")
	-- A fresh pair: the bystander's hit above put a2 into Hitstun and ended its move.
	local d3, a3, at3 = dodgedHeavy()
	local later3 = at3 + daoHeavy.Timing.ActiveSeconds + TICK
	Combat.step(a3, later3, TICK, nil)
	local _, rear = punish(d3, a3, later3 + TICK, REAR)
	local critical = Weapons.get("Jian").CriticalMultiplier or 1.5
	check("from behind, the counter stacks with the rear critical",
		math.abs(rear - plainDamage * Settings.Counter.HitMultiplier * critical) < 1e-6)
end

do
	-- A dodged committed swing plays out: its recovery cannot be cancelled into a guard or a deflect.
	local d, a, at = dodgedHeavy()
	local later = at + daoHeavy.Timing.ActiveSeconds + TICK
	Combat.step(a, later, TICK, nil)
	check("a dodged heavy's recovery cannot be guard-cancelled", not Combat.setGuard(a, true, later) and a.State == "Recovery")
	local dodgedSeen = Combat.unpack(Combat.pack(a, later))
	check("a dodged heavy's recovery shows as open in its snapshot", dodgedSeen ~= nil and dodgedSeen.Open == true)
	check("nor deflect-cancelled", not Combat.tryDeflect(a, later, later) and not Combat.couldDefend(a, later))
	check("so the dodger's hit lands though the attacker holds guard", (punish(d, a, later + TICK, FRONT)) == "CounterHit")
	-- The held guard rises as soon as the swing is over.
	local d2, a2, at2 = dodgedHeavy()
	local over = at2 + daoHeavy.Timing.ActiveSeconds + daoHeavy.Timing.RecoverySeconds + TICK
	a2.GuardHeld = true
	for k = 1, math.ceil((over - at2) / TICK) do tick(a2, at2 + k * TICK) end
	check("the guard rises once the dodged swing ends", a2.State == "Blocking")

	-- A swing that simply missed (nobody dodged through it) keeps its guard cancel.
	local missed = attackerWith(1, "Dao", daoHeavy, T0 + 1)
	local rec = T0 + 1 + daoHeavy.Timing.ActiveSeconds + TICK
	Combat.step(missed, rec, TICK, nil)
	check("an undodged recovery still cancels into a guard", missed.State == "Recovery" and Combat.setGuard(missed, true, rec) and missed.State == "Blocking")
	-- So does a dodged light: only committed attacks are held to their recovery.
	local dl, atl = dashing({ 60 }, 63)
	local outcome, al = strike("Jian", jianLight, dl, atl, {})
	local recl = atl + jianLight.Timing.ActiveSeconds + TICK
	Combat.step(al, recl, TICK, nil)
	check("a dodged light still cancels into a guard", outcome == "Whiff" and al.State == "Recovery" and Combat.setGuard(al, true, recl))
end

do
	-- The window closes with the move: once the attacker is neutral or starts something new, hits are plain.
	local d, a, at = dodgedHeavy()
	local done = at + daoHeavy.Timing.ActiveSeconds + daoHeavy.Timing.RecoverySeconds + 2 * TICK
	for k = 1, math.ceil((done - at) / TICK) do Combat.step(a, at + k * TICK, TICK, nil) end
	check("the dodged attacker returned to neutral", a.State == "Idle")
	check("a hit after the move ended is a plain hit", (punish(d, a, done + TICK, FRONT)) == "Hit")

	local d2, a2, at2 = dodgedHeavy()
	local next = at2 + daoHeavy.Timing.ActiveSeconds + daoHeavy.Timing.RecoverySeconds + 2 * TICK
	for k = 1, math.ceil((next - at2) / TICK) do Combat.step(a2, at2 + k * TICK, TICK, nil) end
	assert(Combat.tryAttack(a2, "Heavy", next))
	for k = 1, math.ceil((daoHeavy.Timing.StartupSeconds + daoHeavy.Timing.ActiveSeconds) / TICK) + 1 do
		Combat.step(a2, next + k * TICK, TICK, nil)
	end
	check("the attacker's next heavy reached its recovery", a2.State == "Recovery")
	check("a hit into the next move's recovery is a plain hit", (punish(d2, a2, a2.StateStart + TICK, FRONT)) == "Hit")
end

-------------------------------------------------------------------------------------------------
-- 5. A deflect's recoil opens the attacker
-------------------------------------------------------------------------------------------------

do
	local d, at = tapping(62, { 60 })
	local outcome, a = strike("Jian", jianLight, d, at, {})
	check("a timed press deflects the light", outcome == "Deflected")
	check("the deflected attacker recoils", a.State == "Blockstun" and Combat.recoiling(a, at + TICK))
	check("a recoiling fighter cannot deflect", not Combat.tryDeflect(a, at + 2 * TICK, at + 2 * TICK))
	check("nor defend at all", not Combat.couldDefend(a, at + 2 * TICK))
	check("the server's buffer is told to hold a Guard press", Combat.defenceLocked(a, at + 2 * TICK))
	-- Clients are told too, so the opening can be shown: the snapshot's Open flag.
	local seen = Combat.unpack(Combat.pack(a, at + 2 * TICK))
	check("a recoiling fighter's snapshot says it is open", seen ~= nil and seen.Open == true and seen.State == "Blockstun")
	local calm = Combat.unpack(Combat.pack(d, at + 2 * TICK))
	check("the deflector's snapshot does not", calm ~= nil and calm.Open == false)
	local source = Combat.new(9, "Jian", T0)
	local hp = a.ActiveHP
	check("a blockable pulse is not guarded by a recoil", Combat.applyArea(source, a, at + 3 * TICK, 5, 5, false, true, {}) == "Hit" and a.ActiveHP < hp)

	-- The riposte: the deflector's Jian light, 117 ms after the deflect, well inside the 320 ms recoil.
	local d2, at2 = tapping(62, { 60 })
	local _, a2 = strike("Jian", jianLight, d2, at2, {})
	local riposte, damage = punish(d2, a2, at2 + 7 * TICK, FRONT)
	check("the riposte inside the recoil lands", riposte == "Hit" and damage > 0)
	check("a recoil cut short is over", not Combat.recoiling(a2, at2 + 8 * TICK))

	-- Once the recoil has run out the fighter is neutral and defends as usual.
	local d3, at3 = tapping(62, { 60 })
	local _, a3 = strike("Jian", jianLight, d3, at3, {})
	local free = at3 + Settings.Stun.DeflectRecoil + TICK
	Combat.step(a3, free, TICK, nil)
	check("the recoil ends on time", a3.State == "Idle" and not Combat.recoiling(a3, free))
	local after = Combat.unpack(Combat.pack(a3, free))
	check("and the snapshot stops saying open", after ~= nil and after.Open == false)
	Combat.setGuard(a3, true, free)
	check("after it a held guard blocks", (punish(d3, a3, free + TICK, FRONT)) == "Blocked")
	-- That block's Blockstun is an ordinary one: it still guards.
	check("ordinary Blockstun still guards", a3.State == "Blockstun" and not Combat.recoiling(a3, free + 2 * TICK)
		and (punish(d3, a3, free + 3 * TICK, FRONT)) == "Blocked")

	-- A lag-rewound contact from before the recoil began is judged by the state it met, not by the recoil.
	local d4, at4 = tapping(62, { 60 })
	local _, a4 = strike("Jian", jianLight, d4, at4, {})
	-- A fighter that blocks a light (ordinary Blockstun), then attacks and is deflected into a recoil.
	local function blockedThenRecoiling(): (any, number, number)
		local held = Combat.new(7, "Jian", T0)
		Combat.setGuard(held, true, T0 + 1)
		local blockedAt = T0 + 1 + TICK
		assert((punish(d4, held, blockedAt, FRONT)) == "Blocked" and held.State == "Blockstun")
		local recoilAt = blockedAt + 0.2
		held.Move, held.MoveStart, held.State = jianLight, recoilAt - jianLight.Timing.StartupSeconds, "Active"
		held.StateStart, held.StateEnd = recoilAt, recoilAt + jianLight.Timing.ActiveSeconds
		local deflector = (tapping(62, { 60 }))
		deflector.DeflectPressedAt, deflector.StateStart = recoilAt - 2 * TICK, recoilAt - 2 * TICK
		deflector.StateEnd = deflector.StateStart + posture.DeflectWindow + posture.DeflectRecovery
		assert(Combat.resolveHit(held, deflector, recoilAt, FRONT, {}) == "Deflected" and Combat.recoiling(held, recoilAt + TICK))
		return held, blockedAt, recoilAt
	end
	local function lateContact(id: number, stamped: number): (any, any)
		local late = Combat.new(id, "Jian", T0)
		late.Move, late.MoveStart, late.State = jianLight, stamped - jianLight.Timing.StartupSeconds, "Recovery"
		return late, { Facing = true, Region = "Torso", Move = jianLight, DefenderState = "Blockstun", At = stamped }
	end
	-- A contact that met the earlier, ordinary Blockstun is resolved now, inside the recoil: it is still Blocked.
	local held, blockedAt, recoilAt = blockedThenRecoiling()
	local late, rewound = lateContact(8, blockedAt + TICK)
	check("a rewound contact from before the recoil is judged by the guard it met", Combat.resolveHit(late, held, recoilAt + TICK, rewound, {}) == "Blocked")
	-- The same kind of contact stamped inside the recoil is a clean hit.
	local held2, _, recoilAt2 = blockedThenRecoiling()
	local late2, inside = lateContact(9, recoilAt2 + TICK)
	check("a contact stamped inside the recoil lands", Combat.resolveHit(late2, held2, recoilAt2 + 2 * TICK, inside, {}) == "Hit")

	-- A recoil ended by a direct state write (the spell interrupt writes Hitstun itself) does not lock defence.
	local d5, at5 = tapping(62, { 60 })
	local _, a5 = strike("Jian", jianLight, d5, at5, {})
	a5.State, a5.StateStart, a5.StateEnd = "Hitstun", at5 + TICK, at5 + TICK + 0.4
	check("a recoil overwritten by another stun does not lock defence", not Combat.defenceLocked(a5, at5 + 2 * TICK))
end

-------------------------------------------------------------------------------------------------
-- 6. Locked-on strikes at a second foe (StrikeGeometry.flankAim)
-------------------------------------------------------------------------------------------------

do
	local Strike = require("../src/simulation/StrikeGeometry")
	local tracking = Settings.Tracking
	local function near(a: number?, b: number): boolean
		return a ~= nil and math.abs(a - b) < 1e-6
	end
	-- The locked target stands ahead (-Z) and is not in the list. A second foe stands 6 studs to the right (+X).
	local flank = { { 6, 0 } }
	local x, z = Strike.flankAim(1, 0, flank)
	check("input at a foe on the flank aims the strike at it", near(x, 1) and near(z, 0))
	local dx, dz = Strike.flankAim(1, -0.5, flank) -- about 27 degrees off the foe's bearing
	check("input within the cone still picks that foe, and aims at the foe itself", near(dx, 1) and near(dz, 0))
	check("circling the target with nobody there keeps the lock's aim", (Strike.flankAim(-1, 0, flank)) == nil)
	check("backing off with nobody behind keeps the lock's aim", (Strike.flankAim(0, 1, flank)) == nil)
	check("no move input keeps the lock's aim", (Strike.flankAim(0, 0, flank)) == nil)
	check("a foe beyond reach is ignored", (Strike.flankAim(1, 0, { { tracking.FlankReach + 1, 0 } })) == nil)
	local edge = math.rad(tracking.FlankCone + 5)
	check("input outside the cone is ignored", (Strike.flankAim(math.cos(edge), math.sin(edge), flank)) == nil)
	-- Two foes in the cone: the one nearest the input's bearing wins, not the nearer body.
	local ax, az = Strike.flankAim(1, 0, { { 3, 2.5 }, { 9, 0.5 } })
	check("of two foes the one the input points at wins", ax ~= nil and az ~= nil and near(ax, 9 / math.sqrt(81.25)) and near(az, 0.5 / math.sqrt(81.25)))
	check("a foe on top of the attacker is ignored", (Strike.flankAim(1, 0, { { 0, 0 } })) == nil)
	-- The locked target itself: pushing toward it never turns the strike to a bystander near that line.
	local bystander = { { 4, -9 } } -- about 24 degrees off straight ahead (-Z)
	check("the bystander is in the cone when the lock is not considered", (Strike.flankAim(0, -1, bystander)) ~= nil)
	check("walking in on the locked foe keeps the lock's aim", (Strike.flankAim(0, -1, bystander, 0, -8)) == nil)
	check("a distant lock dead ahead still keeps it", (Strike.flankAim(0, -1, bystander, 0, -40)) == nil)
	local bx = Strike.flankAim(4, -9, bystander, 0, -8)
	check("pointing nearer the bystander than the lock goes at the bystander", bx ~= nil and bx > 0)
	-- Two foes on one bearing: the nearer one, whichever is listed first.
	local t1 = Strike.flankAim(1, 0, { { 4, 3 }, { 4, -3 } })
	local t2 = Strike.flankAim(1, 0, { { 4, -3 }, { 4, 3 } })
	local n1x, n1z = Strike.flankAim(1, 0, { { 8, 0 }, { 3, 0 } })
	local _, m1z = Strike.flankAim(1, 0, { { 4, 3 }, { 4, -3 } })
	local _, m2z = Strike.flankAim(1, 0, { { 4, -3 }, { 4, 3 } })
	check("mirrored foes give the same pick in either list order", t1 ~= nil and t1 == t2 and m1z == m2z)
	check("two foes on one line: the strike still goes down that line", near(n1x, 1) and near(n1z, 0))

	-- A strike sent off the lock keeps the body until it is over (the camera's locked body turn reads this).
	local side = math.rad(60)
	check("an aim 60 degrees off the lock is off it, one 3 degrees off is not", Strike.offLock(side, 0) and not Strike.offLock(math.rad(3), 0))
	check("off-lock is measured the short way round", not Strike.offLock(math.rad(178), math.rad(-179)))
	check("no strike aim, no hold", Strike.heldAim(nil, "Startup", 0) == nil)
	check("the aim holds before the server shows the windup", Strike.heldAim(side, "Idle", 0.1) == side and Strike.heldAim(side, nil, 0.1) == side)
	check("it holds through windup, swing and recovery however long they run",
		Strike.heldAim(side, "Startup", 2) == side and Strike.heldAim(side, "Active", 2) == side and Strike.heldAim(side, "Recovery", 2) == side)
	check("back in neutral after the strike, the body returns to the lock", Strike.heldAim(side, "Idle", Strike.AimHold + 0.01) == nil)
	check("a stun, a guard or a dodge gives the body back at once",
		Strike.heldAim(side, "Hitstun", 0.05) == nil and Strike.heldAim(side, "Blocking", 0.05) == nil and Strike.heldAim(side, "Dashing", 0.05) == nil)
	-- A player's combo follow-up turns by the weapon's weight; a long pause still earns the shared rate.
	local function degrees(weapon: string, elapsed: number): number
		return math.deg(Strike.linkBudget(Weapons.get(weapon).Weight, elapsed))
	end
	check("an unarmed string may turn 90 degrees between blows", near(degrees("Unarmed", 0), 90))
	check("a Jian string 72, a Dao string 63", near(degrees("Jian", 0), 72) and near(degrees("Dao", 0), 63))
	check("a Guandao holds to the 30 degree minimum", near(degrees("Guandao", 0), tracking.LinkTurnMin))
	check("a long pause in recovery still earns the shared turn rate", near(degrees("Guandao", 0.5), tracking.StartupTurnRate * 0.5))
	check("the shared turn step in recovery is the startup rate (what an enemy's follow-up gets)", near(math.deg(Strike.turnStep("Recovery", 0, 0, 0.1)), tracking.StartupTurnRate * 0.1))
end

-------------------------------------------------------------------------------------------------
-- 7. Boss contacts resolved after a defender grace (the `held` argument)
-------------------------------------------------------------------------------------------------

do
	local at = T0 + 5
	local late = at + 0.05 -- the server resolves the contact 50 ms after it happened
	local function fresh(): (any, any)
		return Combat.new(-100, "Jian", T0), Combat.new(1, "Jian", T0)
	end
	local function heldAt(state: string): any
		return { At = at, State = state, Invulnerable = false }
	end
	-- A deflect pressed 30 ms before the contact, whose packet arrived after it.
	local boss, f = fresh()
	assert(Combat.tryDeflect(f, at + 0.03, at - 0.03))
	check("a deflect pressed before a boss thrust but arriving after it deflects",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousThrust", true, {}, heldAt("Idle")) == "Deflected")
	-- The press and the stamp both matter: the same press against a stamp 300 ms earlier is far too late.
	boss, f = fresh()
	assert(Combat.tryDeflect(f, at + 0.03, at - 0.03))
	check("the same press does not deflect a contact stamped 300 ms before it",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousThrust", true, {}, { At = at - 0.33, State = "Idle", Invulnerable = false }) ~= "Deflected")
	-- A press stamped after the contact changes nothing, and does not turn into a block either.
	boss, f = fresh()
	assert(Combat.tryDeflect(f, at + 0.03, at + 0.02))
	local hp = f.ActiveHP
	check("a deflect pressed after the contact does not deflect it",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousThrust", true, {}, heldAt("Idle")) ~= "Deflected" and f.ActiveHP < hp)
	boss, f = fresh()
	assert(Combat.tryDeflect(f, at + 0.03, at + 0.02))
	check("nor does that late guard block a barrage that met an open fighter",
		Combat.applyBossAttack(boss, f, late, 30, 40, "Barrage", true, {}, heldAt("Idle")) == "Hit")
	-- A dash pressed before the contact, started after it.
	boss, f = fresh()
	assert(Combat.tryDash(f, "Dash", at + 0.03, 1, 0, nil, at - 0.02))
	check("a dash pressed before a boss sweep but arriving after it evades",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousSweep", true, {}, heldAt("Idle")) == "Whiff")
	boss, f = fresh()
	assert(Combat.tryDash(f, "Dash", at + 0.03, 1, 0, nil, at + 0.02))
	check("a dash pressed after the contact does not", Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousSweep", true, {}, heldAt("Idle")) ~= "Whiff")
	-- A guard that was up at the contact and dropped during the hold still blocks.
	boss, f = fresh()
	assert(Combat.setGuard(f, true, at - 0.3))
	assert(f.State == "Blocking")
	Combat.setGuard(f, false, at + 0.01)
	assert(Combat.tryAttack(f, "Light", at + 0.02) and f.Move ~= nil)
	check("a guard held at the contact blocks, though it was dropped for a swing since",
		Combat.applyBossAttack(boss, f, late, 30, 40, "Barrage", true, {}, heldAt("Blocking")) == "Blocked"
			and f.State == "Blockstun" and f.Move == nil)
	-- Invulnerability is the contact's, not the present's.
	boss, f = fresh()
	Combat.cinematic(f, at + 0.02, 1.2)
	check("invulnerability gained after the contact does not escape it",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousSweep", true, {}, heldAt("Idle")) == "Hit")
	boss, f = fresh()
	check("invulnerability at the contact still does",
		Combat.applyBossAttack(boss, f, late, 30, 40, "PerilousSweep", true, {}, { At = at, State = "Idle", Invulnerable = true }) == "Whiff")
	-- A worse stun taken during the hold stays.
	boss, f = fresh()
	f.State, f.StateStart, f.StateEnd = "GuardBroken", at + 0.02, at + 0.02 + Settings.Stun.GuardBroken
	local hpBefore = f.ActiveHP
	check("a block judged at the contact does not shorten a guard break taken since",
		Combat.applyBossAttack(boss, f, late, 30, 40, "Barrage", true, {}, heldAt("Blocking")) == "Blocked"
			and f.State == "GuardBroken" and f.StateEnd > late + 1 and f.ActiveHP < hpBefore)
end

-- 8. A heavy from the weapon's Alternates, given to one fighter through its stats.
do
	local function near(x: number, y: number): boolean
		return math.abs(x - y) < 1e-6
	end
	local unarmed = Weapons.get("Unarmed")
	local palm = unarmed.Moves.Unarmed_HangingPalm
	check("the hanging palm is an Unarmed heavy beside the weapon's own", palm ~= nil and palm.Kind == "Heavy" and unarmed.Heavy.Id == "Unarmed_Heavy")
	local timing = palm.Timing
	check("it hangs 66 ticks, lands over 3 and recovers in 24", timing.StartupFrames == 66 and timing.ActiveFrames == 3 and timing.RecoveryFrames == 24)
	check("contact at 1.100 s, active end at 1.150 s, recovery end at 1.550 s",
		near(timing.StartupSeconds, 1.1) and near(timing.StartupSeconds + timing.ActiveSeconds, 1.15) and near(timing.TotalSeconds, 1.55))
	check("it can be guarded and deflected, and carries no armour", palm.Deflectable and not palm.Unblockable and not palm.HyperArmor)
	check("it hits as the elbow does", palm.BaseDamage == unarmed.Heavy.BaseDamage and palm.PostureDamage == unarmed.Heavy.PostureDamage
		and palm.Reach == unarmed.Heavy.Reach and palm.Arc == unarmed.Heavy.Arc)

	local plain = Combat.new(-1, "Unarmed", T0)
	check("a fighter without the opt-in throws the elbow", plain.HeavyMove == nil and Combat.selectMove(plain, "Heavy", T0).Id == "Unarmed_Heavy")

	local monk = Combat.new(-2, "Unarmed", T0)
	Combat.applyStats(monk, { MaxHP = 85, HeavyMove = "Unarmed_HangingPalm" }, true)
	check("a fighter given the palm throws it", Combat.selectMove(monk, "Heavy", T0).Id == "Unarmed_HangingPalm")
	check("its lights are the weapon's", Combat.selectMove(monk, "Light", T0).Id == "Unarmed_L1")
	assert(Combat.tryAttack(monk, "Heavy", T0))
	check("the palm is the move it starts", monk.State == "Startup" and monk.Move.Id == "Unarmed_HangingPalm")
	local snap = Combat.unpack(Combat.pack(monk, T0 + TICK))
	check("the snapshot names the palm", snap ~= nil and snap.Move == "Unarmed_HangingPalm")
	-- Sampled half a tick after each boundary, so the comparison never sits on one.
	local seen = {}
	for k = 0, 94 do
		Combat.step(monk, T0 + (k + 0.5) * TICK, TICK, nil)
		seen[k] = monk.State
	end
	check("startup through tick 65, active for ticks 66 to 68, recovery to tick 92, then idle",
		seen[65] == "Startup" and seen[66] == "Active" and seen[68] == "Active" and seen[69] == "Recovery" and seen[92] == "Recovery" and seen[93] == "Idle")

	Combat.applyStats(monk, { MaxHP = 85 }, false)
	check("later stats that do not name a heavy keep it", monk.HeavyMove == "Unarmed_HangingPalm")
	check("a move that is not a heavy of the weapon is refused",
		not pcall(Combat.applyStats, Combat.new(-3, "Unarmed", T0), { HeavyMove = "Unarmed_L1" }, true)
			and not pcall(Combat.applyStats, Combat.new(-4, "Jian", T0), { HeavyMove = "Unarmed_HangingPalm" }, true))
	Combat.forceWeapon(monk, "Jian")
	check("after a weapon swap the new weapon's own heavy is thrown", Combat.selectMove(monk, "Heavy", T0 + 2).Id == Weapons.get("Jian").Heavy.Id)
	for _, id in Weapons.WeaponKeys do
		local w = Weapons.get(id)
		check(id .. " keeps its own heavy as the default", Weapons.moveForKind(w, "Heavy", nil) == w.Heavy)
	end

	-- The world's rows: the server hands a foe's Stats table to applyStats as it is written.
	local World = require("../src/shared/WorldDefinitions")
	local row = World.Mobs.CorruptWanderingMonk
	local spawned = Combat.new(-5, row.Weapon, T0)
	Combat.applyStats(spawned, row.Stats, true)
	check("the Oath-Bound Monk's row gives him the palm", row.Stats.HeavyMove == "Unarmed_HangingPalm"
		and Combat.selectMove(spawned, "Heavy", T0).Id == "Unarmed_HangingPalm" and spawned.MaxHP == row.Stats.MaxHP)
	local named, sound = {}, true
	for id, mob in World.Mobs do
		local heavy = mob.Stats.HeavyMove
		if heavy ~= nil then
			table.insert(named, id)
			local move = Weapons.get(mob.Weapon).Moves[heavy]
			sound = sound and move ~= nil and move.Kind == "Heavy"
		end
	end
	check("he is the only foe with a heavy of his own, and every named heavy belongs to its weapon",
		sound and #named == 1 and named[1] == "CorruptWanderingMonk")
end

print(string.format("combat styles: %d passed, %d failed", passed, failed))
if failed > 0 then error("combat styles failed") end
