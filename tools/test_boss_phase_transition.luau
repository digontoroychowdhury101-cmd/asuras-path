--!nonstrict
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/BossEncounterRules")
local Handoff = require("../src/shared/BossHandoff")
local Combat = require("../src/simulation/CombatRules")

local passed, failed = 0, 0
local function check(name, test)
	local ok, result = pcall(test)
	if ok and result then
		passed += 1
	else
		failed += 1
		print("FAIL " .. name .. (if ok then "" else " (" .. tostring(result) .. ")"))
	end
end

for _, id in { "GrandmasterShen", "VenerableBaize", "SovereignWu" } do
	local boss = World.Bosses[id]
	local threshold = boss.Phases[2].HPFraction
	check(id .. " exact HP threshold", function()
		return World.phaseFor(boss, 1, threshold + 0.001, 0) == 1 and World.phaseFor(boss, 1, threshold, 0) == 2
	end)
	check(id .. " single-fire guard through a heal and second crossing", function()
		local committed = World.phaseFor(boss, 1, threshold, 0)
		return World.phaseFor(boss, committed, threshold, 1) == committed
			and World.phaseFor(boss, committed, 1, 0) == committed
			and World.phaseFor(boss, committed, threshold - 0.001, 0) == committed
	end)
	check(id .. " reset starts a fresh phase 1", function()
		local retry = Combat.new(-2, boss.Phases[1].Weapon, 50)
		Combat.applyStats(retry, boss.Phases[1].Stats, true)
		return World.phaseFor(boss, 1, retry.ActiveHP / retry.MaxHP, 0) == 1
			and World.phaseFor(boss, 1, threshold, 0) == 2
	end)
	check(id .. " queues phase 2 prewarm at phase 1 spawn", function()
		return Rules.nextPhaseToWarm(id, 1) == 2 and Rules.nextPhaseToWarm(id, 2) == nil
			and World.phaseFor(boss, 1, 1, 0) == 1
	end)
end

check("cinematic cancels an attack and protects the boss without consuming HP or posture", function()
	local boss = Combat.new(-1, "Guandao", 0)
	local player = Combat.new(1, "Jian", 0)
	Combat.tryAttack(boss, "Light", 1)
	if boss.State ~= "Startup" then return false end
	local hp = boss.ActiveHP
	boss.Posture = 21
	Combat.cinematic(boss, 1.05, 2.8)
	return boss.State == "Recovery" and boss.Move == nil
		and Combat.applyArea(player, boss, 1.4, 40, 20, true, true, {}) == "Whiff"
		and boss.ActiveHP == hp and boss.Posture == 21
end)

local baize = World.Bosses.VenerableBaize.Phases[2].Transition
check("Baize swaps after crystal cover closes and before it opens", function()
	local cover = Rules.PhaseCover.VenerableBaize
	return baize.Duration == 2.8 and 0 < cover.Begin and cover.Begin < cover.Closed
		and cover.Closed < baize.Reveal and baize.Reveal < cover.Open
		and cover.Open < cover.Ends and cover.Ends < baize.Duration
end)
check("Wu delays its visual phase change into the presentation", function()
	local transition = World.Bosses.SovereignWu.Phases[2].Transition
	return transition.Reveal ~= nil and transition.Reveal > 0 and transition.Reveal < Handoff.shot("Phase")
end)

check("phase music keeps a shared track and crossfades to a distinct loaded track", function()
	return Rules.scoreChange("base", "base", true) == "Keep"
		and Rules.scoreChange("base", "phase2", false) == "Keep"
		and Rules.scoreChange("base", "phase2", true) == "Crossfade"
		and Rules.scoreChange(nil, "phase2", true) == "Start"
end)

check("a joining observer uses the live phase and seeks to the current transform beat", function()
	local start = 1765000000
	local timeline = Rules.readPhaseTimeline(Rules.phaseTimeline(2, start, baize.Reveal, baize.Duration))
	local before = Rules.phaseTrackTime(timeline, 1, start + 0.6)
	local latePhaseOne = Rules.phaseTrackTime(timeline, 1, start + baize.Reveal + 0.1)
	local after = Rules.phaseTrackTime(timeline, 2, start + baize.Reveal + 0.2)
	return timeline.Phase == 2 and math.abs(before - 0.6) < 1e-5
		and math.abs(latePhaseOne - baize.Reveal) < 1e-5 and math.abs(after - 0.2) < 1e-5
		and Rules.phaseTrackTime(timeline, 2, start + 3) == nil and Rules.readPhaseTimeline(nil) == nil
end)

print(string.format("Boss phase transition: %d passed, %d failed", passed, failed))
if failed > 0 then error("Boss phase transition regression") end
