--!nonstrict
-- The server catches an error in its step and goes on: a boss then stands still, and every foe after him with him, while nothing says so (Anselm, 26 Dec 2026).
-- The simulator catches nothing and holds positions as the game does, so here every boss is fought through, in each of his forms, against somebody who
-- answers and somebody who runs: one error anywhere in his step fails this suite, and so does a boss who throws no blow at all.
local Sim = require("./an_sim")
local P = require("./an_players")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name, detail) end
end

local function through(name: string, key: string, attributes: { [string]: any })
	local boss = Sim.World.Bosses[key]
	for _, kind in { "Skilled", "RunsEdge" } do
		local blows, form = 0, 1
		local act = P.make(kind, Sim, nil, 3)
		local worked, problem = pcall(Sim.fight, { Key = key, Boss = boss, Seed = 1, Seconds = if kind ~= "Skilled" then 20 elseif key == "SovereignWu" then 90 else 45, Stats = Sim.level(if kind == "Skilled" then 60 else 6), Both = true, Immortal = true, Attributes = attributes, Policy = function(fight, player, now)
			act(fight, player, now)
			for _, foe in fight.Foes do form = math.max(form, foe.E.Model:GetAttribute("AsuraBossPhase") or 1) end
			blows = #fight.Cues
		end })
		check(name .. ", " .. kind .. ": no step of his fails", worked, problem)
		check(name .. ", " .. kind .. ": he strikes", blows > 0, blows)
		if kind == "Skilled" then check(name .. ": seen in every form", form == #boss.Phases, form) end
	end
end
for key in Sim.World.Bosses do through(key, key, {}) end
through("Anselm's new first form", "GrandmasterShen", { AsuraAnselmStrings = true, AsuraAnselmNew = "Unbroken Split Lights Rising TurningStaff TurningTide" })

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error("test_boss_steps_whole failed") end
