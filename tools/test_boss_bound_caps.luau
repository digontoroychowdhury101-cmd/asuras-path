--!nonstrict
-- Bound caps (orchestrator, 9 Dec 2026): a boss's airborne bound flies at no more than about 50 studs/s, so the Ox's
-- Iron Charge and the Twins' Pursuit read heavy instead of catapulted (the 9 Dec recording: 16 to 44 studs in 0.55 s).
-- Iron Charge's Radius is its lane and its travel cap together. Pursuit's leap gets Travel = 50 x (1 - Depart) and
-- lands short of a far target; its trigger (closer.Range) is unchanged, so the boss still closes the rest of the way.
local fs = require("@lune/fs")
local Bodies = require("../src/shared/BossBodies")
local BossRules = require("../src/shared/BossEncounterRules")
local World = require("../src/shared/WorldDefinitions")
local Attacks = require("../src/shared/BossAttackCatalog")

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end
local function find(list, id) for _, m in list do if m.Id == id then return m end end return nil end
local SPEED = 51 -- "about 50" studs per second of flight: Iron Charge's 28 in 0.55 s is 50.9

-- The cap as BossAttackService.start applies it: the aim is pulled back to the limit, then Motion.approach's
-- chargeStop holds the body to it (stopping 2 studs short of a near target).
local function travelled(distance: number, limit: number): number
	local ax = math.min(distance, limit)
	local x, z = Bodies.chargeStop(0, 0, ax, 0, 2, limit)
	return math.sqrt(x * x + z * z)
end

-- 1. Iron Charge: Radius 28, flying Windup - Depart = 0.55 s.
local charge = find(Attacks.Bull, "IronCharge")
check("Iron Charge is listed", charge ~= nil)
local flight = charge.Windup - charge.Depart
check("Iron Charge's Radius is 28", charge.Radius == 28, charge.Radius)
check("Iron Charge flies at no more than 50 studs/s", charge.Radius / flight <= SPEED, charge.Radius / flight)
local worst = 0
for d = 1, 140 do worst = math.max(worst, travelled(d, charge.Radius)) end
check("an Iron Charge bound never exceeds 28 studs at any target distance (1-140)", worst <= 28 + 1e-6, worst)
check("a near target is still reached (stops at the body, not short)", math.abs(travelled(20, charge.Radius) - 18) < 1e-6, travelled(20, charge.Radius))

-- 2. The Twins' Pursuit: Travel = 50 x (1 - Depart), 20 studs for Depart 0.6.
local closer = World.Bosses.TwinSentinels.Phases[1].GapCloser
check("the Twins' gap closer departs at 0.6", closer ~= nil and closer.Depart == 0.6)
local cap = 50 * (1 - closer.Depart)
check("Pursuit's travel cap is 20 studs", math.abs(cap - 20) < 1e-6, cap)
check("Pursuit flies at no more than 50 studs/s", cap / (1 - closer.Depart) <= SPEED)
worst = 0
for d = 1, 140 do worst = math.max(worst, travelled(d, cap)) end
check("a Pursuit bound never exceeds its cap at any target distance (1-140)", worst <= cap + 1e-6, worst)
local tactics = fs.readFile("src/server/Services/BossTactics.luau")
check("BossTactics gives Pursuit Travel from its Depart", string.find(tactics, "Travel = if closer.Depart then 50 * (1 - closer.Depart) else nil", 1, true) ~= nil)
check("BossAttackService caps a non-charge bound by Travel", string.find(fs.readFile("src/server/Services/BossAttackService.luau"),
	"local limit = if attack.Kind == \"ShieldCharge\" then attack.Radius else (attack :: any).Travel", 1, true) ~= nil)

-- 2b. Every Twin move that bounds (has Depart) is capped: a charge by its Radius, anything else by Travel, at about
-- 50 studs/s for its own flight (Windup - Depart). caps2, 9 Dec: Thunder Quickstep 20, Lightning Spear Travel 20.
for _, list in { "Zhao", "Bull" } do
	for _, m in Attacks[list] do
		if not m.Depart then continue end
		local limit = if m.Kind == "ShieldCharge" then m.Radius else m.Travel
		check(string.format("%s.%s's bound has a travel cap", list, m.Id), limit ~= nil)
		if limit then
			local speed = limit / (m.Windup - m.Depart)
			check(string.format("%s.%s flies at no more than about 50 studs/s (%.1f)", list, m.Id, speed), speed <= SPEED)
			local far = 0
			for d = 1, 140 do far = math.max(far, travelled(d, limit)) end
			check(string.format("%s.%s never bounds past its %d-stud cap", list, m.Id, limit), far <= limit + 1e-6, far)
		end
	end
end
check("Thunder Quickstep's Radius is 20", find(Attacks.Zhao, "ThunderQuickstep").Radius == 20)
check("Lightning Spear's Travel is 20", find(Attacks.Zhao, "LightningSpear").Travel == 20)

-- 3. Beyond the cap he still closes. Pursuit keeps its trigger, closer.Range, so a target left past it fires Pursuit
-- again; nearer than that the AI walks in. Either way he never freezes short.
check("Pursuit still triggers on the far target", string.find(tactics,
	"Rules.shouldClose(distance, schedule.FarSince, now, closer.Range, closer.Delay)", 1, true) ~= nil)
for _, d in { 45, 60, 90, 140 } do
	local left = d - travelled(d, cap)
	check(string.format("a target %d studs off is left %.0f studs away and still approached", d, left),
		left > 0 and (left <= closer.Range or BossRules.shouldClose(left, 0, 100, closer.Range, closer.Delay)), left)
end
-- Bosses with no Depart keep their gap closer uncapped until their owners opt in.
for id, b in World.Bosses do
	if id == "TwinSentinels" then continue end
	for i, p in b.Phases do
		check(string.format("%s phase %d's gap closer has no Depart, so no Travel cap", id, i), p.GapCloser == nil or p.GapCloser.Depart == nil)
	end
end

print(string.format("boss bound caps: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss bound caps regression failed") end
