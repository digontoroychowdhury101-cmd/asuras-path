--!nonstrict
-- Lune regression for post-F26 step 6, decision D1: the Iron Bull fights with a boss-only maul and
-- tower shield (IronBullMaul) through the shared server combat path, outside the 12-weapon player
-- registry. Checks the registry and wire order, the snapshot round trip, the moveset's identity, that
-- the drawn path is the validated path, commitment and punish windows, spacing, and the swing cue.
-- Run from the project root: lune run tools/test_iron_bull.luau
local fs = require("@lune/fs")
local Weapons = require("../src/simulation/WeaponSchema")
local Combat = require("../src/simulation/CombatRules")
local Geometry = require("../src/simulation/StrikeGeometry")
local World = require("../src/shared/WorldDefinitions")
local Bodies = require("../src/shared/BossBodies")
local AnimRules = require("../src/shared/BossAnimationRules")

local passed, failed = 0, 0
local function check(name: string, condition: any)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name) end
end
local function src(path: string): string return fs.readFile(path) end
local function has(path: string, text: string): boolean return string.find(src(path), text, 1, true) ~= nil end

-- 1. Registry: the player list is untouched; the maul rides after it on the wire only.
check("player registry still 12", #Weapons.WeaponKeys == 12)
check("maul is not a player weapon", table.find(Weapons.WeaponKeys, "IronBullMaul") == nil)
check("wire = player registry, then boss arms", type(Weapons.WireKeys) == "table" and #Weapons.WireKeys == 13 and Weapons.WireKeys[13] == "IronBullMaul")
local same = true
for i, key in Weapons.WeaponKeys do if (Weapons.WireKeys or {})[i] ~= key then same = false end end
check("every player weapon keeps its wire index", same)
-- Unreleased signature arms (the Seventh Clapper) are built and valid, but nothing in the game can see them.
local clapper = Weapons.Unreleased and Weapons.Unreleased.SeventhClapper
check("clapper built while unreleased", clapper ~= nil and clapper.Heavy.Name == "Seventh Silence")
check("clapper outside Weapons, ById and the wire", Weapons.Weapons.SeventhClapper == nil and Weapons.ById.SeventhClapper == nil
	and table.find(Weapons.WireKeys, "SeventhClapper") == nil)
check("clapper lights pay 14.5/15.5/16.5 with no hyper armour", clapper ~= nil
	and clapper.Light[1].BaseDamage == 14.5 and clapper.Light[2].BaseDamage == 15.5 and clapper.Light[3].BaseDamage == 16.5
	and not clapper.Light[1].HyperArmor and not clapper.Light[3].HyperArmor)
check("clapper heavy holds its beat", clapper ~= nil and clapper.Heavy.Timing.StartupSeconds > Weapons.Weapons.Odachi.Heavy.Timing.StartupSeconds)
check("isBossOnly", Weapons.isBossOnly and Weapons.isBossOnly("IronBullMaul") and not Weapons.isBossOnly("Guandao"))
for _, path in { "src/shared/ArsenalCatalog.luau", "src/server/ProfileStore.luau", "src/shared/ProfileSchema.luau" } do
	check(path .. " never offers the maul", not has(path, "IronBullMaul"))
end
check("held-weapon models leave boss arms to the look", has("src/server/Services/WeaponModels.luau", "Weapons.isBossOnly(id) then return false end"))

-- 2. Roster: the Bull carries it; Zhao keeps the guandao; perilous ids are unchanged.
local twins = World.Bosses.TwinSentinels
check("Bull wields IronBullMaul", twins.Partner.Weapon == "IronBullMaul")
check("Zhao keeps the guandao", twins.Phases[1].Weapon == "Guandao")
check("Bull perilous ids unchanged", twins.Partner.Attacks[1].Id == "IronCharge" and twins.Partner.Attacks[2].Id == "ColossalHammer")

-- 3. Snapshot round trip (the old encoder had no index for a boss weapon).
local ok, snap = pcall(function()
	local f = Combat.new(-7, "IronBullMaul", 0)
	return Combat.unpack(Combat.pack(f, 0))
end)
check("a Bull snapshot packs and unpacks", ok and snap and snap.Weapon == "IronBullMaul")
local okJ, snapJ = pcall(function() return Combat.unpack(Combat.pack(Combat.new(1, "Jian", 0), 0)) end)
check("player snapshots unchanged", okJ and snapJ and snapJ.Weapon == "Jian")

-- 4. Identity: a maul and shield, not a borrowed glaive.
local maul, glaive = Weapons.get("IronBullMaul"), Weapons.get("Guandao")
local moves = { maul.Light[1], maul.Light[2], maul.Light[3], maul.Heavy, maul.RunningAttack, maul.WeaponArt }
local shared = false
for _, m in moves do if glaive.Moves[m.Id] then shared = true end end
check("no move shared with the guandao", not shared)
local blunt = true
for _, m in moves do if m.DamageType ~= "Blunt" then blunt = false end end
check("every maul or shield strike is blunt", blunt)
check("one-handed maul (shield in the off hand)", maul.Grip == "OneHanded")
check("lights shorter than the glaive", maul.Light[1].Reach < glaive.Light[1].Reach and maul.Light[2].Reach < glaive.Light[2].Reach)
check("animation slots name the motion", maul.Light[1].Animation == "IronBull.IronHook" and maul.WeaponArt.Animation == "IronBull.Bell-Breaker")

-- 5. The drawn path is the validated path: lines for the ram, drop and rush; fans for hook, crush, bell.
local function line(m) return m.Arc <= Geometry.SlashArc end
check("Shield Ram, Anvil Drop and Rampart Rush draw as lines", line(maul.Light[2]) and line(maul.Light[3]) and line(maul.RunningAttack))
check("Iron Hook, Ox-Yoke Crush and Bell-Breaker draw as fans", not line(maul.Light[1]) and not line(maul.Heavy) and not line(maul.WeaponArt))
for _, m in moves do
	local path = Geometry.sweep({ Arc = m.Arc, Reach = m.Reach, Lunge = m.Lunge }, 0, 8)
	local _, _, _, x, _, z = Geometry.segment({ Arc = m.Arc, Reach = m.Reach, Lunge = m.Lunge }, 1, 0)
	check(m.Id .. " drawn tip = server tip", math.abs(path[9][1] - x) < 1e-9 and math.abs(path[9][2] - z) < 1e-9
		and math.abs(math.sqrt(x * x + z * z) - (m.Reach + m.Lunge * 0.35)) < 1e-6)
end
-- Bell-Breaker sweeps 200 degrees in front: the 160 degrees behind stay open.
local art = maul.WeaponArt
local edge = math.rad(art.Arc / 2)
check("Bell-Breaker leaves the back open", math.deg(math.pi - edge) >= 79)

-- 6. Commitment and punish windows.
local function deg(r: number): number return math.deg(r) end
check("Iron Hook tracks at most ~16 deg before it commits", deg(Geometry.windupBudget(maul.Light[1].Timing.StartupSeconds)) <= 17)
check("Ox-Yoke Crush commits ~88 deg of windup tracking, then holds", deg(Geometry.windupBudget(maul.Heavy.Timing.StartupSeconds)) <= 90)
check("Anvil Drop recovery >= 0.5 s, slower than the glaive L3 (0.33 s, Heavy weight)", maul.Light[3].Timing.RecoverySeconds >= 0.49 and glaive.Light[3].Timing.RecoverySeconds < 0.35)
check("Ox-Yoke Crush recovery 0.6 s, hyper armour", maul.Heavy.Timing.RecoverySeconds >= 0.59 and maul.Heavy.HyperArmor)
for i, m in moves do
	local g = ({ glaive.Light[1], glaive.Light[2], glaive.Light[3], glaive.Heavy, glaive.RunningAttack, glaive.WeaponArt })[i]
	check(m.Id .. " recovers no faster than its glaive slot", m.Timing.RecoverySeconds >= g.Timing.RecoverySeconds)
	check(m.Id .. " stays reactable", m.Timing.Reactable)
end
check("the 100 ms deflect baseline is untouched", require("../src/shared/CombatSettings").Posture.DeflectWindow == 0.10)

-- 7. Spacing: the Bull engages at the maul's reach, still inside one guard cone beside Zhao.
local bullStop, zhaoStop, gap = maul.Light[1].Reach * 0.6, glaive.Light[1].Reach * 0.6, 2.5 * (1.2 + 1.7)
local zx, zz = Bodies.closeIn(0, 20, 0, 0, zhaoStop)
local bx, bz = Bodies.flank(3, 18, 0, 0, bullStop, zx, zz, gap)
local spread = math.deg(math.abs(((math.atan2(bz, bx) - math.atan2(zz, zx)) + math.pi) % (2 * math.pi) - math.pi))
check(string.format("Bull at %.1f, Zhao at %.1f, %.0f deg apart: one guard covers both", bullStop, zhaoStop, spread), spread <= 2 * math.deg(math.acos(0.15)))

-- 8. Every Bull swing plays its own clip slot; other bosses are unchanged.
check("swing cue for boss-only arms, looks with melee clips and looks with a melee lead only", has("src/server/Services/AIService.luau", "elseif agent.Boss and e and (Weapons.isBossOnly(e.Fighter.Weapon) or AnimationRules.Melee[e.Model:GetAttribute(\"AsuraLookKey\")]")
	and has("src/server/Services/AIService.luau", "or AnimationRules.MeleeLead[e.Model:GetAttribute(\"AsuraLookKey\")]) then"))
check("client plays BossSwing as an action, not a transform", has("src/client/Controllers/InterfaceController.luau", "cue.Kind == \"BossSwing\""))
check("clip slots match the moveset (Pursuit included)", #AnimRules.slots("IronBull", 1) == 14 and #AnimRules.slots("GeneralZhao", 1) == 14)

-- 9. Expansion M4-03: the Ox's reads match the server. Iron Charge draws the lane the server's segment check strikes
--    (BossAttackService strike), and Colossal Hammer's warning and its travelling wave both reach the full radius from
--    where the Ox stands (BossHazards: the wave grows from the origin at Speed out to Radius). The real BossEffects runs
--    on the offline harness (tools/boss_effects_scene.luau); the court floor is Y 179 and the Twins strike from Y 182.
do
	local Scene = require("./boss_effects_scene")
	local Catalog = require("../src/shared/BossAttackCatalog")
	local V3 = require("@lune/roblox").Vector3
	local server = src("src/server/Services/BossAttackService.luau")
	local reach = tonumber(string.match(server, "Rules%.segmentHit%(p%.X, p%.Z, origin%.X, origin%.Z, aim%.X, aim%.Z, ([%d%.]+)%)"))
	check("M4-03: the server strikes a charge within a fixed reach of its segment", reach ~= nil
		and string.find(server, 'if a.Kind == "PerilousThrust" or a.Kind == "ShieldCharge" then', 1, true) ~= nil)
	check("M4-03: the harness sends the server's Telegraph and BossHazard fields", string.find(server, Scene.TelegraphFields, 1, true) ~= nil
		and string.find(server, Scene.HazardFields, 1, true) ~= nil)
	check("M4-03: the hammer's wave grows from the Ox at its Speed out to its Radius", has("src/server/Services/BossHazards.luau",
		"local duration = a.Duration or (if kind == \"Barrage\" then a.Radius / speed + 1 else a.Radius / speed)")
		and has("src/shared/BossEncounterRules.luau", "and distance <= math.min(radius, elapsed * speed + 3)"))
	local function find(list, id) for _, a in Catalog[list] do if a.Id == id then return a end end return nil end
	local charge, hammer = find("Bull", "IronCharge"), find("Bull", "ColossalHammer")
	-- 28 studs since 9 Dec (was 50): the 0.55 s bound stays near 50 studs/s (test_boss_bound_caps).
	check("M4-03: Iron Charge is the 28-stud ShieldCharge, Colossal Hammer the 65-stud wave at speed 26", charge.Kind == "ShieldCharge"
		and charge.Radius == 28 and hammer.Kind == "Shockwave" and hammer.Radius == 65 and hammer.Speed == 26)
	local rootY, ox = 182, V3.new(-1900, 182, -3100)
	for _, case in { { "straight, at the full 28", V3.new(-1900, 182, -3072) }, { "short, 20 studs", V3.new(-1888, 182, -3116) },
		{ "diagonal, 28 studs", V3.new(-1900 + 19.8, 182, -3100 - 19.8) } } do
		local h = Scene.new()
		local data = Scene.telegraph(charge, ox, case[2], rootY, 10)
		local started = h.cue("Telegraph", data, 10)
		local lane = h.named("TwinsChargeLane")[1]
		local ok, detail = Scene.laneMatches(lane, ox, case[2], reach or 0)
		check("M4-03: Iron Charge (" .. case[1] .. ") draws the server's lane: " .. detail, ok)
		check("M4-03: Iron Charge's lane lies on the court floor", lane and math.abs(lane.Position.Y - (rootY - 3)) <= 0.5)
		check("M4-03: Iron Charge draws a lane, not the 30-stud ring", select(3, h.ring(started)) == 0)
		local fill = h.named("TwinsChargeFill")[1]
		local tween
		for _, t in started do if t.Part == fill then tween = t end end
		check("M4-03: Iron Charge's fill runs the lane's length and reaches its far end at impact", tween and lane
			and math.abs(tween.Goal.Size.Z - lane.Size.Z) < 1e-6 and (tween.Goal.CFrame.Position - lane.Position).Magnitude < 1e-6
			and math.abs(tween.Info.Time - (data.impact - 10)) < 1e-6)
		check("M4-03: nothing in Iron Charge's lane blinks (no transparency tween)", tween and tween.Goal.Transparency == nil and #started == 1)
	end
	local h = Scene.new()
	local aim = V3.new(-1900, 182, -3080)
	local data = Scene.telegraph(hammer, ox, aim, rootY, 4)
	local centre, radius, pieces, duration = h.ring(h.cue("Telegraph", data, 4))
	check(string.format("M4-03: Colossal Hammer's warning reaches %.1f studs (server 65)", radius), pieces > 0 and math.abs(radius - hammer.Radius) < 1e-6)
	check("M4-03: Colossal Hammer's warning is centred on the Ox, where the wave starts", centre and math.abs(centre.X - ox.X) < 1e-6
		and math.abs(centre.Z - ox.Z) < 1e-6)
	check("M4-03: Colossal Hammer's warning closes at impact", math.abs(duration - (data.impact - 4)) < 1e-6)
	local waveCentre, waveRadius, wavePieces, travel = h.ring(h.cue("BossHazard", Scene.hazard(hammer, ox, aim, data.impact), data.impact))
	check(string.format("M4-03: Colossal Hammer's wave travels its full %.1f studs (server 65)", waveRadius), wavePieces > 0
		and math.abs(waveRadius - hammer.Radius) < 1e-6 and waveCentre and math.abs(waveCentre.X - ox.X) < 1e-6 and math.abs(waveCentre.Z - ox.Z) < 1e-6)
	check(string.format("M4-03: the drawn wave moves at the server's speed (%.2f s for 65 studs at 26)", travel), math.abs(travel - hammer.Radius / hammer.Speed) < 1e-6)
	check("M4-03: the hammer's warning and wave are tagged for the Play probe's client check", #h.named("TwinsWave") == pieces + wavePieces)
end

print(string.format("iron bull: %d passed, %d failed", passed, failed))
if failed > 0 then error("iron bull regression failed") end
