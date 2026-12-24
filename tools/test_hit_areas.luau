--!nonstrict
-- Where a boss hurts is where the player sees him strike (evidence/bosses/HIT_AREAS.md, 24 Dec 2026). The real BossAttackService, BossMotion and
-- BossHazards with the real world, bodies and catalog on stand-in fighters: the marks of a court lie on its stone, a lunging Twin faces the foe he
-- strikes and hurts nobody where he passed long before, and Anselm's sweep and grab reach no further than his blade and claw. No Studio, no clip.
local fs = require("@lune/fs")
local Scene = require("./rig_scene")
local Bodies = require("../src/shared/BossBodies")
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/BossEncounterRules")
local Catalog = require("../src/shared/BossAttackCatalog")
local Weapons = require("../src/simulation/WeaponSchema")
local V3, CF = Scene.V3, Scene.CF

local passed, failed = 0, 0
local function check(name: string, condition: any, detail: any?)
	if condition then passed += 1 else failed += 1; print("FAIL " .. name .. (if detail ~= nil then " " .. tostring(detail) else "")) end
end

local now, cues, hurt, entities = 100, {}, {}, {}
local Characters = { Now = function() return now end, GetEntity = function(id) return entities[id] end, Entities = function() return entities end,
	Cue = function(kind, id, data) table.insert(cues, { Kind = kind, Source = id, Data = data }) end,
	ApplyBossAttack = function(_, target) table.insert(hurt, { Id = target, At = now }) return "Hit" end, ApplyArea = function() return "Hit" end }
for _, name in { "SetGuard", "Teleport", "StopMoving", "BrakeTo", "Face" } do Characters[name] = function() end end
Characters.BrakeEnd = function() return nil end
local Workspace = { Name = "Workspace", Raycast = function() return nil end, Blockcast = function() return nil end, GetAttribute = function() return nil end }
local services = { Players = { GetPlayers = function() return {} end }, Workspace = Workspace, ReplicatedStorage = { AsurasPath = {
	Shared = { BossTypes = {}, BossBodies = Bodies, BossEncounterRules = Rules, WorldDefinitions = World, BossAttackCatalog = Catalog },
	Simulation = { CombatRules = {}, WeaponSchema = Weapons } } } }
local game = { GetService = function(_, name) return services[name] end }
local env = { game = game, script = { Parent = { CharacterService = Characters } }, workspace = Workspace, Workspace = Workspace }
local Motion = Scene.load("src/server/Services/BossMotion.luau", env)
local Hazards = Scene.load("src/server/Services/BossHazards.luau", env)
local Attacks = Scene.load("src/server/Services/BossAttackService.luau", { game = game, workspace = Workspace, script = { Parent = { CharacterService = Characters,
	BossMotion = Motion, BossHazards = Hazards, EncounterHandoff = { defer = function(_, impact) return impact end } } } })

local function actor(id, encounter, position, scale, weapon, look)
	local attributes = { AsuraEncounter = encounter, AsuraLookKey = look }
	local e
	local model = { Parent = true, SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end,
		GetScale = function() return scale or 1 end, GetDescendants = function() return {} end, IsA = function(_, c) return c == "Model" end }
	function model:PivotTo(cf) e.Root.Position, e.Root.CFrame = cf.Position, cf end
	local root = { Position = position, CFrame = CF.new(position), AssemblyLinearVelocity = V3.zero, Size = V3.new(2, 2, 1) * (scale or 1), Anchored = false }
	function root:SetNetworkOwner() end
	e = { Id = id, Kind = if encounter then "Enemy" else "Player", Fighter = { State = "Idle", ActiveHP = 1000, MaxHP = 1000, Weapon = weapon or "Jian", ReachBonus = 0 },
		Model = model, Humanoid = { HipHeight = 3 }, Root = root }
	entities[id] = e
	return e
end
local BOSS = -7
local planted = 0 -- the furthest he looked from the foe he warned before his feet left the ground
local function find(list, id) for _, m in Catalog[list] do if m.Id == id then return m end end return nil end
-- One cast at player 1, `gap` studs ahead of him along -Z; `others` {ahead, right} stand as players 2, 3, ... `during(t)` may move them.
local function cast(who, move, gap, others, during, partner)
	table.clear(cues); table.clear(hurt); table.clear(entities)
	local boss = World.Bosses[who.Boss]
	local spot = V3.new(boss.Arena.Center.X, boss.Spawn.Y + (who.Lift or 0), boss.Arena.Center.Z)
	local e = actor(BOSS, who.Boss, spot, who.Scale, who.Weapon, who.Look)
	local allowed = { [1] = true }
	local floor = boss.Spawn.Y
	actor(1, nil, V3.new(spot.X, floor, spot.Z - gap))
	for i, at in others or {} do actor(i + 1, nil, V3.new(spot.X + at[2], floor, spot.Z - at[1])); allowed[i + 1] = true end
	if partner then actor(BOSS - 1, who.Boss, V3.new(spot.X + partner[2], spot.Y, spot.Z - partner[1]), 1.7, "IronBullMaul", "IronBull") end
	now += 50
	local from = now
	Attacks.start(BOSS, move, 1, allowed, now)
	local facing
	planted = 0
	local depart = if move.Depart then from + move.Depart else from
	local toward = V3.new(0, 0, -1) -- the foe stood straight ahead when he was warned
	for _ = 1, 400 do
		now += 1 / 60
		if during then during(now - from, spot) end
		local before = #hurt
		local alive = Attacks.step(BOSS, now)
		if now < depart - 0.02 then planted = math.max(planted, math.deg(math.acos(math.clamp(e.Root.CFrame.LookVector:Dot(toward), -1, 1)))) end
		if #hurt > before and not facing then facing = e.Root.CFrame.LookVector end
		if not alive then break end
	end
	return e, spot, facing, from
end
local function hits(id) local n = 0; for _, h in hurt do if h.Id == id then n += 1 end end return n end

local VOSS = { Boss = "TwinSentinels", Scale = 1.2, Weapon = "Guandao", Look = "GeneralZhao" }
local BULL = { Boss = "TwinSentinels", Scale = 1.7, Weapon = "IronBullMaul", Look = "IronBull" }
local HESTER = { Boss = "SovereignWu", Scale = 1.2, Weapon = "Catalyst", Look = "SovereignWu" }
local ANSELM = { Boss = "GrandmasterShen", Scale = 1.3, Weapon = "Guandao", Look = "GrandmasterShen" }

-- 1. Every mark lies on the ground the player sees: a court's stone, or Anselm's lake.
local lift = tonumber(string.match(fs.readFile("src/server/Services/BossArenas.luau"), "Arenas%.FloorLift = ([%d%.]+)")) or -1
for _, case in { { VOSS, "Zhao", "LightningSpear" }, { VOSS, "Zhao", "ThunderQuickstep" }, { BULL, "Bull", "IronCharge" }, { BULL, "Bull", "ColossalHammer" },
	{ HESTER, "Wu", "StarlessSingularity" }, { HESTER, "Wu", "BloodflameRitual" }, { ANSELM, "Shen", "FlowingJian" }, { ANSELM, "Chimera", "BloodWave" } } do
	local boss = World.Bosses[case[1].Boss]
	local court = World.FogGates[boss.FogGate].Court == true
	local stone = boss.Spawn.Y - 3 + (if court then lift else 0)
	cast(case[1], find(case[2], case[3]), 12)
	local low, seen = math.huge, 0
	for _, c in cues do if type(c.Data.y) == "number" and (c.Kind == "Telegraph" or c.Kind == "BossHazard" or c.Kind == "BossStrike") then low = math.min(low, c.Data.y); seen += 1 end end
	check(case[3] .. ": every mark lies on the ground he fights on, not under it", seen >= 2 and low >= stone - 1e-3 and low <= stone + 0.5, string.format("%.2f, ground %.2f, %d cues", low, stone, seen))
end

-- 2. A lunging Twin faces the foe he strikes, however close the foe stands and wherever his brother is.
for _, case in { { VOSS, "Zhao", "LightningSpear" }, { VOSS, "Zhao", "ThunderQuickstep" }, { BULL, "Bull", "IronCharge" } } do
	for _, gap in { 3, 4.5, 5.7, 6, 6.3, 8, 12, 20 } do
		for _, brother in { false, { 14, 0 }, { 10, 8 }, { -20, 0 } } do
			local e, spot, facing = cast(case[1], find(case[2], case[3]), gap, nil, nil, brother or nil)
			local mark = V3.new(spot.X, 0, spot.Z - gap)
			local to = mark - V3.new(e.Root.Position.X, 0, e.Root.Position.Z)
			local off = if facing and to.Magnitude > 0.1 then math.deg(math.acos(math.clamp(V3.new(facing.X, 0, facing.Z).Unit:Dot(to.Unit), -1, 1))) else 180
			check(string.format("%s from %.1f studs%s: he strikes toward his mark", case[3], gap, if brother then string.format(", brother at %d, %d", brother[1], brother[2]) else ""), off < 8 and hits(1) > 0, string.format("%.0f degrees off, %d hits", off, hits(1)))
			check(string.format("%s from %.1f studs%s: he looks at the foe he warns until he leaps", case[3], gap, if brother then string.format(", brother at %d, %d", brother[1], brother[2]) else ""), planted < 8, planted)
		end
	end
end

-- 3. His lane hurts from his feet where he lands to his mark: whoever he passed long before is safe, and so is a foe who dashed through behind him.
for _, case in { { VOSS, "Zhao", "LightningSpear", 20, 1.2 }, { VOSS, "Zhao", "ThunderQuickstep", 20, 1.2 }, { BULL, "Bull", "IronCharge", 28, 1.7 } } do
	for _, brother in { false, { -30, 0 }, { 26, 4 } } do
		local move, gap = find(case[2], case[3]), case[4]
		local e, spot, facing = cast(case[1], move, gap, { { 2, 0 }, { gap / 2, 0 }, { gap, 4 }, { gap, 7 } }, nil, brother or nil)
		local tag = case[3] .. (if brother then ", brother at " .. brother[1] else ", alone")
		check(tag .. ": the foe on the mark is hurt", hits(1) >= 1, hits(1))
		check(tag .. ": where he took off, and halfway, nobody is hurt", hits(2) == 0 and hits(3) == 0, hits(2) .. " " .. hits(3))
		local lane
		for _, k in cues do if k.Kind == "Telegraph" then lane = lane or k.Data end end
		local way = V3.new(lane.x - lane.ox, 0, lane.z - lane.oz)
		check(tag .. ": the mark on the ground has a direction, and it is the way he strikes", way.Magnitude > 0.05 and facing and facing:Dot(way.Unit) > 0.99, way.Magnitude)
		-- five studs behind his feet at the very most: a foe further behind his back is never hurt
		table.clear(hurt)
		local behind = V3.new(e.Root.Position.X, 0, e.Root.Position.Z) - way.Unit * 5.5
		cast(case[1], move, gap, { { -(behind.Z - spot.Z), behind.X - spot.X } }, nil, brother or nil)
		check(tag .. ": nobody 5.5 studs behind his back is hurt", hits(2) == 0, hits(2))
	end
end
do -- the second and third thrust leave his own feet: behind his back is safe, in front of him is not
	local spear = find("Zhao", "LightningSpear")
	cast(VOSS, spear, 20, nil, function(t, spot)
		if t > spear.Windup + 0.1 then entities[1].Root.Position = V3.new(spot.X, entities[1].Root.Position.Y, spot.Z - 14) end -- he dashed through: 3 studs behind Voss's back
	end)
	check("Lightning Spear: a foe who got behind him after the first thrust is not hurt again", hits(1) == 1, hits(1))
	cast(VOSS, spear, 20)
	check("Lightning Spear: a foe who stays on the mark is hurt by all three", hits(1) == 3, hits(1))
	local starts, bad = {}, 0
	for _, k in cues do if k.Kind == "Telegraph" then
		local long = math.sqrt((k.Data.x - k.Data.ox) ^ 2 + (k.Data.z - k.Data.oz) ^ 2)
		table.insert(starts, string.format("%.2f", long))
		if long < 0.05 or long > 6 then bad += 1 end
	end end
	check("Lightning Spear: and each thrust marks the ground it hurts, with a direction", #starts == 3 and bad == 0, table.concat(starts, " "))
end
do -- an attack cut short takes its marks along; one that ran its course does not
	local function cancels() local n = 0; for _, k in cues do if k.Kind == "BossHazardCancel" then n += 1 end end return n end
	for _, case in { { VOSS, "Zhao", "LightningSpear" }, { BULL, "Bull", "IronCharge" }, { HESTER, "Wu", "BloodflameRitual" }, { ANSELM, "Shen", "AbbotSweep" } } do
		local move = find(case[2], case[3])
		cast(case[1], move, 9)
		check(case[3] .. ": run to its end, nothing is taken back", cancels() == 0, cancels())
		cast(case[1], move, 9, nil, function(t) if t > 0.5 then entities[BOSS].Fighter.State = "StanceBroken" end end)
		check(case[3] .. ": broken off in its warning, its marks go", cancels() == 1 and hits(1) == 0, cancels())
	end
end

do -- Cairn's rings run on after his clip lets him go: a flinch in his next move must not wipe them off the screen while they still hurt
	local CAIRN = { Boss = "SlumberingTitan", Scale = 5.8, Weapon = "Unarmed", Look = "SlumberingTitan" }
	local tremor, hand = find("Titan", "WorldTremor"), find("Titan", "CryptHand")
	cast(CAIRN, tremor, 30)
	table.clear(cues)
	Attacks.start(BOSS, tremor, 1, { [1] = true }, now)
	local t0 = now
	while now < t0 + tremor.Hold + 0.2 do now += 1 / 60; Attacks.step(BOSS, now) end
	table.clear(cues)
	Attacks.start(BOSS, hand, 1, { [1] = true }, now)
	entities[BOSS].Fighter.State = "Hitstun"
	Attacks.step(BOSS, now)
	local taken = 0
	for _, k in cues do if k.Kind == "BossHazardCancel" then taken += 1 end end
	check("Cairn: a flinch in his next move leaves his running rings on the screen", taken == 0, taken)
end

-- 4. Anselm: the blade and the claw reach 8.5 and 4.3 studs (measured in his clips); a stud for the body, 1.5 to spare, and nobody behind him.
local function reaches(who, move, ahead, right): boolean
	cast(who, move, 3.4, { { ahead, right } })
	return hits(2) > 0
end
local sweep, grab, glaive = find("Shen", "AbbotSweep"), find("Chimera", "CrimsonEmbrace"), find("Shen", "FlowingJian")
check("Abbot's Sweep: in front it reaches the blade's end", reaches(ANSELM, sweep, 8, 0) and reaches(ANSELM, sweep, 4, 7))
check("Abbot's Sweep: nobody behind him or out of the blade's way is hurt", not reaches(ANSELM, sweep, -6, 0) and not reaches(ANSELM, sweep, 11.5, 0) and not reaches(ANSELM, sweep, -5, 6))
check("Crimson Embrace: he seizes in front of him", (function() cast(ANSELM, grab, 12); return hits(1) == 1 end)())
do
	local e = cast(ANSELM, grab, 12, { { 5, 0 }, { 12, 9 } })
	check("Crimson Embrace: he seizes nobody behind him or nine studs to the side", hits(2) == 0 and hits(3) == 0, hits(2) .. " " .. hits(3))
end
do -- the first warning names every cut to come: on a slow connection the warning of the next one arrives too late to be heard
	local blows = { FlowingJian = 4, WheelOfHeaven = 2, RendingArc = 3 }
	for id, count in blows do
		cast(ANSELM, find("Shen", id) or find("Chimera", id), 6)
		local first, landed = nil, {}
		for _, cue in cues do
			if cue.Kind == "Telegraph" and not first then first = cue.Data end
			if cue.Kind == "BossStrike" then table.insert(landed, cue.Data.at) end
		end
		local right = first ~= nil and type(first.cuts) == "table" and #first.cuts == count and #landed == count
		for n, at in landed do if right and math.abs(first.cuts[n] - at) > 2 / 60 then right = false end end
		check(id .. ": the first warning gives the moment of every cut", right, first and first.cuts and #first.cuts)
	end
	cast(ANSELM, sweep, 6)
	check("a move of one blow sends none", (function() for _, cue in cues do if cue.Kind == "Telegraph" then return cue.Data.cuts == nil end end return false end)())
end
check("Flowing Glaive: four cuts, none past his light", (function() cast(ANSELM, glaive, 6, { { 6 + 17, 0 } }); return hits(1) == 4 and hits(2) == 0 end)(), hits(1) .. " " .. hits(2))
for _, list in Catalog do -- he never starts a move from a stand at a foe it cannot reach
	for _, m in if type(list) == "table" then list else {} do
		if type(m) == "table" and m.MaxRange and not m.Motion and not m.Travel then check(m.Id .. ": he starts it only at a foe it reaches", m.MaxRange <= m.Radius, m.MaxRange) end
	end
end
do -- 22.4 studs a second is a walk: backing away from the first cut on does not answer the other three
	local first = find("Shen", "FlowingJian").Windup
	cast(ANSELM, glaive, 6, nil, function(t, spot) if t > first + 0.2 then entities[1].Root.Position = V3.new(spot.X, entities[1].Root.Position.Y, spot.Z - 6 - (t - first - 0.2) * 22.4) end end)
	check("Flowing Glaive: a player who only walks backwards after the first cut is caught by the second", hits(1) == 2, hits(1))
end
-- 5. Low rings: what lies flat on the ground can be jumped.
local tactics = fs.readFile("src/server/Services/BossTactics.luau")
check("a pursuit's ring can be jumped like the flat ring it is", string.find(tactics, 'Id = "Pursuit".-Height = 4') ~= nil)
check("and so can Anselm's wave and landing", find("Chimera", "BloodWave").Height == 4 and find("Chimera", "GuandaoSkyfall").Height == 4)
-- 6. Skarn's wind blows away from him.
check("Skarn's wind carries the player away from him", string.find(fs.readFile("src/server/Services/BossAttackService.luau"), "push(w, victim, direction(p - point, w.Forward), a.Gust, 0.4)", 1, true) ~= nil)

print(string.format("hit areas: %d passed, %d failed", passed, failed))
if failed > 0 then error("hit areas regression failed") end
