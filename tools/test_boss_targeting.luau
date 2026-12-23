--!nonstrict
-- Boss target spread (Combat Systems, 14 Dec 2026; creator: bosses must attack several players, not lock onto one).
-- Three stand-in fighters round a boss: the real BossTargeting.pick, driven the way AIService.spreadTarget drives it
-- (note the target every step, re-pick at a free moment once held HOLD seconds), then the wiring in AIService.
local fs = require("@lune/fs")
local Targeting = require("../src/shared/BossTargeting")

local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then passed += 1 else failed += 1 print("FAIL " .. name) end
end

-- AIService.spreadTarget's rule, step by step (free = no move running and the fighter Idle).
local function run(fighters: { { Id: number, Distance: number } }, steps: { boolean }, dt: number): { number }
	local target, heldId, heldSince, attended, order = fighters[1].Id, 0, 0, {}, {}
	for i, free in steps do
		local now = (i - 1) * dt
		if target ~= heldId then heldId, heldSince = target, now table.insert(order, target) end
		attended[target] = now
		if free and now - heldSince >= Targeting.HOLD then target = Targeting.pick(target, attended, fighters) end
	end
	return order
end

local three = { { Id = 1, Distance = 6 }, { Id = 2, Distance = 12 }, { Id = 3, Distance = 9 } }
local allFree = table.create(200, true)
local order = run(three, allFree, 0.1)
check("starts on the first fighter, then turns to the nearest one never attended (3 at 9 studs before 2 at 12)",
	order[1] == 1 and order[2] == 3 and order[3] == 2)
check("then goes round all three in turn, the one attended longest ago next", order[4] == 1 and order[5] == 3 and order[6] == 2)
check("holds each fighter HOLD seconds: 20 s of free steps make 7 turns, not one a step", #order == 7)

local solo = run({ { Id = 5, Distance = 4 } }, allFree, 0.1)
check("solo: one fighter, the target never changes", #solo == 1 and solo[1] == 5)

-- Mid-move steps never turn it: busy for 6 s, then free.
local steps = {}
for i = 1, 100 do steps[i] = i > 60 end
local busy = run(three, steps, 0.1)
check("never turns mid-move: held 6 s while busy, turns at the first free step after (6 s), then 3 s later", #busy == 3 and busy[2] == 3 and busy[3] == 2)

check("one candidate (the others down or out of reach) keeps the current target", Targeting.pick(1, {}, { { Id = 2, Distance = 3 } }) == 1)
check("ties on attended time go to the nearest", Targeting.pick(1, { [1] = 5, [2] = 2, [3] = 2 },
	{ { Id = 1, Distance = 1 }, { Id = 2, Distance = 8 }, { Id = 3, Distance = 4 } }) == 3)

-- The wiring: both boss paths call it, the tactics path re-picks before its step, the Wyrm's only while Idle and free.
local ai = fs.readFile("src/server/Services/AIService.luau")
check("AIService requires BossTargeting", string.find(ai, "require(Shared.Shared.BossTargeting)", 1, true) ~= nil)
local spread = string.find(ai, "spreadTarget(agent, self, now, not agent.TacticsBusy", 1, true)
local tactic = string.find(ai, "local busy = BossTactics.step(agent.Id, boss, agent.Phase, agent.Target", 1, true)
check("updateBoss re-picks before BossTactics.step, free only when no tactic ran last step, no blow is warned and Idle in Combat",
	spread ~= nil and tactic ~= nil and spread < tactic
		and string.find(ai, 'not agent.TacticsBusy and agent.Pending == nil and f.State == "Idle" and agent.Mode == "Combat")', 1, true) ~= nil
		and string.find(ai, "agent.TacticsBusy = busy", 1, true) ~= nil)
local wyrmStep = string.find(ai, "if BossAttacks.step(agent.Id, now) then spreadTarget(agent, self, now, false) return true end", 1, true)
local wyrmFree = string.find(ai, 'spreadTarget(agent, self, now, self.Fighter.State == "Idle")', 1, true)
local wyrmStart = string.find(ai, "BossAttacks.start(agent.Id, attack, target.Id, allowed, now)", 1, true)
check("updateWyrm notes its target mid-move and re-picks before BossAttacks.start", wyrmStep ~= nil and wyrmFree ~= nil
	and wyrmStart ~= nil and wyrmStep < wyrmFree and wyrmFree < wyrmStart)
check("only fighters it may target are candidates (Allowed and isTargetable)",
	string.find(ai, "if e and isTargetable(agent, e) then", 1, true) ~= nil)

print(string.format("boss targeting: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss targeting failed") end
