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

-- Baize's pillar pounce (orchestrator, 10 Dec 2026): a plunging dive has its own limit, 100 studs/s across the floor. The
-- dive takes max(35% of the windup, distance / 100); the rise and the hold on the column keep their time, and the impact
-- (so the warning) moves later for a far landing. The real BossMotion on a stand-in Baize in his own arena; no Studio.
local pounceNote = ""
do
	local Scene = require("./rig_scene")
	local V3 = Scene.V3
	local baize = World.Bosses.VenerableBaize
	local pounce = find(Attacks.Baize, "MeteorPounce")
	local built = true
	local entity
	local Workspace = { Raycast = function() return if built then {} else nil end }
	local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace,
		ReplicatedStorage = { AsurasPath = { Shared = { WorldDefinitions = World, BossBodies = Bodies },
			Simulation = { WeaponSchema = require("../src/simulation/WeaponSchema") } } } }
	local Motion = Scene.load("src/server/Services/BossMotion.luau", {
		game = { GetService = function(_, name) return services[name] end },
		script = { Parent = { CharacterService = { GetEntity = function() return entity end, StopMoving = function() end } } },
		Workspace = Workspace,
	})
	local c = baize.Arena.Center
	local function stand()
		local root = { Position = V3.new(c.X, baize.Spawn.Y, c.Z), Anchored = false, Size = V3.new(2, 2, 1), AssemblyLinearVelocity = V3.zero }
		function root:SetNetworkOwner() end
		local model = { GetAttribute = function(_, key) return if key == "AsuraEncounter" then "VenerableBaize" else nil end,
			GetScale = function() return baize.Scale end }
		function model:PivotTo(cf) root.Position = cf.Position end
		entity = { Id = 9, Root = root, Model = model, Fighter = { State = "Idle", Weapon = "Unarmed" }, Humanoid = { HipHeight = 3 } }
	end
	-- One pounce at the target: when it lands, how long and how far the dive is, and when he reaches and leaves the column.
	local function dive(tx: number, tz: number)
		stand()
		local aim = V3.new(c.X + tx, baize.Spawn.Y, c.Z + tz)
		local impact = Motion.plungeImpact(9, aim, 0, pounce.Windup)
		Motion.begin(9, "Pillar", aim, 0, impact)
		local perch, reached, left
		for t = 0, impact - 0.005, 0.005 do
			Motion.step(9, t)
			local at = entity.Root.Position
			if not reached and perch == nil and t >= pounce.Windup * 0.3 then perch, reached = at, t end
			if perch and not left and (at - perch).Magnitude > 1e-6 then left = t - 0.005 end
		end
		Motion.step(9, impact)
		local landed = entity.Root.Position
		return impact, impact - left, V3.new(landed.X - perch.X, 0, landed.Z - perch.Z).Magnitude, reached, left
	end
	local worst, longest, held = 0, 0, true
	for tx = -70, 70, 14 do
		for tz = -60, 60, 12 do
			local impact, seconds, studs, reached, left = dive(tx, tz)
			worst = math.max(worst, studs / seconds)
			longest = math.max(longest, impact)
			held = held and math.abs(left - pounce.Windup * 0.65) < 0.011 and reached <= pounce.Windup * 0.3 + 0.006
				and math.abs(seconds - math.max(pounce.Windup * 0.35, studs / 100)) < 0.011
		end
	end
	check("a pounce never crosses the floor faster than 100 studs/s, wherever the target stands", worst <= 100.5, worst)
	check("he reaches the column at 30% of the windup and leaves it at 65%, however long the dive; the dive is max(0.735 s, studs / 100)", held)
	check("the longest pounce in his arena lands later than the 2.1 s windup", longest > pounce.Windup + 0.3, longest)
	local impact, seconds, studs = dive(0, 0)
	check("a target at the arena's centre keeps its feel: the dive is under 0.85 s", seconds < 0.85 and impact < pounce.Windup + 0.12, seconds)
	built = false
	stand()
	check("with no built column he leaps straight and the impact stays", Motion.plungeImpact(9, V3.new(c.X + 40, baize.Spawn.Y, c.Z), 0, pounce.Windup) == pounce.Windup)
	check("BossAttackService warns for the later landing", string.find(fs.readFile("src/server/Services/BossAttackService.luau"),
		'if attack.Motion == "Pillar" then impact = Motion.plungeImpact(id, aim, now, impact, (attack :: any).Climb) end\n\tturnedAside[id] = nil\n\tactive[id] = { Attack = attack, Impact = impact,', 1, true) ~= nil)
	pounceNote = string.format(" (pounce: fastest dive %.1f studs/s, centre dive %.2f s over %.0f studs, longest %.2f s)", worst, seconds, studs, longest)
end
print(string.format("boss bound caps: %d passed, %d failed", passed, failed) .. pounceNote)
if failed > 0 then error("boss bound caps regression failed") end
