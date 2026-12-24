--!nonstrict
-- A boss with a blade shorter than his fight was built for (Voss, 24 Dec 2026): StepIn. He begins to warn as far off as before, walks in
-- while he warns, stands, and cuts. Off for every boss until its data names the studs.
-- Run from the project root: python3 tools/lune_compat.py tools/test_boss_step.luau
local fs = require("@lune/fs")
local Vector3 = require("@lune/roblox").Vector3
local Sim = require("./foe_sim")
local Players = require("./foe_players")
local Bodies = require("../src/shared/BossBodies")
local Buffer = require("../src/simulation/InputBuffer")
local SOURCE = fs.readFile("src/server/Services/AIService.luau")
local TICK = Sim.TICK
local passed, failed = 0, 0
local function check(name, ok, got)
	if ok then passed += 1 else failed += 1; print("FAIL " .. name .. (if got ~= nil then " (" .. tostring(got) .. ")" else "")) end
end

-- 1. How far he may go: shortened for his partner and the court's edge, never turned.
local near = function(a, b) return math.abs(a - b) < 0.26 end
check("alone he goes the whole way", Bodies.stride(0, 0, 0, -1, 3.4, nil, nil) == 3.4)
check("he stops where he would come too near his partner", near(Bodies.stride(0, 0, 0, -1, 3.4, { x = 0, z = -10, gap = 8 }, nil), 2))
check("already too near, he may still walk away from him", Bodies.stride(0, 0, 0, 1, 3.4, { x = 0, z = -4, gap = 8 }, nil) == 3.4)
check("but not closer", Bodies.stride(0, 0, 0, -1, 3.4, { x = 0, z = -4, gap = 8 }, nil) == 0)
check("the court's edge holds him", near(Bodies.stride(0, 0, 0, 1, 3.4, nil, { x = 0, z = 0, hx = 50, hz = 2 }), 2))
for _, boss in Sim.World.Bosses do check(boss.Id .. " stands and cuts as before", (boss :: any).StepIn == nil) end

-- AIService's own lines that make the second of a pair out of the first.
do
	local from = string.find(SOURCE, "local partnerBoss = table.clone(boss)", 1, true)
	local to = string.find(SOURCE, "local ally = newAgent(partnerId", from, true)
	local make = require("@lune/luau").load("local boss, opening, partner = ...\n" .. string.sub(SOURCE, from, to - 1) .. "\nreturn partnerBoss", { debugName = "partner" })
	local boss = { Id = "Pair", StepIn = 3.4 }
	local other = make(boss, { AI = {} }, {})
	check("one brother's step is not the other's", other.StepIn == nil and other.Id == "Pair" and boss.StepIn == 3.4)
	other = make(boss, { AI = {} }, { StepIn = 1 })
	check("he may have his own", other.StepIn == 1)
end

-- 2. The real decide() with a glaive bearer in Voss's place.
-- `strikes`: the player cuts at him while he walks in, so he guards, deflects or reels in the middle of his step.
local function bout(seed, stepIn, bonus, strikes)
	local s = { Swings = 0, Moving = 0, Far = 0, Most = 0, Short = 0, Broken = 0 }
	local last, lastAt, step, struck = nil, nil, nil, nil
	Sim.fight({ Source = SOURCE, New = false, Mob = "HollowBellWarden", Seed = seed, Seconds = 25, PlayerStats = { MaxHP = 1500 }, Setup = function(f)
		local agent = f.Agents[-1001]
		agent.Boss = { Id = "Probe", Archetype = "Duo", StepIn = stepIn, Arena = { Center = Vector3.new(0, 0, 0), Size = Vector3.new(180, 100, 180) } }
		f.Entities[-1001].Fighter.ReachBonus = bonus
	end, Policy = function(f, player, now)
		local foe, agent = f.Entities[-1001], f.Agents[-1001]
		local away = player.Root.Position - foe.Root.Position
		-- His blow is over and the next is not pressed yet: the player stands 9.3 studs off again.
		if struck and foe.Fighter.State == "Idle" and not agent.Pending and Buffer.count(foe.Buffer, now) == 0 then
			struck = nil
			player.Root.Position = foe.Root.Position + away.Unit * 9.3
		end
		local gap = (foe.Root.Position - player.Root.Position).Magnitude
		player.Fighter.ActiveHP, player.Fighter.Posture, foe.Fighter.ActiveHP = player.Fighter.MaxHP, 0, foe.Fighter.MaxHP
		if agent.Pending and agent.Pending ~= last then last = agent.Pending; s.Far = math.max(s.Far, gap) end
		if foe.Fighter.State == "Startup" and foe.Fighter.MoveStart ~= lastAt then
			lastAt, struck = foe.Fighter.MoveStart, true
			s.Swings += 1
			s.Most = math.max(s.Most, gap)
			if gap > 7 + 0.3 then s.Short += 1 end
			local v = foe.Root.AssemblyLinearVelocity
			if Vector3.new(v.X, 0, v.Z).Magnitude > 1 then s.Moving += 1 end
		end
		if step and not agent.Step and now < step.Till - Sim.TICK / 2 then s.Broken += 1 end
		if strikes and agent.Step and not step then f.Characters.PushIntent(1, "Light") end
		step = agent.Step
	end })
	return s
end
local swings, broken, cuts, fell = 0, 0, 0, 0
for seed = 1, 6 do
	local today, short = bout(seed, nil, 0), bout(seed, 3.4, -3.5)
	check("today he cuts", today.Swings > 0)
	check("he begins to warn as far off as today", short.Far > 7.5 and short.Far <= 10.3, short.Far)
	check("and stands within his own reach when he cuts", short.Most <= 7 * 0.95 + 0.3, short.Most)
	check("still, not on the move", short.Moving == 0, short.Moving)
	swings += short.Swings
	local struck = bout(seed, 3.4, -3.5, true)
	broken += struck.Broken
	cuts += struck.Swings
	fell += struck.Short
end
check("he cuts often enough", swings >= 12, swings)
check("a player who strikes into his step stops it", broken >= 6, broken)
check("and he closes in all the same: his blow still reaches", fell <= cuts * 0.1, fell .. " of " .. cuts .. " cut short")
print(string.format("boss step: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss step failed") end
