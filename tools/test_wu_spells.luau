--!nonstrict
-- Hester's spells can be answered (24 Dec 2026). The real BossHazards on stand-ins: her five spears reach a player one after another on
-- one beat, the same from every side of her, and a glide that keeps above her fire for its one second is not burned. No Studio, no look.
local Scene = require("./rig_scene")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local World = require("../src/shared/WorldDefinitions")
local V3 = Scene.V3

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local clock, landed, sent, player = 0, {}, {}, nil
local Characters = { Entities = function() return { player } end, Cue = function(_, _, data) table.insert(sent, data) end,
	ApplyBossAttack = function(_, _, damage) table.insert(landed, { At = clock, Damage = damage }) end }
local Hazards = Scene.load("src/server/Services/BossHazards.luau", { game = { GetService = function()
	return { AsurasPath = { Shared = { BossTypes = {}, BossEncounterRules = Rules } } } end }, script = { Parent = { CharacterService = Characters } } })
local spears, _, fire = Catalog.Wu[1], Catalog.Wu[2], Catalog.Wu[3]
-- One cast from the origin; `where` gives the player's place at each moment after the release.
local function cast(move, where: (number) -> any)
	table.clear(landed); table.clear(sent)
	player = { Id = 1, Kind = "Player", Fighter = { State = "Idle" }, Root = { Position = where(0), AssemblyLinearVelocity = V3.zero } }
	local h = Hazards.new(move, V3.new(0, 3, 0), where(0), 0, { [1] = true })
	clock = 0
	while Hazards.step(-1, h, clock) and clock < 20 do clock += 1 / 30; player.Root.Position = where(clock) end
	return clock
end

local beat
for _, side in { V3.new(0, 0, 1), V3.new(1, 0, 0), V3.new(0, 0, -1), V3.new(-1, 0, 0) } do
	local name = string.format("(%d, %d)", side.X, side.Z)
	local over = cast(spears, function() return V3.new(0, 3, 0) + side * 35 end)
	check("five spears reach a player who stands still " .. name, #landed == spears.Count, #landed)
	local even = #landed > 1
	for i = 2, #landed do if math.abs(landed[i].At - landed[i - 1].At - spears.Each) > 0.07 then even = false end end
	check("one on each beat, never two at once " .. name, even)
	local times = {}
	for i, l in landed do times[i] = l.At end
	beat = beat or times
	local same = true
	for i, t in times do if math.abs(t - (beat[i] or 0)) > 0.07 then same = false end end
	check("on the same beat from every side of her " .. name, same)
	check("the first gives time to see it come " .. name, times[1] and times[1] > 0.7, times[1])
	check("and she stands open a moment after the last " .. name, times[5] and over - times[5] > 0.7 and over - times[5] < 2, times[5] and over - times[5])
	check("a spear that waits is already seen at her hand " .. name, sent[5] ~= nil and sent[5].index == 5 and (V3.new(sent[5].x, 0, sent[5].z)).Magnitude < 4)
end
cast(spears, function() return V3.new(1, 11, 0) end)
check("nobody is struck by a spear still in her hand", #landed == spears.Count and landed[2].At >= spears.Each - 1e-6, landed[2] and landed[2].At)

cast(fire, function() return V3.new(20, 3, 0) end)
check("her fire burns whoever stands in it, twice", #landed == 2 and landed[1].Damage == fire.Damage and landed[2].Damage == fire.Damage * Hazards.ZoneTick, #landed)
cast(fire, function(t) return V3.new(20, 3 + (if t < 1.35 then 4.5 else 0), 0) end) -- a glide keeps above 4 for about 1.7 s (Combat, 11 Dec)
check("GLIDE OVER IT is true", #landed == 0, #landed)
-- Her dark star pulls over the ground. Jumping straight up from its middle once wrote "not a number" into the player's speed.
for _, at in { V3.new(0, 9, 0), V3.new(1.5, 7, 0), V3.new(10, 3, 0) } do
	cast(Catalog.Wu[2], function(t) return if t == 0 then V3.new(0, 3, 0) else at end) -- aimed at the middle, where the player stood
	local v = player.Root.AssemblyLinearVelocity
	check("the pull is a real speed at " .. tostring(at), v.X == v.X and v.Z == v.Z and v.Magnitude < 19)
	check("and only pulls from two studs out at " .. tostring(at), (v.X < -17) == (at.X > 2), v.X)
end
for i, phase in World.Bosses.SovereignWu.Phases do
	for _, move in phase.Attacks do
		local counter = move.Counter or select(2, Rules.classify(move.Kind))
		check(move.Id .. "'s banner is an order with its keys", type(Rules.CounterCall[counter]) == "string" and type(Rules.CounterKeys[counter]) == "string")
	end
	check("form " .. i .. ": no fixed order, and no feint she has no clip for", phase.MixUp ~= nil and phase.MixUp.Feint == 0 and phase.MixUp.Flourish == 0
		and Rules.mixChoice(phase.MixUp, false, 0) == "Attack")
	check("form " .. i .. ": never the same spell twice running", Rules.pickMove(phase.Attacks, phase.Attacks[1].Id, 0) ~= 1 and Rules.pickMove(phase.Attacks, phase.Attacks[3].Id, 0.999) ~= 3)
end

print(string.format("wu spells: %d passed, %d failed", passed, failed))
if failed > 0 then error("wu spells regression failed") end
