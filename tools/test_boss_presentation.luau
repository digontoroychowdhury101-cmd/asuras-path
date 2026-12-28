--!nonstrict
-- Lune regression for playtest findings #13, #16, #17 and #23 (batches 11-13). Runs the real
-- CostumeKit, BossSkin, EncounterHandoff, EncounterHandoffController, CreatureMotion poses and the
-- BossHandoff/BossBodies rules: every boss look validates and builds non-colliding on a rig, the
-- Twins resolve their own skins, a valid template binds and a broken one is diagnosed, weapons end
-- at the server's reach, creature bodies sit inside their hurt capsules with feet on the ground,
-- the Titan leaves the ankle camera clear, the beast steers and leaps clear of the pillars, and
-- the entry handoff protects, holds, skips and restores. Geometry uses nominal R15 rest poses and
-- emulated Model:ScaleTo; it is not a Studio view of the bosses.
-- Run from the project root: lune run tools/test_boss_presentation.luau
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local Schema = require("../src/shared/CostumeSchema")
local Bodies = require("../src/shared/BossBodies")
local HandoffRules = require("../src/shared/BossHandoff")
local BossRules = require("../src/shared/BossEncounterRules")
local TutorialRules = require("../src/shared/TutorialRules")
local InputMap = require("../src/shared/InputMap")
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local World = require("../src/shared/WorldDefinitions")
local AnimRules = require("../src/shared/BossAnimationRules")
local Attacks = require("../src/shared/BossAttackCatalog")
local V3, CF, Instance = Scene.V3, Scene.CF, Scene.Instance

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local LOOKS = {}
for _, file in { "LooksDuelists", "LooksBeasts", "LooksSovereigns" } do
	for key, look in Scene.load("src/shared/" .. file .. ".luau", { script = { Parent = { CostumeSchema = Schema } } }) do LOOKS[key] = look end
end
local BOSS_LOOK = { GrandmasterShen = "GrandmasterShen", TwinSentinels = "GeneralZhao", VenerableBaize = "VenerableBaize",
	SlumberingTitan = "SlumberingTitan", SovereignWu = "SovereignWu", AzureWyrm = "AzureWyrm" }

-- 1. Every boss look is valid data, within budget, and each two-phase boss changes visibly.
for key, look in LOOKS do
	local ok, problems = Schema.validate(look)
	check(key .. " look validates (" .. table.concat(problems, "; ") .. ")", ok)
	if (look.Phases or 1) > 1 then
		local only = { 0, 0 }
		for _, p in look.Pieces do if p.Phase then only[p.Phase] += 1 end end
		check(key .. " phase 1 and 2 each own pieces", only[1] >= 2 and only[2] >= 3)
	end
end
for id, key in BOSS_LOOK do check(id .. " has an authored look", LOOKS[key] ~= nil and World.Bosses[id] ~= nil) end
check("the Twins are dressed apart", LOOKS.GeneralZhao and LOOKS.IronBull and LOOKS.GeneralZhao.Key ~= LOOKS.IronBull.Key)

-- 2. Weapons end where the authoritative strike does: tip ~ (weapon reach + bonus), scaled.
local function tip(look, phase: number): number
	local far = 0
	for _, p in look.Pieces do
		if p.Role == "Weapon" and Schema.visible(p, phase) then
			local c, e = Scene.box(p)
			far = math.max(far, math.sqrt(c.X ^ 2 + c.Z ^ 2) + math.max(e.X, e.Z))
		end
	end
	return far
end
local cases = {
	{ "Shen master glaive", LOOKS.GrandmasterShen, 1, Weapons.Weapons.Guandao.Reach, 1.3 },
	{ "Shen chimera glaive", LOOKS.GrandmasterShen, 2, Weapons.Weapons.Guandao.Reach, 1.3 },
	{ "Zhao guandao", LOOKS.GeneralZhao, 1, Weapons.Weapons.Guandao.Reach, 1.2 },
	{ "Iron Bull maul", LOOKS.IronBull, 1, Weapons.Weapons.IronBullMaul.Reach, 1.7 },
	{ "Wu staff", LOOKS.SovereignWu, 1, Weapons.Weapons.Catalyst.Reach, 1.2 },
}
for _, case in cases do
	local reach = tip(case[2], case[3]) * case[5]
	check(string.format("%s tip %.1f vs reach %.1f", case[1], reach, case[4]), math.abs(reach - case[4]) <= 1.25)
end
check("roster scales match the authored weapon lengths", World.Bosses.TwinSentinels.Scale == 1.2 and World.Bosses.TwinSentinels.Partner.Scale == 1.7
	and World.Bosses.SovereignWu.Scale == 1.2 and World.Bosses.GrandmasterShen.Scale == 1.3)

-- 3. Creature bodies sit inside their hurt capsules; feet on the ground; hull within the body.
local function segDistance(p, a, b): number
	local ab, ap = b - a, p - a
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (a + ab * t)).Magnitude
end
for _, pair in { { "VenerableBaize", "Beast" }, { "AzureWyrm", "Dragon" } } do
	local look, shape = LOOKS[pair[1]], Bodies.Shapes[pair[2]]
	local caps = {}
	for _, c in shape.Capsules do table.insert(caps, { A = V3.new(c.A[1], c.A[2], c.A[3]), B = V3.new(c.B[1], c.B[2], c.B[3]), R = c.Radius }) end
	local outside, feet, grounded = {}, 0, 0
	for _, p in look.Pieces do
		local centre = Scene.box(p)
		if p.Role == "Body" then
			local best = math.huge
			for _, c in caps do best = math.min(best, segDistance(centre, c.A, c.B) - c.R) end
			if best > 0.45 then table.insert(outside, p.Name) end
		elseif p.Role == "Foot" then
			feet += 1
			local c, e = Scene.box(p)
			if math.abs((c.Y - e.Y) - Schema.Ground) <= 0.12 then grounded += 1 end
		end
	end
	check(pair[1] .. " body pieces lie on its hurt capsules (" .. table.concat(outside, ",") .. ")", #outside == 0)
	check(pair[1] .. " four feet rest on the ground", feet == 4 and grounded == 4)
	local covered = 0
	for _, c in caps do
		for _, point in { c.A, c.B } do
			for _, p in look.Pieces do
				local centre, e = Scene.box(p)
				local d = point - centre
				if p.Role == "Body" and math.abs(d.X) <= e.X + 0.3 and math.abs(d.Y) <= e.Y + 0.3 and math.abs(d.Z) <= e.Z + 0.3 then covered += 1; break end
			end
		end
	end
	check(pair[1] .. " every capsule end is inside visible body", covered == #caps * 2)
	local hull = Bodies.Hulls[pair[2]]
	check(pair[1] .. " world hull stays off the floor", hull[5] - hull[2] / 2 > Schema.Ground + 1)
	check(pair[1] .. " broad-phase reach covers the capsules", shape.Reach >= 3.4)
end

-- 3b. Baize's sculpt body (phase 2 skin). Reference points: the uploaded rig's bones in the root's frame at scale 1, from the
-- 3 Dec 2026 vertex fit (GLB aligned to the Studio bones within 0.008 studs). Each must lie on its region's capsule, so a
-- blow at the head, a splayed foreleg or the tail plume lands where it is drawn.
do
	local shape, hull = Bodies.Shapes.BaizeSculpt, Bodies.Hulls.BaizeSculpt
	local regions = { Head = true, Torso = true, LeftArm = true, RightArm = true, LeftLeg = true, RightLeg = true }
	local caps = {}
	for _, cap in shape.Capsules do
		check("sculpt capsule region " .. cap.Region .. " is an injury region", regions[cap.Region])
		table.insert(caps, { Region = cap.Region, A = V3.new(cap.A[1], cap.A[2], cap.A[3]), B = V3.new(cap.B[1], cap.B[2], cap.B[3]), R = cap.Radius })
	end
	local function on(region, p)
		local best = math.huge
		for _, cap in caps do if cap.Region == region then best = math.min(best, segDistance(p, cap.A, cap.B) - cap.R) end end
		return best
	end
	for _, b in {
		{ "Head", "Head", -0.39, -0.70, -4.07 }, { "Jaw", "Head", -0.44, -1.36, -3.96 }, { "Neck1", "Torso", 0, 0.01, -2.29 },
		{ "Spine4", "Torso", 0, 0.03, -1.41 }, { "Hips", "Torso", 0, -0.19, 2.09 }, { "Tail1", "Torso", -0.23, -0.57, 2.18 }, { "Tail8", "Torso", 0.19, 1.2, 4.6 },
		{ "L_UpperArm", "LeftArm", -2.71, -1.18, -2.24 }, { "L_ForeToes", "LeftArm", -2.71, -2.94, -3.89 },
		{ "L_Thigh", "LeftLeg", -1.43, -0.72, 2.1 }, { "L_HindToes", "LeftLeg", -3.0, -2.8, 3.75 },
	} do
		local p = V3.new(b[3], b[4], b[5])
		check("sculpt bone " .. b[1] .. " lies on its " .. b[2] .. " capsule", on(b[2], p) <= 0)
		if b[3] < -0.5 then -- the right side mirrors the left
			local mirrored = string.gsub(string.gsub(b[2], "Left", "Right"), "^L_", "R_")
			check("sculpt bone " .. b[1] .. " mirrored lies on " .. mirrored, on(mirrored, V3.new(-b[3], b[4], b[5])) <= 0)
		end
	end
	local box, furthest, lowest = shape.Box, 0, math.huge
	local inBox = true
	for _, cap in caps do
		for _, p in { cap.A, cap.B } do
			furthest = math.max(furthest, p.Magnitude + cap.R)
			lowest = math.min(lowest, p.Y - cap.R)
			if math.abs(p.X) + cap.R > box[2] + 1e-6 or math.abs(p.Y - box[1]) + cap.R > box[3] + 1e-6 or math.abs(p.Z) + cap.R > box[4] + 1e-6 then inBox = false end
		end
	end
	check("sculpt broad-phase box holds every capsule", inBox)
	check("sculpt reach covers the furthest capsule surface", shape.Reach >= furthest)
	check("sculpt capsules stop at the ground (paws at y = -3)", lowest >= Schema.Ground - 0.15)
	check("sculpt world hull stays off the floor", hull[6] and hull[5] - hull[2] / 2 > Schema.Ground + 1)
	check("sculpt hull runs muzzle to haunch inside the capsules' length", hull[6] - hull[3] / 2 >= -box[4] and hull[6] + hull[3] / 2 <= box[4])
	check("the phase 2 template brings the sculpt body", Bodies.ByTemplate.AsuraBoss_VenerableBaize_P2 == "BaizeSculpt")
	local actor = Instance.new("Model")
	check("an actor without a skin body uses its archetype hull", Bodies.hullFor(actor, "Beast") == Bodies.Hulls.Beast)
	actor:SetAttribute("AsuraBody", "BaizeSculpt")
	check("an actor marked with a skin body uses that hull", Bodies.hullFor(actor, "Beast") == hull)
	check("steering clearance is half the hull at scale plus half a stud", math.abs(Bodies.clearance(hull, 1.5) - (hull[3] * 0.75 + 0.5)) < 1e-9)
	local skinSrc = src("src/server/Services/BossSkin.luau")
	check("BossSkin swaps the body when a skin attaches", skinSrc:find("applyBody(actor, template.Name)", 1, true) ~= nil
		and skinSrc:find("Characters.ScaleEnemy(id, scale, shape)", 1, true) ~= nil)
	check("lunge stop, perch and steering read the actor's current hull",
		select(2, string.gsub(src("src/server/Services/BossMotion.luau"), "Bodies.hullFor%(e.Model, boss.Archetype%)", "")) == 3
		and src("src/server/Services/AIService.luau"):find("Bodies.hullFor(e.Model, agent.Boss.Archetype)", 1, true) ~= nil)
	local motionSrc = src("src/server/Services/BossMotion.luau")
	check("a lunge ends where its hull would meet a wall (anchored flights ignore the world)",
		motionSrc:find("Workspace:Blockcast(start, Vector3.new(hull[1], hull[2], hull[3]) * scale, flat, params)", 1, true) ~= nil
		and motionSrc:find('if kind == "Lunge" then target = wallStop(e, e.Root.Position, target) end', 1, true) ~= nil
		and motionSrc:find("params.RespectCanCollide = true", 1, true) ~= nil)
	check("a hull body's lunge lands standing on the ground, not at the target's root height",
		motionSrc:find("return Vector3.new(x, if ground then ground.Position.Y + stand else from.Y, z)", 1, true) ~= nil
		and motionSrc:find("local stand = e.Humanoid.HipHeight + e.Root.Size.Y / 2", 1, true) ~= nil)
end

-- 3c. A clawed beast stands with its muzzle short of the player and still lands its strikes (creator: "decide based on
-- player experience and aesthetics", 3 Dec 2026). Before this, Baize stopped at light reach x 0.6 (2.4 studs from the
-- player's root) with its head 5 to 7.6 studs ahead of its own root, so the head sat inside the player.
do
	local Geometry = require("../src/simulation/StrikeGeometry")
	local unarmed = Weapons.get("Unarmed")
	local light = unarmed.Light[1].Reach
	local moves = table.clone(unarmed.Light)
	table.insert(moves, unarmed.Heavy)
	local scale = World.Bosses.VenerableBaize.Scale
	check("Baize fights with its own claws", World.Bosses.VenerableBaize.Phases[2].Weapon == "Unarmed")
	check("the sculpt's front is its muzzle", math.abs(Bodies.front(Bodies.Shapes.BaizeSculpt, 1) - 5.05) < 1e-6)
	local titanScale = World.Bosses.SlumberingTitan.Scale
	for _, case in { { "Beast", scale }, { "BaizeSculpt", scale }, { "TitanSculpt", titanScale } } do
		local key, scale = case[1], case[2]
		local shape = Bodies.Shapes[key]
		local front = math.max(Bodies.front(shape, scale), (shape.Swing or 0) * scale)
		local standoff, bonus = Bodies.bodyFight(shape, "Unarmed", scale, light)
		check(key .. ": the muzzle stops short of the player's chest", standoff ~= nil and standoff - front >= 1.5 - 1e-9)
		check(key .. ": the claw reach fits the fighter's bonus cap", bonus >= 0 and bonus <= Bodies.bonusCap(scale) and Bodies.bonusCap(scale) <= 4 * math.max(scale, 2))
		local swingAt = if key == "TitanSculpt" then light + bonus - 0.5 else (light + bonus) * 0.95 -- a colossus: reach - 0.5 (AIService)
		check(key .. ": it swings from where it stops (AI swings within reach x 0.95, a colossus within reach - 0.5)", swingAt >= (standoff or math.huge), { swingAt, standoff })
		for _, move in moves do
			local _, _, _, tx, _, tz = Geometry.segment(move, 1, bonus)
			check(key .. ": " .. move.Id .. " reaches past the player's root from the standoff", math.sqrt(tx * tx + tz * tz) >= (standoff or math.huge) + 0.5)
		end
		check(key .. ": the old stop left the head in the player", light * 0.6 < front)
	end
	-- The Titan fights with its own stone fists (creator, 3 Dec 2026); its walk swings the left fist 3.55 studs ahead of
	-- the root (phase_check.py), past the capsules' 2.88, so it stops with that swing short of the player.
	local titanShape = Bodies.Shapes.TitanSculpt
	check("the Titan fights with its own fists", World.Bosses.SlumberingTitan.Phases[1].Weapon == "Unarmed" and #World.Bosses.SlumberingTitan.Phases == 1)
	check("the Titan's walk swings its fist past its capsules", titanShape.Swing ~= nil and titanShape.Swing > Bodies.front(titanShape, 1))
	local ts = Bodies.bodyFight(titanShape, "Unarmed", titanScale, light)
	check("the Titan stops with its swinging fist short of the player", ts ~= nil and math.abs(ts - (titanShape.Swing * titanScale + Bodies.MuzzleGap)) < 1e-6)
	check("the Titan's skin and costume both wear the stone hull", Bodies.Hulls.TitanSculpt ~= nil and Bodies.Hulls.Colossus == Bodies.Hulls.TitanSculpt
		and Bodies.ByTemplate.AsuraBoss_SlumberingTitan_P1 == "TitanSculpt")
	local th = Bodies.Hulls.TitanSculpt
	check("the Titan's hull stays above its feet and inside its reach", th[5] - th[2] / 2 > -3 and th[6] - th[3] / 2 > -titanShape.Swing)
	-- phase_check.json: the hanging fists stand 2.85 ahead of the root at rest, so a wall stops them with the trunk
	check("the Titan's hull holds its fists at rest", th[6] - th[3] / 2 <= -2.85)
	-- A deathblow reaches a sculpt body from its front on the ground, not root to root: the Titan's root sits 8.6 studs
	-- inside its chest and 6 above a player's root, so the old reach asked the player to stand inside the stone.
	local titanActor = Instance.new("Model")
	titanActor:ScaleTo(titanScale)
	local tfront = Bodies.front(titanShape, titanScale)
	local here, there = V3.new(0, 9, 0), V3.new(0, 3, -(tfront + 4))
	check("an actor without a sculpt body is measured root to root", math.abs(Bodies.deathblowDistance(titanActor, here, there) - (here - there).Magnitude) < 1e-6)
	titanActor:SetAttribute("AsuraBody", "TitanSculpt")
	check("a sculpt body is measured from its front on the ground", math.abs(Bodies.deathblowDistance(titanActor, here, there) - 4) < 1e-6
		and Bodies.deathblowDistance(titanActor, here, V3.new(0, 3, -1)) == 0)
	local tactics = src("src/server/Services/BossTactics.luau")
	check("a kneeling sculpt keeps its height and bows (no 6-stud sink into the floor)", tactics:find('e.Model:GetAttribute("AsuraBody") ~= nil', 1, true) ~= nil
		and tactics:find('SetAttribute("AsuraKneeling", true)', 1, true) ~= nil and tactics:find('SetAttribute("AsuraKneeling", nil)', 1, true) ~= nil)
	check("the server's deathblow and the lock prompt read the same distance",
		src("src/server/CharacterService.luau"):find("Bodies.deathblowDistance(other.Model, other.Root.Position, attacker.Root.Position)", 1, true) ~= nil
		and src("src/client/Controllers/InterfaceController.luau"):find("Bodies.deathblowDistance(", 1, true) ~= nil)
	local p1 = Bodies.bodyFight(Bodies.Shapes.Beast, "Unarmed", scale, light)
	local p2 = Bodies.bodyFight(Bodies.Shapes.BaizeSculpt, "Unarmed", scale, light)
	check("the phase 2 sculpt stands further off than the costume", p1 ~= nil and p2 ~= nil and p2 > p1)
	local none, zero = Bodies.bodyFight(Bodies.Shapes.Dragon, "Guandao", 2.2, 7.5)
	check("a boss with a held weapon keeps its weapon's spacing and reach", none == nil and zero == 0)
	local actor = Instance.new("Model")
	check("an actor without a skin body uses its archetype shape", Bodies.shapeFor(actor, "Beast") == Bodies.Shapes.Beast)
	actor:SetAttribute("AsuraBody", "BaizeSculpt")
	check("an actor marked with a skin body uses that shape", Bodies.shapeFor(actor, "Beast") == Bodies.Shapes.BaizeSculpt)
	local ai, motion = src("src/server/Services/AIService.luau"), src("src/server/Services/BossMotion.luau")
	check("both AI reach reads fit the body first", select(2, string.gsub(ai, "fitBody%(agent, self%)\n\tlocal reach = reachOf%(agent, f%)", "")) == 2)
	check("a boss walks in to the body's standoff", ai:find("math.max(reach * 0.6, fitBody(agent, self) or 0)", 1, true) ~= nil)
	check("a lunge or pounce lands at the body's standoff", motion:find("return math.max(stop, standoff or 0)", 1, true) ~= nil)
end

-- 4. Titan: slim shins and a camera that stays clear behind a player at the ankles (scale 3).
local titan, scale = LOOKS.SlumberingTitan, 3
local boxes = {}
for _, p in titan.Pieces do local c, e = Scene.box(p); table.insert(boxes, { C = c * scale, E = e * scale, Name = p.Name }) end
for bone, spec in Schema.R15 do
	if bone ~= "HumanoidRootPart" then
		table.insert(boxes, { C = V3.new(spec.At[1], spec.At[2], spec.At[3]) * scale, E = V3.new(spec.Size[1], spec.Size[2], spec.Size[3]) * (scale / 2), Name = bone })
	end
end
local function hitsBox(a, b, box): boolean
	local lo, hi = box.C - box.E, box.C + box.E
	local t0, t1 = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local d = b[axis] - a[axis]
		if math.abs(d) < 1e-6 then
			if a[axis] < lo[axis] or a[axis] > hi[axis] then return false end
		else
			local u, v = (lo[axis] - a[axis]) / d, (hi[axis] - a[axis]) / d
			t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
			if t0 > t1 then return false end
		end
	end
	return true
end
local ground, blocked, wide, samples = Schema.Ground * scale, 0, {}, 0
for _, b in boxes do
	if b.C.Y - b.E.Y < ground + 0.55 * 3 * scale / 2 and math.abs(b.C.X) > 0 and math.max(b.E.X, b.E.Z) > 0.75 * scale then table.insert(wide, b.Name) end
end
check("nothing below the knee is wider than a slim shin (" .. table.concat(wide, ",") .. ")", #wide == 0)
for _, side in { -1, 1 } do
	for k = 0, 15 do
		local a = k / 16 * math.pi * 2
		local dir = V3.new(math.cos(a), 0, math.sin(a))
		local ankle = V3.new(side * 0.5 * scale, ground + 1, 0)
		local player = ankle + dir * (0.5 * scale + 3)
		local eye, camera = player + V3.new(0, 2, 0), player + dir * 12 + V3.new(0, 4, 0)
		local standing = true -- only places a player can stand: not inside the other leg or between them
		for _, b in boxes do
			local d = player - b.C
			if math.abs(d.X) < b.E.X + 1 and math.abs(d.Z) < b.E.Z + 1 and player.Y + 3 > b.C.Y - b.E.Y and player.Y < b.C.Y + b.E.Y then standing = false end
		end
		if not standing then continue end
		samples += 1
		for _, b in boxes do if hitsBox(eye, camera, b) then blocked += 1; print("  camera ray meets " .. b.Name); break end end
	end
end
check("follow camera behind a player at either ankle never passes through the Titan (" .. blocked .. "/" .. samples .. ")", blocked == 0 and samples >= 16)

-- 5. Baize steers round the pillars and its pounce never clips one.
local boss = World.Bosses.VenerableBaize
local pillars = Bodies.pillars(boss)
check("four frost pillars from shared data", #pillars == 4 and src("src/server/Services/BossArenas.luau"):find("Bodies.pillars(boss)", 1, true))
-- The columns stand on the arena floor wherever the arena is (3 Dec 2026: on the summit they stood at
-- Y 0, 600 studs under the floor, and a phase change mid-pounce dropped Baize into the void).
check("frost pillars stand on the arena floor", pillars[1].Base == boss.Spawn.Y - 3
	and src("src/server/Services/BossArenas.luau"):find("pillar.Base + pillar.Top / 2", 1, true) ~= nil)
local rng = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end }
local c = boss.Arena.Center
-- both bodies Baize fights in: the stand-in costume's hull (phase 1) and the sculpt's longer one (phase 2 skin)
for _, body in { "Beast", "BaizeSculpt" } do
local clear = Bodies.clearance(Bodies.Hulls[body], boss.Scale)
math.randomseed(11)
local inside, stuck = 0, 0
for _ = 1, 160 do
	local x, z = c.X + rng:NextNumber(-80, 80), c.Z + rng:NextNumber(-80, 80)
	local tx, tz = c.X + rng:NextNumber(-80, 80), c.Z + rng:NextNumber(-80, 80)
	local ok = true
	for _, p in pillars do if math.abs(x - p.X) < p.Half + clear + 1 and math.abs(z - p.Z) < p.Half + clear + 1 then ok = false end end
	for _, p in pillars do if math.abs(tx - p.X) < p.Half + clear + 1 and math.abs(tz - p.Z) < p.Half + clear + 1 then ok = false end end
	if not ok then continue end
	local arrived = false
	for _ = 1, 600 do
		local wx, wz = Bodies.steer(x, z, tx, tz, pillars, clear)
		local dx, dz = wx - x, wz - z
		local len = math.sqrt(dx * dx + dz * dz)
		if math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2) < 1 then arrived = true; break end
		x, z = x + dx / math.max(len, 1e-6) * math.min(len, 0.5), z + dz / math.max(len, 1e-6) * math.min(len, 0.5)
		for _, p in pillars do if math.abs(x - p.X) < p.Half + clear * 0.5 and math.abs(z - p.Z) < p.Half + clear * 0.5 then inside += 1 end end
	end
	if not arrived then stuck += 1 end
end
check(body .. " steered walks never enter a pillar's footprint", inside == 0)
check(body .. " steered walks reach their goal", stuck == 0)
end
local clear = Bodies.clearance(Bodies.Hulls.Beast, boss.Scale)
local high, clipped, oldClipped = 0, 0, 0
for k = 1, 40 do
	local p = pillars[(k % 4) + 1]
	local perchY = Bodies.perchY(p, boss.Scale)
	high = perchY
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(4 + clear, 70)
	local from = { p.X + math.cos(a) * r, p.Base + 3 * boss.Scale, p.Z + math.sin(a) * r }
	local perch, radius = { p.X, perchY, p.Z }, p.Half * math.sqrt(2) + 2.5 * boss.Scale
	for step = 0, 40 do
		local u = step / 40
		for _, path in { Bodies.arc(from, perch, perchY, radius, false, true, u), Bodies.arc(perch, from, perchY, radius, true, false, u) } do
			local d = math.sqrt((path[1] - p.X) ^ 2 + (path[3] - p.Z) ^ 2)
			if d < p.Half + 2.5 * boss.Scale * 0.5 and path[2] - 3 * boss.Scale < p.Base + p.Top - 0.01 then clipped += 1 end
		end
		local old = { from[1] + (perch[1] - from[1]) * u, from[2] + (perch[2] - from[2]) * u, from[3] + (perch[3] - from[3]) * u }
		local d = math.sqrt((old[1] - p.X) ^ 2 + (old[3] - p.Z) ^ 2)
		if d < p.Half + 2.5 * boss.Scale * 0.5 and old[2] - 3 * boss.Scale < p.Base + p.Top - 0.01 then oldClipped += 1 end
	end
end
check("pounce rises before and falls after the column (0 clipping samples)", clipped == 0)
check("the old straight-line pounce clipped the column (regression proof)", oldClipped > 0)
check("perched feet rest on the pillar top", math.abs(high - 3 * boss.Scale - pillars[1].Base - pillars[1].Top - 0.2) < 1e-6)

-- 6. Real CostumeKit on rigs: non-colliding welded pieces, phases, hidden creature bodies.
local Kit = Scene.load("src/server/Services/CostumeKit.luau", { game = { GetService = function() return { WaitForChild = function() return { Shared = { CostumeSchema = Schema, BossRigs = { ByTemplate = {} } } } end } end } })
for key, look in LOOKS do
	local rig = Scene.rig(key)
	local stock = Instance.new("Part"); stock.Name = "AsuraWeapon"; stock.Parent = rig
	local folder, missing = Kit.build(rig, look, 1)
	local bad, count = 0, 0
	for _, piece in folder:GetChildren() do
		count += 1
		local weld = piece:FindFirstChild("AsuraBind")
		if piece.CanCollide or piece.CanQuery or piece.CanTouch or not piece.Massless or piece.Anchored or not weld or weld.Part1 ~= piece or weld.Part0.Parent ~= rig then bad += 1 end
	end
	check(key .. " every piece is a non-colliding welded part on a live limb", bad == 0 and count == #look.Pieces and #missing == 0)
	check(key .. " carries its own weapon (generic block removed)", rig:FindFirstChild("AsuraWeapon") == nil and rig:GetAttribute("AsuraWeaponVisual") == "Costume")
	local hidden = rig:FindFirstChild("UpperTorso").Transparency == 1
	check(key .. " creature looks hide the humanoid, humanoid looks keep it", hidden == (look.Rig == "Creature"))
	if (look.Phases or 1) > 1 then
		Kit.phase(rig, 2)
		local wrong = 0
		for _, piece in folder:GetChildren() do
			local tag = piece:GetAttribute("AsuraPhase")
			if tag and (piece.Transparency == 1) ~= (tag ~= 2) then wrong += 1 end
		end
		check(key .. " phase 2 shows its own pieces and hides phase 1's", wrong == 0)
	end
end
local beast = Scene.rig("Baize")
Kit.build(beast, LOOKS.VenerableBaize, 1)
local leg = beast.AsuraAttire:FindFirstChild("ForelegL")
local hinge = leg:GetAttribute("AsuraPivot") * leg.Size
local expect = leg.AsuraBind.C0:PointToObjectSpace(V3.new(-0.75, -1.05, -1.25))
check("joint hinge stored scale-free and maps back to the authored shoulder", (hinge - expect).Magnitude < 1e-4)
beast:ScaleTo(1.5)
check("hinge survives Model:ScaleTo (emulated)", ((leg:GetAttribute("AsuraPivot") * leg.Size) - expect * 1.5).Magnitude < 1e-3)
local finger = Scene.rig("Wyrm"); Kit.build(finger, LOOKS.AzureWyrm, 1)
check("wing tips ride the inner wing (second hinge)", finger.AsuraAttire.WingFingerL:GetAttribute("AsuraPivot2") ~= nil)
local shen = Scene.rig("Shen"); Kit.build(shen, LOOKS.GrandmasterShen, 1)
check("rig skin and cloth take the phase colours", shen.Head.Color == shen.AsuraAttire:GetAttribute("Skin1") and shen.UpperTorso.Color == shen.AsuraAttire:GetAttribute("Cloth1"))
Kit.phase(shen, 2)
check("chimera recolours the rig", shen.UpperTorso.Color == shen.AsuraAttire:GetAttribute("Cloth2"))

-- 7. Skin binding: per-actor keys, phase templates, valid binding, diagnosed failures.
local function mesh(name, bone)
	local m = Instance.new("MeshPart"); m.Name = name; m:SetAttribute("AsuraBone", bone)
	local a = Instance.new("Attachment"); a.Name = "AsuraBind"; a.CFrame = CF.new(); a.Parent = m
	m.Size, m.CFrame = V3.new(1, 1, 1), CF.new()
	return m
end
local library = Instance.new("Folder"); library.Name = "AsuraAssets"
local function template(name, bones)
	local t = Instance.new("Model"); t.Name = name
	for _, b in bones do mesh("Skin" .. b, b).Parent = t end
	t.Parent = library
	return t
end
local full = table.clone(Schema.RequiredBones.Humanoid)
template("AsuraBoss_GeneralZhao", full)
template("AsuraBoss_IronBull_P1", full)
template("AsuraBoss_GrandmasterShen_P2", { "Head", "UpperTorso" })
local storage = { FindFirstChild = function(_, n) return if n == "AsuraAssets" then library else nil end }
local prewarmFolder = Instance.new("Folder"); prewarmFolder.Name = "AsuraSkinPrewarm"
local switches: any = {}
local Skin = Scene.load("src/server/Services/BossSkin.luau", {
	workspace = { GetAttribute = function(_, name) return switches[name] end },
	game = { GetService = function(_, n) return if n == "ServerStorage" then storage else { FindFirstChild = function() return prewarmFolder end, WaitForChild = function() return { Shared = { CostumeSchema = Schema, BossRigs = { ByTemplate = {} }, BossBodies = Bodies, AnselmScenes = { on = function(which) return which == "Change" end } } } end } end },
	script = { Parent = { PbrAssets = { validate = function() return true end } } } })
local function actor(key, encounter, phase)
	local rig = Scene.rig(key)
	rig:SetAttribute("AsuraLookKey", key); rig:SetAttribute("AsuraEncounter", encounter); rig:SetAttribute("AsuraBossPhase", phase)
	return rig
end
local zhao, bull = actor("GeneralZhao", "TwinSentinels", 1), actor("IronBull", "TwinSentinels", 1)
check("each Twin resolves its own template", Skin.resolve(library, zhao).Name == "AsuraBoss_GeneralZhao" and Skin.resolve(library, bull).Name == "AsuraBoss_IronBull_P1")
do -- the new Monk takes the old one's place as soon as his body is there, and only his
	local monk = actor("CorruptWanderingMonk", nil, nil)
	template("AsuraBoss_CorruptWanderingMonk", full)
	check("today's Monk while the new body is not there", Skin.resolve(library, monk).Name == "AsuraBoss_CorruptWanderingMonk")
	template("AsuraBoss_CorruptWanderingMonk_V1", full)
	check("the new body takes his place wherever he stands", Skin.resolve(library, monk).Name == "AsuraBoss_CorruptWanderingMonk_V1")
	monk:SetAttribute("AsuraStockBody", true)
	check("one who only borrows the look keeps the old body", Skin.resolve(library, monk).Name == "AsuraBoss_CorruptWanderingMonk")
	check("and nobody else's", Skin.resolve(library, zhao).Name == "AsuraBoss_GeneralZhao")
end
do -- Anselm's new body lies in the library and stays unused until its switch is on
	local shen = actor("GrandmasterShen", nil, 1)
	local old, new = template("AsuraBoss_GrandmasterShen_P1", full), template("AsuraBoss_GrandmasterShen_P1_V1", full)
	check("the new Anselm waits for his switch", Skin.resolve(library, shen).Name == "AsuraBoss_GrandmasterShen_P1")
	switches.AsuraAnselmBody = true
	check("switched on, he is the new one", Skin.resolve(library, shen).Name == "AsuraBoss_GrandmasterShen_P1_V1")
	shen:SetAttribute("AsuraBossPhase", 2)
	check("his second form keeps its old body", Skin.resolve(library, shen) == nil or Skin.resolve(library, shen).Name == "AsuraBoss_GrandmasterShen_P2")
	switches.AsuraAnselmBody = nil
	old:Destroy(); new:Destroy()
end
Kit.build(zhao, LOOKS.GeneralZhao, 1)
check("a valid template binds, hides the rig and the costume but keeps the weapon", Skin.attach(zhao) and zhao:FindFirstChild("AsuraBossSkin")
	and zhao.UpperTorso.Transparency == 1 and zhao.AsuraAttire.Lamellar0.Transparency == 1 and zhao.AsuraAttire.GuandaoHaft.Transparency == 0
	and zhao:GetAttribute("AsuraSkinStatus") == "Template:AsuraBoss_GeneralZhao")
template("AsuraBoss_SlumberingTitan_P1", full)
local titan = actor("SlumberingTitan", "SlumberingTitan", 1)
titan:SetAttribute("AsuraBody", "TitanSculpt") -- spawned with its sculpt body already, so the skin keeps it
local titanOk = Skin.attach(titan)
local sides = { [true] = 0, [false] = 0 }
if titanOk then for _, p in titan.AsuraBossSkin:GetChildren() do if p:IsA("MeshPart") then sides[p.DoubleSided] += 1 end end end
check("Cairn's skin draws back faces; other skins stay one-sided", titanOk and sides[true] == #full and sides[false] == 0
	and zhao.AsuraBossSkin:FindFirstChildWhichIsA("MeshPart").DoubleSided ~= true)
template("AsuraBoss_AzureWyrm_P1", full)["Skin" .. full[1]].Name = "model.007" -- one of Skarn's six membrane chunks
local wyrmSkin = actor("AzureWyrm", "AzureWyrm", 1)
wyrmSkin:SetAttribute("AsuraBody", "WyrmSculpt") -- spawned with its sculpt body, as Cairn above
local wyrmOk, wsides = Skin.attach(wyrmSkin), { [true] = 0, [false] = 0 }
if wyrmOk then for _, p in wyrmSkin.AsuraBossSkin:GetChildren() do if p:IsA("MeshPart") then wsides[p.DoubleSided == true] += 1 end end end
check("Skarn draws back faces on his wing chunks only", wyrmOk and wsides[true] == 1 and wsides[false] == #full - 1)
local bound = 0
for _, p in zhao.AsuraBossSkin:GetChildren() do if p:FindFirstChildOfClass("WeldConstraint") and not p.CanCollide and not p.CanQuery then bound += 1 end end
check("skin meshes are welded, non-colliding and non-querying", bound == #full and #full == 15)
local shenActor = actor("GrandmasterShen", "GrandmasterShen", 2)
check("an incomplete phase template is refused and diagnosed", not Skin.attach(shenActor) and string.find(shenActor:GetAttribute("AsuraSkinStatus"), "missing LowerTorso", 1, true))
local wu = actor("SovereignWu", "SovereignWu", 1)
check("a missing template falls back to the costume, named", not Skin.attach(wu) and string.find(wu:GetAttribute("AsuraSkinStatus"), "Fallback:Costume (no AsuraBoss_SovereignWu_P1", 1, true))
-- Post-F26 Shen handoff: a skin must cover every limb it hides, and a skin that carries its own weapon
-- replaces the costume weapon (no doubled blade); a later phase without one shows the costume weapon again.
local handless = table.clone(full); table.remove(handless, table.find(handless, "LeftHand"))
template("AsuraBoss_Handless", handless)
local handActor = actor("Handless", "Handless", 1)
check("a humanoid skin missing a hand is refused (hands would vanish)", not Skin.attach(handActor) and string.find(handActor:GetAttribute("AsuraSkinStatus"), "missing LeftHand", 1, true))
local armed = template("AsuraBoss_GrandmasterShen_P1", full)
local blade = mesh("GlaiveBladeMesh", "RightHand"); blade:SetAttribute("AsuraRole", "Weapon"); blade.Parent = armed
library.AsuraBoss_GrandmasterShen_P2:Destroy()
mesh("Shen2_Bead1", "Head").Parent = template("AsuraBoss_GrandmasterShen_P2", full)
local master = actor("GrandmasterShen", "GrandmasterShen", 1)
Kit.build(master, LOOKS.GrandmasterShen, 1)
check("a skin with its own weapon hides the costume weapon", Skin.attach(master) and master.AsuraBossSkin:GetAttribute("OwnsWeapon") == true
	and master.AsuraAttire.MasterGlaiveBlade.Transparency == 1 and master.AsuraBossSkin.GlaiveBladeMesh.Transparency == 0)
check("the next form's template is copied once for clients to preload", prewarmFolder:FindFirstChild("AsuraBoss_GrandmasterShen_P2") ~= nil)
Kit.phase(master, 1)
check("re-showing the phase keeps the costume weapon hidden under a weapon skin", master.AsuraAttire.MasterGlaiveBlade.Transparency == 1)
master:SetAttribute("AsuraBossPhase", 2); Kit.phase(master, 2)
check("phase 2 skin without a weapon shows the costume glaive again", Skin.attach(master) and master.AsuraBossSkin:GetAttribute("OwnsWeapon") == false
	and master.AsuraAttire.GlaiveHaft.Transparency == 0 and master.AsuraAttire.MasterGlaiveBlade.Transparency == 1
	and master:GetAttribute("AsuraSkinStatus") == "Template:AsuraBoss_GrandmasterShen_P2")
check("no bead floats round the head of his second form", master.AsuraBossSkin.Shen2_Bead1.Transparency == 1 and master.AsuraBossSkin.SkinHead.Transparency == 0)
check("creature skins only need the root bone", Schema.RequiredBones.Creature[1] == "HumanoidRootPart" and #Schema.RequiredBones.Creature == 1)
check("template names: phase, look, then legacy", table.concat(Schema.templates("GeneralZhao", 2, "TwinSentinels", "Ancient Oath"), ",")
	== "AsuraBoss_GeneralZhao_P2,AsuraBoss_GeneralZhao,AsuraBoss_TwinSentinels_Ancient Oath,AsuraBoss_TwinSentinels")

-- 8. The entry handoff (#16): lock, protection, hold, deferral, skip, release.
local window = HandoffRules.window("Intro", 10)
check("lock covers the shot, protection adds the camera blend", window.Lock == 10 + HandoffRules.Shots.Intro and window.Ends == window.Lock + HandoffRules.Blend)
check("no impact before readable control + lead", HandoffRules.defer(10.5, window) == window.Ends + HandoffRules.Lead and HandoffRules.defer(99, window) == 99)
local skipped = HandoffRules.skip(window, 11)
check("skipping ends the lock now and keeps the blend", skipped.Lock == 11 and skipped.Ends == 11 + HandoffRules.Blend and skipped.Skipped)
local fighters, now, held = {}, 100, {}
for _, id in { 1, 2, -9 } do fighters[id] = { Fighter = Combat.new(id, "Jian", 0) } end
local Characters = { Now = function() return now end, GetEntity = function(id) return fighters[id] end,
	Cinematic = function(id, d) Combat.cinematic(fighters[id].Fighter, now, d) end }
local Handoff = Scene.load("src/server/Services/EncounterHandoff.luau", {
	game = { GetService = function() return { WaitForChild = function() return { Shared = { BossHandoff = HandoffRules } } end } end },
	script = { Parent = { CharacterService = Characters } } })
Handoff.SetHolder(function(boss, t) held[boss] = t end)
local open = Handoff.begin("TwinSentinels", "Intro", { 1, 2 }, { -9 })
local function hit(id) return Combat.applyArea(fighters[-9].Fighter, fighters[id].Fighter, now, 40, 20, true, true, {}) end
now = 101
check("participants are locked and cannot be struck during the shot", hit(1) == "Whiff" and fighters[1].Fighter.State == "Recovery" and Combat.isInvulnerable(fighters[2].Fighter, now))
check("the boss is held until control returns", held.TwinSentinels == open.Ends)
check("boss impacts defer to the readable lead", Handoff.defer("TwinSentinels", 101.2) == open.Ends + HandoffRules.Lead)
local ok1 = Handoff.skip(1)
now = 101 + HandoffRules.Blend + 0.01
check("one skip frees only that player, after the blend", ok1 and not Combat.isInvulnerable(fighters[1].Fighter, now) and Combat.isInvulnerable(fighters[2].Fighter, now)
	and held.TwinSentinels == open.Ends)
local before = held.TwinSentinels
Handoff.skip(2)
check("when everyone has skipped the boss hold ends with them", held.TwinSentinels < before and held.TwinSentinels == now + HandoffRules.Blend)
check("a second skip is refused", not Handoff.skip(2))
fighters[1].Fighter = Combat.new(1, "Jian", 0)
Handoff.begin("GrandmasterShen", "Phase", { 1 })
now = 101.3
Handoff.release(1)
check("death/leave releases the lock immediately", not Combat.isInvulnerable(fighters[1].Fighter, now + 0.01) and not Handoff.isProtected(1))
check("protection ends exactly when control resumes", (function()
	fighters[2].Fighter = Combat.new(2, "Jian", 0)
	local w = Handoff.begin("SovereignWu", "Intro", { 2 })
	now = w.Ends - 0.01
	local inside = hit(2) == "Whiff"
	now = w.Ends + 0.01
	return inside and hit(2) == "Hit"
end)())
local ai = src("src/server/Services/AIService.luau")
check("phase wave is scheduled no sooner than the handoff allows", string.find(ai, "scheduleShockwave(agent, transition.Shockwave, now, false, HandoffRules.earliest(window))", 1, true) ~= nil)
check("boss entry opens the Intro handoff and announces the shot", string.find(ai, 'Handoff.begin(boss.Id, "Intro", participants, members, shot)', 1, true) and string.find(ai, "shot = shot })", 1, true))
check("held bosses neither move nor attack", string.find(ai, "if now < agent.HoldUntil then", 1, true) and string.find(src("src/server/Services/BossTactics.luau"), "function Tactics.hold", 1, true))
check("every boss impact passes the handoff", string.find(src("src/server/Services/BossAttackService.luau"), "impact = Handoff.defer(encounter, impact)", 1, true) ~= nil)
check("fights forget their handoff; leavers are released", string.find(src("src/server/Services/WorldService.luau"), "EncounterHandoff.forget(fight.BossId)", 1, true)
	and string.find(src("src/server/Services/WorldService.luau"), "EncounterHandoff.release(userId)", 1, true))
local phaseWindow = HandoffRules.window("Phase", 0)
for id, boss in World.Bosses do
	for _, phase in boss.Phases do
		if phase.Transition then
			check(id .. " transition still ends near its authored length", HandoffRules.earliest(phaseWindow) <= phase.Transition.Duration + 0.1)
		end
	end
end

-- 9. Client side of the handoff: shot, closed input, skip on any command, restore on reset/KO.
local log = {}
local camera = { BossShotState = nil }
function camera:BossShot(id, d) self.BossShotState = { Id = id, D = d }; table.insert(log, "shot" .. d) end
function camera:EndBossShot() self.BossShotState = nil; table.insert(log, "end") end
local input = { MenuOpen = false, OnCommand = nil }
function input:SetMenu(open) self.MenuOpen = open; table.insert(log, "menu" .. tostring(open)) end
function input:Label(c) return if c == "Interact" then "E" else "?" end
local cueListener, sent = nil, {}
local own = { Snapshot = { State = "Idle" } }
local state = { LocalId = 7, OnCue = function(_, f) cueListener = f; return function() end end, Own = function() return own end }
local pill = Instance.new("TextButton")
local Controller = Scene.load("src/client/Controllers/EncounterHandoffController.luau", {
	game = { GetService = function(_, n) return if n == "Players" then { LocalPlayer = { GetAttribute = function() return "TwinSentinels" end } } else { WaitForChild = function() return { Shared = { InputMap = InputMap } } end } end },
	script = { Parent = { WaitForChild = function(_, n) return n end } },
	require = function(m) return if m == "UiKit" then { button = function() return pill end } else m end })
local client = Controller.new(state, camera, input, { Gui = (function() local g = Instance.new("ScreenGui"); g.DisplayOrder = 10; return g end)() }, function(a) table.insert(sent, a) end)
cueListener({ Kind = "BossIntro", Source = -9, Data = { participants = { 7 }, shot = 2.4, boss = "TwinSentinels" } })
check("entry shot frames the boss for the server's lock and closes input", camera.BossShotState and camera.BossShotState.D == 2.4 and input.MenuOpen and pill.Visible)
input.OnCommand("Light")
check("any command skips: intent sent, camera and input restored", sent[1] == "Skip" and camera.BossShotState == nil and not input.MenuOpen and not pill.Visible)
cueListener({ Kind = "BossPhase", Source = -9, Data = { participants = { 7 }, shot = 1.2 } })
cueListener({ Kind = "BossReset", Source = -9, Data = {} })
check("reset ends a shot and restores input", camera.BossShotState == nil and not input.MenuOpen)
cueListener({ Kind = "BossEnrage", Source = -9, Data = { boss = "TwinSentinels", shot = 1.1 } })
own.Snapshot.State = "KO"; client:Update()
check("death mid-shot restores the follow camera and input", camera.BossShotState == nil and not input.MenuOpen)
own.Snapshot.State = "Idle"
cueListener({ Kind = "BossPhase", Source = -9, Data = { participants = { 8 }, boss = "Other", shot = 1.2 } })
check("other players' shots are ignored", camera.BossShotState == nil)
cueListener({ Kind = "BossIntro", Source = -9, Data = { participants = { 7 }, shot = 2.4 } })
camera.BossShotState = nil; client:Update()
check("a shot that ends naturally reopens input", not input.MenuOpen and #sent == 1)
check("bootstrap mounts the handoff and creature controllers", string.find(src("src/client/Bootstrap.client.luau"), "Handoff.new(state, camera, input, ui", 1, true)
	and string.find(src("src/client/Bootstrap.client.luau"), "creatures:Update(frame)", 1, true))
check("interface leaves handoff shots to the controller", string.find(src("src/client/Controllers/InterfaceController.luau"), "if data.shot == nil then self.Camera:BossShot", 1, true) ~= nil)
check("boss framing grows with the actor", string.find(src("src/client/Controllers/BossCinematics.luau"), "span * 1.4 + 6", 1, true) ~= nil)

-- 10. Creature poses, readable phase VFX and counter teaching (#13).
local Motion = Scene.load("src/client/Controllers/CreatureMotion.luau", { game = { GetService = function() return {} end } })
local fl, fr, hl = Motion.angles("LegFL", 0, 1, 1, nil, false), Motion.angles("LegFR", 0, 1, 1, nil, false), Motion.angles("LegHR", 0, 1, 1, nil, false)
check("trot moves diagonal legs together and opposite pairs apart", math.abs(fl - hl) < 1e-9 and math.abs(fl + fr) < 1e-9 and math.abs(fl) > 0.1)
check("legs rest when standing", Motion.angles("LegFL", 0, 1, 0, nil, false) == 0)
check("jaw opens for grabs and breath", Motion.angles("Jaw", 0, 0, 0, "PerilousGrab", false) > math.rad(20) and Motion.angles("Jaw", 0, 0, 0, nil, false) < math.rad(6))
local _, _, flap = Motion.angles("WingL", 0.2, 0, 0, nil, true)
local _, _, fold = Motion.angles("WingL", 0.2, 0, 0, nil, false)
check("wings beat in flight and fold on the ground", math.abs(flap) > math.rad(10) and fold < 0 and fold > math.rad(-20))
local _, sweep = Motion.angles("Tail1", 0.25, 0, 0, "Tail", false)
check("tail strike sweeps wide", math.abs(sweep) > math.rad(15))
local effects = src("src/client/Controllers/BossEffects.luau")
check("phase bloom is translucent and sized to the actor, not 35 studs", string.find(effects, "Vector3.one * span * 1.6", 1, true) and not string.find(effects, "Vector3.one * 35", 1, true))
local counters = {}
for _, kind in { "PerilousSweep", "PerilousThrust", "PerilousGrab", "Gravity", "Shockwave", "Barrage" } do
	local _, counter = BossRules.classify(kind)
	counters[counter] = true
end
for counter in counters do
	local keys = BossRules.CounterKeys[counter]
	local text = keys and TutorialRules.text(keys, function(c) return InputMap.label(c, "Keyboard") end)
	check("counter '" .. counter .. "' teaches real keys: " .. tostring(text), text and not string.find(text, "{", 1, true) and not string.find(text, "[?]", 1, true))
end
-- The banner gives the player an order, never the counter's bare name (c19 critique: "PERILOUS — AIR GLIDE" read as the boss's move).
for _, kind in { "PerilousSweep", "Tail", "PerilousThrust", "PerilousCut", "PerilousGrab", "Gravity", "Shockwave", "Leap", "Ritual", "Breath", "Barrage" } do
	local _, counter = BossRules.classify(kind)
	local call = BossRules.CounterCall[counter]
	check("banner for " .. kind .. " is an order, not the counter's name: " .. tostring(call),
		type(call) == "string" and call == string.upper(call) and call ~= string.upper(counter) and #call <= 20)
end
check("the banner shows the order", string.find(src("src/client/Controllers/CombatHud.luau"),
	"Callouts.warn(self.Callouts, BossRules.CounterCall[order] or order,", 1, true) ~= nil)
check("whoever stands too far to run under Skarn's breath is told to glide over it", string.find(src("src/client/Controllers/CombatHud.luau"), '> data.safe + 30 then order = "Air Glide" end', 1, true) ~= nil)
check("hints only on the first few warnings", BossRules.CounterHintCount == 3 and string.find(src("src/client/Controllers/CombatHud.luau"), "count <= BossRules.CounterHintCount", 1, true))
check("felled-in-flight bosses come down before dissolving", string.find(src("src/server/CharacterService.luau"), "A boss felled mid-flight", 1, true) ~= nil)

-- 11. The shared boss animation contract (F10): per actor, phase and attack, honest fallbacks.
local function attrs(t) return function(name) return t[name] end end
local none = attrs({})
for look, sets in AnimRules.Moves do
	for phase = 1, #sets do
		local slots = AnimRules.slots(look, phase)
		local stock, ids = 0, 0
		for _, action in slots do
			local r = AnimRules.resolve(look, phase, action, nil, "R15", none)
			if r.Source == "Stock" and AnimRules.validId(r.Id) then stock += 1 end
			if string.sub(r.Key, 1, #look + 3) == look .. "_P" .. phase then ids += 1 end
		end
		check(look .. " P" .. phase .. ": every slot falls back to a stock track under its own key", stock == #slots and ids == #slots)
		for _, move in Attacks[sets[phase]] do check(look .. " P" .. phase .. " requests " .. move.Id, table.find(slots, move.Id) ~= nil) end
	end
end
check("every roster boss look has a move contract", AnimRules.Moves.GrandmasterShen and AnimRules.Moves.AzureWyrm and AnimRules.Moves.IronBull and AnimRules.Moves.GeneralZhao)
local spears = AnimRules.resolve("SovereignWu", 1, "SoulSpears", nil, "R15", none)
local thrust = AnimRules.resolve("GeneralZhao", 1, "LightningSpear", nil, "R15", none)
check("attack kinds pick their stand-in (cast vs thrust)", spears.Id ~= thrust.Id and spears.Key == "SovereignWu_P1_SoulSpears" and not spears.Looped)
local creature = AnimRules.resolve("VenerableBaize", 2, "MeteorPounce", nil, "Creature", none)
check("a creature with nothing authored keeps its procedural pose", creature.Source == "Procedural" and creature.Id == nil)
local wide = attrs({ AsuraBossAnimation_SlumberingTitan_CryptHand = "rbxassetid://111" })
check("a look-wide override survives the phase change", AnimRules.resolve("SlumberingTitan", 1, "CryptHand", nil, "Creature", wide).Id == "rbxassetid://111"
	and AnimRules.resolve("SlumberingTitan", 2, "CryptHand", nil, "Creature", wide).Source == "Override")
local phased = attrs({ AsuraBossAnimation_SovereignWu_P2_Idle = "rbxassetid://222", AsuraBossAnimation_SovereignWu_Idle = "rbxassetid://333" })
check("a phase override beats the look-wide one only in its phase", AnimRules.resolve("SovereignWu", 2, "Idle", nil, "R15", phased).Id == "rbxassetid://222"
	and AnimRules.resolve("SovereignWu", 1, "Idle", nil, "R15", phased).Id == "rbxassetid://333")
check("an attack without its own track uses the look's Strike override", AnimRules.resolve("GeneralZhao", 1, "ThunderQuickstep", nil, "R15",
	attrs({ AsuraBossAnimation_GeneralZhao_Strike = "rbxassetid://444" })).Id == "rbxassetid://444")
check("Shen's legacy override names still count", AnimRules.resolve("GrandmasterShen", 2, "Transform", nil, "R15",
	attrs({ AsuraBossAnimation_Shen_Phase2_Transform = "rbxassetid://555" })).Source == "Override")
check("malformed overrides are ignored", AnimRules.resolve("SovereignWu", 1, "Idle", nil, "R15", attrs({ AsuraBossAnimation_SovereignWu_Idle = "555" })).Source == "Stock")
check("status names the stand-ins honestly", AnimRules.status("GrandmasterShen", 1, "R15", none) == "Fallback:Stock 0/13 authored (first missing GrandmasterShen_P1_Idle)"
	and string.find(AnimRules.status("AzureWyrm", 1, "Creature", none), "Fallback:CreatureMotion 0/8", 1, true) ~= nil)
-- Slots a look can never enter are marked, so audits skip them (Wyrm chat, 10 Dec 2026).
do
	local never = AnimRules.NotApplicable.AzureWyrm
	local count, gaitNames = 0, true
	for action in never do
		count += 1
		gaitNames = gaitNames and AnimRules.resolve("AzureWyrm", 1, action, nil, "Creature", none).Priority == "Movement" -- a typo would resolve as an attack
	end
	check("Skarn's guard, turn, back and strafe slots are marked not applicable (7, all real gait or guard slots)", count == 7 and gaitNames
		and not AnimRules.applies("AzureWyrm", "GuardLoop") and not AnimRules.applies("AzureWyrm", "StrafeLeft"))
	check("his live slots and every other look's still apply", AnimRules.applies("AzureWyrm", "WalkForward") and AnimRules.applies("AzureWyrm", "RunForward")
		and AnimRules.applies("AzureWyrm", "HitLightBack") and AnimRules.applies("IronBull", "GuardLoop") and AnimRules.applies("Nobody", "TurnLeft"))
	local Flight = require("../src/shared/BossFlight")
	local asked = false
	for _, airborne in { true, false } do
		for _, speed in { 0, 0.5, 2, 6, 12, 30, 80 } do
			for _, yaw in { -3, -0.5, 0, 0.5, 3 } do
				for _, current in { "Hover", "Glide", "GlideBankLeft", "WalkForward", "RunForward" } do
					local action = Flight.gait("AzureWyrm", airborne, speed, 4, yaw, current, 10)
					if action and never[action] then asked = true end
				end
			end
		end
	end
	check("the flying gait never asks for a slot marked not applicable", not asked)
	local counted = 0
	for _, action in AnimRules.slots("AzureWyrm", 1) do if AnimRules.applies("AzureWyrm", action) then counted += 1 end end
	check("status counts only slots that apply", string.find(AnimRules.status("AzureWyrm", 1, "Creature", none), "0/" .. counted, 1, true) ~= nil)
end
local all = {}
for _, action in AnimRules.slots("IronBull", 1) do all["AsuraBossAnimation_IronBull_" .. action] = "rbxassetid://9" end
check("status reports a fully authored actor (Bull: 5 + 6 maul/shield swings + Pursuit + Zhao's 2 on the oath)", AnimRules.status("IronBull", 1, "R15", attrs(all)) == "Authored 14/14")
check("the Bull's swings are their own slots, in WeaponSchema order", #AnimRules.Melee.IronBull == 6 and AnimRules.Melee.IronBull[1] == Weapons.get("IronBullMaul").Light[1].Id
	and AnimRules.Melee.IronBull[6] == Weapons.get("IronBullMaul").WeaponArt.Id)
local guandao = Weapons.get("Guandao")
check("Zhao's Guandao swings are their own slots, in WeaponSchema order", #AnimRules.Melee.GeneralZhao == 6 and AnimRules.Melee.GeneralZhao[1] == guandao.Light[1].Id
	and AnimRules.Melee.GeneralZhao[3] == guandao.Light[3].Id and AnimRules.Melee.GeneralZhao[4] == guandao.Heavy.Id
	and AnimRules.Melee.GeneralZhao[6] == guandao.WeaponArt.Id)
local zhaoSlots = AnimRules.slots("GeneralZhao", 1)
check("Zhao requests the brief's keys, Pursuit and the Bull's two on the oath included", #zhaoSlots == 14 and table.find(zhaoSlots, "Pursuit") and table.find(zhaoSlots, "IronCharge")
	and table.find(zhaoSlots, "ColossalHammer") and table.find(zhaoSlots, "Transform") and table.find(zhaoSlots, "Guandao_Art"))
for action, list in AnimRules.Contacts.GeneralZhao do
	check("Zhao's " .. action .. " contacts are a slot with rising times", (table.find(zhaoSlots, action) ~= nil) and list[1] > 0
		and (list[2] == nil or list[2] > list[1]))
end
local spearMove = Attacks.Zhao[1]
-- The Twins step round on their own turn clips (0.9 s loops authored at 220 deg/s) instead of pivoting on planted feet.
for _, twin in { "GeneralZhao", "IronBull" } do
	local turn, rate = AnimRules.turning(twin, math.rad(-220), nil)
	check(twin .. " steps round at 220 deg/s on its TurnRight clip", turn == "TurnRight" and math.abs(rate - 1) < 1e-6)
end
-- The Twins' travel clips hold their root through the planted anticipation and leave at the move's Depart (9 Dec glide
-- fix). The server scales Depart with the windup as the client scales the clip, so it matches only while each windup is
-- the clip's first contact; test_boss_depart.luau drives BossMotion itself.
local function find(list, id) for _, m in list do if m.Id == id then return m end end return nil end
local departs = { { Attacks.Zhao, "LightningSpear", 0.4 }, { Attacks.Zhao, "ThunderQuickstep", 0.6 }, { Attacks.Bull, "IronCharge", 0.95 } }
for _, row in departs do
	local m = find(row[1], row[2])
	check(row[2] .. " leaves at " .. row[3] .. " s, inside its windup", m ~= nil and m.Depart == row[3] and m.Depart < m.Windup)
	for _, twin in { "GeneralZhao", "IronBull" } do
		check(twin .. "'s " .. row[2] .. " clip contact is the windup Depart is scaled by", m ~= nil
			and math.abs(AnimRules.Contacts[twin][row[2]][1] - m.Windup) < 1e-6)
	end
end
check("Iron Charge's bound is 7 studs high", (find(Attacks.Bull, "IronCharge") :: any).AerialHeight == 7)
local twinsGap = World.Bosses.TwinSentinels.Phases[1].GapCloser
check("the Twins' Pursuit leaves 0.6 s into its 1 s windup, on the clip's contact", twinsGap ~= nil and twinsGap.Depart == 0.6
	and math.abs(AnimRules.Contacts.GeneralZhao.Pursuit[1] - 1) < 1e-6)
for id, b in World.Bosses do
	if id == "TwinSentinels" then continue end
	for _, p in b.Phases do
		check(id .. "'s gap closer keeps the old glide (no Depart until its owner opts in)", p.GapCloser == nil or p.GapCloser.Depart == nil)
		for _, m in p.Attacks or {} do
			check(id .. "'s " .. m.Id .. " has no Depart", (m :: any).Depart == nil)
		end
	end
end
check("BossTactics passes the gap closer's Depart to Pursuit, stretched with its 1.2 s windup", string.find(src("src/server/Services/BossTactics.luau"), "Depart = if closer.Depart then closer.Depart * PURSUIT else nil", 1, true) ~= nil
	and string.find(src("src/server/Services/BossTactics.luau"), "local PURSUIT = 1.2", 1, true) ~= nil)
check("BossAttackService scales a move's Depart with its windup", string.find(src("src/server/Services/BossAttackService.luau"),
	"seen + attack.Depart * (impact - seen) / math.max(attack.Windup, 0.01)", 1, true) ~= nil)
check("the Lightning Spear clip's thrusts sit on the server's pulse spacing", spearMove.Id == "LightningSpear"
	and math.abs(AnimRules.Contacts.GeneralZhao.LightningSpear[1] - spearMove.Windup) < 1e-6
	and math.abs(AnimRules.Contacts.GeneralZhao.LightningSpear[2] - AnimRules.Contacts.GeneralZhao.LightningSpear[1] - spearMove.Interval) < 1e-6
	and #AnimRules.Contacts.GeneralZhao.LightningSpear == spearMove.Repeats)
-- Sovereign Wu's clips lock to her catalogued windups: the contact is when the server's hazard is released.
local wuSlots = AnimRules.slots("SovereignWu", 1)
for _, wuMove in Attacks.Wu do
	local list = AnimRules.Contacts.SovereignWu[wuMove.Id]
	check("Wu's " .. wuMove.Id .. " contact is its catalogued windup, on a slot she requests", list ~= nil and #list == 1
		and math.abs(list[1] - wuMove.Windup) < 1e-6 and table.find(wuSlots, wuMove.Id) ~= nil)
end
check("Wu's Strike contact matches the other bosses'", AnimRules.Contacts.SovereignWu.Strike[1] == AnimRules.Contacts.GrandmasterShen.Strike[1])
local sworn = attrs({ AsuraBossEnraged = true, AsuraBossAnimation_GeneralZhao_P1_Oath_Idle = "rbxassetid://61", AsuraBossAnimation_GeneralZhao_P1_Idle = "rbxassetid://60",
	AsuraBossAnimation_GeneralZhao_P1_IronCharge = "rbxassetid://62" })
check("under the oath Zhao prefers his Oath_ clip and falls back to the plain one", AnimRules.resolve("GeneralZhao", 1, "Idle", nil, "R15", sworn).Id == "rbxassetid://61"
	and AnimRules.resolve("GeneralZhao", 1, "IronCharge", nil, "R15", sworn).Id == "rbxassetid://62"
	and AnimRules.resolve("GeneralZhao", 1, "Idle", nil, "R15", attrs({ AsuraBossAnimation_GeneralZhao_P1_Oath_Idle = "rbxassetid://61" })).Source == "Stock")
check("an unauthored reaction resolves to nothing, never a stock strike", AnimRules.resolve("GeneralZhao", 1, "PostureBreak", nil, "R15", none).Id == nil
	and AnimRules.resolve("GeneralZhao", 1, "PostureBreak", nil, "R15", none).Source == "None"
	and AnimRules.resolve("GeneralZhao", 1, "PostureBreak", nil, "R15", attrs({ AsuraBossAnimation_GeneralZhao_PostureBreak = "rbxassetid://63" })).Priority == "Action3")
check("every attack-cancelling server state has a reaction", AnimRules.Reactions.KO and AnimRules.Reactions.StanceBroken and AnimRules.Reactions.DeathblowVictim
	and AnimRules.Reactions.Hitstun and AnimRules.Reactions.GuardBroken)
-- Phase lock: the contact lands on the impact; out-of-range time holds or skips ahead.
local function near(a, b) return math.abs(a - b) < 1e-6 end
local p0, s0, h0 = AnimRules.startPlan(0.8, 0.8)
local p1, s1, h1 = AnimRules.startPlan(0.8, 2.0)
local p2, s2, h2 = AnimRules.startPlan(0.8, 0.2)
local p3, s3, h3 = AnimRules.startPlan(0.15, -0.1)
check("a fresh attack lands its contact on the impact", near(p0, 0) and near(s0, 1) and near(h0, 0)
	and near(p1, 0) and near(s1, AnimRules.SyncSpeed.Min) and near(h1 + 0.8 / s1, 2.0)
	and near(s2, AnimRules.SyncSpeed.Max) and near(h2, 0) and near(p2 + 0.2 * s2, 0.8)
	and near(p3, 0.15) and near(h3, 0))
check("a repeat cue means the thrust its impact spacing names", AnimRules.contactFor({ 0.8, 1.5, 2.2 }, 0) == 1 and AnimRules.contactFor({ 0.8, 1.5, 2.2 }, 0.7) == 2
	and AnimRules.contactFor({ 0.8, 1.5, 2.2 }, 1.45) == 3 and AnimRules.contactFor({ 0.8, 1.5, 2.2 }, 0.2) == 1)
check("re-timing reaches the next contact or plays on", near(AnimRules.retime(1.5, 0.8, 0.7), 1) and near(AnimRules.retime(1.5, 0.8, 0.5), 1.4)
	and near(AnimRules.retime(1.5, 1.6, 0.5), 1) and near(AnimRules.retime(1.5, 0.8, 0), AnimRules.SyncSpeed.Max))
check("an unauthored Bull swing stands in with the stock strike", AnimRules.resolve("IronBull", 1, "IronBullMaul_L3", nil, "R15", none).Source == "Stock")
check("a gait follows the root: walk, run, back, strafe, standing, guard", AnimRules.gait("IronBull", 2.8, 1.7, 1, 0) == "WalkForward" and AnimRules.gait("IronBull", 9, 1.7, 1, 0) == "RunForward"
	and AnimRules.gait("IronBull", 2, 1.7, -1, 0) == "WalkBackward" and AnimRules.gait("IronBull", 2, 1.7, 0.1, 1) == "StrafeRight" and AnimRules.gait("IronBull", 2, 1.7, 0.1, -1) == "StrafeLeft"
	and AnimRules.gait("IronBull", 0.2, 1.7, 1, 0) == nil and AnimRules.gait("IronBull", 2, 1.7, 1, 0, "Blocking") == "GuardLoop" and AnimRules.gait("IronBull", 2, 1.7, 1, 0, "Blockstun") == "GuardHit")
do
	local _, rate = AnimRules.gait("IronBull", 2.805, 1.7, 1, 0)
	local _, fast = AnimRules.gait("IronBull", 40, 1.7, 1, 0)
	check("gait rate matches planted feet to the root and stays clamped", near(rate, 1) and fast == AnimRules.GaitRate.Max and AnimRules.gait("Nobody", 3, 1, 1, 0) == nil)
	local walk = AnimRules.resolve("IronBull", 1, "WalkForward", nil, "R15", none)
	check("an unauthored gait stands in with nothing, never a stock strike", walk.Source == "None" and walk.Looped and walk.Priority == "Movement")
end
-- Sovereign Wu's travel data (Wu session, 10 Dec 2026): rates that pace her cloth, turns at the default rate, and her float's start and stop.
do
	local wr, float = AnimRules.Locomotion.SovereignWu, AnimRules.Floats.SovereignWu
	check("Wu's rates: drift 8, fast glide 13, back and strafes 8", wr.WalkForward == 8 and wr.RunForward == 13 and wr.WalkBackward == 8 and wr.StrafeLeft == 8 and wr.StrafeRight == 8)
	local drift, driftRate = AnimRules.gait("SovereignWu", 9.6, 1.2, 1, 0)
	local glide, glideRate = AnimRules.gait("SovereignWu", 15.6, 1.2, 1, 0)
	check("at scale 1.2 she drifts at 9.6 studs/s and glides at 15.6, both at playback 1", drift == "WalkForward" and near(driftRate, 1) and glide == "RunForward" and near(glideRate, 1))
	local wuTurn, wuTurnRate = AnimRules.turning("SovereignWu", math.rad(220), nil)
	check("she turns at the default 220 deg/s", AnimRules.Turns.SovereignWu == true and AnimRules.TurnRates.SovereignWu == nil and wuTurn == "TurnLeft" and near(wuTurnRate, 1))
	check("her float starts with Takeoff for 0.55 s and stops with Land for 0.9 s", float.Start == "Takeoff" and float.Stop == "Land" and float.StartFor == 0.55 and float.StopFor == 0.9)
end
-- The Slumbering Titan's authored set (tools/animation/titan/): contacts lock to his catalogued windups, every gait he can
-- be asked for has a rate (a missing one would index nil), and his turns step at his own slower rate.
do
	local titanSlots = AnimRules.slots("SlumberingTitan", 1)
	for _, move in Attacks.Titan do
		local list = AnimRules.Contacts.SlumberingTitan[move.Id]
		local repeats = (move :: any).Repeats or 1
		local ok = list ~= nil and #list == repeats and math.abs(list[1] - move.Windup) < 1e-6 and table.find(titanSlots, move.Id) ~= nil
		if ok and repeats > 1 then ok = math.abs(list[2] - list[1] - (move :: any).Interval) < 1e-6 end
		check("the Titan's " .. move.Id .. " contacts are its catalogued windup and interval", ok)
	end
	local rates = AnimRules.Locomotion.SlumberingTitan
	check("the Titan has a rate for every gait the rules can pick", rates.WalkForward and rates.RunForward and rates.WalkBackward
		and rates.StrafeLeft and rates.StrafeRight)
	local action, rate = AnimRules.gait("SlumberingTitan", rates.WalkForward * 3, 3, 1, 0)
	check("the Titan's walk plants its feet at his own stride", action == "WalkForward" and near(rate, 1))
	check("the Titan strafes and backs off with his own steps", AnimRules.gait("SlumberingTitan", 3, 3, 0.1, 1) == "StrafeRight"
		and AnimRules.gait("SlumberingTitan", 3, 3, -1, 0) == "WalkBackward")
	-- Venerable Baize's authored set (tools/animation/baize/, 30 clips): contacts on his catalogued windups, a rate for every
	-- gait, turns at his own rate, and a top speed his gallop can plant (Combat Systems, 10 Dec 2026).
	local baizeSlots = AnimRules.slots("VenerableBaize", 1)
	for _, move in Attacks.Baize do
		local list = AnimRules.Contacts.VenerableBaize[move.Id]
		check("Baize's " .. move.Id .. " contact is its catalogued windup", list ~= nil and #list == 1 and math.abs(list[1] - move.Windup) < 1e-6
			and table.find(baizeSlots, move.Id) ~= nil)
	end
	local bc = AnimRules.Contacts.VenerableBaize
	check("Baize's Strike lands 0.5 s in and his Transform slam 1.55 s in", bc.Strike[1] == 0.5 and bc.Transform[1] == 1.55)
	local br = AnimRules.Locomotion.VenerableBaize
	check("Baize's gait rates are the bake's at his measured 5.5 studs per rig unit", br.WalkForward == 1.65 and br.RunForward == 7.15 and br.WalkBackward == 1.21 and br.StrafeLeft == 1.32 and br.StrafeRight == 1.32)
	local baize = World.Bosses.VenerableBaize
	local bScale = baize.Scale
	local bWalk, bWalkRate = AnimRules.gait("VenerableBaize", br.WalkForward * bScale, bScale, 1, 0)
	check("Baize's walk plants its paws at his own stride", bWalk == "WalkForward" and near(bWalkRate, 1))
	local bRun, bRunRate = AnimRules.gait("VenerableBaize", br.RunForward * bScale, bScale, 1, 0, nil, nil, 2)
	check("his second form gallops on the same rate", bRun == "RunForward" and near(bRunRate, 1))
	local ceiling = br.RunForward * bScale * AnimRules.GaitRate.Max
	check("Baize's speed cap is inside his gallop's planted range", baize.MoveSpeedCap ~= nil and baize.MoveSpeedCap <= ceiling
		and baize.MoveSpeedCap >= br.RunForward * bScale * AnimRules.GaitRate.Min, baize.MoveSpeedCap)
	local _, capRate = AnimRules.gait("VenerableBaize", baize.MoveSpeedCap, bScale, 1, 0)
	check("at his cap the gallop is not clamped (the paws match the ground)", capRate < AnimRules.GaitRate.Max and near(capRate, baize.MoveSpeedCap / (br.RunForward * bScale)))
	check("Baize names no TurnRate, so he keeps his strafe and back-step", (baize :: any).TurnRate == nil)
	local bTurn, bTurnRate = AnimRules.turning("VenerableBaize", math.rad(50), nil)
	check("Baize steps round at 50 deg/s", bTurn == "TurnLeft" and near(bTurnRate, 1) and AnimRules.Turns.VenerableBaize == true)
	local turn, turnRate = AnimRules.turning("SlumberingTitan", math.rad(45), nil)
	local _, shenRate = AnimRules.turning("GrandmasterShen", math.rad(220), nil)
	check("the Titan steps round at 45 deg/s; Shen keeps 220", turn == "TurnLeft" and near(turnRate, 1) and near(shenRate, 1))
	-- Film 6 (20 Dec): Drust's idle paws rode a building turn; his turn clip starts sooner and his gait fades from and to a stand are short
	check("Drust starts a turn clip at 20 deg/s, where other looks still wait for 40", AnimRules.turning("VenerableBaize", math.rad(25), nil) == "TurnLeft"
		and AnimRules.turning("SlumberingTitan", math.rad(25), nil) == nil and AnimRules.turning("SlumberingTitan", math.rad(41), nil) == "TurnLeft")
	check("a turn keeps stepping down to 18 deg/s for every look", AnimRules.turning("VenerableBaize", math.rad(19), "TurnLeft") == "TurnLeft"
		and AnimRules.turning("VenerableBaize", math.rad(17), "TurnLeft") == nil and AnimRules.turning("GrandmasterShen", math.rad(19), "TurnRight") == "TurnLeft")
	check("Drust's gait fades 0.05 s from a stand and 0.1 s to one; unlisted looks keep 0.2",
		near(AnimRules.gaitBlend("VenerableBaize", "FadeIn"), 0.05) and near(AnimRules.gaitBlend("VenerableBaize", "FadeOut"), 0.1)
		and near(AnimRules.gaitBlend("SlumberingTitan", "FadeIn"), 0.2) and near(AnimRules.gaitBlend("AzureWyrm", "FadeOut"), 0.2)
		and near(AnimRules.gaitBlend("VenerableBaize", "TurnKeep"), 18))
end
check("the Bull's contacts are its schema's first active frames", (function()
	local W = Weapons.get("IronBullMaul")
	local contacts = AnimRules.Contacts.IronBull
	local function near(a, b) return math.abs(a - b) < 0.002 end -- the manifest rounds to the nearest millisecond
	return near(contacts.IronBullMaul_L1[1], W.Light[1].Timing.StartupSeconds) and near(contacts.IronBullMaul_L2[1], W.Light[2].Timing.StartupSeconds) and near(contacts.IronBullMaul_L3[1], W.Light[3].Timing.StartupSeconds)
		and near(contacts.IronBullMaul_Heavy[1], W.Heavy.Timing.StartupSeconds) and near(contacts.IronBullMaul_Running[1], W.RunningAttack.Timing.StartupSeconds) and near(contacts.IronBullMaul_Art[1], W.WeaponArt.Timing.StartupSeconds)
end)())
check("cosmetic tracks drive no gameplay (no marker/keyframe hooks)", not string.find(src("src/server/Services/BossAttackService.luau") .. src("src/simulation/CombatRules.luau")
	.. src("src/server/Services/AIService.luau") .. src("src/server/CharacterService.luau"), "MarkerReached", 1, true))

-- Server: the phase reaches the skin and the status; imported tracks bind per look.
local shared = { CostumeSchema = Schema, BossBodies = Bodies, BossAnimationRules = AnimRules, WaitForChild = function() return {} end }
local Appearance = Scene.load("src/server/Services/BossAppearance.luau", {
	game = { GetService = function(_, n)
		if n == "ServerStorage" then return storage end
		return { WaitForChild = function() return { Shared = shared } end }
	end },
	script = { Parent = { BossSkin = Skin, CharacterService = { GetEntityByModel = function() return nil end }, CostumeKit = { phase = function() end } } } })
template("AsuraBoss_GrandmasterShen_P1", full)
local shen = actor("GrandmasterShen", "GrandmasterShen", 1)
Appearance.phase(shen, "DisciplinedMaster", 1)
local p1 = Skin.resolve(library, shen)
Appearance.phase(shen, "DemonicChimera", 2) -- beginTransition: the set changes before applyPhase finishes
check("the phase-2 skin resolves when the set changes (was _P1 until the transition ended)", p1.Name == "AsuraBoss_GrandmasterShen_P1"
	and Skin.resolve(library, shen).Name == "AsuraBoss_GrandmasterShen_P2")
check("phase change rewrites the animation status", string.find(shen:GetAttribute("AsuraAnimationStatus"), "first missing GrandmasterShen_P2_Idle", 1, true) ~= nil)
local tracks = Instance.new("Folder"); tracks.Name = "AsuraBossAnimations"; tracks.Parent = library
local function anim(name, id) local a = Instance.new("Animation"); a.Name = name; a.AnimationId = id; a.Parent = tracks end
anim("SovereignWu_P2_Idle", "rbxassetid://777"); anim("SovereignWuX_Idle", "rbxassetid://778"); anim("SovereignWu_Bad", "nope"); anim("AzureWyrm_Idle", "rbxassetid://779")
local wuActor = actor("SovereignWu", "SovereignWu", 1)
Appearance.bindAnimations(wuActor, library)
check("imported tracks bind to their own look only", wuActor:GetAttribute("AsuraBossAnimation_SovereignWu_P2_Idle") == "rbxassetid://777"
	and wuActor:GetAttribute("AsuraBossAnimation_SovereignWuX_Idle") == nil and wuActor:GetAttribute("AsuraBossAnimation_SovereignWu_Bad") == nil
	and wuActor:GetAttribute("AsuraBossAnimation_AzureWyrm_Idle") == nil)
check("bosses bind imported tracks at spawn", string.find(src("src/server/Services/BossAppearance.luau"), "Appearance.bindAnimations(model, ServerStorage:FindFirstChild(\"AsuraAssets\"))", 1, true) ~= nil)

-- Client: the dispatcher requests per actor and attack, re-resolves on phase, yields creature joints.
local function fakeActor(look, rig, attributes)
	local a = { Name = look, attributes = attributes or {}, loads = {} }
	a.attributes.AsuraLookKey = look; a.attributes.AsuraRig = rig
	function a:GetAttribute(n) return self.attributes[n] end
	function a:SetAttribute(n, v) self.attributes[n] = v end
	function a:FindFirstChild() return nil end
	local animator = { LoadAnimation = function(_, animation)
		local t = { Id = animation.AnimationId, IsPlaying = true, TimePosition = 0, Length = 0 }
		function t:Play(_, _, speed) self.Speed, self.IsPlaying = speed or 1, true end
		function t:AdjustSpeed(speed) self.Speed = speed end
		function t:Stop() self.IsPlaying = false end
		function t:Destroy() end
		table.insert(a.loads, t)
		return t
	end }
	local humanoid = { RigType = "R15", FindFirstChildOfClass = function() return animator end }
	function a:FindFirstChildOfClass(c) return if c == "Humanoid" then humanoid else nil end
	return a
end
-- no flying look here: BossFlight answers nothing (tools/test_wyrm_flight.luau covers it)
local FLIGHT_STUB = { Looks = {}, contacts = function() return nil end, deferredStart = function() return nil end }
local Dispatch = Scene.load("src/client/Controllers/BossAnimations.luau", {
	game = { GetService = function() return { AsurasPath = { Shared = { BossAnimationRules = AnimRules, BossFlight = FLIGHT_STUB }, Simulation = { AnimationTiming = { MAX_RATE = 1.5 } } } } end },
	script = { Parent = { PlaybackScale = { of = function() return 1, 1 end } } },
	Instance = { new = function() return { Destroy = function() end } end },
	Enum = { HumanoidRigType = { R6 = "R6" }, AnimationPriority = { Idle = 1, Action = 2, Action4 = 4 } } })
local zhaoA, bullA = fakeActor("GeneralZhao", "Humanoid"), fakeActor("IronBull", "Humanoid")
Dispatch.action(zhaoA, false, "LightningSpear", "PerilousThrust"); Dispatch.action(bullA, false, "ColossalHammer", "Shockwave")
check("each Twin requests its own attack slot", zhaoA.attributes.AsuraAnimationPlaying == "GeneralZhao_P1_LightningSpear|Stock"
	and bullA.attributes.AsuraAnimationPlaying == "IronBull_P1_ColossalHammer|Stock" and zhaoA.loads[1].Id ~= bullA.loads[1].Id)
local shenA = fakeActor("GrandmasterShen", "Humanoid")
Dispatch.action(shenA, true, nil); Dispatch.action(shenA, false, "Shockwave", "Shockwave")
check("the wave of a change of form leaves his Transform playing", #shenA.loads == 1 and shenA.loads[1].IsPlaying
	and string.find(shenA.attributes.AsuraAnimationPlaying, "_Transform", 1, true) ~= nil, shenA.attributes.AsuraAnimationPlaying)
local shenB = fakeActor("GrandmasterShen", "Humanoid")
Dispatch.action(shenB, false, "Shockwave", "Shockwave")
check("a wave of its own still starts a swing", #shenB.loads == 1, shenB.attributes.AsuraAnimationPlaying)
local wuA = fakeActor("SovereignWu", "Humanoid", { AsuraBossPhase = 1, AsuraAnimationSet = "Ancient Oath", AsuraBossAnimation_SovereignWu_P2_Idle = "rbxassetid://777" })
Dispatch.sync(wuA); Dispatch.sync(wuA)
check("idle is requested once per phase", #wuA.loads == 1 and wuA.attributes.AsuraAnimationPlaying == "SovereignWu_P1_Idle|Stock")
wuA.attributes.AsuraBossPhase, wuA.attributes.AsuraAnimationSet = 2, "Unbound"
Dispatch.sync(wuA)
check("a phase change re-resolves and plays the phase override", #wuA.loads == 2 and wuA.loads[2].Id == "rbxassetid://777" and not wuA.loads[1].IsPlaying)
local wyrmA = fakeActor("AzureWyrm", "Creature")
Dispatch.action(wyrmA, false, "AzureTail", "Tail")
check("a creature without tracks loads nothing and keeps procedural motion", #wyrmA.loads == 0 and wyrmA.attributes.AsuraAuthoredMotion == nil
	and wyrmA.attributes.AsuraAnimationPlaying == "AzureWyrm_P1_AzureTail|Procedural")
wyrmA.attributes.AsuraBossAnimation_AzureWyrm_AzureTail = "rbxassetid://880"
Dispatch.action(wyrmA, false, "AzureTail", "Tail")
check("an authored creature track plays and claims the joints", #wyrmA.loads == 1 and wyrmA.attributes.AsuraAuthoredMotion == true)
check("CreatureMotion releases joints an authored track owns", string.find(src("src/client/Controllers/CreatureMotion.luau"), "AsuraAuthoredMotion\") == true", 1, true) ~= nil)
check("telegraphs pass the move, kind and impact to the dispatcher", string.find(src("src/client/Controllers/InterfaceController.luau"), "BossAnimations.action(sourceEntity.Model, cue.Kind == \"BossPhase\" or cue.Kind == \"BossEnrage\",", 1, true) ~= nil
	and string.find(src("src/client/Controllers/InterfaceController.luau"), "if data.run then data.move .. \"Run\" else data.move, data.kind, data.impact or data.finish, data.ends)", 1, true) ~= nil)
check("the boss frame hands each actor's server state to the dispatcher", string.find(src("src/client/Controllers/InterfaceController.luau"), "BossAnimations.sync(entity.Model, entity.Snapshot and entity.Snapshot.State, entity.Snapshot)", 1, true) ~= nil)
check("Zhao's shared-Guandao light swings are cued for their clips", string.find(src("src/server/Services/AIService.luau"), "AnimationRules.Melee[e.Model:GetAttribute(\"AsuraLookKey\")]", 1, true) ~= nil)

-- The Lightning Spear plays once across its three pulses: phase-locked, re-timed, never restarted.
local clock = 100
Dispatch.now = function() return clock end
local spearA = fakeActor("GeneralZhao", "Humanoid", { AsuraBossAnimation_GeneralZhao_LightningSpear = "rbxassetid://70",
	AsuraBossAnimation_GeneralZhao_P1_Idle = "rbxassetid://71" })
Dispatch.sync(spearA)
Dispatch.action(spearA, false, "LightningSpear", "PerilousThrust", clock + 0.8)
local spear = spearA.loads[2]
check("the spear starts from its first frame at speed 1 for a 0.8 s windup", #spearA.loads == 2 and spear.Id == "rbxassetid://70" and near(spear.Speed, 1)
	and near(spear.TimePosition, 0))
local function advance(dt) clock += dt; spear.TimePosition += dt * spear.Speed; Dispatch.sync(spearA) end
advance(0.8)
check("speed returns to 1 once the first thrust lands", near(spear.Speed, 1) and near(spear.TimePosition, 0.8))
advance(0.1)
Dispatch.action(spearA, false, "LightningSpear", "PerilousThrust", 100 + 1.5 + 0.2) -- pulse 2, impact deferred 0.2 s
check("a repeat pulse re-times the running track instead of restarting it", #spearA.loads == 2 and spear.IsPlaying
	and near(spear.Speed, (1.5 - 0.9) / 0.8) and spearA.attributes.AsuraAnimationPlaying == "GeneralZhao_LightningSpear|Override")
advance(0.8)
check("the deferred second thrust lands on its server impact", near(spear.TimePosition, 1.5) and near(spear.Speed, 1))
for _, lead in { 0.5, 0.6 } do -- a light through her one Strike clip: from the front, and longer when your back is turned
	local wuL = fakeActor("SovereignWu", "Humanoid", { AsuraBossPhase = 1, AsuraBossAnimation_SovereignWu_P1_Strike = "rbxassetid://73" })
	Dispatch.action(wuL, false, "Unarmed_L1", nil, clock + lead)
	local swing = wuL.loads[#wuL.loads]
	check(`a light warned {lead} s ahead meets its blow`, swing.Id == "rbxassetid://73" and near(swing.TimePosition + swing.Speed * lead, 0.5))
end
spearA.attributes.AsuraBossAnimation_GeneralZhao_PostureBreak = "rbxassetid://72"
Dispatch.sync(spearA, "StanceBroken")
check("a posture break stops the spear and plays the authored reaction", not spear.IsPlaying and #spearA.loads == 3 and spearA.loads[3].Id == "rbxassetid://72")
Dispatch.sync(spearA, "StanceBroken")
check("a reaction plays once per state", #spearA.loads == 3)
local hollow = fakeActor("GeneralZhao", "Humanoid")
Dispatch.action(hollow, false, "Guandao_L1", "Light", clock + 0.4)
Dispatch.sync(hollow, "KO")
check("an unauthored reaction returns the actor to its idle", hollow.attributes.AsuraAnimationPlaying == "GeneralZhao_P1_Idle|Stock" and not hollow.loads[1].IsPlaying)
local fallen = fakeActor("GeneralZhao", "Humanoid")
fallen.attributes.AsuraBossAnimation_GeneralZhao_Death = "rbxassetid://73"
Dispatch.sync(fallen, "KO")
local fall = fallen.loads[#fallen.loads]
check("a fallen boss plays its authored Death", fall.Id == "rbxassetid://73" and fall.IsPlaying)
fall.Length, fall.TimePosition = 3, 1
local loads = #fallen.loads
Dispatch.sync(fallen, "KO")
check("the fall is not interrupted", fall.IsPlaying and fall.Speed ~= 0 and #fallen.loads == loads)
fall.TimePosition = 2.95
Dispatch.sync(fallen, "KO")
check("the fall holds its last frame instead of going back to idle", fall.Speed == 0 and #fallen.loads == loads)
fall.IsPlaying = false
Dispatch.sync(fallen, "KO")
check("a corpse never restarts a clip", #fallen.loads == loads)
do -- no boss strikes out of his idle pose: his lights are cued, and a shared Strike clip has the time to reach its contact
	for _, look in { "GrandmasterShen", "GeneralZhao", "IronBull", "SovereignWu", "SlumberingTitan", "VenerableBaize" } do -- Skarn has no ordinary swings
		check(look .. "'s light swings are seen", AnimRules.Melee[look] ~= nil or AnimRules.MeleeLead[look] ~= nil)
		if AnimRules.MeleeLead[look] then check(look .. "'s one strike clip lands on time", near(AnimRules.MeleeLead[look], AnimRules.Contacts[look].Strike[1])) end
	end
end
do -- a broken stance: he stays down for as long as he can be finished, then gets up
	local Stun = require("../src/shared/CombatSettings").Stun
	-- Runs one boss's broken stance at 60 frames a second and returns his clip's place in the clip at each tenth of a second.
	local function breaks(look: string, state: string)
		local prefix = "AsuraBossAnimation_" .. look .. "_P1_"
		local a = fakeActor(look, "Humanoid", { [prefix .. "Idle"] = "rbxassetid://90", [prefix .. "PostureBreak"] = "rbxassetid://91",
			[prefix .. "StaggerLoop"] = if look == "IronBull" then "rbxassetid://92" else nil })
		Dispatch.sync(a, "Idle")
		local shown, last = {}, Stun[state]
		for i = 0, math.floor(last * 60 + 0.5) - 1 do
			Dispatch.sync(a, state, { ActionSeq = 1, StateDuration = last })
			local track = a.loads[#a.loads]
			track.Length = if track.Id == "rbxassetid://91" then 1 else 1.4
			clock += 1 / 60
			track.TimePosition += track.Speed / 60
			if track.Id == "rbxassetid://91" and track.TimePosition >= 1 then track.IsPlaying = false end
			if i % 6 == 0 then table.insert(shown, { Id = track.Id, At = track.TimePosition, Playing = track.IsPlaying }) end
		end
		Dispatch.sync(a, "Idle")
		return shown, a.loads[#a.loads]
	end
	for _, state in { "StanceBroken", "GuardBroken" } do
		local ticks = Stun[state] * 10
		local bull, up = breaks("IronBull", state)
		local loops = 0
		for i = 11, #bull do if bull[i].Id == "rbxassetid://92" and bull[i].Playing then loops += 1 end end
		check("the Bulwark kneels on in his own loop until the end: " .. state, loops == #bull - 10 and #bull >= ticks - 1, loops)
		check("and then he is up again: " .. state, up.Id == "rbxassetid://90")
		local shen, rise = breaks("GrandmasterShen", state)
		local held = true
		for i = 13, #shen do if shen[i].Id ~= "rbxassetid://91" or not shen[i].Playing or shen[i].At < 0.95 then held = false end end
		check("Anselm stays on his knee until the end: " .. state, held, shen[#shen].At)
		check("and then he is up again: " .. state, rise.Id == "rbxassetid://90")
		local wu = breaks("SovereignWu", state)
		local mid = wu[math.floor(#wu / 2)]
		check("Hester hangs off balance through the middle: " .. state, mid.At > 0.3 and mid.At < 0.6 and mid.Playing, mid.At)
		check("and closes her guard as it ends: " .. state, wu[#wu].At > 0.85, wu[#wu].At)
	end
end
do -- a struck guard shows: 0.18 s of Blockstun, and the 0.4 s recoil plays out
	local Guard = Scene.load("src/client/Controllers/BossAnimations.luau", {
		game = { GetService = function() return { AsurasPath = { Shared = { BossAnimationRules = AnimRules, BossFlight = FLIGHT_STUB }, Simulation = { AnimationTiming = { MAX_RATE = 1.5 } } } } end },
		script = { Parent = { PlaybackScale = { of = function() return 1, 1 end }, GaitVelocity = { step = function(gait) gait.Velocity, gait.YawRate = V3.zero, 0 end } } },
		Instance = { new = function() return { Destroy = function() end } end },
		Enum = { HumanoidRigType = { R6 = "R6" }, AnimationPriority = { Idle = 1, Movement = 2, Action = 3, Action3 = 3, Action4 = 4 } } })
	Guard.now = function() return clock end
	local ox = fakeActor("IronBull", "Humanoid", { AsuraBossAnimation_IronBull_P1_Idle = "rbxassetid://93", AsuraBossAnimation_IronBull_P1_GuardLoop = "rbxassetid://94",
		AsuraBossAnimation_IronBull_P1_GuardHit = "rbxassetid://95" })
	local root = { CFrame = CF.new(0, 3, 0), Position = V3.new(0, 3, 0), Anchored = false, IsA = function() return true end }
	function ox:FindFirstChild(name) return if name == "HumanoidRootPart" then root else nil end
	function ox:GetScale() return 1 end
	Guard.sync(ox, "Blocking"); Guard.sync(ox, "Blocking")
	Guard.sync(ox, "Blockstun")
	local hit = ox.loads[#ox.loads]
	check("a struck guard recoils", hit.Id == "rbxassetid://95" and hit.IsPlaying)
	hit.TimePosition = 0.18
	Guard.sync(ox, "Blocking")
	check("the recoil outlasts the stun", ox.loads[#ox.loads] == hit and hit.IsPlaying)
	Guard.sync(ox, "Blockstun")
	check("the next blow starts it over", ox.loads[#ox.loads] == hit and hit.TimePosition == 0)
	hit.IsPlaying = false
	Guard.sync(ox, "Blocking")
	check("then he holds his guard", ox.loads[#ox.loads].Id == "rbxassetid://94")
end
do -- Drust's hunt (Services.DrustHunt): the server names his step and times the clips of a leap; without the clips he looks as he did
	local pace, yaw = V3.zero, 0
	local strings: boolean? = true -- Workspace attribute AsuraAnselmStrings
	local Hunts = Scene.load("src/client/Controllers/BossAnimations.luau", {
		workspace = { GetAttribute = function(_, name) return if name == "AsuraAnselmStrings" then strings else nil end },
		game = { GetService = function() return { AsurasPath = { Shared = { BossAnimationRules = AnimRules, BossFlight = FLIGHT_STUB }, Simulation = { AnimationTiming = { MAX_RATE = 1.5 } } } } end },
		script = { Parent = { PlaybackScale = { of = function() return 1, 1 end }, GaitVelocity = { step = function(gait) gait.Velocity, gait.YawRate = pace, yaw end } } },
		Instance = { new = function() return { Destroy = function() end } end },
		Enum = { HumanoidRigType = { R6 = "R6" }, AnimationPriority = { Idle = 1, Movement = 2, Action = 3, Action3 = 3, Action4 = 4 } } })
	Hunts.now = function() return clock end
	local LENGTH = { Coil = 1.1, Freeze = 0.6, Pounce = 0.55, Catch = 0.7, Caught = 1.5, SpringAway = 0.6, CoilLanded = 1.05, Vigil = 3, FeralClaws = 1.65, Idle = 5.6 }
	local LOOP = { Freeze = true, Vigil = true, Idle = true, StalkLeft = true, TurnOutLeft = true, RunForward = true }
	local function drust(names)
		local slots, of = {}, {}
		for i, name in names do slots["AsuraBossAnimation_VenerableBaize_P1_" .. name] = "rbxassetid://" .. 1000 + i; of["rbxassetid://" .. 1000 + i] = name end
		local a = fakeActor("VenerableBaize", "Creature", slots)
		local root = { CFrame = CF.new(0, 3, 0), Position = V3.new(0, 3, 0), Anchored = false, IsA = function() return true end }
		function a:FindFirstChild(name) return if name == "HumanoidRootPart" then root else nil end
		function a:GetScale() return 1.5 end
		-- steps the world to `untilTime`; returns what stood on him each frame: the newest clip still playing, idle and gait aside
		function a:run(untilTime, state, each)
			local told = {}
			while clock < untilTime do
				clock += 1 / 60
				for _, t in self.loads do
					local name = of[t.Id]
					t.Looped = LOOP[name] == true
					t.Length = LENGTH[name] or 1
					if t.IsPlaying then
						t.TimePosition += (t.Speed or 1) / 60
						if t.TimePosition >= t.Length then if t.Looped then t.TimePosition -= t.Length else t.IsPlaying = false end end
					end
				end
				Hunts.sync(self, state or "Idle")
				local top = "none"
				for _, t in self.loads do if t.IsPlaying then top = of[t.Id] end end
				if told[#told] ~= top then table.insert(told, top) end
				if each then each(top) end
			end
			return table.concat(told, " ")
		end
		return a
	end
	local ALL = { "Idle", "Coil", "Freeze", "Pounce", "Catch", "Caught", "SpringAway", "CoilLanded", "Vigil", "FeralClaws", "StalkLeft", "TurnOutLeft", "RunForward", "Strike" }
	clock = 5000
	local a = drust(ALL)
	a:run(5000.2)
	a.attributes.AsuraBossClips = "Coil@5000.550@0.000@1.000;Pounce@5001.650@0.000@1.100;Catch@5002.150@0.000@1.000"
	Hunts.action(a, false, "Pounce", "PerilousThrust", 5002.15)
	local gap = false
	local order = a:run(5003.2, nil, function(top) if clock > 5000.6 and clock < 5002.8 and top == "Idle" then gap = true end end)
	check("a leap plays its clips one out of the other, and its warning starts nothing else", order == "Idle Coil Pounce Catch Idle", order)
	check("with no stand in between", not gap)
	a.attributes.AsuraBossClips = "Coil@5003.300@0.000@1.000;Freeze@5003.650@0.000@1.000;Coil@5004.250@0.350@1.000;Pounce@5005.000@0.000@1.100;Catch@5005.500@0.000@1.000"
	local from = nil
	order = a:run(5004.27, nil, function(top) if top == "Coil" and clock > 5004.2 then from = a.loads[#a.loads].TimePosition end end)
	check("the held stillness goes back into the coil where it left it", order == "Idle Coil Freeze Coil" and from and from >= 0.34 and from < 0.42, order .. " " .. tostring(from))
	order = a:run(5004.4, "Hitstun")
	a.attributes.AsuraBossClips = ""
	order = a:run(5005.8)
	check("a blow he reels from ends the list: no leap plays afterwards", not string.find(order, "Pounce", 1, true) and not string.find(order, "Catch", 1, true), order)
	a.attributes.AsuraBossClips = "SpringAway@5005.900@0.000@1.000;CoilLanded@5006.500@0.000@1.000"
	a:run(5006.55)
	local loads = #a.loads
	a.attributes.AsuraBossClips = "CoilLanded@5006.500@0.000@1.000;Pounce@5007.600@0.000@1.100;Catch@5008.100@0.000@1.000"
	order = a:run(5007.5)
	check("the next leap goes on out of his landing without starting it over", #a.loads == loads and order == "CoilLanded", order .. " " .. #a.loads - loads)
	a:run(5009)
	a.attributes.AsuraBossClips = "Vigil@5009.000@0.000@1.000"
	order = a:run(5013.5)
	check("he stands over her for as long as it lasts", order == "Vigil", order)
	a.attributes.AsuraBossClips = ""
	order = a:run(5013.8)
	check("and no longer", order == "Idle", order)
	-- the same claw twice in a string
	loads = #a.loads
	Hunts.action(a, false, "FeralClaws", "PerilousSweep", clock + 1)
	a:run(clock + 1.02)
	Hunts.action(a, false, "FeralClaws", "PerilousSweep", clock + 0.9)
	check("the second claw of a string is a second swing", #a.loads == loads + 2 and a.loads[#a.loads].TimePosition < 0.1, #a.loads - loads)
	a:run(clock + 2)
	-- the stalk
	pace = V3.new(0, 0, -9)
	order = a:run(clock + 0.3)
	check("walking, he gallops as he does today", order == "Idle RunForward" or order == "RunForward", order)
	a.attributes.AsuraBossGait = "StalkLeft"
	order = a:run(clock + 0.3)
	check("round his prey he stalks, at the pace of his paws", string.find(order, "StalkLeft", 1, true) and math.abs(a.loads[#a.loads].Speed - 9 / 6.8) < 0.01, order .. " " .. a.loads[#a.loads].Speed)
	a.attributes.AsuraBossGait, yaw = "TurnOutLeft", math.rad(70)
	pace = V3.new(0, 0, -1.35)
	order = a:run(clock + 0.3)
	check("and turns out of it with his eyes on them", string.find(order, "TurnOutLeft", 1, true) and math.abs(a.loads[#a.loads].Speed - 70 / 60) < 0.01, order .. " " .. a.loads[#a.loads].Speed)
	pace, yaw = V3.zero, 0
	-- Anselm: the same steps in four ways of carrying the glaive
	local shen = fakeActor("GrandmasterShen", "Humanoid", { AsuraBossAnimation_GrandmasterShen_P1_StalkLeftShoulder = "rbxassetid://2001",
		AsuraBossAnimation_GrandmasterShen_P1_StalkLeftTrailing = "rbxassetid://2002", AsuraBossGait = "StalkLeft", AsuraGlaiveCarry = "Shoulder" })
	local at = { CFrame = CF.new(0, 3, 0), Position = V3.new(0, 3, 0), Anchored = false, IsA = function() return true end }
	function shen:FindFirstChild(name) return if name == "HumanoidRootPart" then at else nil end
	function shen:GetScale() return 1.3 end
	local function walks(seconds)
		local stop = clock + seconds
		while clock < stop do clock += 1 / 60; Hunts.sync(shen, "Idle") end
		return shen.loads[#shen.loads]
	end
	pace = V3.new(-3, 0, 0)
	local first = walks(0.2)
	check("round the player he walks with the glaive on his shoulder", first and first.Id == "rbxassetid://2001" and math.abs(first.Speed - 1) < 0.01, first and first.Id)
	first.TimePosition, shen.attributes.AsuraGlaiveCarry = 4.0, "Trailing"
	local second = walks(0.2)
	check("he lets the blade down without losing his step", second.Id == "rbxassetid://2002" and math.abs(second.TimePosition - 4.0 % AnimRules.Stride) < 0.05, second.TimePosition)
	shen.attributes.AsuraGlaiveCarry = "Staff"
	walks(0.2)
	check("a carry without its clip leaves him today's step", shen.loads[#shen.loads].Id ~= "rbxassetid://2001" and not string.find(tostring(AnimRules.stalk("GrandmasterShen", 1, "StalkLeft", 3, 0)), "%d"))
	pace, shen.attributes.AsuraBossGait = V3.zero, nil
	local before = #shen.loads
	walks(1)
	check("without a clip for it his halt is today's stand", #shen.loads == before, #shen.loads - before)
	shen.attributes.AsuraBossAnimation_GrandmasterShen_P1_StandStaff = "rbxassetid://2003"
	local halt = walks(0.5)
	check("he halts with the shaft on the ground", halt.Id == "rbxassetid://2003" and halt.IsPlaying and halt.Looped, halt.Id)
	shen.attributes.AsuraGlaiveCarry = "Shoulder"
	walks(0.5)
	check("any other carry halts as today", not halt.IsPlaying)
	shen.attributes.AsuraGlaiveCarry, shen.attributes.AsuraBossGait, pace = "Trailing", "StalkLeft", V3.new(-3, 0, 0)
	check("from the halt he walks on", walks(0.3).Id == "rbxassetid://2002")
	pace, shen.attributes.AsuraGlaiveCarry, shen.attributes.AsuraBossGait = V3.zero, "Staff", nil
	local planted = walks(0.5)
	local steps = #shen.loads
	yaw = math.rad(90); walks(0.3)
	check("he turns round the planted shaft", planted.Id == "rbxassetid://2003" and planted.IsPlaying and #shen.loads == steps, #shen.loads - steps)
	yaw, shen.attributes.AsuraBossGait, pace = 0, "StalkLeft", V3.new(-0.5, 0, 0)
	walks(0.2)
	check("a first slow reading after the halt is no side step of the old kind", planted.IsPlaying and #shen.loads == steps, #shen.loads - steps)
	pace, shen.attributes.AsuraBossGait = V3.zero, nil
	local function anselm(clips)
		local slots = { AsuraBossAnimation_GrandmasterShen_P1_Strike = "rbxassetid://2010" }
		for name, id in clips do slots["AsuraBossAnimation_GrandmasterShen_P1_" .. name] = "rbxassetid://" .. id end
		local a = fakeActor("GrandmasterShen", "Humanoid", slots)
		function a:FindFirstChild(name) return if name == "HumanoidRootPart" then at else nil end
		function a:GetScale() return 1.3 end
		local function run(seconds, state)
			local stop = clock + seconds
			while clock < stop - 1e-6 do
				clock += 1 / 60
				local t = a.loads[#a.loads]
				if t and t.IsPlaying then t.TimePosition += (t.Speed or 1) / 60 end
				Hunts.sync(a, state)
			end
			return a.loads[#a.loads]
		end
		return a, run
	end
	-- An attack that chooses its end on the way: that end's clip is the whole attack and takes over wherever he is in it.
	local one, cuts = anselm({ UnbrokenGlaive = 2011, UnbrokenGlaive_Up = 2012 })
	local first = clock + 0.8
	Hunts.action(one, false, "UnbrokenGlaive", "PerilousCut", first)
	cuts(0.87)
	Hunts.action(one, false, "UnbrokenGlaive", "PerilousCut", first + 0.55)
	local base = cuts(0.53)
	check("three cuts begin as one clip", base.Id == "rbxassetid://2011" and base.IsPlaying and math.abs(base.TimePosition - 1.38) < 0.03, base.TimePosition)
	local was, loaded = base.TimePosition, #one.loads
	Hunts.action(one, false, "UnbrokenGlaive", "PerilousCut", first + 1.37, "Down")
	check("an end nobody has drawn is his general stroke", #one.loads == loaded + 1 and one.loads[#one.loads].Id == "rbxassetid://2010" and not base.IsPlaying)
	one, cuts = anselm({ UnbrokenGlaive = 2011, UnbrokenGlaive_Up = 2012 })
	first = clock + 0.8
	Hunts.action(one, false, "UnbrokenGlaive", "PerilousCut", first)
	cuts(1.38)
	base = one.loads[#one.loads]
	was = base.TimePosition
	Hunts.action(one, false, "UnbrokenGlaive", "PerilousCut", first + 1.1, "Up")
	local up = one.loads[#one.loads]
	check("his chosen end takes over in the same picture", up.Id == "rbxassetid://2012" and not base.IsPlaying and up.TimePosition == was, up.TimePosition)
	cuts(first + 1.1 - clock)
	check("and its third cut lands when the server says", math.abs(up.TimePosition - 1.9) < 0.03, up.TimePosition)
	local late, on = anselm({ UnbrokenGlaive = 2011, UnbrokenGlaive_Up = 2012 })
	Hunts.action(late, false, "UnbrokenGlaive", "PerilousCut", clock + 0.4, "Up")
	check("whoever comes to it late sees it from there", math.abs(on(0.4).TimePosition - 1.9) < 0.03, late.loads[#late.loads].TimePosition)
	-- His guard against the way the cut comes.
	local own, guard = anselm({ GuardLoop = 2021, GuardHit = 2022, BlockHigh = 2023 })
	own.attributes.AsuraGuardWay = "High"
	local shaft = guard(0.6, "Blocking")
	check("the shaft goes up against the way of the cut and waits", shaft.Id == "rbxassetid://2023" and shaft.Speed == 0 and math.abs(shaft.TimePosition - AnimRules.Blocks.GrandmasterShen.Ready) < 0.03, shaft.TimePosition)
	Hunts.sync(own, "Blockstun")
	check("the cut that meets it lets it go on", shaft.TimePosition == AnimRules.Blocks.GrandmasterShen.Struck and shaft.Speed == 1, shaft.TimePosition)
	guard(0.18, "Blockstun"); guard(0.4, "Blocking")
	check("it gives way and stands again", shaft.IsPlaying and shaft.Speed == 0 and math.abs(shaft.TimePosition - AnimRules.Blocks.GrandmasterShen.Held) < 0.03, shaft.TimePosition)
	Hunts.sync(own, "Blockstun")
	check("the second cut shakes it again", shaft.TimePosition == AnimRules.Blocks.GrandmasterShen.Struck)
	guard(0.18, "Blockstun")
	own.attributes.AsuraGuardWay = nil
	guard(0.2, "Idle")
	check("lowering it he shoves", shaft.IsPlaying and shaft.Speed == 1 and shaft.TimePosition > 0.55, shaft.TimePosition)
	guard(0.4, "Idle")
	check("and then stands", not shaft.IsPlaying)
	own.attributes.AsuraGuardWay = "High"
	guard(0.3, "Blocking"); guard(0.18, "Blockstun")
	own.attributes.AsuraGuardWay, own.attributes.AsuraBossGait, pace = nil, "StalkLeft", V3.new(-3, 0, 0)
	local shove = guard(0.05, "Blocking")
	check("the word that he lowers it may come in two parts", shove.Id == "rbxassetid://2023" and shove.IsPlaying)
	guard(0.15, "Idle")
	check("he shoves the sword off before he walks on", shove.IsPlaying and shove.TimePosition > 0.6 and shove.TimePosition < 0.8, shove.TimePosition)
	guard(0.3, "Idle")
	check("and then walks on", not shove.IsPlaying)
	own.attributes.AsuraGuardWay, own.attributes.AsuraBossGait, pace = "High", nil, V3.zero
	guard(0.6, "Blocking")
	own.attributes.AsuraGuardWay = nil
	check("nobody struck it: the shaft waits for the second part too", guard(0.1, "Blocking").Id == "rbxassetid://2023" and own.loads[#own.loads].Speed == 0)
	guard(0.2, "Idle")
	-- The server lets him go before the clip ends: the rest of it gives way as soon as he does something else.
	local free, goes = anselm({ SplitLake = 2031, StalkLeftBeads = 2032 })
	free.attributes.AsuraBossAttack, free.attributes.AsuraGlaiveCarry = "PerilousCut", "Beads"
	Hunts.action(free, false, "SplitLake", "PerilousCut", clock + 1.25)
	local chop = free.loads[1]; chop.Length = 3.667
	free.attributes.AsuraBossGait, pace = "StalkLeft", V3.new(-3, 0, 0)
	goes(2.4, "Idle")
	check("as long as the attack holds him its clip goes on", chop.IsPlaying and #free.loads == 1, #free.loads)
	free.attributes.AsuraBossAttack, pace = nil, V3.zero
	goes(0.2, "Idle")
	check("free and standing he comes to rest in it", chop.IsPlaying)
	pace = V3.new(-3, 0, 0)
	goes(0.1, "Idle")
	check("free and walking he walks", not chop.IsPlaying and free.loads[#free.loads].Id ~= chop.Id and table.find({ free.loads[2] and free.loads[2].Id, free.loads[3] and free.loads[3].Id }, "rbxassetid://2032") ~= nil)
	for _, case in { { "with his strings off", nil, 1 }, { "in his second form", true, 2 } } do
		strings, pace = case[2], V3.zero
		local old, moves = anselm({})
		old.attributes.AsuraBossAnimation_GrandmasterShen_AbbotSweep = "rbxassetid://2041"
		old.attributes.AsuraBossPhase, old.attributes.AsuraBossAttack = case[3], "PerilousSweep"
		Hunts.action(old, false, "AbbotSweep", "PerilousSweep", clock + 1)
		local sweep = old.loads[1]; sweep.Length = 3
		moves(1.4, "Idle")
		old.attributes.AsuraBossAttack, pace = nil, V3.new(-3, 0, 0)
		moves(0.3, "Idle")
		moves(0.3, "Blocking")
		check("today's clip plays to its end " .. case[1], sweep.Id == "rbxassetid://2041" and sweep.IsPlaying and #old.loads == 1, #old.loads)
	end
	strings, pace = true, V3.zero
	own.attributes.AsuraGuardWay = "Side"
	check("a way without its clip has today's guard", guard(0.2, "Blocking").Id == "rbxassetid://2021" and guard(0.05, "Blockstun").Id == "rbxassetid://2022")
	own.attributes.AsuraGuardWay = nil
	guard(1, "Idle")
	own.attributes.AsuraGuardWay = "High"
	check("a cut that comes before the shaft is up still shakes it", guard(0.05, "Blockstun").Id == "rbxassetid://2023" and own.loads[#own.loads].TimePosition >= AnimRules.Blocks.GrandmasterShen.Struck)
	-- some of them missing (an upload that failed): as if there were none, or he would fly in his crouch
	local c = drust({ "Idle", "Coil", "Freeze", "Catch", "SpringAway", "CoilLanded", "Vigil", "Caught", "Strike" })
	c:run(clock + 0.2)
	c.attributes.AsuraBossClips = string.format("Coil@%.3f@0.000@1.000;Pounce@%.3f@0.000@1.100;Catch@%.3f@0.000@1.000", clock + 0.35, clock + 1.45, clock + 1.95)
	Hunts.action(c, false, "Pounce", "PerilousThrust", clock + 1.95)
	order = c:run(clock + 1.6)
	check("with one of the clips missing the leap keeps the swing it had", order == "Strike", order)
	-- without the clips: today's look
	local b = drust({ "Idle", "Strike", "RunForward", "FeralClaws" })
	b:run(clock + 0.2)
	b.attributes.AsuraBossClips = string.format("Coil@%.3f@0.000@1.000;Pounce@%.3f@0.000@1.100;Catch@%.3f@0.000@1.000", clock + 0.35, clock + 1.45, clock + 1.95)
	Hunts.action(b, false, "Pounce", "PerilousThrust", clock + 1.95)
	order = b:run(clock + 1.6)
	check("without the new clips the leap keeps the swing it had", order == "Strike", order)
	pace = V3.new(0, 0, -9)
	b.attributes.AsuraBossGait = "StalkLeft"
	order = b:run(clock + 2)
	check("and he runs as he did", string.find(order, "RunForward", 1, true) ~= nil and not string.find(order, "Stalk", 1, true), order)
	local wu = AnimRules.resolve("SovereignWu", 1, "Pounce", nil, "Creature", function() return nil end)
	check("nobody else has a hunt's clips", AnimRules.Stalk.SovereignWu == nil and AnimRules.Sequence.SovereignWu == nil and wu.Id == nil)
end
do -- a finisher: the body waits for the blade (0.46 s), and its clip still ends with the state
	local Stun = require("../src/shared/CombatSettings").Stun
	local held = fakeActor("GrandmasterShen", "Humanoid", { AsuraBossAnimation_GrandmasterShen_P1_PostureBreak = "rbxassetid://76",
		AsuraBossAnimation_GrandmasterShen_P1_DeathblowVictim = "rbxassetid://77" })
	Dispatch.sync(held, "StanceBroken", { ActionSeq = 1, StateDuration = 2 })
	local kneel = held.loads[#held.loads]
	local began = clock
	Dispatch.sync(held, "DeathblowVictim", { ActionSeq = 2, StateDuration = Stun.DeathblowVictim })
	clock = began + AnimRules.VictimWait - 0.02
	Dispatch.sync(held, "DeathblowVictim", { ActionSeq = 2, StateDuration = Stun.DeathblowVictim })
	check("he stays broken until the blade is nearly in", kneel.Id == "rbxassetid://76" and kneel.IsPlaying and held.loads[#held.loads] == kneel)
	clock = began + AnimRules.VictimWait + 0.001
	Dispatch.sync(held, "DeathblowVictim", { ActionSeq = 2, StateDuration = Stun.DeathblowVictim })
	local jolt = held.loads[#held.loads]
	check("then his own clip starts, a little faster", jolt.Id == "rbxassetid://77" and jolt.IsPlaying and near(jolt.Speed, AnimRules.VictimRate))
	check("so the jolts, 0.15 to 0.24 s into it, meet the blade at 0.46 s", math.abs(AnimRules.VictimWait + 0.195 / AnimRules.VictimRate - 0.46) < 0.01)
	check("and it stands where it always stood when the state ends", near((Stun.DeathblowVictim - AnimRules.VictimWait) * AnimRules.VictimRate, Stun.DeathblowVictim))
	local count = #held.loads
	clock += 0.5
	Dispatch.sync(held, "DeathblowVictim", { ActionSeq = 2, StateDuration = Stun.DeathblowVictim })
	check("once only", #held.loads == count)
	jolt.IsPlaying = false
	Dispatch.sync(held, "Idle")
	Dispatch.sync(held, "DeathblowVictim", { ActionSeq = 3, StateDuration = Stun.DeathblowVictim })
	check("the next finisher waits again", held.loads[#held.loads].Id ~= "rbxassetid://77" or not held.loads[#held.loads].IsPlaying)
	-- A boss with no clip of his own for it (Hester) hangs broken through the whole finisher.
	local bare = fakeActor("SovereignWu", "Humanoid", { AsuraBossAnimation_SovereignWu_P1_PostureBreak = "rbxassetid://78", AsuraBossAnimation_SovereignWu_P1_Idle = "rbxassetid://79" })
	Dispatch.sync(bare, "StanceBroken", { ActionSeq = 1, StateDuration = 2.5 })
	local hang = bare.loads[#bare.loads]
	hang.Length = 1
	local function run(state, seconds, duration, seq)
		for _ = 1, math.floor(seconds * 60 + 0.5) do
			Dispatch.sync(bare, state, { ActionSeq = seq, StateDuration = duration })
			clock += 1 / 60
			hang.TimePosition += hang.Speed / 60
			if hang.TimePosition >= 1 then hang.IsPlaying = false end
		end
	end
	run("StanceBroken", 1.5, 2.5, 1)
	run("DeathblowVictim", 1.2, Stun.DeathblowVictim, 2)
	check("a boss without a finisher clip stays broken while the blade is in", bare.loads[#bare.loads] == hang and hang.IsPlaying and hang.TimePosition < 0.8, hang.TimePosition)
end
do -- a heavy's longer stagger plays the heavy flinch; the next blow inside a stagger flinches again
	local Stun = require("../src/shared/CombatSettings").Stun
	local struck = fakeActor("GrandmasterShen", "Humanoid", { AsuraBossAnimation_GrandmasterShen_P1_HitLightFront = "rbxassetid://74",
		AsuraBossAnimation_GrandmasterShen_P1_HitHeavyFront = "rbxassetid://75" })
	local function blow(seq, stun) Dispatch.sync(struck, "Hitstun", { ActionSeq = seq, StateDuration = stun }); return struck.loads[#struck.loads].Id end
	check("a light blow plays the light flinch", blow(1, Stun.HitstunLight) == "rbxassetid://74" and #struck.loads == 1)
	blow(1, Stun.HitstunLight)
	check("one blow flinches once", #struck.loads == 1)
	check("a heavy landing inside that stagger plays the heavy flinch", blow(2, Stun.HitstunHeavy) == "rbxassetid://75" and #struck.loads == 2)
	struck.attributes.AsuraBossAnimation_GrandmasterShen_P1_HitHeavyFront = nil
	check("a look without a heavy flinch keeps its light one", blow(3, Stun.HitstunHeavy) == "rbxassetid://74" and #struck.loads == 3)
	struck.attributes.AsuraBossAnimation_GrandmasterShen_P1_HitHeavyFront = "rbxassetid://75"
	blow(4, Stun.HitstunHeavy)
	local reel, before = struck.loads[#struck.loads], #struck.loads
	Dispatch.sync(struck, "Hitstun", { ActionSeq = 4, StateDuration = Stun.HitstunHeavy })
	check("the heavy flinch plays through the stagger", reel.Id == "rbxassetid://75" and reel.IsPlaying and #struck.loads == before)
	Dispatch.sync(struck, "Idle", { ActionSeq = 5, StateDuration = 0 })
	check("and ends with it, though the clip is longer", not reel.IsPlaying and struck.attributes.AsuraAnimationPlaying == "GrandmasterShen_P1_Idle|Stock")
	check("an infused light (0.15 s longer) is still a light", AnimRules.heavyHit("HitLightBack", Stun.HitstunLight + 0.15) == nil)
end
check("a corpse fades before the server removes it", AnimRules.DeathFadeAt + 1.3 < 4.0)
check("an authored fall keeps the Humanoid's Animator running", string.find(src("src/server/CharacterService.luau"), 'GetAttribute("AsuraAuthoredDeath") == true then 0.01 else 0', 1, true) ~= nil)

-- Prewarm: a boss preloads this phase's gait, turns and reactions before its attacks, so his first walk or turn does not
-- hold the paws in the idle pose while the clip downloads (Drust take 4, 15 Dec 2026: 2 s walk glide, 0.7 s turn skate).
do
	local preloaded = {}
	local services = { AsurasPath = { Shared = { BossAnimationRules = AnimRules, BossFlight = FLIGHT_STUB, BossEncounterRules = BossRules },
		Simulation = { AnimationTiming = { MAX_RATE = 1.5 } } },
		PreloadAsync = function(_, list) for _, clip in list do table.insert(preloaded, clip.AnimationId) end end }
	local Warm = Scene.load("src/client/Controllers/BossAnimations.luau", {
		game = { GetService = function() return services end },
		script = { Parent = { PlaybackScale = { of = function() return 1, 1 end } } },
		Instance = { new = function() return { Destroy = function() end } end },
		task = { spawn = function(f, ...) f(...) end },
		Enum = { HumanoidRigType = { R6 = "R6" }, AnimationPriority = { Idle = 1, Movement = 2, Action = 3, Action4 = 4 } } })
	local ids = { Idle = 1, WalkForward = 2, RunForward = 3, TurnLeft = 4, TurnRight = 5, PostureBreak = 6, MeteorPounce = 7 }
	local attrs = { AsuraBossPhase = 1, AsuraBossPhases = 2, AsuraAnimationStatus = "Authored" }
	for key, n in ids do
		attrs["AsuraBossAnimation_VenerableBaize_P1_" .. key] = "rbxassetid://10" .. n
		attrs["AsuraBossAnimation_VenerableBaize_P2_" .. key] = "rbxassetid://20" .. n
	end
	local drust = fakeActor("VenerableBaize", "Creature", attrs)
	Warm.sync(drust)
	local function at(id: string): number? return table.find(preloaded, id) end
	check("prewarm preloads this phase's walk, run and both turns", at("rbxassetid://102") and at("rbxassetid://103") and at("rbxassetid://104")
		and at("rbxassetid://105"), table.concat(preloaded, ","))
	check("this phase's reactions are preloaded", at("rbxassetid://106") ~= nil)
	check("this phase's gait is queued before its attacks", (at("rbxassetid://102") or 99) < (at("rbxassetid://107") or 0))
	check("the next form's gait and turns are still preloaded", at("rbxassetid://202") and at("rbxassetid://204") ~= nil)
	local count = #preloaded
	Warm.sync(drust)
	check("prewarm runs once per actor", #preloaded == count)
	local slots, want = { AsuraBossPhase = 1, AsuraAnimationStatus = "Authored" }, { "StalkLeftBeads", "StandStaff", "BlockHigh", "BlockSide", "UnbrokenGlaive", "UnbrokenGlaive_Up", "SplitLake", "Pursuit" }
	for n, name in want do slots["AsuraBossAnimation_GrandmasterShen_P1_" .. name] = "rbxassetid://30" .. n end
	Warm.sync(fakeActor("GrandmasterShen", "Humanoid", slots))
	for n, name in want do check("Anselm's " .. name .. " is preloaded", at("rbxassetid://30" .. n) ~= nil) end
end
-- A flying look's gait (BossFlight) is preloaded too: Skarn is not in Rules.Locomotion, so his first run played on the idle
-- for 1.0 s while RunForward downloaded, the body covering 14 studs (W49b, 20 Dec 2026).
do
	local preloaded = {}
	local services = { AsurasPath = { Shared = { BossAnimationRules = AnimRules, BossFlight = require("../src/shared/BossFlight"),
		BossEncounterRules = BossRules }, Simulation = { AnimationTiming = { MAX_RATE = 1.5 } } },
		PreloadAsync = function(_, list) for _, clip in list do table.insert(preloaded, clip.AnimationId) end end }
	local Warm = Scene.load("src/client/Controllers/BossAnimations.luau", {
		game = { GetService = function() return services end },
		script = { Parent = { PlaybackScale = { of = function() return 1, 1 end }, WyrmSoundPlayer = { step = function() end } } },
		Instance = { new = function() return { Destroy = function() end } end },
		task = { spawn = function(f, ...) f(...) end },
		Enum = { HumanoidRigType = { R6 = "R6" }, AnimationPriority = { Idle = 1, Movement = 2, Action = 3, Action4 = 4 } } })
	local gait = { "WalkForward", "RunForward", "Hover", "FlyForward", "Glide", "Takeoff", "Land" }
	local attrs = { AsuraBossPhase = 1, AsuraBossPhases = 1, AsuraAnimationStatus = "Authored" }
	for n, key in gait do attrs["AsuraBossAnimation_AzureWyrm_P1_" .. key] = "rbxassetid://30" .. n end
	Warm.sync(fakeActor("AzureWyrm", "Creature", attrs))
	local missing = {}
	for n, key in gait do if not table.find(preloaded, "rbxassetid://30" .. n) then table.insert(missing, key) end end
	check("prewarm preloads a flying look's ground and flight gait", #missing == 0, table.concat(missing, ","))
end

-- 12. The Twins flank instead of sharing one engage point (F10: 0.6 studs apart in Studio).
do
	local zx, zz = Bodies.closeIn(0, 20, 0, 0, 4)
	local bx, bz = Bodies.flank(0.5, 22, 0, 0, 4, zx, zz, 7.25)
	check("the second Twin swings round the target, clear of its partner", math.sqrt((bx - zx) ^ 2 + (bz - zz) ^ 2) >= 7.25 - 1e-6
		and math.abs(math.sqrt(bx * bx + bz * bz) - 4) < 1e-6)
	local fx, fz = Bodies.flank(0, -20, 0, 0, 4, zx, zz, 7.25)
	local cx, cz = Bodies.closeIn(0, -20, 0, 0, 4)
	check("a Twin already on another side keeps its own engage point", fx == cx and fz == cz)
	local ax, az = Bodies.flank(0, 0, 0, 0, 4, 0, 4, 7.25)
	check("flank resolves a coincident start", ax == ax and math.sqrt((ax) ^ 2 + (az - 4) ^ 2) >= 7.25 - 1e-6)
	check("AI chases flank the living partner", string.find(src("src/server/Services/AIService.luau"), "Bodies.flank(at.X, at.Z, to.X, to.Z, reach * 0.6", 1, true) ~= nil)
end

-- 13. Expansion M4-03: Zhao's Thunder Quickstep draws the lane the server's segment check strikes (as the Ox's Iron Charge
--     does in test_iron_bull), the oath keeps the lane when a Twin inherits a charge, and every other boss keeps the shared
--     warning ring, centred where it always was, at the true hit radius (the 30-stud cap was dropped on 8 Dec). The real BossEffects runs on tools/boss_effects_scene.
do
	local EffectsScene = require("./boss_effects_scene")
	local server = src("src/server/Services/BossAttackService.luau")
	local reach = tonumber(string.match(server, "Rules%.segmentHit%(p%.X, p%.Z, origin%.X, origin%.Z, aim%.X, aim%.Z, ([%d%.]+)%)")) or 0
	local function find(list, id) for _, a in Attacks[list] do if a.Id == id then return a end end return nil end
	local step = find("Zhao", "ThunderQuickstep")
	check("M4-03: Thunder Quickstep is the 20-stud ShieldCharge (caps2, 9 Dec: 0.4 s at about 50 studs/s)", step.Kind == "ShieldCharge" and step.Radius == 20)
	local zhao = V3.new(-1900, 182, -3100)
	for _, case in { { "at the full 20", V3.new(-1900 + 20, 182, -3100) }, { "short, 12 studs", V3.new(-1900, 182, -3112) } } do
		local h = EffectsScene.new()
		local started = h.cue("Telegraph", EffectsScene.telegraph(step, zhao, case[2], 182, 0), 0)
		local ok, detail = EffectsScene.laneMatches(h.named("TwinsChargeLane")[1], zhao, case[2], reach)
		check("M4-03: Thunder Quickstep (" .. case[1] .. ") draws the server's lane: " .. detail, ok)
		check("M4-03: Thunder Quickstep draws a lane, not the 30-stud ring", select(3, h.ring(started)) == 0)
	end
	do -- the oath: a Twin that inherits Iron Charge strikes with the pair's element and still draws the lane
		local h = EffectsScene.new()
		local charge = table.clone(find("Bull", "IronCharge"))
		charge.Element = "Lightning+Iron"
		local aim = V3.new(-1880, 182, -3060)
		local ok, detail = EffectsScene.laneMatches((function()
			h.cue("Telegraph", EffectsScene.telegraph(charge, zhao, aim, 182, 0), 0)
			return h.named("TwinsChargeLane")[1]
		end)(), zhao, aim, reach)
		check("M4-03: an inherited Iron Charge under the oath draws the server's lane: " .. detail, ok)
	end
	-- Every other boss: the warning ring is centred on the aim at the move's true radius, and nothing is tagged as a Twins read.
	-- A shockwave's is centred on its boss, where the wave leaves (BossHazards measures from there; styl-vfx 11 Dec). A barrage's radius is how
	-- far its shots fly, and only the shots strike: it has no ring (24 Dec).
	local unchanged, rings = true, 0
	for list, moves in Attacks do
		if list == "Zhao" or list == "Bull" then continue end
		for _, attack in moves do
			if attack.Kind == "Breath" then continue end -- the Wyrm's breath run keeps its own lane (not a ring)
			local h = EffectsScene.new()
			local aim = V3.new(40, 3, -25)
			local centre, radius, pieces = h.ring(h.cue("Telegraph", EffectsScene.telegraph(attack, V3.new(0, 3, 0), aim, 3, 0), 0))
			if attack.Kind == "Barrage" then
				check(attack.Id .. " warns no ground: its shots follow their target", pieces == 0)
				continue
			end
			rings += 1
			if pieces ~= 32 or math.abs(radius - attack.Radius) > 1e-6 or not centre
				or math.abs(centre.X - (if attack.Kind == "Shockwave" then 0 else aim.X)) > 1e-6
				or math.abs(centre.Z - (if attack.Kind == "Shockwave" then 0 else aim.Z)) > 1e-6
				or #h.named("TwinsChargeLane") > 0 or #h.named("TwinsWave") > 0 then
				unchanged = false
				print(string.format("  %s.%s: ring %.1f from %d pieces", list, attack.Id, radius, pieces))
			end
		end
	end
	check(string.format("M4-03: every other boss draws its ring at the aim, at the true hit radius (%d moves, Shen's included)", rings), unchanged and rings >= 20)
	do -- an untagged warning (no move id) and the other bosses' waves are drawn as before
		local h = EffectsScene.new()
		local _, radius = h.ring(h.cue("Telegraph", { kind = "Shockwave", radius = 240, x = 0, y = 0, z = 0, impact = 1 }, 0))
		check("a warning with no move id draws its full radius (240, World Tremor's size)", math.abs(radius - 240) < 1e-6)
		local blood = find("Chimera", "BloodWave")
		local _, wave = h.ring(h.cue("BossHazard", EffectsScene.hazard(blood, V3.new(0, 3, 0), V3.new(10, 3, 0), 0), 0))
		check("M4-03: Blood Wave still travels its own full radius, untagged", math.abs(wave - blood.Radius) < 1e-6 and #h.named("TwinsWave") == 0)
	end
end

-- 14. Expansion R-01 (O-D13, M4-03): the Twins' light-telegraph lead is Shen's 0.25 s; Lightning Spear draws the same ground
--     lane a charge draws, with the same segment reach; each charge's lunge stops at its listed distance; no transition is
--     shorter than a third of a second (test_photosensitivity's RATE). Appended cases only.
do
	local EffectsScene = require("./boss_effects_scene")
	local FLASH_RATE = 1 / 3
	local function attackOf(list, id) for _, a in Attacks[list] do if a.Id == id then return a end end return nil end
	local lead = AnimRules.LightLead
	check("R-01: Shen's light-telegraph lead is 0.25 s (the reference)", lead.GrandmasterShen == 0.25)
	check(string.format("R-01: Zhao's light-telegraph lead is 0.25 s, as Shen's (now %s)", tostring(lead.GeneralZhao)), lead.GeneralZhao == 0.25)
	check(string.format("R-01: the Iron Ox's light-telegraph lead is 0.25 s, as Shen's (now %s)", tostring(lead.IronBull)), lead.IronBull == 0.25)

	-- Lightning Spear: a ground lane in the charge's telegraph language, struck along the segment the server checks.
	local server = src("src/server/Services/BossAttackService.luau")
	local reach = tonumber(string.match(server, "Rules%.segmentHit%(p%.X, p%.Z, origin%.X, origin%.Z, aim%.X, aim%.Z, ([%d%.]+)%)")) or 0
	local spear = attackOf("Zhao", "LightningSpear")
	local zhao = V3.new(-1900, 182, -3100)
	for _, case in { { "14 studs", V3.new(-1900 + 14, 182, -3100) }, { "full 30", V3.new(-1900, 182, -3130) } } do
		local h = EffectsScene.new()
		local started = h.cue("Telegraph", EffectsScene.telegraph(spear, zhao, case[2], 182, 0), 0)
		local ok, detail = EffectsScene.laneMatches(h.named("TwinsChargeLane")[1], zhao, case[2], reach)
		check("R-01: Lightning Spear (" .. case[1] .. ") draws the lane the server's segment check strikes: " .. detail, ok)
		check("R-01: Lightning Spear (" .. case[1] .. ") draws no 30-stud ring", select(3, h.ring(started)) == 0)
		-- No new flashing: the lane holds its transparency (no tween touches it) and every tween lasts at least a third of a second.
		local steady, slow = #started > 0, false
		for _, t in started do
			if t.Goal.Transparency ~= nil then steady = false end
			if t.Info.Time < FLASH_RATE then slow = true end
		end
		check("R-01: Lightning Spear (" .. case[1] .. ") holds its transparency and eases over at least a third of a second", steady and not slow)
	end
	-- The later pulses are cued without the origin or aim, so they would draw a ring: the repeat cue must carry the lane's fields.
	local pulse = string.match(server, "Characters%.Cue%(\"Telegraph\", id, %{ class = Rules%.warning%(kind%)(.-)impact = current%.Impact %+ Rules%.pulseOffset")
	check("R-01: Lightning Spear's later pulses carry origin and aim, so they draw the lane too", pulse ~= nil
		and string.find(pulse, "ox = ", 1, true) ~= nil and string.find(pulse, "oz = ", 1, true) ~= nil
		and string.find(pulse, " x = ", 1, true) ~= nil and string.find(pulse, " z = ", 1, true) ~= nil)

	-- Each charge stops at its listed distance: the lunge's travel never exceeds the move's Radius, however far the target stands.
	local charges = {}
	for list, moves in Attacks do
		for _, a in moves do if a.Kind == "ShieldCharge" then table.insert(charges, { list = list, attack = a }) end end
	end
	check("R-01: the Twins have two charges (Thunder Quickstep, Iron Charge)", #charges == 2)
	local chargeStop = Bodies.chargeStop
	check("R-01: BossBodies exposes chargeStop(fx, fz, tx, tz, stop, limit), the lunge's capped end", type(chargeStop) == "function")
	check("R-01: BossMotion caps a lunge through Bodies.chargeStop", string.find(src("src/server/Services/BossMotion.luau"), "Bodies.chargeStop(", 1, true) ~= nil)
	do -- 4 Dec 2026: Baize staged in the Frostmere court perched on four unbuilt columns at Y 409.7
		local motion = src("src/server/Services/BossMotion.luau")
		check("a pillar perch needs a built column (raycast at its top)",
			string.find(motion, "if not columnStands(e, pillar) then break end", 1, true) ~= nil)
		check("a Pillar pounce with no built column becomes an Aerial leap",
			string.find(motion, 'if kind == "Pillar" and not built then', 1, true) ~= nil and string.find(motion, 'kind = "Aerial"', 1, true) ~= nil)
	end
	for _, entry in charges do
		local a = entry.attack
		for _, distance in { 60, 90 } do
			-- The Twin stands at the origin, its target `distance` studs away on +X; the body stops 2.5 studs short of the target.
			local x, z = 0, 0
			if chargeStop then x, z = chargeStop(0, 0, distance, 0, 2.5, a.Radius) end
			local travel = math.sqrt(x * x + z * z)
			check(string.format("R-01: %s travels at most its listed %g studs (target %d away, travel %.2f)", a.Id, a.Radius, distance, travel),
				chargeStop ~= nil and travel <= a.Radius + 1e-6)
		end
		-- A near target is not shortened: the body still closes to its stop point (12 studs away, stopping 2.5 short: 9.5 travelled).
		local x, z = 0, 0
		if chargeStop then x, z = chargeStop(0, 0, 12, 0, 2.5, a.Radius) end
		check(string.format("R-01: %s still closes on a near target (9.5 studs travelled)", a.Id), chargeStop ~= nil and math.abs(x - 9.5) < 1e-6 and math.abs(z) < 1e-6)
	end
end

print(string.format("boss presentation: %d passed, %d failed", passed, failed))
if failed > 0 then error("boss presentation regression failed") end
