--!nonstrict
-- The Twin Sentinels take turns on one player (24 Dec 2026). Before, 777 of 904 double hits were one brother's named attack with the other's ordinary
-- swing inside it, and a careful player beat the pair 8 times in 100. AIService's own code, with two foes in the brothers' place (foe_sim: Pair, Named).
-- Run from the project root: python3 tools/lune_compat.py tools/test_twins_turns.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Sim = require("./foe_sim")
local Spacing = require("../src/shared/MobSpacing")
local Rules = require("../src/shared/BossEncounterRules")
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local VOSS, BULWARK = -1001, -1002
local passed, failed = 0, 0
local function check(name, ok, got)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if got ~= nil then " (" .. tostring(got) .. ")" else "")) end
end

-- One fight against a player who stands still. `named`: seconds into the fight -> whether Voss is in a named attack. `falls`: when he falls.
-- `split`: the Bulwark is on a second player, off to the side.
local function bout(seed, named, falls, split)
	local out = { Warned = {}, Swung = {}, Soonest = math.huge } -- { who, when }; Soonest: from standing again to Voss's next warning
	local raw, began, startedAt, stood, busy = {}, nil, {}, nil, false
	Sim.fight({ Source = SOURCE, Mob = "TollCaptain", Count = 2, Seed = seed, Seconds = 40, PlayerStats = { MaxHP = 1500 }, Pair = true,
		Named = function(id, _, _, _, _, now) return id == VOSS and began ~= nil and named(now - began) end,
		Setup = function(f)
			for id, agent in f.Agents do agent.Boss, agent.Phase, agent.Allowed = { Id = "Pair", Archetype = "Duo" }, 1, { [1] = true } end
			if split then
				f.Entities[2] = f.Body(2, "Jian", 30, 0, { MaxHP = 1500 })
				f.Agents[BULWARK].Target, f.Agents[BULWARK].Allowed = 2, { [2] = true }
			end
		end,
		Policy = function(f, player, now)
			began = began or now
			local t = now - began
			player.Fighter.ActiveHP, player.Fighter.Posture = player.Fighter.MaxHP, 0
			for _, id in { VOSS, BULWARK } do
				local e = f.Entities[id]
				if falls and id == VOSS and t >= falls then e.Fighter.State, e.Fighter.ActiveHP = "KO", 0 end
				local tell = e.Model.Attributes.AsuraTelegraph
				if tell and tell ~= raw[id] then
					table.insert(out.Warned, { id, t })
					if id == VOSS and stood then out.Soonest = math.min(out.Soonest, t - stood) end
				end
				if id == VOSS then
					if e.Fighter.State ~= "Idle" then busy, stood = true, nil elseif busy then busy, stood = false, t end
				end
				raw[id] = tell
				if e.Fighter.State == "Startup" and e.Fighter.MoveStart ~= startedAt[id] then
					startedAt[id] = e.Fighter.MoveStart
					table.insert(out.Swung, { id, t })
				end
			end
		end })
	return out
end
local function count(list, who, from, to)
	local n = 0
	for _, x in list do if x[1] == who and x[2] >= from and x[2] < to then n += 1 end end
	return n
end

-- 1. While one brother's named attack runs, and for a breath after it, the other opens nothing. Before and after it he does.
local into, outside, both, apart, share = 0, 0, 0, 0, { [VOSS] = 0, [BULWARK] = 0 }
for seed = 1, 6 do
	local r = bout(seed, function(t) return t % 8 >= 4 and t % 8 < 7 end)
	for start = 4, 36, 8 do
		into += count(r.Warned, BULWARK, start + 0.05, start + 3 + Spacing.TurnGap - 0.05)
		outside += count(r.Warned, BULWARK, start + 3 + Spacing.TurnGap - 0.05, start + 8 + 0.05)
	end
	-- 2. And their ordinary swings do not begin together.
	local free = bout(seed, function() return false end)
	for i, a in free.Swung do
		share[a[1]] += 1
		for j = i + 1, #free.Swung do
			local b = free.Swung[j]
			if a[1] ~= b[1] then if math.abs(a[2] - b[2]) < 0.35 then both += 1 end; apart += 1; break end
		end
	end
end
check("no swing is opened into a brother's named attack", into == 0, into)
check("between them he strikes as ever", outside >= 10, outside)
check("neither keeps the turn for himself", math.min(share[VOSS], share[BULWARK]) >= 0.3 * (share[VOSS] + share[BULWARK]), share[VOSS] .. " and " .. share[BULWARK])
check("the brothers' own swings do not begin together", both <= apart * 0.03 and apart >= 20, both .. " of " .. apart)

-- 3. One of them has fallen, in the middle of his named attack: the other waits for nobody.
local alone, longest = 0, 0
for seed = 1, 6 do
	local r = bout(seed, function(t) return t >= 10 end, 14)
	local last = 14
	for _, x in r.Warned do
		if x[1] == BULWARK and x[2] >= 14 then alone += 1; longest = math.max(longest, x[2] - last); last = x[2] end
	end
	check("while his brother's attack ran he held back", count(r.Warned, BULWARK, 10.05, 14) == 0, count(r.Warned, BULWARK, 10.05, 14))
end
check("then he fights on alone", alone >= 30, alone)
check("without a long wait for a ghost", longest < 6, longest)

-- 3b. Each of them on a player of his own: neither waits for a brother who cannot take his turn.
for seed = 1, 4 do
	local r = bout(seed, function() return false end, nil, true)
	check("with his brother on another player he waits for nobody", r.Soonest < Spacing.TurnGap, r.Soonest)
	check("both fight on", count(r.Warned, VOSS, 0, 40) >= 8 and count(r.Warned, BULWARK, 0, 40) >= 8, count(r.Warned, VOSS, 0, 40) .. " and " .. count(r.Warned, BULWARK, 0, 40))
end

-- 4. A ring is its caster's blow until it has run out (BossAttackService.lastImpact), also once he has been let go.
local service = fs.readFile("src/server/Services/BossAttackService.luau")
local from = string.find(service, "function Service.lastImpact", 1, true)
local to = string.find(service, "local function wyrmHits", from, true)
local cut = string.find(service, "local function lastCut", 1, true) -- the helper it counts with
local env = { Service = {}, Rules = Rules, released = {}, active = {} }
luau.load(string.sub(service, cut, string.find(service, "local function brace", cut, true) - 1) .. string.sub(service, from, to - 1), { debugName = "lastImpact", environment = env })()
local function last(attack) env.active[1] = { Attack = attack, Impact = 10 }; return env.Service.lastImpact(1) end
check("the hammer's ring counts until it has run out", math.abs(last({ Kind = "Shockwave", Radius = 65, Speed = 26 }) - 12.5) < 1e-6, last({ Kind = "Shockwave", Radius = 65, Speed = 26 }))
check("a ring without a speed of its own runs at 36", math.abs(last({ Kind = "Shockwave", Radius = 72 }) - 12) < 1e-6)
check("a thrust ends with its last stab", math.abs(last({ Kind = "PerilousThrust", Radius = 30, Repeats = 3, Interval = 0.7 }) - 11.4) < 1e-6, last({ Kind = "PerilousThrust", Radius = 30, Repeats = 3, Interval = 0.7 }))
check("a ring he is let go of keeps the same end", string.find(service, "Last = Service.lastImpact(id)", 1, true) ~= nil)

print(string.format("twins turns: %d passed, %d failed", passed, failed))
if failed > 0 then error("twins turns failed") end
