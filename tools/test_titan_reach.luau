--!nocheck
-- Cairn must reach whoever stands still before him (25 Dec 2026: in film 615 he struck nobody at his feet for 16 s).
-- AIService's own source walks and strikes; the body stops a little short of its goal, as Humanoid:MoveTo does. Roblox names no
-- figure for that; reports go up to 1.5 studs. A goal is only given anew when it has moved 0.75 studs or after 4 s (CharacterService.MoveTo).
-- Not modelled: his great moves, pillars, the floor, his turning. No Studio, nothing drawn.
local fs = require("@lune/fs")
local Vector3 = require("@lune/roblox").Vector3
local Sim = require("./foe_sim")
local Bodies = require("../src/shared/BossBodies")
local boss = Sim.World.Bosses.SlumberingTitan
local source = fs.readFile("src/server/Services/AIService.luau")

local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name, detail) end
end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local SECONDS = 26 -- six to walk 45 studs, then 20 to count
-- short: how far from its goal the body stops. drift: the player shifts his feet by this much once, after 6 s.
local function stand(short: number, drift: number?)
	local nearest, blows = math.huge, 0
	local seen = nil
	Sim.fight({ Source = source, Seed = 7, Seconds = SECONDS, Apart = 45,
		Setup = function(fight)
			local e, agent, phase = fight.Entities[-1001], fight.Agents[-1001], boss.Phases[1]
			e.Fighter = Sim.Combat.new(e.Id, phase.Weapon, 0)
			Sim.Combat.applyStats(e.Fighter, phase.Stats, true)
			e.Model.GetScale = function() return boss.Scale end
			e.Model.Attributes.AsuraLookKey, e.Model.Attributes.AsuraBody = boss.Id, "TitanSculpt"
			e.Pace = boss.MoveSpeedCap / Sim.Settings.Movement.WalkSpeed
			agent.Kind, agent.Definition, agent.Boss, agent.Profile, agent.Mind, agent.Phase = "Boss", boss.Id, boss, phase.AI, nil, 1
			local last, issued = Vector3.new(math.huge, 0, 0), 0
			function fight.Characters.MoveTo(id, point)
				if (point - last).Magnitude > 0.75 or fight.Now - issued > 4 then last, issued, fight.Entities[id].Goal = point, fight.Now, point end
			end
			function fight.Characters.StopMoving(id) last, fight.Entities[id].Goal = fight.Entities[id].Root.Position, nil end
			seen = fight
		end,
		Policy = function(fight, player, now)
			local e = fight.Entities[-1001]
			player.Fighter.ActiveHP, player.Fighter.PermanentDeficit, player.Fighter.Posture = player.Fighter.MaxHP, 0, 0
			if e.Goal and flat(e.Goal - e.Root.Position).Magnitude <= short then e.Goal = nil end
			if drift and now > 106 then player.Root.Position += flat(player.Root.Position - e.Root.Position).Unit * drift; drift = nil end
			nearest = math.min(nearest, flat(player.Root.Position - e.Root.Position).Magnitude)
		end })
	return seen.Record.Swings, nearest, seen.Record.FoeOutcomes
end

local standoff = Bodies.bodyFight(Bodies.Shapes.TitanSculpt, "Unarmed", boss.Scale, Sim.Weapons.get("Unarmed").Light[1].Reach)
for _, short in { 0, 0.25, 0.5, 0.75, 1, 1.5 } do
	local blows, nearest, landed = stand(short)
	print(string.format("stops %.2f short: %d fist blows in 20 s, %d landed, nearest %.2f studs (standoff %.2f)", short, blows, (landed.Hit or 0) + (landed.CounterHit or 0), nearest, standoff))
	check(string.format("he strikes somebody who stands still, though his body stops %.2f studs short", short), blows >= 3, blows)
	check(string.format("and does not walk into him (%.2f short)", short), nearest > standoff - 1, nearest)
end
for _, short in { 0, 1.5 } do
	local blows, nearest = stand(short, 0.7)
	print(string.format("stops %.2f short, the player shifts 0.7 studs away: %d fist blows, nearest %.2f", short, blows, nearest))
	check(string.format("he still strikes when the player shifts his feet (%.2f short)", short), blows >= 3, blows)
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then error(failed .. " failed") end
