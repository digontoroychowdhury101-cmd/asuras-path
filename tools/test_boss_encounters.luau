--!strict
-- Engine-free checks run directly with work/bin/luau/luau. Runtime components use the companion runner.
local World = require("../src/shared/WorldDefinitions")
local Rules = require("../src/shared/BossEncounterRules")
local Combat = require("../src/simulation/CombatRules")
local Weapons = require("../src/simulation/WeaponSchema")
local Store = require("../src/server/ProfileStore")
local Profile = require("../src/shared/ProfileSchema")
local checks = 0
local function check(value: any, message: string)
	assert(value, message); checks += 1
end
local function near(a: number, b: number): boolean return math.abs(a - b) < 1e-6 end
local roster = { "GrandmasterShen", "VenerableBaize", "SlumberingTitan", "SovereignWu", "TwinSentinels", "AzureWyrm" }
local kinds: { [string]: boolean } = {}
for _, id in roster do
	local boss = assert(World.Bosses[id])
	-- Cutover: only Shen has a gate and a live arena; the archived five keep their data on reserved sites, ungated.
	if boss.Inactive then
		check(World.FogGates[boss.FogGate] == nil and World.Regions[boss.Region] ~= nil, "archived boss has no gate and sits on a reserved site")
	else
		local gate = assert(World.FogGates[boss.FogGate])
		check(gate.Boss == id, "gate binds the right encounter")
		check(World.contains(boss.Arena, gate.Inside.X, gate.Inside.Y, gate.Inside.Z), "entrant lands inside")
		check(not World.contains(boss.Arena, gate.Outside.X, gate.Outside.Y, gate.Outside.Z), "outsider lands outside")
		check(World.regionAt(boss.Arena.Center.X, boss.Arena.Center.Y, boss.Arena.Center.Z) == boss.Region, "arena has a reachable region")
	end
	for index, phase in boss.Phases do
		check(Weapons.Weapons[phase.Weapon] ~= nil, "phase weapon exists")
		check(phase.Attacks and #phase.Attacks >= 2, "archetype has multiple attacks")
		check(World.phaseFor(boss, index, 1, 0) == index, "phase cannot regress")
		if index > 1 then
			check(World.phaseFor(boss, index - 1, 0.51, 0) == index - 1, "phase holds above threshold")
			check(World.phaseFor(boss, index - 1, 0.5, 0) == index, "phase fires on threshold")
			check(World.phaseFor(boss, index - 1, 0.9, 1) == index, "deathblow also transitions")
		end
		for _, attack in phase.Attacks or {} do
			check(Rules.AttackKinds[attack.Kind] == true, "known attack classification")
			check(Rules.impact(10, attack.Windup) >= 10.65, "warning precedes impact")
			check(not attack.Repeats or (attack.Interval or 1) >= Rules.MinimumWarning, "each repeated strike remains reactable")
			kinds[attack.Kind] = true
		end
	end
end
for _, kind in { "PerilousSweep", "PerilousThrust", "PerilousGrab", "Shockwave", "Barrage", "Gravity", "Ritual", "Breath", "Tail" } do
	check(kinds[kind], "roster covers " .. kind)
end
local unblockable, counter = Rules.classify("PerilousSweep")
check(unblockable and counter == "Double Jump", "sweep requires jump")
check(select(2, Rules.classify("PerilousThrust")) == "Deflect", "thrust has a deflect counter")
check(select(2, Rules.classify("PerilousGrab")) == "Slide Dash", "grab has a slide counter")
check(Rules.tightDeflect(5, 5.1) and not Rules.tightDeflect(5, 5.1001) and not Rules.tightDeflect(5.01, 5), "100ms inclusive boundary")
local function fighter(id: number): Combat.Fighter return Combat.new(id, "Jian", 0) end
for _, kind in { "PerilousSweep", "PerilousGrab" } do
	local source, target = fighter(1), fighter(2)
	target.State = "Blocking"
	check(Combat.applyBossAttack(source, target, 5, 20, 20, kind, true, {}) == "Hit", "perilous bypasses guard")
	check(target.ActiveHP < target.MaxHP, "blocked perilous still deals damage")
	if kind == "PerilousGrab" then check(target.State == "Recovery" and target.InvulnerableUntil > 5, "grab locks cinematic victim") end
end
-- A boss warning tells the truth about the guard: it reads Heavy exactly when a held guard blocks the attack.
for kind in Rules.AttackKinds do
	local source, target = fighter(1), fighter(2)
	target.State = "Blocking"
	local blocked = Combat.applyBossAttack(source, target, 5, 20, 20, kind, true, {}) == "Blocked"
	check((Rules.warning(kind) == "Heavy") == blocked, "the " .. kind .. " warning matches the held-guard rule")
end
-- Stage 2: the thrust shares the ordinary deflect rule (half-tick tolerance, injury/spam scaling) but is
-- capped at the baseline window, so a widened window (0.4 here) never widens a perilous deflect.
local HALF = 0.5 / 60
for _, timing in { 0, 0.05, 0.1, 0.1 + HALF - 1e-4, 0.1 + 1 / 60, -0.001, -1 / 60 } do
	local source, target = fighter(1), fighter(2)
	source.PostureCapacity = 400
	target.State, target.DeflectPressedAt, target.DeflectWindow = "Deflecting", 5, 0.4
	local outcome = Combat.applyBossAttack(source, target, 5 + timing, 20, 30, "PerilousThrust", true, {})
	local valid = timing >= -HALF and timing <= 0.1 + HALF
	check((outcome == "Deflected") == valid, "boss thrust ignores the ordinary wide deflect window")
	if valid then check(source.Posture >= 75 and target.ActiveHP == target.MaxHP, "tight deflect reflects massive posture") end
end
do
	local source, target = fighter(1), fighter(2)
	Combat.cinematic(target, 10, 2.4)
	check(Combat.applyBossAttack(source, target, 11, 40, 30, "PerilousGrab", true, {}) == "Whiff", "phase sequence is invulnerable")
	check(not Combat.isInvulnerable(target, 12.5), "invulnerability expires")
end
check(not Rules.waveHit(30, 0, 0.5, 0.4, 30, 100, 9), "wave does not hit before arrival")
check(Rules.waveHit(30, 0, 1, 0.9, 30, 100, 9), "wave hits on arrival")
check(Rules.waveHit(30, 0, 1.5, 0.5, 30, 100, 9), "swept collision survives a delayed frame")
check(not Rules.waveHit(30, 10, 1, 0.9, 30, 100, 9), "air glide clears frost")
check(not Rules.waveHit(105, 0, 4, 3, 30, 100, 9), "wave respects its radius")
check(Rules.segmentHit(10, 2, 0, 0, 30, 0, 3) and not Rules.segmentHit(10, 5, 0, 0, 30, 0, 3), "thrust corridor collision")
check(not Rules.shouldClose(60, 10, 12, 40, 2.5) and Rules.shouldClose(60, 10, 12.5, 40, 2.5), "range clamp needs sustained distance")
check(not Rules.shouldClose(39, 0, 20, 40, 2.5), "range clamp stops in melee")
check(Rules.enrage(1, false) and not Rules.enrage(1, true) and not Rules.enrage(2, false), "survivor enrages once")
check(Rules.lifecycle(1, false, true) == "Sealed", "fog remains sealed with a survivor")
check(Rules.lifecycle(0, false, true) == "Reset", "party wipe releases fog")
check(Rules.lifecycle(1, true, true) == "Victory", "defeat releases fog")
check(Rules.lifecycle(1, false, false) == "Reset", "missing boss releases fog")
-- Barrier never traps (ticket 10): leaving, KO and reset all end sealed with nobody inside, and nothing
-- the coordinator or a respawn can place a player lands where the barrier re-captures them.
do
	local shen = World.Bosses.GrandmasterShen
	local gate = assert(World.FogGates[shen.FogGate])
	local o, t = gate.Outside, gate.Trigger
	check(not World.contains(t, o.X, o.Y, o.Z), "expelled player is outside the capture trigger")
	-- A walled domain (the old summit) expels into the next region; Shen's lake (win-106) is open water in the Bellwood, so its
	-- outside point is the causeway at the temple stair, outside the arena and its trigger (checked above).
	check(gate.Summons == true or World.regionAt(o.X, o.Y, o.Z) ~= shen.Region, "outside point is not in the domain region")
	local dx, dy, dz = o.X - gate.Placement.X, o.Y - gate.Placement.Y, o.Z - gate.Placement.Z
	check(math.sqrt(dx * dx + dy * dy + dz * dz) > 18, "expelled player is beyond the prompt radius")
	for id, altar in World.Altars do
		local s = altar.Spawn
		check(not World.contains(shen.Arena, s.X, s.Y, s.Z) and not World.contains(t, s.X, s.Y, s.Z), "respawn point never inside the arena or trigger: " .. id)
	end
	-- Every way the last participant can end (KO, respawning, left, disconnected) is living == 0 -> Reset, never Sealed.
	check(Rules.lifecycle(0, false, true) == "Reset", "KO or left or respawning participants release the fog")
	check(Rules.lifecycle(0, false, false) == "Reset", "KO with the boss already gone releases the fog")
	check(Rules.lifecycle(2, false, true) == "Sealed" and Rules.lifecycle(1, false, true) == "Sealed", "a living participant keeps it sealed, one leaver does not release")
end
for _, amount in { 0, 1, 4000, 6401 } do
	local total = 0
	local drops = Rules.loot(amount, 12)
	for _, drop in drops do total += drop.Amount; check(near(drop.X^2 + drop.Z^2, 49), "loot disperses radially") end
	check(#drops == 12 and total == amount, "loot conserves reward")
end
-- Persistence is the actual store transaction, including replay and rejoin behavior.
local data: any = {}
local db: any = { UpdateAsync = function(_self: any, key: string, transform: any): any
	local value = transform(Store.Copy(data[key])); if value ~= nil then data[key] = Store.Copy(value) end
	return Store.Copy(data[key])
end }
local store = Store.new(db, Profile, { owner = "boss-tests", attempts = 3, leaseSeconds = 180, now = function() return 1000 end, wait = function() end })
check(store:Load(901) ~= nil, "profile opens")
local before = store:Souls(901).essence
for _, id in roster do
	check(store:RecordBossDefeat(901, id, World.Bosses[id].Essence), "boss reward commits")
	check(store:Souls(901).world.bosses[id], "boss flag persists")
end
local banked = store:Souls(901).essence
check(banked > before, "victory banks essence")
check(store:RecordBossDefeat(901, "GrandmasterShen", World.Bosses.GrandmasterShen.Essence), "duplicate victory is idempotent")
check(store:Souls(901).essence == banked, "duplicate victory does not duplicate loot")
check(store:Release(901), "profile closes durably")
local rejoined = Store.new(db, Profile, { owner = "boss-rejoin", attempts = 3, leaseSeconds = 180, now = function() return 1001 end, wait = function() end })
check(rejoined:Load(901) ~= nil, "profile rejoins")
for _, id in roster do check(rejoined:Souls(901).world.bosses[id], "all six boss flags survive rejoin") end
check(rejoined:Souls(901).essence == banked, "banked essence survives rejoin")
-- Fog-gate refusals must reach the player: source-level (needs @lune/fs; skipped under plain luau, run by lune_compat --all).
local okFs, fs = pcall(function() return require("@lune/fs") end) -- literal require so lune_compat rewrites it
if okFs then
	local world: string = fs.readFile("src/server/Services/WorldService.luau")
	local ui: string = fs.readFile("src/client/Controllers/InterfaceController.luau")
	local body = string.match(world, "local function traverseGate.-\nend\n")
	check(body ~= nil, "traverseGate found")
	local seen = 0
	for reason in string.gmatch(body or "", 'return false, "(%w+)"') do
		seen += 1
		check(string.find(ui, "\n\t" .. reason .. ' = "', 1, true) ~= nil or string.find(ui, '["' .. reason .. '"]', 1, true) ~= nil, "REASONS text for refusal " .. reason)
	end
	check(seen >= 6, "every traverseGate refusal inspected")
	check(string.find(world, 'traverseGate(player.UserId, gate)\n\t\t\tplayer:SetAttribute("AsuraResult", (if ok then "" else "!") .. reason)', 1, true) ~= nil, "gate prompt publishes AsuraResult")
	-- Baseline rule (fb51a42): one sealed fight per gate (ArenaOccupied), simultaneous entrants/arena occupants join at seal, felled is per-player permanent
	-- once the win is paid (settled, 26 Dec: a win under a tenth of the damage may still be earned).
	check(string.find(body or "", 'if settled(s, gate.Boss) then return false, "BossFelled" end\n\tif fights[gate.Id] then return false, "ArenaOccupied" end', 1, true) ~= nil, "participant rule unchanged from baseline")
	-- Trap: a player already inside the arena (reset/teleport) walking out across the trigger never seals; only one seen outside first does.
	local gates = string.match(world, "local function updateGates.-\nend\n") or ""
	check(string.find(gates, "and wasArmed[userId] and (inBounds(gate.Trigger", 1, true) ~= nil, "trigger requires an outside-first entrant")
	check(string.find(gates, "if not inBounds(boss.Arena, p) then\n\t\t\t\t\tgateArmed[userId] = true", 1, true) ~= nil, "outside the arena arms the trigger")
	check(string.find(gates, "elseif not inBounds(reach, p) then\n\t\t\t\t\tgateArmed[userId] = nil", 1, true) ~= nil, "inside the arena clear of the trigger disarms")
	-- Engine gate.Trigger.Size is a plain {X,Y,Z} table: run the real `reach` line with a Vector3 that has no arithmetic.
	do
		local line = assert(string.match(gates, "\n\t\t(local reach = [^\n]+)"), "reach line present")
		local fake: any = { new = function(x: number, y: number, z: number) return { X = x, Y = y, Z = z } end }
		local chunk = assert((loadstring :: any)("local gate, Vector3 = ...\n" .. line .. "\nreturn reach"))
		local g = assert(World.FogGates[World.Bosses.GrandmasterShen.FogGate])
		local ok, reach = pcall(chunk, { Trigger = { Center = g.Trigger.Center, Size = { X = g.Trigger.Size.X, Y = g.Trigger.Size.Y, Z = g.Trigger.Size.Z } } }, fake)
		check(ok and reach.Size.X == g.Trigger.Size.X + 4 and reach.Size.Z == g.Trigger.Size.Z + 4, "disarm margin adds 4 studs to the plain-table trigger size")
	end
	-- Walk-in (Mac 02): with the shipped data, every foot sample between outside and the trigger stays armed (no strip disarms a walker).
	do
		local shen = World.Bosses.GrandmasterShen
		local g = assert(World.FogGates[shen.FogGate])
		local c, sz = g.Trigger.Center, g.Trigger.Size
		local reach = { Center = c, Size = { X = sz.X + 4, Y = sz.Y + 4, Z = sz.Z + 4 } }
		local armedNow = true
		for z = g.Outside.Z, c.Z - sz.Z * 0.5, -0.25 do
			local inArena = World.contains(shen.Arena, c.X, g.Inside.Y + 3, z)
			if inArena and not World.contains(reach, c.X, g.Inside.Y + 3, z) then armedNow = false end
		end
		check(armedNow, "walking in from the outside point reaches the trigger still armed")
	end
	-- Retired builders stay unreachable from boss arenas.
	local arenas: string = fs.readFile("src/server/Services/BossArenas.luau")
	for _, name in { "CampaignTerrain", "MonasteryService", "CampaignWorld", "MonasteryTerrain" } do
		check(string.find(arenas, name, 1, true) == nil, "BossArenas does not reference " .. name)
	end
end
-- Arena floor never coplanar with the terrain pad (z-fight panels, 10e): source-level, needs @lune/fs.
if okFs then
	local Overworld = require("../src/shared/Overworld")
	local src: string = fs.readFile("src/server/Services/BossArenas.luau")
	local lift = tonumber(string.match(src, "Arenas%.FloorLift = ([%d%.]+)"))
	check(lift ~= nil and string.find(src, "boss.Spawn.Y - 3 + Arenas.FloorLift", 1, true) ~= nil, "floor and approach tops use FloorLift")
	local barrier = Overworld.Barrier
	local top = barrier.BossSpawn.Y - 3 + (lift or 0)
	local c, s = barrier.Arena.Center, barrier.Arena.Size
	local minGap, maxGap = math.huge, -math.huge
	for fx = -1, 1, 0.25 do
		for fz = -1, 1, 0.25 do
			local gap = top - (Overworld.heightAt(c.X + fx * s.X / 2, c.Z + fz * s.Z / 2) + 2) -- written voxel surface = heightAt + 2
			minGap, maxGap = math.min(minGap, gap), math.max(maxGap, gap)
		end
	end
	check(minGap >= 0.05, "the summit pad still seats the original slab without overlap")
	check(maxGap <= 2, "the summit pad still sits within one step of its original slab")
	-- Reserved (archived) sites: the spawn and the future slab top (spawn - 3 + FloorLift) sit just on the terrain
	-- at the arena centre. Baize's was 89 studs in the air and Wu's 236 under the ravine floor (Play, v238).
	for id, site in Overworld.ReservedArenas do
		local c = site.Arena.Center
		if id == "SlumberingTitan" and Overworld.UnderhallEnabled then
			-- Underground: the Titan stands on the Underhall's drawn slate, and the hall's roof stays under the shelf's surface.
			local hall = require("../src/shared/UnderhallLayout")
			local floor = hall.Origin[2] + hall.FloorTop
			local roof = hall.Origin[2] + hall.Hall.Center[2] + hall.Hall.Size[2] / 2
			check(c.Y == math.ceil(floor + 4.5), string.format("reserved %s stands on the Underhall floor (%.1f over %d)", id, c.Y, floor))
			check(roof < Overworld.heightAt(c.X, c.Z) - 8, "the Underhall's roof stays under the shelf's written crust")
		else
			local gap = c.Y - 3 + (lift or 0) - (Overworld.heightAt(c.X, c.Z) + 2)
			check(gap >= 0.05 and gap <= 2, string.format("reserved %s floor sits on the terrain (gap %.1f)", id, gap))
		end
	end
end
-- Arena entrance faces (ArenaFaces): unset keeps the original north layout exactly; the other faces rotate it.
do
	local Faces = require("../src/shared/ArenaFaces")
	local size = { X = 220, Z = 200 }
	local north = Faces.walls(size, nil)
	local legacy = { -- the hard-coded north layout this replaced
		{ { 2, 100, 200 }, { -110, 48, 0 } }, { { 2, 100, 200 }, { 110, 48, 0 } }, { { 220, 100, 2 }, { 0, 48, -100 } },
		{ { 97, 100, 2 }, { -61.5, 48, 100 } }, { { 97, 100, 2 }, { 61.5, 48, 100 } },
	}
	check(#north == 5, "five perimeter pieces with an entrance")
	for i, want in legacy do
		for k = 1, 3 do
			check(near(north[i].Size[k], want[1][k]) and near(north[i].Offset[k], want[2][k]), "unset entrance keeps the north layout, piece " .. i)
		end
	end
	local a = Faces.approach(size, nil)
	check(near(a.Offset[3], 120) and a.Size[3] == 40 and a.Size[1] == 30, "unset entrance keeps the north approach slab")
	for _, face in { "+Z", "-Z", "+X", "-X" } do
		local nx, nz = Faces.normal(face :: any)
		local walls = Faces.walls(size, face :: any)
		check(#walls == 5, face .. ": five perimeter pieces")
		local onFace, gapOk = 0, true
		for _, w in walls do
			local out = if nx ~= 0 then w.Offset[1] * nx else w.Offset[3] * nz
			local half = if nx ~= 0 then size.X / 2 else size.Z / 2
			if near(out, half) then
				onFace += 1
				local along = if nx ~= 0 then math.abs(w.Offset[3]) - w.Size[3] / 2 else math.abs(w.Offset[1]) - w.Size[1] / 2
				gapOk = gapOk and near(along, Faces.Aperture / 2)
			end
		end
		check(onFace == 2 and gapOk, face .. ": the entrance face is split round a 26-stud aperture")
		local ap = Faces.approach(size, face :: any)
		local out = if nx ~= 0 then ap.Offset[1] * nx else ap.Offset[3] * nz
		local depth = if nx ~= 0 then ap.Size[1] else ap.Size[3]
		local half = if nx ~= 0 then size.X / 2 else size.Z / 2
		check(near(out - depth / 2, half) and ap.Offset[2] == -2, face .. ": the approach slab starts at the entrance face, outside the floor")
	end
	check(not pcall(Faces.walls, size, "up" :: any), "an unknown entrance face is refused")
end
print(string.format("Boss encounters: %d checks passed", checks))
