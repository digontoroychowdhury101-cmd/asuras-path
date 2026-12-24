--!nonstrict
-- A boss answers a spell he sees (SpellDodge), and never by a hidden miss: he springs aside, sets his guard or leaves the ground, a person's time
-- after the cast begins, for half the casts, and with his switch off not at all. The real rule, AIService's own function, the real casts and the
-- real dash and guard of CombatRules. No Studio.
-- Run from the project root: python3 tools/lune_compat.py tools/test_spell_dodge.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Scene = require("./rig_scene")
local Combat = require("../src/simulation/CombatRules")
local Spells = require("../src/simulation/SpellSchema")
local SpellRules = require("../src/simulation/SpellRules")
local Settings = require("../src/shared/CombatSettings")
local World = require("../src/shared/WorldDefinitions")
local Dodge = require("../src/shared/SpellDodge")
local V3 = Scene.V3
local passed, failed = 0, 0
local function check(name, ok, got)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if got ~= nil then " (" .. tostring(got) .. ")" else "")) end
end
local function between(path, from, to)
	local source = string.gsub(fs.readFile(path), "\r\n", "\n")
	local i = assert(string.find(source, from, 1, true), from)
	return string.sub(source, i, assert(string.find(source, to, i, true), to) - 1)
end

local TICK = 1 / 60
local on, people, roused = true, {}, 0
local Characters = { GetEntity = function(id) return people[id] end }
function Characters.PushIntent(id, action, _, x, z)
	if action == "Dash" then Combat.tryDash(people[id].Fighter, "Dash", people.Now, x, z, {}, people.Now) end
end
function Characters.SetGuard(id, held) return Combat.setGuard(people[id].Fighter, held, people.Now) end
local answers = luau.load(between("src/server/Services/AIService.luau", "local function answersSpell(", "local function updateWyrm(") .. "\nreturn answersSpell", {
	debugName = "AIService", environment = { workspace = { GetAttribute = function(_, k) return k == "AsuraSpellDodge" and on end }, Characters = Characters, SpellDodge = Dodge,
		Settings = Settings, BossAttacks = { rouse = function() roused += 1; return true end }, flat = function(v) return V3.new(v.X, 0, v.Z) end,
		flatUnit = function(v) local m = math.sqrt(v.X * v.X + v.Z * v.Z); return if m > 1e-5 then V3.new(v.X / m, 0, v.Z / m) else V3.zero end } })()

-- One spell cast at a boss who stands free, `gap` studs off. Returns the seconds from the cast to his answer, the answer, and both fighters.
local function cast(key, spell, gap, seed, options)
	options = options or {}
	local boss = World.Bosses[key]
	local weapon = options.Weapon or boss.Phases[1].Weapon
	local scale = boss.Scale or 1
	local you, him = Combat.new(1, "Jian", 0), Combat.new(-7, weapon, 0)
	him.MaxStamina, him.Stamina = 300, 300
	local way = if options.Behind then 1 else -1
	people = { Now = 0, [1] = { Id = 1, Fighter = you, Root = { Position = V3.new(0, 3, -gap) } },
		[-7] = { Id = -7, Fighter = him, Root = { Position = V3.new(0, 3, 0), CFrame = { LookVector = V3.new(0, 0, way) } }, Model = { GetScale = function() return scale end } } }
	local state = (seed * 48271 + 11) % 2147483647
	him.RootUntil = options.Rooted or him.RootUntil
	local agent = { Id = -7, Target = 1, Mode = options.Mode or "Engage", DodgeRested = options.Rested, Rng = { NextNumber = function()
		state = state * 48271 % 2147483647
		return state / 2147483647
	end } }
	you.Qi = 100
	local made = assert(SpellRules.begin(you, spell, 0, {}, nil))
	for i = 0, 600 do
		people.Now = i * TICK
		agent.TacticsBusy = options.Busy ~= nil and people.Now >= options.Busy[1] and people.Now < options.Busy[2]
		if options.Broken and people.Now >= options.Broken then you.Cast = nil end
		local how = answers(agent, boss, people[-7], people.Now)
		if how then return people.Now, how, him, made, agent end
	end
	return nil, nil, him, made, agent
end
local function share(key, spell, gap, options)
	local n, soonest = 0, math.huge
	for seed = 1, 400 do
		local at = cast(key, spell, gap, seed * 7919, options)
		if at then n += 1; soonest = math.min(soonest, at) end
	end
	return n / 400, soonest
end

-- D-01 half of the casts, never sooner than a person could
for _, row in { { "VenerableBaize", "Aside" }, { "GrandmasterShen", "Aside" }, { "SovereignWu", "Aside" }, { "SlumberingTitan", "Brace" }, { "AzureWyrm", "Rise" } } do
	local key, want = row[1], row[2]
	local part, soonest = share(key, "HeavenlyLightningSpear", 40)
	check(`D-01 {key} answers about half the spears he sees`, part > 0.4 and part < 0.6, part)
	check(`D-01 {key} never before 0.35 s`, soonest >= Dodge.Sight - 1e-6, soonest)
	local how
	for seed = 1, 20 do if not how then _, how = cast(key, "HeavenlyLightningSpear", 40, seed) end end
	check(`D-01 {key} goes {want}`, how == want, how)
end
do
	local how
	for seed = 1, 20 do if not how then _, how = cast("TwinSentinels", "HeavenlyLightningSpear", 40, seed, { Weapon = "IronBullMaul" }) end end
	check("D-01 the Bulwark stands behind his shield", how == "Brace", how)
end

-- D-02 what he does not answer
check("D-02 the palm lands before anybody could move", share("VenerableBaize", "ThunderclapPalm", 7) == 0)
check("D-02 a spell begun behind his back", share("VenerableBaize", "HeavenlyLightningSpear", 40, { Behind = true }) == 0)
check("D-02 a spell that cannot reach him", share("VenerableBaize", "DragonsMaw", 60) == 0)
check("D-02 a second one inside five seconds", share("VenerableBaize", "HeavenlyLightningSpear", 40, { Rested = 11 }) == 0)
check("D-02 a spell that hurts nobody", share("VenerableBaize", "JadeAegis", 10) == 0)
check("D-02 one begun while his own blow is on its way", share("VenerableBaize", "HeavenlyLightningSpear", 40, { Busy = { 0, 0.15 } }) == 0)
check("D-02 one begun in his opening, however slow", share("VenerableBaize", "CelestialSupernova", 8, { Busy = { 0, 1 } }) == 0)
check("D-02 a boss who has not found the player yet", share("VenerableBaize", "HeavenlyLightningSpear", 40, { Mode = "Alert" }) == 0)
check("D-02 a cast that was broken off", share("VenerableBaize", "CelestialSupernova", 8, { Broken = 1 }) == 0)
do
	local near, busy = share("VenerableBaize", "HeavenlyLightningSpear", 40, { Mode = "Combat" }), share("VenerableBaize", "CelestialSupernova", 8, { Busy = { 0.5, 2 } })
	check("D-02 near him as well as far off", near > 0.4 and near < 0.6, near)
	check("D-02 a slow spell he saw begin, though he struck once in between", busy > 0.4 and busy < 0.6, busy)
	local _, _, held = cast("VenerableBaize", "HeavenlyLightningSpear", 40, 7919, { Rooted = 99 })
	check("D-02 rooted he stays, and nothing is left over for his next dodge", share("VenerableBaize", "HeavenlyLightningSpear", 40, { Rooted = 99 }) == 0 and held.StepScale == nil)
end
on = false
check("D-02 nothing at all with the switch off", share("VenerableBaize", "HeavenlyLightningSpear", 40) == 0)
on = true

-- D-03 a slow spell is answered as it comes down, not as it begins
do
	local checked = 0
	for _, id in Spells.Order do
		local s = Spells.get(id)
		if s.Startup < 200 or s.Damage <= 0 then continue end
		for seed = 1, 20 do
			local at, _, _, made = cast("VenerableBaize", id, 8, seed)
			if at then checked += 1; check(`D-03 {id}: he waits for it`, at >= made.Release - Dodge.Lead.Aside - TICK, at) end
		end
	end
	check("D-03 a slow spell was seen", checked > 0, checked)
end

-- D-04 no hidden miss: all through the spring he can be struck, and it takes him well clear of where he stood; behind his guard he is hurt a little
do
	local at, him
	for seed = 1, 20 do if not at then at, _, him = cast("VenerableBaize", "HeavenlyLightningSpear", 40, seed) end end
	check("D-04 he springs", him.State == "Dashing" and him.DashDistance > 10, him.State)
	check("D-04 straight to the side", math.abs(him.DashDirX) > 0.99, him.DashDirX)
	local struck = 0
	for i = 0, 12 do
		local copy = table.clone(him)
		if Combat.applyArea(Combat.new(1, "Jian", 0), copy, at + i * TICK, 20, 10, false, true, {}) == "Hit" then struck += 1 end
	end
	check("D-04 he can be struck in every moment of it", struck == 13, struck)
	local meets = false
	for seed = 1, 20 do
		local _, how, _, made, agent = cast("SlumberingTitan", "EmberCataclysm", 25, seed)
		if how then meets = agent.GuardUntil > made.Release + Spells.get("EmberCataclysm").Delay end
	end
	check("D-04 his guard is still up when the first pillar rises", meets)
	local guard
	for seed = 1, 20 do if not guard or guard.State ~= "Blocking" then _, _, guard = cast("SlumberingTitan", "HeavenlyLightningSpear", 40, seed) end end
	check("D-04 Cairn's guard is up", guard.State == "Blocking", guard.State)
	local before = guard.ActiveHP
	local out = Combat.applyArea(Combat.new(1, "Jian", 0), guard, 1, 20, 10, false, true, {})
	check("D-04 a spell on his guard is told as a block and still hurts", out == "Blocked" and guard.ActiveHP < before, out)
end

-- D-05 Skarn's rest: its first second belongs to the player, and he never flies twice running
do
	local active, finished, skies = {}, 0, {}
	local Service = luau.load("local Service = {}\n" .. between("src/server/Services/BossAttackService.luau", "function Service.rouse(", "function Service.start(") .. "\nreturn Service",
		{ debugName = "rouse", environment = { active = active, skies = skies, finish = function(id) active[id] = nil; finished += 1 end } })()
	local function rest(move, since) active[-7] = { Wyrm = { Move = { Id = move, Rest = 2 }, Resting = true, Ends = 2 - since } }; return Service.rouse(-7, 0, Dodge.Opening) end
	check("D-05 half a second into his rest he stays", not rest("AzureTail", 0.5))
	check("D-05 later he goes", rest("AzureTail", 1.1) and finished == 1)
	skies[-7] = { Live = { {} } }
	check("D-05 not while his marks lie on the floor", not rest("AzureTail", 1.1))
	skies[-7] = nil
	check("D-05 not straight after a flight", not rest("Orbit", 1.1))
	active[-7] = { Wyrm = { Move = { Id = "AzureTail", Rest = 2 }, Resting = true, Ends = 0.5, Bite = {} } }
	check("D-05 not once he has begun to bite", not Service.rouse(-7, 0, Dodge.Opening))
	active[-7] = { Wyrm = { Move = { Id = "AzureTail" }, Ends = 1 } }
	check("D-05 today's Skarn, without the storm's rest, is left alone", not Service.rouse(-7, 0, Dodge.Opening))
	check("D-05 nothing to end", not Service.rouse(-9, 0, Dodge.Opening))
end

-- D-06 the server forgets a cast that is broken off, and keeps one that was let go: its spell is still in the air
do
	local step = luau.load("return function(now) " .. between("src/server/Services/MagicService.luau", "for id,p in pending do", "Effects.step(now,dt)") .. " end",
		{ debugName = "pending", environment = { pending = people, Characters = { GetActor = function(id) return people[id].Actor end, Cue = function() end },
			Rules = { valid = function(_, c) return not c.Off end }, Effects = { release = function() end } } })()
	for _, off in { true, false } do
		table.clear(people)
		local f = { Cast = { Off = off, Release = 1 } }
		people[1] = { Actor = { Fighter = f }, Fighter = f, Cast = f.Cast }
		step(2)
		check("D-06 " .. (if off then "broken off" else "let go"), people[1] == nil and (f.Cast == nil) == off)
	end
end
print(string.format("spell dodge: %d passed, %d failed", passed, failed))
if failed > 0 then error("test_spell_dodge failed") end
